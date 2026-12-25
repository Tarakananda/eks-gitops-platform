{{- define "platform-api.name" -}}platform-api{{- end -}}
{{- define "platform-api.labels" -}}
app.kubernetes.io/name: platform-api
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}
{{- define "platform-api.selectorLabels" -}}
app.kubernetes.io/name: platform-api
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}
