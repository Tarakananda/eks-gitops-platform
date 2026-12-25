import json, threading, unittest, urllib.request
from http.server import ThreadingHTTPServer
import server

class TestService(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.httpd = ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)
        cls.port = cls.httpd.server_address[1]
        threading.Thread(target=cls.httpd.serve_forever, daemon=True).start()
    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()
    def get(self, path):
        with urllib.request.urlopen(f"http://127.0.0.1:{self.port}{path}") as r:
            return r.status, r.read().decode()
    def test_healthz(self):
        code, body = self.get("/healthz")
        self.assertEqual(code, 200); self.assertEqual(json.loads(body)["status"], "ok")
    def test_readyz(self):
        code, body = self.get("/readyz")
        self.assertEqual(code, 200); self.assertIn("version", json.loads(body))
    def test_metrics_prometheus_format(self):
        self.get("/healthz")
        code, body = self.get("/metrics")
        self.assertEqual(code, 200)
        self.assertIn("http_requests_total", body)
        self.assertIn("process_uptime_seconds", body)
    def test_404(self):
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self.get("/nope")
        self.assertEqual(ctx.exception.code, 404)

if __name__ == "__main__":
    unittest.main()
