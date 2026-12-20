FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py common.py panel.py policy.py kb.md ./
COPY panel_static ./panel_static
RUN useradd -r -u 10001 appuser
USER appuser
CMD ["sh", "-c", "uvicorn ${APP_MODULE:-app:app} --host 0.0.0.0 --port ${PORT:-8080} --workers 1 --no-server-header"]
