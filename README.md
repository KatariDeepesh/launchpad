# LaunchPad
![CI](https://github.com/KatariDeepesh/launchpad/actions/workflows/ci.yml/badge.svg)
A GitOps deployment platform built around a small Notes API. The goal: every change is tested, scanned and shipped to Kubernetes automatically, with monitoring built in.

> 🚧 Work in progress: see the [Roadmap](#roadmap) for what's built and what's next.

## What's built so far

- **Notes API** (FastAPI): create, list, read, update and delete notes
- **Database layer** (SQLAlchemy): SQLite locally, configurable through `DATABASE_URL`
- **Input validation** (Pydantic) with correct HTTP status codes (201, 204, 404, 422)
- **Automated tests** (pytest): every endpoint, each test on an isolated in-memory database
- **Linting and formatting** (ruff)

## Tech stack

Python 3.12 · FastAPI · SQLAlchemy · Pydantic · pytest · ruff

## Getting started

```bash
git clone https://github.com/KatariDeepesh/launchpad.git
cd launchpad
python -m venv .venv
source .venv/bin/activate        # Windows Git Bash: source .venv/Scripts/activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Open http://127.0.0.1:8000/docs for interactive API documentation.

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
```

## Roadmap

- [x] Notes API with database and tests
- [x] Linting and formatting
- [x] Docker and docker-compose (PostgreSQL)
- [x] CI pipeline with GitHub Actions (lint, test, build, push to GHCR)
- [ ] Kubernetes deployment with Helm on kind
- [ ] Infrastructure as code with Terraform
- [ ] GitOps with Argo CD
- [ ] Monitoring with Prometheus and Grafana

## License

MIT