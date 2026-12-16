# LaunchPad

[![CI](https://github.com/KatariDeepesh/launchpad/actions/workflows/ci.yml/badge.svg)](https://github.com/KatariDeepesh/launchpad/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/KatariDeepesh/launchpad)](https://github.com/KatariDeepesh/launchpad/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A GitOps delivery platform for a small Notes API, built end to end on a local Kubernetes cluster. Every push is linted, tested, scanned for vulnerabilities and packaged as an image; Argo CD deploys it from Git; Prometheus and Grafana watch it and raise alerts when it breaks. One `terraform apply` builds the whole environment from nothing in a few minutes.

![Grafana dashboard for the LaunchPad API](docs/images/grafana-dashboard.png)

## Architecture

```mermaid
flowchart LR
    dev(["Developer"])

    subgraph github["GitHub"]
        repo[("Repository<br/>app, Helm chart,<br/>values-kind.yaml")]
        ci["GitHub Actions<br/>lint, test, build,<br/>Trivy scan"]
        ghcr[("GHCR<br/>container images")]
    end

    subgraph kind["kind cluster (created by Terraform)"]
        subgraph ns_argocd["argocd"]
            argo["Argo CD"]
        end
        subgraph ns_app["launchpad"]
            api["Notes API<br/>FastAPI, 3 replicas"]
            pg[("PostgreSQL")]
            redis[("Redis cache")]
        end
        subgraph ns_mon["monitoring"]
            prom["Prometheus"]
            am["Alertmanager"]
            graf["Grafana"]
        end
    end

    tf["Terraform"]

    dev -- "git push" --> repo
    repo -- "triggers" --> ci
    ci -- "push image (tag = commit SHA)" --> ghcr
    ci -- "commit new image tag" --> repo
    argo -- "watches every 60s" --> repo
    argo -- "syncs Helm chart" --> api
    ghcr -- "image pull" --> api
    api --> pg
    api --> redis
    prom -- "scrapes /metrics" --> api
    prom -- "firing alerts" --> am
    graf -- "queries" --> prom
    tf -. "creates cluster, installs<br/>Argo CD and monitoring" .-> kind
```

**Who owns what:**

| Layer | Tool | Lives in |
|---|---|---|
| Platform: cluster, namespaces, secrets, Argo CD, monitoring stack | Terraform | `terraform/` |
| Application: API, PostgreSQL, Redis, scrape config, alerts, dashboard | Helm chart, deployed by Argo CD | `charts/launchpad/` |
| What version runs where | Git (one file) | `charts/launchpad/values-kind.yaml` |
| Build, test, scan, publish, promote | GitHub Actions | `.github/workflows/ci.yml` |

## How a change reaches the cluster

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer
    participant Git as GitHub repo
    participant CI as GitHub Actions
    participant Reg as GHCR
    participant Argo as Argo CD
    participant K8s as kind cluster

    Dev->>Git: git push (code change)
    Git->>CI: start pipeline
    CI->>CI: ruff, pytest, helm lint, terraform validate
    CI->>CI: build image, Trivy scan (blocks HIGH/CRITICAL)
    CI->>Reg: push image tagged with the commit SHA
    CI->>Git: commit "Deploy SHA to kind" (new tag in values-kind.yaml)
    Argo->>Git: poll every 60s, sees new commit
    Argo->>K8s: rolling update of the API
    K8s->>Reg: pull the new image
    Note over Argo,K8s: Self-heal reverts manual changes.<br/>Rollback = git revert of the Deploy commit.
```

## What's built

- **Notes API** (FastAPI, SQLAlchemy, Pydantic): create, list, read, update and delete notes, with input validation and correct status codes (201, 204, 404, 422)
- **PostgreSQL** for storage and **Redis** for caching the notes list (60 s, cleared on every change, `X-Cache: HIT/MISS` header; the API keeps working if Redis is down)
- **Tests and code quality**: 14 pytest tests on isolated in-memory databases, ruff for linting and formatting
- **Docker**: slim image with OS security patches, non-root user; docker-compose for local runs with health checks
- **CI/CD pipeline** (GitHub Actions): lint, test, Helm lint, Terraform validate, image build, **Trivy** vulnerability gate, push to GHCR, then a deploy commit to Git. Every third-party action is pinned to a commit SHA and kept current by **Dependabot**
- **Kubernetes with Helm**: one chart for the API (replicas, readiness and liveness probes, resource limits), PostgreSQL (persistent volume) and Redis
- **Infrastructure as code with Terraform**: kind cluster, namespaces, a random database password stored only as a Kubernetes Secret, Argo CD and the monitoring stack; `terraform destroy` removes it all
- **GitOps with Argo CD**: the cluster always matches Git. Automated sync, prune and self-heal; a rollback is a `git revert`
- **Monitoring with Prometheus and Grafana**: the API exposes `/metrics` (requests by route and status, latency histogram, cache hits); the chart ships a ServiceMonitor, two alert rules and a Grafana dashboard covering the four golden signals

## Tech stack

| Area | Tools |
|---|---|
| Application | Python 3.12, FastAPI, SQLAlchemy 2, Pydantic, PostgreSQL 16, Redis 7 |
| Quality | pytest, ruff, Trivy, Dependabot |
| Packaging | Docker, docker-compose, GitHub Container Registry |
| CI/CD | GitHub Actions, Argo CD (GitOps) |
| Infrastructure | Kubernetes (kind), Helm, Terraform |
| Observability | Prometheus, Alertmanager, Grafana, kube-prometheus-stack |

## Screenshots

| Argo CD: the app and everything it deployed | Prometheus: an alert firing during a drill |
|---|---|
| ![Argo CD application tree](docs/images/argocd-app.png) | ![LaunchPadApiDown alert firing](docs/images/prometheus-alert.png) |

| GitHub Actions: lint, test, scan, push, deploy |
|---|
| ![GitHub Actions pipeline run](docs/images/ci-pipeline.png) |

## Quick start: the full platform on your laptop

Needs Docker, [Terraform](https://developer.hashicorp.com/terraform) and kubectl (about 6 GB of free memory for Docker).

```bash
git clone https://github.com/KatariDeepesh/launchpad.git
cd launchpad/terraform
terraform init
terraform apply                              # kind cluster + Argo CD + monitoring (a few minutes)
kubectl get applications -n argocd           # wait for Synced / Healthy
kubectl port-forward -n launchpad svc/launchpad-api 8000:80
```

Open http://localhost:8000/docs. Run `terraform output` for the commands that open the other UIs:

| UI | Address | Login |
|---|---|---|
| API docs | http://localhost:8000/docs | none |
| Argo CD | http://localhost:8080 | `admin`, password from `argocd_password_command` |
| Grafana | http://localhost:3000 | `admin`, `terraform output -raw grafana_admin_password` |
| Prometheus | http://localhost:9090 | none |
| Alertmanager | http://localhost:9093 | none |

Remove everything with `terraform destroy`.

## Day-to-day operations

- **Ship code:** push to `main`. CI builds, scans and writes the new image tag into `charts/launchpad/values-kind.yaml`; Argo CD rolls it out within a minute.
- **Change a setting** (replicas, image, cache): edit `values-kind.yaml`, commit, push. Don't use `kubectl edit` or `helm upgrade`: Argo CD reverts manual changes.
- **Roll back:** `git revert <the Deploy commit>` and push.
- **Change the chart:** edit `charts/launchpad/`, bump `version` in `Chart.yaml`, push.
- **Change the platform** (versions of Argo CD or the monitoring stack): edit `terraform/`, then `terraform plan` and `terraform apply`.

## Monitoring

The API exposes these metrics at `/metrics`:

| Metric | Type | Labels |
|---|---|---|
| `http_requests_total` | counter | `method`, `path` (route template), `status` |
| `http_request_duration_seconds` | histogram | `method`, `path` |
| `notes_cache_lookups_total` | counter | `result` (`hit` or `miss`) |

With `monitoring.enabled: true` (set in `values-kind.yaml`) the chart adds a **ServiceMonitor** (Prometheus scrapes every API pod every 15 s), a **PrometheusRule** with two alerts, and the **LaunchPad API** Grafana dashboard (requests per second, error rate, p95 latency, pods up, cache hit ratio, CPU and memory per pod), stored as JSON in `charts/launchpad/dashboards/`.

| Alert | Fires when | Severity |
|---|---|---|
| `LaunchPadApiDown` | no API pod answers a scrape for 1 minute | critical |
| `LaunchPadHighErrorRate` | more than 5% of responses are 5xx for 5 minutes | warning |

## Design decisions

- **GitOps instead of `kubectl apply` from CI.** CI never gets cluster credentials; it only writes a tag to Git. Git is the audit log of every deployment, and a rollback is a revert.
- **Terraform for the platform, Argo CD for the app.** Terraform builds things that change rarely (cluster, Argo CD, monitoring). The app changes many times a day, so it is deployed from Git without a `terraform apply`.
- **No passwords in Git.** Terraform generates the database and Grafana passwords and stores them as Kubernetes Secrets; the chart only references the Secret by name.
- **A security gate before publishing.** The image is pushed only if Trivy finds no fixable HIGH or CRITICAL vulnerability. Actions are pinned to commit SHAs, because version tags can be moved to malicious code.
- **Monitoring as code.** Scrape config, alerts and dashboard live in the Helm chart, so they are versioned and deployed with the app they watch.
- **Low-cardinality metrics.** Metric labels use the route template (`/notes/{note_id}`), never the raw URL, so the number of time series stays small however many notes exist.
- **Alerts on symptoms users feel** (API down, error rate), not on causes such as CPU.

## Lessons learned

- The Trivy gate blocked the first image on HIGH OpenSSL CVEs in the Debian base image; `apt-get upgrade` in the Dockerfile fixed it, and nothing was published until the scan passed.
- An alert drill showed that **deployment health is not service health**: with the database table renamed, Argo CD still reported Synced and Healthy while the error-rate alert fired. The Redis cache even hid the failure for the first 60 seconds.
- A rollback drill with a non-existent image tag left the old pods serving traffic (`ImagePullBackOff` on the new ones) until a `git revert` restored the previous tag.
- Terraform drift detection: a label added by hand with `kubectl` showed up in `terraform plan` and was reverted by `terraform apply`.

## Other ways to run it

**Docker Compose** (API, PostgreSQL and Redis, no Kubernetes):

```bash
docker compose up --build
```

Or only the published image (SQLite, no cache): `docker run --rm -p 8000:8000 ghcr.io/katarideepesh/launchpad:latest`

**Helm on a plain kind cluster** (no Terraform or Argo CD; uses the chart's dev-only database password):

```bash
kind create cluster --name launchpad
docker build -t launchpad:k8s .
kind load docker-image launchpad:k8s --name launchpad
helm install launchpad charts/launchpad -n launchpad --create-namespace
kubectl port-forward -n launchpad svc/launchpad-api 8000:80
```

**Python only** (SQLite, no cache):

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
uvicorn app.main:app --reload
```

Open http://localhost:8000/docs in each case.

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

## Project structure

```
app/                     # FastAPI application
  main.py                #   API routes
  database.py            #   database connection and sessions
  models.py              #   database tables
  schemas.py             #   request/response validation
  cache.py               #   Redis caching for the notes list
  metrics.py             #   Prometheus metrics and /metrics
tests/                   # pytest tests (isolated database per test)
charts/launchpad/        # Helm chart
  values.yaml            #   every setting and its default
  values-kind.yaml       #   the environment Argo CD deploys (image tag written by CI)
  templates/             #   Kubernetes manifests, ServiceMonitor, alert rules, dashboard ConfigMap
  dashboards/            #   Grafana dashboard JSON
terraform/               # kind cluster, namespaces, secrets, Argo CD, monitoring stack
.github/
  workflows/ci.yml       # CI/CD pipeline
  dependabot.yml         # monthly update PRs for actions and Python packages
docs/images/             # screenshots used in this README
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
- [x] Architecture diagram, documentation and v1.0.0 release


## License

[MIT](LICENSE)
