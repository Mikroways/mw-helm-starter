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
app.kubernetes.io/component: {{ include "<CHARTNAME>.fullname" . }}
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
  {{- if .volumeSpec.existingClaim -}}
    {{- printf "%s" (tpl .volumeSpec.existingClaim .root) -}}
  {{- else -}}
      {{- printf "%s-%s" .volumeName  (include "<CHARTNAME>.fullname" .root) -}}
  {{- end -}}
{{- end -}}

{{/*
Create a default fully qualified object name based on container name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "<CHARTNAME>.containerObjectName" -}}
{{- printf "%s-%s" .container (include "<CHARTNAME>.fullname" .root ) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified job name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "<CHARTNAME>.jobName" -}}
{{- printf "%s-%s" .job (include "<CHARTNAME>.fullname" .root ) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified cronjob name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "<CHARTNAME>.cronjobName" -}}
{{- printf "%s-%s" .cronjob (include "<CHARTNAME>.fullname" .root ) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified extra Deployment name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "<CHARTNAME>.deploymentName" -}}
{{- printf "%s-%s" .deployment (include "<CHARTNAME>.fullname" .root ) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Selector labels for extra Deployment
*/}}
{{- define "<CHARTNAME>.extraDeploymentSelectorLabels" -}}
app.kubernetes.io/name: {{ include "<CHARTNAME>.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ include "<CHARTNAME>.deploymentName" . }}
{{- end }}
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
Value of the kubectl.kubernetes.io/default-container annotation of a pod: the
container that kubectl logs, exec and attach use without -c. The value must be
one of the containers of the pod: otherwise the annotation names a container
that does not exist, for example after a rename of app. Empty when the value is
empty, or when podAnnotations already has the annotation: the annotation of the
user takes precedence.
Arguments: value, containers, podAnnotations, key (the path of the value in the
error message).
*/}}
{{- define "<CHARTNAME>.defaultContainer" -}}
{{- with .value -}}
{{- $containers := default dict $.containers -}}
{{- if not (hasKey $containers .) -}}
{{- fail (printf "%s %q must be one of the containers (%s)" $.key . (join ", " (keys $containers | sortAlpha))) -}}
{{- end -}}
{{- if not (hasKey (default dict $.podAnnotations) "kubectl.kubernetes.io/default-container") -}}
{{- . -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
ConfigMaps and Secrets are named after the container only, so containers with
the same name in .Values.containers, jobs, cronjobs and extraDeployments share
them. Fail when two of them define different config.env or config.secretEnv:
otherwise one container silently gets the other one's variables.
*/}}
{{- define "<CHARTNAME>.validateContainerConfigs" -}}
{{- $sources := list (dict "owner" "containers" "containers" .Values.containers) -}}
{{- range $name, $values := .Values.jobs }}
{{- $sources = append $sources (dict "owner" (printf "jobs.%s" $name) "containers" $values.containers) -}}
{{- end }}
{{- range $name, $values := .Values.cronjobs }}
{{- $sources = append $sources (dict "owner" (printf "cronjobs.%s" $name) "containers" $values.containers) -}}
{{- end }}
{{- range $name, $values := .Values.extraDeployments }}
{{- $sources = append $sources (dict "owner" (printf "extraDeployments.%s" $name) "containers" $values.containers) -}}
{{- end }}
{{- range $key := list "env" "secretEnv" }}
{{- $seen := dict -}}
{{- range $source := $sources }}
{{- range $container, $spec := $source.containers }}
{{- $value := dig "config" $key dict (default dict $spec) -}}
{{- if $value }}
{{- if hasKey $seen $container }}
{{- $previous := get $seen $container -}}
{{- if ne (toYaml $previous.value) (toYaml $value) }}
{{- fail (printf "container %q has a different config.%s in %s and in %s. They would share one object named after the container: rename one of them" $container $key $previous.owner $source.owner) -}}
{{- end }}
{{- else }}
{{- $_ := set $seen $container (dict "owner" $source.owner "value" $value) -}}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Copy of base with the keys of override, for securityContext defaults that a pod
or a container overrides key by key. merge is not used because it drops false
values, for example readOnlyRootFilesystem: false.
Arguments: base, override.
*/}}
{{- define "<CHARTNAME>.overrideKeys" -}}
{{- $result := deepCopy (default dict .base) -}}
{{- range $key, $value := (default dict .override) }}
{{- $_ := set $result $key $value -}}
{{- end }}
{{- toYaml $result -}}
{{- end -}}

{{/*
initContainers are copied as is, with the defaults of the other containers:
containerSecurityContext key by key and the /tmp mount.
Arguments: root, initContainers.
*/}}
{{- define "<CHARTNAME>.initContainers" -}}
{{- $initContainers := list -}}
{{- range .initContainers }}
{{- $initContainer := deepCopy . -}}
{{- $securityContext := include "<CHARTNAME>.overrideKeys" (dict "base" $.root.Values.containerSecurityContext "override" $initContainer.securityContext) | fromYaml -}}
{{- $_ := set $initContainer "securityContext" $securityContext -}}
{{- if include "<CHARTNAME>.mountTmp" (dict "root" $.root "container" $initContainer) }}
{{- $_ := set $initContainer "volumeMounts" (append (default list $initContainer.volumeMounts) (dict "name" "tmp" "mountPath" "/tmp")) -}}
{{- end }}
{{- $initContainers = append $initContainers $initContainer -}}
{{- end }}
{{- toYaml $initContainers -}}
{{- end -}}

{{/*
"true" when a container already mounts a volume on /tmp, with or without a
trailing slash: persistence, extraVolumeMounts or, for initContainers,
volumeMounts. The chart does not add its /tmp mount to that container.
Argument: the container values.
*/}}
{{- define "<CHARTNAME>.mountsTmp" -}}
{{- $mountPaths := list -}}
{{- range $name, $spec := .persistence }}
{{- $mountPaths = append $mountPaths (default dict $spec).mountPath -}}
{{- end }}
{{- range .extraVolumeMounts }}
{{- $mountPaths = append $mountPaths .mountPath -}}
{{- end }}
{{- range .volumeMounts }}
{{- $mountPaths = append $mountPaths .mountPath -}}
{{- end }}
{{- range $mountPaths }}
{{- if eq (clean (toString .)) "/tmp" }}true{{ end }}
{{- end }}
{{- end -}}

{{/*
"true" when tmpVolume is enabled and the chart mounts /tmp in the container.
Arguments: root, container.
*/}}
{{- define "<CHARTNAME>.mountTmp" -}}
{{- if and .root.Values.tmpVolume.enabled (not (include "<CHARTNAME>.mountsTmp" .container)) }}true{{ end }}
{{- end -}}

{{/*
"true" when the chart mounts /tmp in at least one container of the pod.
Arguments: root, containers (dictionary), initContainers (list).
*/}}
{{- define "<CHARTNAME>.podMountsTmp" -}}
{{- range $name, $container := .containers }}
{{- include "<CHARTNAME>.mountTmp" (dict "root" $.root "container" $container) }}
{{- end }}
{{- range .initContainers }}
{{- include "<CHARTNAME>.mountTmp" (dict "root" $.root "container" .) }}
{{- end }}
{{- end -}}

{{/*
emptyDir volume of tmpVolume. The volume name "tmp" is reserved: fail when
persistence or extraVolumes of the pod use it.
Arguments: root, volumesHolder, extraVolumes, objectDescription, objectName.
*/}}
{{- define "<CHARTNAME>.tmpVolume" -}}
{{- $volumeNames := list -}}
{{- range $container, $persistence := .volumesHolder }}
{{- $volumeNames = concat $volumeNames (keys $persistence) -}}
{{- end }}
{{- range .extraVolumes }}
{{- $volumeNames = append $volumeNames .name -}}
{{- end }}
{{- if has "tmp" $volumeNames }}
{{- fail (printf "%s %s: the volume name \"tmp\" is reserved for tmpVolume. Rename the volume in persistence or extraVolumes, or set tmpVolume.enabled to false" .objectDescription .objectName) }}
{{- end }}
- name: tmp
  emptyDir:
    {{- toYaml (default dict .root.Values.tmpVolume.emptyDir) | nindent 4 }}
{{- end -}}
