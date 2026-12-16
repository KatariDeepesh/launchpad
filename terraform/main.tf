# The LaunchPad platform: cluster -> namespace + password Secret -> Argo CD + monitoring
# -> Application. Terraform builds the platform once. From then on Argo CD deploys the app from Git.

# 1. The kind cluster (one control-plane node, like "kind create cluster").
resource "kind_cluster" "this" {
  name           = var.cluster_name
  node_image     = var.node_image
  wait_for_ready = true

  # Merge the cluster's credentials into your normal kubeconfig so kubectl keeps working.
  kubeconfig_path = pathexpand("~/.kube/config")
}

# 2. The namespace for the app. Argo CD deploys into it.
resource "kubernetes_namespace_v1" "launchpad" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# 3. A random Postgres password. Generated once, then kept in the Terraform state.
#    Letters and digits only, because it goes inside the DATABASE_URL connection string.
resource "random_password" "postgres" {
  length  = 24
  special = false
}

# 4. The password as a Kubernetes Secret. The chart reads it through
#    postgres.auth.existingSecret (set in values-kind.yaml), so Git never holds the password.
resource "kubernetes_secret_v1" "postgres_auth" {
  metadata {
    name      = "launchpad-postgres-auth"
    namespace = kubernetes_namespace_v1.launchpad.metadata[0].name
  }

  data = {
    password = random_password.postgres.result
  }
}

# 5. Argo CD itself, from the official Helm chart.
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true

  # Argo CD has several components; give them time to pull images and start.
  wait    = true
  timeout = 600

  values = [
    yamlencode({
      configs = {
        cm = {
          # Check Git for changes every 60 seconds (default 120s plus up to 60s jitter).
          "timeout.reconciliation"        = "60s"
          "timeout.reconciliation.jitter" = "0s"
        }
        params = {
          # Serve the UI over plain HTTP. Fine behind kubectl port-forward on a laptop.
          "server.insecure" = true
        }
      }
      # Not needed here: Dex (single sign-on) and the notifications controller.
      dex = {
        enabled = false
      }
      notifications = {
        enabled = false
      }
    })
  ]
}

# 6. The Argo CD Application: "deploy charts/launchpad from this Git repo into this namespace,
#    and keep it in sync". Installed with the argocd-apps chart, after Argo CD (and its
#    Application CRD) exist.
resource "helm_release" "launchpad_app" {
  name       = "launchpad-app"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version
  namespace  = helm_release.argocd.namespace

  values = [
    yamlencode({
      applications = {
        launchpad = {
          namespace = helm_release.argocd.namespace
          project   = "default"
          source = {
            repoURL        = var.git_repo_url
            targetRevision = var.git_revision
            path           = "charts/launchpad"
            helm = {
              # Later files win: chart defaults, then the kind environment settings.
              valueFiles = ["values.yaml", "values-kind.yaml"]
            }
          }
          destination = {
            server    = "https://kubernetes.default.svc"
            namespace = kubernetes_namespace_v1.launchpad.metadata[0].name
          }
          syncPolicy = {
            automated = {
              prune    = true # delete resources that were removed from Git
              selfHeal = true # undo changes made by hand in the cluster
            }
            # If a sync fails (for example a CRD isn't there yet), try again instead of
            # waiting for the next commit: after 10s, 20s, 40s, ... up to 5 times.
            retry = {
              limit = 5
              backoff = {
                duration    = "10s"
                factor      = 2
                maxDuration = "3m"
              }
            }
          }
        }
      }
    })
  ]

  # The password Secret must exist before the pods that read it start, and the
  # monitoring CRDs (ServiceMonitor, PrometheusRule) before the chart objects that use them.
  depends_on = [kubernetes_secret_v1.postgres_auth, helm_release.monitoring]
}

# 7. A random password for the Grafana "admin" user. Read it with:
#    terraform output -raw grafana_admin_password
resource "random_password" "grafana" {
  length  = 24
  special = false
}

# 8. Monitoring: kube-prometheus-stack = Prometheus Operator, Prometheus, Alertmanager,
#    Grafana, node-exporter and kube-state-metrics, with ready-made dashboards and alerts.
#    The chart is stored as an OCI artifact in GitHub's container registry.
resource "helm_release" "monitoring" {
  name             = "monitoring"
  repository       = "oci://ghcr.io/prometheus-community/charts"
  chart            = "kube-prometheus-stack"
  version          = var.monitoring_chart_version
  namespace        = "monitoring"
  create_namespace = true

  wait    = true
  timeout = 600

  values = [
    yamlencode({
      prometheus = {
        prometheusSpec = {
          scrapeInterval     = "15s" # how often targets are scraped (default 30s)
          evaluationInterval = "15s" # how often alert rules are checked
          retention          = "2d"  # a laptop doesn't need 10 days of history
          # By default Prometheus only picks up ServiceMonitors and rules labelled with
          # this Helm release. false = pick them up from every namespace, so the
          # LaunchPad chart (deployed by Argo CD) needs no special label.
          serviceMonitorSelectorNilUsesHelmValues = false
          podMonitorSelectorNilUsesHelmValues     = false
          ruleSelectorNilUsesHelmValues           = false
          resources = {
            requests = { cpu = "100m", memory = "400Mi" }
            limits   = { memory = "1Gi" }
          }
        }
      }
      alertmanager = {
        alertmanagerSpec = {
          resources = {
            requests = { cpu = "10m", memory = "32Mi" }
            limits   = { memory = "128Mi" }
          }
        }
      }
      grafana = {
        # Dashboards come from ConfigMaps labelled grafana_dashboard=1 in any namespace
        # (the chart default). The LaunchPad dashboard is one of them.
        defaultDashboardsTimezone = "browser"
      }
      # On kind these control-plane parts only listen on 127.0.0.1 inside the node, so
      # Prometheus can't reach them and would raise "target down" alerts. Skip them.
      kubeControllerManager = { enabled = false }
      kubeScheduler         = { enabled = false }
      kubeEtcd              = { enabled = false }
      kubeProxy             = { enabled = false }
    })
  ]

  set_sensitive = [
    {
      name  = "grafana.adminPassword"
      value = random_password.grafana.result
    }
  ]
}
