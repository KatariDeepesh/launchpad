# Values printed after "terraform apply". Show them again any time with "terraform output".

output "cluster_name" {
  description = "Name of the kind cluster."
  value       = kind_cluster.this.name
}

output "kube_context" {
  description = "kubectl context for the cluster."
  value       = kind_cluster.this.context_name
}

output "argocd_ui_command" {
  description = "Run this, then open http://localhost:8080 (user: admin)."
  value       = "kubectl port-forward -n ${helm_release.argocd.namespace} svc/argocd-server 8080:80"
}

output "argocd_password_command" {
  description = "Prints the initial password of the Argo CD admin user."
  value       = "kubectl -n ${helm_release.argocd.namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
}

output "port_forward_command" {
  description = "Run this, then open http://localhost:8000/docs"
  value       = "kubectl port-forward -n ${var.namespace} svc/launchpad-api 8000:80"
}

output "grafana_ui_command" {
  description = "Run this, then open http://localhost:3000 (user: admin)."
  value       = "kubectl port-forward -n ${helm_release.monitoring.namespace} svc/monitoring-grafana 3000:80"
}

output "grafana_admin_password" {
  description = "Password of the Grafana admin user. Show it with: terraform output -raw grafana_admin_password"
  value       = random_password.grafana.result
  sensitive   = true
}

output "prometheus_ui_command" {
  description = "Run this, then open http://localhost:9090"
  value       = "kubectl port-forward -n ${helm_release.monitoring.namespace} svc/monitoring-kube-prometheus-prometheus 9090:9090"
}

output "alertmanager_ui_command" {
  description = "Run this, then open http://localhost:9093"
  value       = "kubectl port-forward -n ${helm_release.monitoring.namespace} svc/monitoring-kube-prometheus-alertmanager 9093:9093"
}
