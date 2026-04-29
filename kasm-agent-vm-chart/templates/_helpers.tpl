{{/*
Expand the name of the chart.
*/}}
{{- define "kasm-agent-vm.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "kasm-agent-vm.fullname" -}}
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
{{- define "kasm-agent-vm.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "kasm-agent-vm.labels" -}}
helm.sh/chart: {{ include "kasm-agent-vm.chart" . }}
{{ include "kasm-agent-vm.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: kasm
{{- end }}

{{/*
Selector labels
*/}}
{{- define "kasm-agent-vm.selectorLabels" -}}
app.kubernetes.io/name: {{ include "kasm-agent-vm.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Determine the manager hostname
*/}}
{{- define "kasm-agent-vm.managerHostname" -}}
{{- if .Values.kasm.manager.externalHostname }}
{{- .Values.kasm.manager.externalHostname }}
{{- else }}
{{- printf "%s.%s.svc.%s:%d" .Values.kasm.manager.serviceName .Release.Namespace (default "cluster.local" .Values.clusterDomain) (int .Values.kasm.manager.servicePort) }}
{{- end }}
{{- end }}

{{/*
Get namespace for deployment
*/}}
{{- define "kasm-agent-vm.namespace" -}}
{{- if .Values.namespace }}
{{- .Values.namespace }}
{{- else }}
{{- .Release.Namespace }}
{{- end }}
{{- end }}
