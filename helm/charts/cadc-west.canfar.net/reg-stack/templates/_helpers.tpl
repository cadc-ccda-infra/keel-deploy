{{- define "cadc-west-reg-stack.regPropertiesConfigMapName" -}}
{{- printf "%s-reg-properties" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}