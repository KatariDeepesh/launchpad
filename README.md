# LaunchPad

![CI](https://github.com/KatariDeepesh/launchpad/actions/workflows/ci.yml/badge.svg)

A GitOps deployment platform built around a small Notes API. The goal: every change is tested, scanned and shipped to Kubernetes automatically, with monitoring built in.

> 🚧 Work in progress: see the [Roadmap](#roadmap) for what's built and what's next.

## What's built so far

- **Notes API** (FastAPI): create, list, read, update and delete notes
- **Database layer** (SQLAlchemy): PostgreSQL in Docker, SQLite for quick local runs, switched with `DATABASE_URL` only
- **Input validation** (Pydantic) with correct HTTP status codes (201, 204, 404, 422)
- **Automated tests** (pytest): every endpoint, each test on an isolated in-memory database
- **Linting and formatting** (ruff)
- **Docker**: slim image, OS security patches applied, runs as a non-root user
- **docker-compose**: API + PostgreSQL with health checks and a persistent volume
- **Redis caching**: the notes list is cached for 60 seconds (`X-Cache: HIT/MISS` header), cleared on every change, and the API keeps working if Redis is down
- **CI/CD pipeline** (GitHub Actions): lint → test → Helm chart lint → Terraform format and validate → build → Trivy vulnerability scan → push to GitHub Container Registry. The image is only published if the scan passes; third-party actions are pinned by commit SHA
- **Kubernetes with Helm**: one chart deploys the API (2 replicas, readiness and liveness probes), PostgreSQL (persistent volume) and Redis to a local kind cluster, with everything configurable in `values.yaml`
- **Infrastructure as code with Terraform**: one `terraform apply` creates the kind cluster, the namespace, a random database password (stored as a Kubernetes Secret, never in Git) and installs Argo CD; `terraform destroy` removes it all
- **GitOps with Argo CD**: Argo CD watches this repo and keeps the cluster matching `charts/launchpad/values-kind.yaml`. After every green build on `main`, CI writes the new image tag into that file; Argo CD deploys it within a minute. Manual changes in the cluster are reverted automatically (self-heal), and a rollback is a `git revert`
- **Monitoring with Prometheus and Grafana**: the API exposes `/metrics` (requests by route and status, latency histogram, cache hits). Terraform installs kube-prometheus-stack; the Helm chart adds a ServiceMonitor, two alert rules (API down, error rate above 5%) and a Grafana dashboard, all deployed from Git by Argo CD

## Tech stack

Python 3.12 · FastAPI · SQLAlchemy · PostgreSQL · Redis · Pydantic · pytest · ruff · Docker · docker-compose · GitHub Actions · Trivy · GHCR · Kubernetes (kind) · Helm · Terraform · Argo CD · Prometheus · Grafana · Alertmanager

## Run it with Docker (recommended)

```bash
git clone https://github.com/KatariDeepesh/launchpad.git
cd launchpad
docker compose up --build
```

Open http://localhost:8000/docs for interactive API documentation.

Or run the published image directly:

```bash
docker run --rm -p 8000:8000 ghcr.io/katarideepesh/launchpad:latest
```

## Run it on Kubernetes with Terraform and Argo CD (GitOps)

Needs Docker, [Terraform](https://developer.hashicorp.com/terraform) and kubectl. Terraform creates the kind cluster and installs Argo CD; Argo CD then deploys the Helm chart from this repo, using the image CI published to GHCR.

```bash
cd terraform
terraform init
terraform apply
kubectl get applications -n argocd        # wait for Synced / Healthy
kubectl port-forward -n launchpad svc/launchpad-api 8000:80
```

Open http://localhost:8000/docs. For the Argo CD UI, run `terraform output` and use the `argocd_ui_command` and `argocd_password_command` it prints (user `admin`, http://localhost:8080). Remove everything with `terraform destroy`.

## Monitoring

Terraform installs [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack) in the `monitoring` namespace. With `monitoring.enabled: true` (set in `values-kind.yaml`) the chart adds:

- a **ServiceMonitor**: Prometheus scrapes `/metrics` on every API pod every 15 seconds
- a **PrometheusRule** with two alerts: `LaunchPadApiDown` (no API pod up for 1 minute) and `LaunchPadHighErrorRate` (more than 5% 5xx responses for 5 minutes)
- the **LaunchPad API** Grafana dashboard (requests per second, error rate, p95 latency, pods up, cache hit ratio, CPU and memory per pod), stored as JSON in `charts/launchpad/dashboards/`

```bash
cd terraform
terraform output -raw grafana_admin_password; echo
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80                        # Grafana, user admin
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090   # Prometheus
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-alertmanager 9093:9093 # Alertmanager
```

Metrics the API exposes:

| Metric | Type | Labels |
|---|---|---|
| `http_requests_total` | counter | `method`, `path` (route template), `status` |
| `http_request_duration_seconds` | histogram | `method`, `path` |
| `notes_cache_lookups_total` | counter | `result` (`hit` or `miss`) |

## How a change reaches the cluster

```
git push → CI: test → build → Trivy scan → push image :<sha>
        → CI commits "Deploy <sha> to kind" (api.image.tag in values-kind.yaml)
        → Argo CD sees the new commit (checks every 60s) → rolling update
```

- **Change a setting** (replicas, image, cache): edit `charts/launchpad/values-kind.yaml`, commit, push. Don't use `kubectl edit` or `helm upgrade`: Argo CD reverts manual changes.
- **Roll back**: `git revert <the Deploy commit>` and push. Argo CD deploys the previous image.
- **See what's running**: `kubectl get applications -n argocd` or the Argo CD UI (history of every sync, with the Git commit behind it).

## Run it on Kubernetes with Helm (manual, without Argo CD)

Needs Docker, [kind](https://kind.sigs.k8s.io/), kubectl and [Helm](https://helm.sh/). Uses a locally built image and the chart defaults (dev-only database password).

```bash
kind create cluster --name launchpad
docker build -t launchpad:k8s .
kind load docker-image launchpad:k8s --name launchpad
helm install launchpad charts/launchpad -n launchpad --create-namespace
kubectl port-forward -n launchpad svc/launchpad-api 8000:80
```

Open http://localhost:8000/docs. Check it end to end with `helm test launchpad -n launchpad`.

Change settings without editing files, for example `--set api.replicas=3`. See `charts/launchpad/values.yaml` for every option.

## Run it locally without Docker

```bash
python -m venv .venv
source .venv/bin/activate        # Windows Git Bash: source .venv/Scripts/activate
pip install -r requirements-dev.txt
uvicorn app.main:app --reload
```

## API endpoints

| Method | Endpoint | Description |
|---|---|---|
| GET | `/health` | Health check |
| GET | `/metrics` | Prometheus metrics |
| POST | `/notes` | Create a note |
| GET | `/notes` | List all notes |
| GET | `/notes/{id}` | Get one note |
| PATCH | `/notes/{id}` | Update a note (only the fields sent) |
| DELETE | `/notes/{id}` | Delete a note |

## Running checks

```bash
ruff check . && ruff format --check . && python -m pytest -v
helm lint charts/launchpad -f charts/launchpad/values-kind.yaml
(cd terraform && terraform fmt -check && terraform validate)
```

## CI/CD pipeline

```
push to main (both jobs run in parallel)
   ├─ Check Terraform: terraform fmt -check → terraform init → terraform validate
   └─ Lint and test:   ruff → ruff format --check → pytest → helm lint
        └─ Build, scan and push image (only if tests pass):
             build image → Trivy scan (fails on fixable HIGH/CRITICAL CVEs)
                → push to ghcr.io/katarideepesh/launchpad (:latest and :<commit-sha>)
                  └─ Deploy (main only): write the new tag into values-kind.yaml,
                       commit and push → Argo CD syncs it to the cluster
```

## Project structure

```
app/
  main.py        # API routes
  database.py    # database connection and session handling
  models.py      # database table definitions
  schemas.py     # request/response validation
  cache.py       # Redis caching for the notes list
  metrics.py     # Prometheus metrics and the /metrics endpoint
tests/
  conftest.py    # test fixtures (isolated database per test)
  test_health.py
  test_notes.py
  test_metrics.py
.github/workflows/
  ci.yml         # CI/CD pipeline
charts/launchpad/
  Chart.yaml     # chart name and version
  values.yaml    # every setting you can change (image, replicas, resources, credentials)
  values-kind.yaml # the kind environment Argo CD deploys (image tag written by CI)
  templates/     # Kubernetes manifests (incl. ServiceMonitor, alert rules, dashboard ConfigMap)
  dashboards/    # Grafana dashboard JSON
terraform/
  versions.tf    # Terraform and provider versions
  providers.tf   # how the kind, kubernetes and helm providers connect
  variables.tf   # inputs (cluster name, chart versions, Git repo to watch)
  main.tf        # kind cluster, namespace, password Secret, Argo CD, monitoring, Argo CD Application
  outputs.tf     # values printed after apply
Dockerfile
compose.yaml
```

## Roadmap

- [x] Notes API with database and tests
- [x] Linting and formatting
- [x] Docker and docker-compose (PostgreSQL)
- [x] CI pipeline with GitHub Actions (lint, test, build, Trivy scan, push to GHCR)
- [x] Redis caching
- [x] Kubernetes deployment with Helm on kind
- [x] Infrastructure as code with Terraform
- [x] GitOps with Argo CD
- [x] Monitoring with Prometheus and Grafana
- [ ] Architecture diagram and project write-up

## License

MIT
