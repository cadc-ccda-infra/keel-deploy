# Skaha Metrics deployment

The Science Platform Metrics API is **not** a separate Argo CD application. It ships in the published **Skaha Helm chart** (chart **>= 1.10.1**) under the top-level `metrics` key and is always required on that chart. Skaha and Metrics share one Helm release. Skaha `GET /skaha/v1/session?view=stats` reads cluster **capacity** and **allocated** from Metrics instead of listing nodes.

This document describes how that stack is wired on CANFAR. Chart templates and the Metrics HTTP contract live in the [science-platform](https://github.com/opencadc/science-platform) repository; this repo owns **chart version pins**, **values**, and **Argo CD Applications**.

## Architecture

```mermaid
flowchart LR
  Portal[Science Portal] --> Skaha["Skaha Tomcat\n/skaha/v1/session?view=stats"]
  Skaha -->|"SKAHA_METRICS_BACKEND_URL"| Metrics["Metrics API :8000"]
  Metrics --> Redis[(Release Redis)]
  Metrics --> CQ["Kueue ClusterQueues\ncadc and src"]
  Skaha --> LR[Session LimitRange]
```

- **Science Portal** calls Skaha `view=stats` (platform load). It does not call Metrics directly.
- **Skaha** uses the in-cluster Metrics Service URL the chart injects as `SKAHA_METRICS_BACKEND_URL`. There is no in-process stats cache; Metrics owns Redis TTL and snapshot freshness.
- **Metrics** aggregates **platform** totals from the configured Kueue ClusterQueues. Cohort membership is not a Metrics source. Platform GPU capacity is the sum of those queues' `nvidia.com/gpu` **nominalQuota** (today `cadc` 32 + `src` 0). ResourceFlavor CRs and node allocatable are not inputs.
- **LimitRange** in the session namespace supplies per-session ceilings (`maxCPUCores` / `maxRAM` / `maxGPU` on the stats payload). That is independent of Kueue quota.
- Metrics has **no public ingress** on CANFAR. Edge debugging of Metrics is optional and off by default.

When Metrics is unreachable or the platform report is not usable, Skaha returns **503** with `"Platform statistics unavailable"` (fail closed). Unrelated Skaha routes do not require Metrics.

## Where it is deployed

| Environment | Argo Application | Namespace | Hostname | Metrics |
| ----------- | ---------------- | --------- | -------- | ------- |
| canfar.net staging | [`canfar-skaha-staging`](../argocd/applications/canfar.net/skaha/staging.yaml) | `canfar-system-staging` | `staging.canfar.net` | required (`metrics`) |
| canfar.net production | [`canfar-skaha-prod`](../argocd/applications/canfar.net/skaha/prod.yaml) | `canfar-system-production` | `ws-uv.canfar.net` | required (`metrics`) |
| src.canfar.net staging | [`src-skaha-staging`](../argocd/applications/src.canfar.net/skaha/staging.yaml) | `canfar-src-staging` | `staging-src.canfar.net` | disabled in overlay where applicable |
| src.canfar.net production | [`src-skaha-prod`](../argocd/applications/src.canfar.net/skaha/prod.yaml) | `canfar-src-production` | `src.canfar.net` | disabled in overlay where applicable |

canfar.net Metrics still lists **both** ClusterQueues (`cadc` and `src`) so platform totals cover the whole Keel cluster. canfar.net Skaha only routes sessions to Community/CQ `cadc`; listing `src` does not launch SRC sessions. SRC Skaha does not run a second Metrics copy.

Staging and prod canfar.net Skaha both read the same ClusterQueues. `cadc` admits `canfar-workloads` and `canfar-staging-workloads` into one nominal quota, so both overlays see the same platform GPU capacity and cluster-wide allocated usage.

[`helm/values/canfar.net/skaha/integration.yaml`](../helm/values/canfar.net/skaha/integration.yaml) only sets `METRICS_ENVIRONMENT`. There is no canfar.net Skaha integration Application in this repo yet.

## GitOps sources

```text
argocd/applications/canfar.net/skaha/
  staging.yaml          # Harbor chart + base.yaml + staging.yaml
  prod.yaml

helm/values/canfar.net/skaha/
  base.yaml             # shared Skaha defaults
  staging.yaml          # metrics + telemetry + hostname
  prod.yaml
  integration.yaml      # METRICS_ENVIRONMENT stub only

helm/values/src.canfar.net/skaha/
  staging.yaml          # Metrics off / not co-driving platform stats for SRC
```

Each Skaha Application pulls the **skaha** chart from `oci://images.opencadc.org/platform/charts/skaha` (`targetRevision` on the Application) and overlays values from this Git repo (`ref: values`). Do not treat `deployments/helm/applications/archived/skaha` as the install source. Do not sync a leftover `metricsBackend` key against chart >= 1.10.1; that key fails the render.

Kueue ClusterQueues that Metrics reads are documented in [Kueue ClusterQueues](kueue.md).

## Values that matter

Operational knobs live under `metrics` in the environment overlay. Chart defaults apply for probes, Service shape, and resource requests unless you override them.

| Key | Role on CANFAR |
| --- | -------------- |
| `metrics.platformName` | Platform path segment / `SKAHA_METRICS_PLATFORM_NAME` (default `canfar`). |
| `metrics.clusterName` | Must match the Mimir/Prometheus **`cluster`** label (`keel-prod` on this cluster). |
| `metrics.rbac.enabled` | Chart-owned Kueue ClusterRole. **Leave `false` on keel-prod** (see [RBAC](#rbac)). |
| `metrics.rbac.namespaces` | Workload namespaces Metrics may list LocalQueues in (User reports). Must match the sessions namespace for that overlay. |
| `metrics.image.tag` | Metrics image pin. |
| `metrics.prometheus.url` / `metrics.otlp.endpoint` | PromQL base and OTLP push target. |
| `metrics.env` | Additional `METRICS_*` map (queues, nested `METRICS_OTEL__*`). |
| `telemetry.controller` / `telemetry.otlp` | Skaha Tomcat OTLP metrics. `telemetry.metrics` stays `false` (reserved). |

Typical env keys in the canfar.net overlays:

- `METRICS_PROVIDERS__KUEUE__CLUSTER_QUEUES` — `'["cadc","src"]'` (JSON array string)
- Nested `METRICS_OTEL__*` — Metrics application OTLP (see [Telemetry](#telemetry))

List-valued Metrics settings are **JSON arrays**, not comma-separated strings. Queue names here must match the live ClusterQueue objects.

`metrics.rbac.namespaces` (or matching `METRICS_PROVIDERS__KUEUE__NAMESPACES`) must be the sessions workload namespace for that overlay:

| Overlay | Sessions namespace | Metrics namespaces |
| ------- | ----------------- | ------------------ |
| staging | `canfar-staging-workloads` | `canfar-staging-workloads` |
| prod | `canfar-workloads` | `canfar-workloads` |

Platform GPU does not use that list. User LocalQueue listing does.

Redis: empty `metrics.redis.url` uses this release's Bitnami Redis (`redis://…-redis-master…:6379/0`). Set the URL only for a different Redis. Cache integrity uses the chart-owned generate-once Secret, not a plaintext key in `metrics.env`.

Public Metrics ingress stays off. Skaha talks to:

```text
http://<release>-skaha-metrics-api.<namespace>.svc.keel-prod.local:8000
```

(Exact Service name follows the chart; confirm with `kubectl -n <ns> get svc`.)

## RBAC

Capsule on **keel-prod** forbids this tenant from creating or modifying `ClusterRole` / `ClusterRoleBinding`. GitOps therefore keeps:

```yaml
metrics:
  rbac:
    enabled: false
rbac:
  clusterRole:
    create: false
```

Do not flip those on in this cluster. ClusterQueue `get`/`list` for the Metrics identity is **ambient** (provisioned outside the Skaha release). Namespaced LocalQueue Role/RoleBinding in tenant namespaces such as `canfar-workloads` remains allowed.

The Metrics process uses the release ServiceAccount token to read Kueue. Confirm that ServiceAccount can:

```bash
kubectl auth can-i get clusterqueues.kueue.x-k8s.io --as=system:serviceaccount:<namespace>:<sa>
kubectl auth can-i list clusterqueues.kueue.x-k8s.io --as=system:serviceaccount:<namespace>:<sa>
```

Platform metrics fail closed if those grants are missing.

## Telemetry

Roll Metrics OTEL independently of Skaha. Chart `telemetry.metrics` remains `false`; Metrics export is nested `METRICS_OTEL__*` and/or `metrics.otlp.endpoint`.

On keel-prod the Prometheus OTLP receiver is **not** classic `:4318`. Use the operator Service:

| Workload | Setting | Endpoint |
| -------- | ------- | -------- |
| Metrics | `metrics.otlp.endpoint` (or nested OTEL env) | `http://prometheus-operated.monitoring.svc:9090/api/v1/otlp/v1/metrics` |
| Skaha Tomcat | `telemetry.otlp.destination` | `http://prometheus-operated.monitoring.svc:9090/api/v1/otlp` (Java agent appends `/v1/metrics`) |

`prometheus.monitoring.svc` does not resolve; use `prometheus-operated.monitoring.svc`.

## Verify

Substitute the Argo release name and namespace for the environment you are checking.

```bash
# Workload
kubectl -n canfar-system-staging get deploy,svc -l app.kubernetes.io/component=metrics-api

# In-cluster health (path is /healthz or /readyz depending on the pinned Metrics image)
kubectl -n canfar-system-staging exec deploy/canfar-skaha-staging-skaha-metrics-api -- \
  python3 -c 'import urllib.request; print(urllib.request.urlopen("http://127.0.0.1:8000/healthz").read().decode())'

# Platform report
kubectl -n canfar-system-staging exec deploy/canfar-skaha-staging-skaha-metrics-api -- \
  python3 -c 'import urllib.request; print(urllib.request.urlopen("http://127.0.0.1:8000/apis/canfar.net/v1alpha1/metrics/platform/canfar").read().decode())'

# Authenticated platform stats (anonymous GET returns 400: no group memberships)
curl -E "$CADCPROXY" "https://staging.canfar.net/skaha/v1/session?view=stats"
```

Expect `view=stats` **200** with cluster capacity/allocated aligned to the Metrics snapshot (GPU capacity **32** after the ClusterQueue sync), plus session ceilings from LimitRange. A Metrics outage should produce **503**, not zeros from node listing.

Science Portal platform-load on the same hostname is the user-facing check of the same Skaha route.

## Changing the deployment

1. Edit the environment overlay under `helm/values/<domain>/skaha/`.
2. Pin a new chart version only in the matching `argocd/applications/.../skaha/*.yaml` (`targetRevision`), after that chart is published to Harbor.
3. Keep `METRICS_PROVIDERS__KUEUE__CLUSTER_QUEUES` in lockstep with ClusterQueue names ([Kueue ClusterQueues](kueue.md)).
4. Keep `metrics.rbac.namespaces` equal to that overlay's sessions workload namespace.
5. Leave SRC without a second Metrics workload unless you intend one in the SRC Skaha release.
