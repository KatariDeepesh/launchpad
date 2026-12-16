from prometheus_client import REGISTRY


def requests_count(method, path, status):
    """Current value of http_requests_total for these labels (0 if never seen)."""
    labels = {"method": method, "path": path, "status": status}
    return REGISTRY.get_sample_value("http_requests_total", labels) or 0


def test_metrics_endpoint_serves_prometheus_format(client):
    response = client.get("/metrics")
    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/plain")
    assert "# TYPE http_requests_total counter" in response.text


def test_requests_are_counted_by_route_template(client):
    before = requests_count("GET", "/notes/{note_id}", "404")
    client.get("/notes/12345")
    client.get("/notes/67890")
    after = requests_count("GET", "/notes/{note_id}", "404")
    # Two different URLs, one time series: the label is the template, not the note id.
    assert after - before == 2


def test_status_code_is_recorded(client):
    before = requests_count("POST", "/notes", "201")
    client.post("/notes", json={"title": "Metrics", "content": "count me"})
    assert requests_count("POST", "/notes", "201") - before == 1


def test_health_and_metrics_are_not_counted(client):
    client.get("/health")
    client.get("/metrics")
    assert requests_count("GET", "/health", "200") == 0
    assert requests_count("GET", "/metrics", "200") == 0


def test_unknown_urls_share_one_label(client):
    before = requests_count("GET", "unmatched", "404")
    client.get("/does-not-exist")
    client.get("/also-missing")
    assert requests_count("GET", "unmatched", "404") - before == 2
