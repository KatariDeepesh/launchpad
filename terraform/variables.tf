# Inputs. Each has a default, so "terraform apply" works with no extra flags.
# Override one with -var, e.g.: terraform apply -var="git_revision=my-branch"
#
# Terraform builds the platform (cluster, Argo CD, monitoring, the password Secret).
# What runs inside it (image tag, replicas) lives in Git, in charts/launchpad/values-kind.yaml.

variable "cluster_name" {
  description = "Name of the kind cluster."
  type        = string
  default     = "launchpad"
}

variable "node_image" {
  description = "kind node image, which sets the Kubernetes version. This is the default of kind v0.33.0."
  type        = string
  default     = "kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"
}

variable "namespace" {
  description = "Namespace the app is deployed into."
  type        = string
  default     = "launchpad"
}

variable "argocd_chart_version" {
  description = "Version of the argo-cd Helm chart (10.20.12 installs Argo CD v3.6.6)."
  type        = string
  default     = "10.20.12"
}

variable "argocd_apps_chart_version" {
  description = "Version of the argocd-apps Helm chart, which creates the Argo CD Application."
  type        = string
  default     = "2.0.10"
}

variable "git_repo_url" {
  description = "Git repository Argo CD watches. It must be public (or Argo CD needs credentials)."
  type        = string
  default     = "https://github.com/KatariDeepesh/launchpad.git"
}

variable "git_revision" {
  description = "Branch, tag or commit Argo CD deploys from."
  type        = string
  default     = "main"
}

variable "monitoring_chart_version" {
  description = "Version of the kube-prometheus-stack Helm chart (Prometheus, Alertmanager, Grafana)."
  type        = string
  default     = "96.2.2"
}
