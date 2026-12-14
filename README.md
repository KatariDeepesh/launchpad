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
- **CI/CD pipeline** (GitHub Actions): lint → test → build → Trivy vulnerability scan → push to GitHub Container Registry. The image is only published if the scan passes; third-party actions are pinned by commit SHA

## Tech stack

Python 3.12 · FastAPI · SQLAlchemy · PostgreSQL · Pydantic · pytest · ruff · Docker · docker-compose · GitHub Actions · Trivy · GHCR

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
```

## CI/CD pipeline

```
push to main
   └─ Lint and test:  ruff → ruff format --check → pytest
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
tests/
  conftest.py    # test fixtures (isolated database per test)
  test_health.py
  test_notes.py
.github/workflows/
  ci.yml         # CI/CD pipeline
Dockerfile
compose.yaml
```

## Roadmap

- [x] Notes API with database and tests
- [x] Linting and formatting
- [x] Docker and docker-compose (PostgreSQL)
- [x] CI pipeline with GitHub Actions (lint, test, build, Trivy scan, push to GHCR)
- [ ] Redis caching
- [ ] Kubernetes deployment with Helm on kind
- [ ] Infrastructure as code with Terraform
- [ ] GitOps with Argo CD
- [ ] Monitoring with Prometheus and Grafana

## License

MIT