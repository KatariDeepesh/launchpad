# The whole LaunchPad environment: cluster -> image -> namespace -> app.
# Terraform works out the order from the references between resources.

# 1. The kind cluster (one control-plane node, like "kind create cluster").
resource "kind_cluster" "this" {
  name           = var.cluster_name
  node_image     = var.node_image
  wait_for_ready = true

  # Merge the cluster's credentials into your normal kubeconfig so kubectl and helm keep working.
  kubeconfig_path = pathexpand("~/.kube/config")
}

# 2. Copy the locally built API image into the cluster (same as "kind load docker-image").
resource "kind_load" "api" {
  image        = "${var.api_image_repository}:${var.api_image_tag}"
  cluster_name = kind_cluster.this.name
}

# 3. The namespace for the app.
resource "kubernetes_namespace_v1" "launchpad" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# 4. A random Postgres password. Generated once, then kept in the Terraform state.
#    Letters and digits only, because it goes inside the DATABASE_URL connection string.
resource "random_password" "postgres" {
  length  = 24
  special = false
}

# 5. The Helm release, installed from the chart in this repo.
resource "helm_release" "launchpad" {
  name      = "launchpad"
  chart     = "${path.module}/../charts/launchpad"
  namespace = kubernetes_namespace_v1.launchpad.metadata[0].name

  # Wait until every pod is ready; fail the apply if that takes longer than 5 minutes.
  wait    = true
  timeout = 300

  # Same as a values file passed with -f. Only what differs from values.yaml.
  values = [
    yamlencode({
      api = {
        replicas = var.api_replicas
        image = {
          repository = var.api_image_repository
          tag        = var.api_image_tag
        }
      }
    })
  ]

  # Secrets go in set_sensitive so they are hidden in plan output.
  set_sensitive = [
    {
      name  = "postgres.auth.password"
      value = random_password.postgres.result
    }
  ]

  # The image must be inside the cluster before the pods start.
  depends_on = [kind_load.api]
}
