# reg OAI content

Static OAI-PMH XML for CADC `reg` on CADC West. OpenCADC expects this tree at `/content`; authority is in `/config/reg.properties`.

## Layout

- `content/` — source XML (directory structure preserved in Git).
- `staging/` — ConfigMaps for `cadc-reg-staging` (Argo CD third source on the staging Application).
- `Dockerfile` — optional content image for a future init-based mount when the reg chart supports it.

## Staging

- Helm values: `helm/values/cadc-west.canfar.net/reg/staging-oai.yaml` (volume mounts + `configMap.items` paths).
- Manifests: `staging/reg-properties-configmap.yaml`, `staging/oai-content-configmap.yaml`.

After editing `content/`:

```bash
./manifests/canfar.net/reg/generate-oai-configmap.sh
```

Commit the updated `staging/oai-content-configmap.yaml` and `staging-oai.yaml`.