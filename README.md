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
- **Infrastructure as code with Terraform**: one `terraform apply` creates the kind cluster, loads the image, creates the namespace, generates a random database password and installs the Helm chart; `terraform destroy` removes it all

## Tech stack

Python 3.12 · FastAPI · SQLAlchemy · PostgreSQL · Redis · Pydantic · pytest · ruff · Docker · docker-compose · GitHub Actions · Trivy · GHCR · Kubernetes (kind) · Helm · Terraform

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

## Run it on Kubernetes with Terraform (one command)

Needs Docker, [Terraform](https://developer.hashicorp.com/terraform) and kubectl. Terraform creates the kind cluster, loads the image and installs the Helm chart.

```bash
docker build -t launchpad:k8s .
cd terraform
terraform init
terraform apply
kubectl port-forward -n launchpad svc/launchpad-api 8000:80
```

Open http://localhost:8000/docs. Settings are Terraform variables (see `terraform/variables.tf`), for example `terraform apply -var="api_replicas=3"`. Remove everything with `terraform destroy`.

## Run it on Kubernetes with Helm (manual)

Needs Docker, [kind](https://kind.sigs.k8s.io/), kubectl and [Helm](https://helm.sh/).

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
| POST | `/notes` | Create a note |
| GET | `/notes` | List all notes |
| GET | `/notes/{id}` | Get one note |
| PATCH | `/notes/{id}` | Update a note (only the fields sent) |
| DELETE | `/notes/{id}` | Delete a note |

## Running checks

```bash
ruff check . && ruff format --check . && python -m pytest -v
helm lint charts/launchpad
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
```

## Project structure

```
app/
  main.py        # API routes
  database.py    # database connection and session handling
  models.py      # database table definitions
  schemas.py     # request/response validation
  cache.py       # Redis caching for the notes list
tests/
  conftest.py    # test fixtures (isolated database per test)
  test_health.py
  test_notes.py
.github/workflows/
  ci.yml         # CI/CD pipeline
charts/launchpad/
  Chart.yaml     # chart name and version
  values.yaml    # every setting you can change (image, replicas, resources, credentials)
  templates/     # Kubernetes manifests with placeholders filled from values.yaml
terraform/
  versions.tf    # Terraform and provider versions
  providers.tf   # how the kind, kubernetes and helm providers connect
  variables.tf   # inputs (cluster name, image, replicas)
  main.tf        # kind cluster, image load, namespace, password, Helm release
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
- [ ] GitOps with Argo CD
- [ ] Monitoring with Prometheus and Grafana

## License

MIT
