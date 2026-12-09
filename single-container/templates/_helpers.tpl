{{/*
Expand the name of the chart.
*/}}
{{- define "<CHARTNAME>.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "<CHARTNAME>.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "<CHARTNAME>.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "<CHARTNAME>.labels" -}}
helm.sh/chart: {{ include "<CHARTNAME>.chart" . }}
{{ include "<CHARTNAME>.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "<CHARTNAME>.selectorLabels" -}}
app.kubernetes.io/name: {{ include "<CHARTNAME>.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "<CHARTNAME>.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "<CHARTNAME>.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Get the name of the persistent volume claim
*/}}
{{- define "<CHARTNAME>.pvcName" -}}
  {{- if .Values.persistence.existingClaim -}}
    {{- printf "%s" (tpl .Values.persistence.existingClaim $) -}}
  {{- else -}}
      {{- printf "%s" (include "<CHARTNAME>.fullname" .) -}}
  {{- end -}}
{{- end -}}

{{/*
Port of the Service used by the Ingress, the HTTPRoute and the test pod.
It must be one of service.ports: otherwise they target a port the Service does
not expose and traffic never arrives.
*/}}
{{- define "<CHARTNAME>.servicePort" -}}
{{- $port := .Values.service.servicePort -}}
{{- $ports := list -}}
{{- range .Values.service.ports }}
{{- $ports = append $ports (toString .port) -}}
{{- end }}
{{- if not $ports -}}
{{- fail "service.ports is empty: the Ingress, the HTTPRoute and the test pod need a Service" -}}
{{- end -}}
{{- if not (has (toString $port) $ports) -}}
{{- fail (printf "service.servicePort (%v) must be one of the ports in service.ports (%s)" $port (join ", " $ports)) -}}
{{- end -}}
{{- $port -}}
{{- end -}}

{{/*
"true" when one of the mount paths is /tmp, with or without a trailing slash.
Argument: list of mount paths.
*/}}
{{- define "<CHARTNAME>.mountsTmp" -}}
{{- range . }}
{{- if eq (clean (toString .)) "/tmp" }}true{{ end }}
{{- end }}
{{- end -}}
