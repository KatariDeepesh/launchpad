"""Prometheus metrics for the API.

Every request is counted and timed by a middleware, and Prometheus reads the numbers
from GET /metrics. Labels use the route template ("/notes/{note_id}"), not the real URL
("/notes/42"), so the number of time series stays small no matter how many notes exist.
"""

import time

from fastapi import FastAPI, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

REQUESTS = Counter(
    "http_requests_total",
    "HTTP requests handled by the API.",
    ["method", "path", "status"],
)

LATENCY = Histogram(
    "http_request_duration_seconds",
    "Time spent handling an HTTP request, in seconds.",
    ["method", "path"],
    # Upper bounds of the buckets: most requests should land in the first few.
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0),
)

CACHE_LOOKUPS = Counter(
    "notes_cache_lookups_total",
    "Lookups of the cached notes list, by result (hit or miss).",
    ["result"],
)

# Not worth measuring: Prometheus scraping and Kubernetes probes would drown real traffic.
SKIP_PATHS = {"/metrics", "/health"}


def setup_metrics(app: FastAPI) -> None:
    """Add the metrics middleware and the GET /metrics endpoint to the app."""

    @app.middleware("http")
    async def record_request(request: Request, call_next):
        if request.url.path in SKIP_PATHS:
            return await call_next(request)

        start = time.perf_counter()
        status = 500  # stays 500 if the handler crashes
        try:
            response = await call_next(request)
            status = response.status_code
            return response
        finally:
            # The matched route is known only after the request has been routed.
            route = request.scope.get("route")
            path = getattr(route, "path", "unmatched")
            LATENCY.labels(request.method, path).observe(time.perf_counter() - start)
            REQUESTS.labels(request.method, path, str(status)).inc()

    @app.get("/metrics", include_in_schema=False)
    def metrics():
        return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
