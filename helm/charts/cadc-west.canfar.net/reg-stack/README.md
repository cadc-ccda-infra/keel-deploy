# cadc-west-reg-stack

Umbrella chart for the CADC West **reg** (IVOA Registry) deployment.

| Dependency | Source | Role |
| ---------- | ------ | ---- |
| `reg` | `oci://images.opencadc.org/core/charts/reg` | OpenCADC registry service |
| `reg-oai-cadc-content` | `../reg-oai-cadc-content` | OAI-PMH XML ConfigMap (optional) |

Environment overlays live in `helm/values/cadc-west.canfar.net/reg-stack/`. Enable OAI publishing with:

```yaml
oai:
  enabled: true

reg:
  application:
    authority: cadc.nrc.ca
  volumeMounts:
    # ... plus oai-content and reg-properties mounts (see staging.yaml)
```

OAI volume `configMap.name` values must match the Argo CD Helm release name (by default the `Application` metadata.name), e.g. `cadc-reg-staging-oai-content` for staging.

After changing `Chart.yaml` dependencies, from this directory:

```bash
helm dependency update
```