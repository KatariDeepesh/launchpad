# Inputs. Each has a default, so "terraform apply" works with no extra flags.
# Override one with -var, e.g.: terraform apply -var="api_replicas=3"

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
  description = "Namespace the app is installed into."
  type        = string
  default     = "launchpad"
}

variable "api_image_repository" {
  description = "Docker image for the API. It must exist in your local Docker (docker images)."
  type        = string
  default     = "launchpad"
}

variable "api_image_tag" {
  description = "Tag of the API image."
  type        = string
  default     = "k8s"
}

variable "api_replicas" {
  description = "How many API pods to run."
  type        = number
  default     = 2

  validation {
    condition     = var.api_replicas >= 1 && var.api_replicas <= 5
    error_message = "api_replicas must be between 1 and 5."
  }
}
