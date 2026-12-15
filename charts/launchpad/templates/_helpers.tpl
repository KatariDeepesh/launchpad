{{/*
Reusable template snippets. Files starting with "_" render nothing on their own.
*/}}

{{/* Base name for every resource, e.g. "launchpad" for release "launchpad". */}}
{{- define "launchpad.fullname" -}}
{{- .Release.Name | trunc 50 | trimSuffix "-" -}}
{{- end -}}

{{/* Labels added to every resource. */}}
{{- define "launchpad.labels" -}}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Labels a Service and Deployment use to find their pods.
Call with a dict: (dict "root" $ "component" "api")
*/}}
{{- define "launchpad.selectorLabels" -}}
app.kubernetes.io/name: {{ .root.Chart.Name }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end -}}

{{/* Service names, used both for the Services and in connection URLs. */}}
{{- define "launchpad.postgresHost" -}}
{{ include "launchpad.fullname" . }}-postgres
{{- end -}}

{{- define "launchpad.redisHost" -}}
{{ include "launchpad.fullname" . }}-redis
{{- end -}}

{{/* Secret that holds the Postgres password (key "password"): yours, or the chart's own. */}}
{{- define "launchpad.postgresSecretName" -}}
{{- if .Values.postgres.auth.existingSecret -}}
{{ .Values.postgres.auth.existingSecret }}
{{- else -}}
{{ include "launchpad.fullname" . }}-postgres
{{- end -}}
{{- end -}}
