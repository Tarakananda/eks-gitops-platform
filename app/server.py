"""Sample microservice: stdlib-only HTTP server with health, readiness and
Prometheus metrics endpoints. Deliberately dependency-free so the image is
small, reproducible and easy to scan."""
import json, os, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

START = time.time()
REQUESTS = {}          # (path, status) -> count
LATENCY_SUM = 0.0
LATENCY_COUNT = 0
VERSION = os.environ.get("APP_VERSION", "dev")

def log(level, msg, **kw):
    print(json.dumps({"level": level, "msg": msg, "version": VERSION, **kw}), flush=True)

class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body, ctype="application/json"):
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        global LATENCY_SUM, LATENCY_COUNT
        t0 = time.time()
        path = self.path.split("?")[0]
        if path == "/healthz":
            code, body, ctype = 200, json.dumps({"status": "ok"}), "application/json"
        elif path == "/readyz":
            code, body, ctype = 200, json.dumps({"status": "ready", "version": VERSION}), "application/json"
        elif path == "/metrics":
            lines = ["# HELP http_requests_total Requests by path and status",
                     "# TYPE http_requests_total counter"]
            for (p, s), n in sorted(REQUESTS.items()):
                lines.append(f'http_requests_total{{path="{p}",status="{s}"}} {n}')
            lines += ["# HELP http_request_duration_seconds_sum Cumulative latency",
                      "# TYPE http_request_duration_seconds_sum counter",
                      f"http_request_duration_seconds_sum {LATENCY_SUM:.6f}",
                      "# HELP http_request_duration_seconds_count Requests timed",
                      "# TYPE http_request_duration_seconds_count counter",
                      f"http_request_duration_seconds_count {LATENCY_COUNT}",
                      "# HELP process_uptime_seconds Seconds since start",
                      "# TYPE process_uptime_seconds gauge",
                      f"process_uptime_seconds {time.time()-START:.3f}"]
            code, body, ctype = 200, "\n".join(lines) + "\n", "text/plain; version=0.0.4"
        elif path == "/":
            code, body, ctype = 200, json.dumps({"service": "platform-api", "version": VERSION}), "application/json"
        else:
            code, body, ctype = 404, json.dumps({"error": "not found", "path": path}), "application/json"
        self._send(code, body, ctype)
        dt = time.time() - t0
        REQUESTS[(path, str(code))] = REQUESTS.get((path, str(code)), 0) + 1
        LATENCY_SUM += dt; LATENCY_COUNT += 1
        log("info", "request", path=path, status=code, duration_ms=round(dt*1000, 2))

    def log_message(self, *args):  # silence default stderr logging
        pass

if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8080"))
    log("info", "starting", port=port)
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()
