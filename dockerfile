FROM python:3.14-slim

WORKDIR /app

ENV PYTHONUNBUFFERED=1 \
PYTHONDONTWRITEBYTECODE=1 \
MODEL_PATH=/app/model/model.pkl

# Required by XGBoost on slim Linux images
RUN apt-get update && apt-get install -y --no-install-recommends libgomp1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY backend/ ./backend/
COPY src/ ./src/
COPY model/ ./model/

# makes it runa s an app user rather that root
RUN useradd --system --user-group --no-create-home appuser\
    && chown -R appuser:appuser /app

USER appuser

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 CMD [ "python", "-c", "import.urllib.request; urllib.request.urlopen(http://127.0.0.1:8000/health)"]
CMD ["uvicorn", "backend.main:app", "--host", "0.0.0.0", "--port", "8000"]


