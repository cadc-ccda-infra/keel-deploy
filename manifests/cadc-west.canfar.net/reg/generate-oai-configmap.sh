#!/usr/bin/env bash
# Regenerate OAI ConfigMap manifest and Helm staging-oai.yaml volume items.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$ROOT/../../.." && pwd)"
CONTENT_DIR="$ROOT/content"
CM_NAME="cadc-reg-staging-oai-content"
OUT_CM="$ROOT/staging/oai-content-configmap.yaml"
OUT_VALUES="$REPO_ROOT/helm/values/cadc-west.canfar.net/reg/staging-oai.yaml"

if [[ ! -d "$CONTENT_DIR" ]]; then
  echo "missing $CONTENT_DIR" >&2
  exit 1
fi

mkdir -p "$(dirname "$OUT_CM")"

{
  echo "apiVersion: v1"
  echo "kind: ConfigMap"
  echo "metadata:"
  echo "  name: ${CM_NAME}"
  echo "  labels:"
  echo "    app.kubernetes.io/instance: cadc-reg-staging"
  echo "data:"
  while IFS= read -r -d '' f; do
    rel="${f#${CONTENT_DIR}/}"
    key="${rel//\//__}"
    echo "  ${key}: |"
    sed 's/^/    /' "$f"
  done < <(find "$CONTENT_DIR" -type f ! -path '*/\.*' -print0 | sort -z)
} >"$OUT_CM"

{
  echo "# OAI staging mounts — generated from manifests/canfar.net/reg/content/"
  echo "# Regenerate: manifests/canfar.net/reg/generate-oai-configmap.sh"
  echo "volumeMounts:"
  echo "  - mountPath: /usr/share/tomcat/.ssl/"
  echo "    name: servops-cert"
  echo "    readOnly: true"
  echo "  - name: oai-content"
  echo "    mountPath: /content"
  echo "    readOnly: true"
  echo "  - name: reg-properties"
  echo "    mountPath: /config/reg.properties"
  echo "    subPath: reg.properties"
  echo "    readOnly: true"
  echo "volumes:"
  echo "  - name: servops-cert"
  echo "    secret:"
  echo "      defaultMode: 420"
  echo "      secretName: servops-clientcert"
  echo "  - name: oai-content"
  echo "    configMap:"
  echo "      name: ${CM_NAME}"
  echo "      items:"
  while IFS= read -r -d '' f; do
    rel="${f#${CONTENT_DIR}/}"
    key="${rel//\//__}"
    printf '        - key: %s\n          path: %s\n' "$key" "$rel"
  done < <(find "$CONTENT_DIR" -type f ! -path '*/\.*' -print0 | sort -z)
  echo "  - name: reg-properties"
  echo "    configMap:"
  echo "      name: cadc-reg-staging-reg-properties"
} >"$OUT_VALUES"

echo "wrote $OUT_CM"
echo "wrote $OUT_VALUES"