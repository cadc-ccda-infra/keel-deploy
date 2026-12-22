{{- define "reg-oai-cadc-content.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "reg-oai-cadc-content.configMapName" -}}
{{- printf "%s-oai-content" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "reg-oai-cadc-content.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
app.kubernetes.io/name: {{ include "reg-oai-cadc-content.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}