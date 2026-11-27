# SQLSentinel container
#   docker build -t sqlsentinel .
#   docker run -p 8000:8000 -e GROQ_API_KEY=your_key sqlsentinel
FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PORT=8000

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .

# Sample databases to try it with, and the embedding model, baked into the image
# so the first upload doesn't have to download anything.
RUN python scripts/make_sample_db.py \
 && (python -c "from app.core.schema_index import _get_embedder; _get_embedder()(['warm up'])" \
     || echo "Embedding model will download on first use instead")

EXPOSE 8000
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
