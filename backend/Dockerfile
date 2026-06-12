FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app

EXPOSE 8000
# Cloud Run injects PORT (8080); default to 8000 for local/compose.
CMD exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000}
