# Provider configuration: how each plugin connects to what it manages.

# kind talks to your local Docker. Nothing to configure.
provider "kind" {}

# The kubernetes and helm providers connect to the cluster that kind_cluster creates,
# using the address and certificates it exports. No kubeconfig context switching needed.
provider "kubernetes" {
  host                   = kind_cluster.this.endpoint
  client_certificate     = kind_cluster.this.client_certificate
  client_key             = kind_cluster.this.client_key
  cluster_ca_certificate = kind_cluster.this.cluster_ca_certificate
}

provider "helm" {
  kubernetes = {
    host                   = kind_cluster.this.endpoint
    client_certificate     = kind_cluster.this.client_certificate
    client_key             = kind_cluster.this.client_key
    cluster_ca_certificate = kind_cluster.this.cluster_ca_certificate
  }
}
