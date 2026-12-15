# Values printed after "terraform apply". Show them again any time with "terraform output".

output "cluster_name" {
  description = "Name of the kind cluster."
  value       = kind_cluster.this.name
}

output "kube_context" {
  description = "kubectl context for the cluster."
  value       = kind_cluster.this.context_name
}

output "helm_release" {
  description = "Helm release name, namespace and revision."
  value       = "${helm_release.launchpad.name} in ${helm_release.launchpad.namespace} (revision ${helm_release.launchpad.metadata.revision})"
}

output "port_forward_command" {
  description = "Run this, then open http://localhost:8000/docs"
  value       = "kubectl port-forward -n ${var.namespace} svc/${helm_release.launchpad.name}-api 8000:80"
}
