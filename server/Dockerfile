FROM python:3.13-slim
WORKDIR /app
RUN pip install --no-cache-dir 'psycopg[binary]==3.2.13'
COPY server /app/server
COPY design /app/design
ENV LASTTRANSFER_HOST=0.0.0.0 LASTTRANSFER_PORT=8000 LASTTRANSFER_REQUIRE_DATABASE=1 LASTTRANSFER_PATH_PREFIX=/last_transfer
CMD ["python", "server/app.py"]
