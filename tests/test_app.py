from app.main import app

client = app.test_client()


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_version_defaults_to_dev(monkeypatch):
    monkeypatch.delenv("APP_VERSION", raising=False)
    assert client.get("/version").get_json() == {"version": "dev"}


def test_version_reads_environment(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc123")
    assert client.get("/version").get_json() == {"version": "abc123"}


def test_security_headers():
    assert client.get("/health").headers["X-Content-Type-Options"] == "nosniff"
