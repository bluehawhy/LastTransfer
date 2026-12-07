import concurrent.futures
from contextlib import closing
import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from http.server import ThreadingHTTPServer

import app


class ApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        app.DB_PATH = Path(cls.temp.name) / "game.db"
        app.initialize()
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.url = "http://127.0.0.1:" + str(cls.server.server_port)

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join()
        cls.temp.cleanup()

    def request(self, path, method="GET", token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        request = urllib.request.Request(self.url + path, method=method, headers=headers,
                                         data=b"{}" if method == "POST" else None)
        try:
            with urllib.request.urlopen(request) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            with error:
                return error.code, json.load(error)

    def test_progress_and_concurrency(self):
        self.assertEqual(len(self.request("/v1/stages")[1]["stages"]), 160)
        self.assertEqual(len(self.request("/v1/maps")[1]["maps"]), 8)
        self.assertEqual(len(self.request("/v1/towers")[1]["towers"]), 7)
        token = self.request("/v1/players", "POST")[1]["token"]
        self.assertEqual(self.request("/v1/me")[0], 401)
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lambda _: self.request("/v1/attempts", "POST", token), range(2)))
        self.assertEqual(sorted(code for code, _ in results), [201, 409])
        attempt = next(body["attempt_id"] for code, body in results if code == 201)
        self.assertEqual(self.request("/v1/me", token=token)[1]["tower_coins"], 0)
        self.assertEqual(self.request("/v1/attempts/" + attempt + "/fail", "POST", token)[0], 200)
        self.assertEqual(self.request("/v1/attempts/" + attempt + "/fail", "POST", token)[0], 404)
        self.assertEqual(self.request("/v1/attempts", "POST", token)[0], 409)
        with closing(app.connect()) as db:
            db.execute("UPDATE players SET recharge_at=recharge_at-600")
        self.assertEqual(self.request("/v1/me", token=token)[1]["tower_coins"], 1)
        self.assertEqual(self.request("/v1/attempts", "POST", token)[0], 201)


if __name__ == "__main__":
    unittest.main()
