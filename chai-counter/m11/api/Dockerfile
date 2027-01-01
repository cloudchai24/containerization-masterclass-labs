# syntax=docker/dockerfile:1
FROM python:3.13-slim

ENV PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
WORKDIR /srv

# Dependencies first, so this layer is cached until requirements.txt changes.
COPY requirements.txt .
RUN pip install --root-user-action=ignore -r requirements.txt

COPY app app

RUN useradd --system --uid 10001 chai
USER chai

EXPOSE 8000
# Exec form: uvicorn is PID 1 and receives SIGTERM, so the container stops at once.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
