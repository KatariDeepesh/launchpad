# Which Terraform version and which providers (plugins) this project needs.
# "~> 0.13" means 0.13.x only; "~> 3.3" means any 3.x from 3.3 up.
# The exact versions picked are recorded in .terraform.lock.hcl (commit that file).

terraform {
  required_version = ">= 1.10"

  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.13"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.6"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}
