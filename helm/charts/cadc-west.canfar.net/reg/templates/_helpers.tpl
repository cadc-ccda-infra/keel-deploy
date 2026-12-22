{{- define "cadc-west-reg.regPropertiesConfigMapName" -}}
{{- printf "%s-reg-properties" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}