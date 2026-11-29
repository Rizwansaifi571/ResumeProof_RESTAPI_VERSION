# ResumeProof MS2 — verification worker (FastAPI + BullMQ consumer)
FROM python:3.12-slim
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    MS2_PORT=3002

COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app

RUN useradd --create-home --uid 1001 appuser
USER appuser

EXPOSE 3002
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD python -c "import os,sys,urllib.request; sys.exit(0 if urllib.request.urlopen('http://localhost:%s/health' % os.environ['MS2_PORT']).status == 200 else 1)"

# create_app() is a factory, so uvicorn needs --factory.
# `exec` makes uvicorn PID 1 so SIGTERM triggers the lifespan shutdown (worker cancel).
CMD ["sh", "-c", "exec uvicorn app.main:create_app --factory --host 0.0.0.0 --port ${MS2_PORT}"]
