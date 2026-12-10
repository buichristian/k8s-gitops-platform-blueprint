from fastapi.testclient import TestClient

from main import app

client = TestClient(app)


def test_health_and_readiness():
    assert client.get("/healthz").json() == {"status": "ok"}
    assert client.get("/readyz").json() == {"status": "ready"}


def test_version_and_metrics():
    assert "version" in client.get("/version").json()
    assert client.get("/metrics").status_code == 200
