import os
import random
from typing import Callable

from fastapi import FastAPI, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

APP_VERSION = os.getenv("APP_VERSION", "dev")
SIMULATE_ERRORS = os.getenv("SIMULATE_ERRORS", "false").lower() == "true"
REQUESTS = Counter("app_http_requests_total", "HTTP requests", ["method", "path", "status"])
LATENCY = Histogram("app_http_request_duration_seconds", "HTTP request latency", ["path"])

app = FastAPI(title="Platform API", version=APP_VERSION)


@app.middleware("http")
async def instrument_requests(request, call_next: Callable):
    with LATENCY.labels(request.url.path).time():
        response = await call_next(request)
    REQUESTS.labels(request.method, request.url.path, str(response.status_code)).inc()
    return response


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/readyz")
def readyz():
    return {"status": "ready"}


@app.get("/version")
def version():
    return {"version": APP_VERSION}


@app.get("/work")
def work():
    if SIMULATE_ERRORS and random.random() < 0.8:
        return Response(status_code=500, content="simulated canary failure")
    return {"status": "ok", "version": APP_VERSION}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
