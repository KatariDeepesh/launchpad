def create_note(client, title="Test note", content="Some content"):
    return client.post("/notes", json={"title": title, "content": content})


def test_create_note(client):
    response = create_note(client)
    assert response.status_code == 201
    data = response.json()
    assert data["title"] == "Test note"
    assert "id" in data


def test_list_notes(client):
    create_note(client, title="First")
    create_note(client, title="Second")
    response = client.get("/notes")
    assert response.status_code == 200
    assert len(response.json()) == 2


def test_get_note(client):
    note_id = create_note(client).json()["id"]
    response = client.get(f"/notes/{note_id}")
    assert response.status_code == 200
    assert response.json()["title"] == "Test note"


def test_get_missing_note_returns_404(client):
    response = client.get("/notes/999")
    assert response.status_code == 404
    assert response.json()["detail"] == "Note not found"


def test_update_changes_only_sent_fields(client):
    note_id = create_note(client, title="Old title", content="Keep me").json()["id"]
    response = client.patch(f"/notes/{note_id}", json={"title": "New title"})
    assert response.status_code == 200
    assert response.json()["title"] == "New title"
    assert response.json()["content"] == "Keep me"


def test_delete_note(client):
    note_id = create_note(client).json()["id"]
    assert client.delete(f"/notes/{note_id}").status_code == 204
    assert client.get(f"/notes/{note_id}").status_code == 404


def test_empty_title_is_rejected(client):
    response = client.post("/notes", json={"title": ""})
    assert response.status_code == 422


def test_list_works_without_redis(client):
    # Tests run without REDIS_URL, so the cache is off and every read is a MISS
    create_note(client)
    response = client.get("/notes")
    assert response.status_code == 200
    assert response.headers["X-Cache"] == "MISS"
