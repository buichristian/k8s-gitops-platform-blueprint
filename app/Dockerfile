FROM python:3.12.16-slim-trixie
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --no-compile -r requirements.txt
COPY main.py .
ARG APP_VERSION=1.0.0
ARG SIMULATE_ERRORS=false
ENV APP_VERSION=${APP_VERSION} SIMULATE_ERRORS=${SIMULATE_ERRORS}
RUN useradd --system --uid 10001 --create-home appuser
USER 10001:10001
EXPOSE 8000
ENTRYPOINT ["uvicorn", "main:app", "--host=0.0.0.0", "--port=8000"]
