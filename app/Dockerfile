FROM python:3.12-alpine
# Non-root, no shell tooling beyond the interpreter, read-only-friendly.
RUN addgroup -S app && adduser -S app -G app
WORKDIR /srv
COPY server.py .
USER app
EXPOSE 8080
ENV PORT=8080 PYTHONUNBUFFERED=1
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1
ENTRYPOINT ["python3", "server.py"]
