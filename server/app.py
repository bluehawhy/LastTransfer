"""Local game API for the LastTransfer prototype."""
from contextlib import closing
import hashlib
import hmac
import json
import os
import secrets
import sqlite3
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATABASE_URL = os.environ.get("DATABASE_URL")
DB_PATH = Path(os.environ.get("LASTTRANSFER_DB", ROOT / "server" / "game.db"))
MAPS = ("gwangju", "daejeon", "busan-city", "daegu", "incheon", "seoul-city", "busan", "capital")
DIFFICULTIES = ("normal", "intermediate", "advanced", "hardcore")
TOWERS = ("경비 초소", "산탄 포대", "전자기 교란기", "신호 감시탑", "선로 차단기", "관통 포대", "조명탄 발사대")
INTERVAL = 600


class PostgresConnection:
    def __init__(self):
        import psycopg
        from psycopg.rows import dict_row
        self.connection = psycopg.connect(DATABASE_URL, autocommit=True, row_factory=dict_row)

    def execute(self, sql, params=()):
        if sql == "BEGIN IMMEDIATE":
            sql = "BEGIN"
        elif sql.startswith("SELECT * FROM players WHERE token_hash="):
            sql += " FOR UPDATE"
        return self.connection.execute(sql.replace("?", "%s"), params)

    def executemany(self, sql, values):
        with self.connection.cursor() as cursor:
            cursor.executemany(sql.replace("?", "%s"), values)

    def commit(self):
        self.connection.execute("COMMIT")

    def rollback(self):
        self.connection.execute("ROLLBACK")

    def close(self):
        self.connection.close()


def connect():
    if DATABASE_URL:
        return PostgresConnection()
    if os.environ.get("LASTTRANSFER_REQUIRE_DATABASE") == "1":
        raise RuntimeError("DATABASE_URL is required")
    db = sqlite3.connect(DB_PATH, timeout=10, isolation_level=None)
    db.row_factory = sqlite3.Row
    db.execute("PRAGMA foreign_keys = ON")
    db.execute("PRAGMA busy_timeout = 10000")
    return db


def initialize():
    if DATABASE_URL:
        return
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    with closing(connect()) as db:
        db.executescript("""
        CREATE TABLE IF NOT EXISTS players (
          id TEXT PRIMARY KEY, token_hash TEXT NOT NULL UNIQUE,
          coins INTEGER NOT NULL DEFAULT 0 CHECK(coins >= 0),
          tower_coins INTEGER NOT NULL DEFAULT 1 CHECK(tower_coins >= 0),
          recharge_at INTEGER NOT NULL, stage INTEGER NOT NULL DEFAULT 1
            CHECK(stage BETWEEN 1 AND 161)
        );
        CREATE TABLE IF NOT EXISTS unlocked_towers (
          player_id TEXT NOT NULL REFERENCES players(id),
          tower_id INTEGER NOT NULL CHECK(tower_id BETWEEN 1 AND 7),
          PRIMARY KEY(player_id, tower_id)
        );
        CREATE TABLE IF NOT EXISTS attempts (
          id TEXT PRIMARY KEY, player_id TEXT NOT NULL REFERENCES players(id),
          stage INTEGER NOT NULL, status TEXT NOT NULL CHECK(status IN ('active','failed','cleared')),
          created_at INTEGER NOT NULL, finished_at INTEGER
        );
        CREATE UNIQUE INDEX IF NOT EXISTS one_active_attempt
          ON attempts(player_id) WHERE status = 'active';
        """)


def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()


def recharge(db, player, now):
    earned = max(0, (now - player["recharge_at"]) // INTERVAL)
    if earned:
        db.execute("UPDATE players SET tower_coins=tower_coins+?, recharge_at=recharge_at+? WHERE id=?",
                   (earned, earned * INTERVAL, player["id"]))
    return db.execute("SELECT * FROM players WHERE id=?", (player["id"],)).fetchone()


def stage_info(number):
    if not 1 <= number <= 160:
        return None
    name = MAPS[(number - 1) % 8]
    return {"number": number, "difficulty": DIFFICULTIES[(number - 1) // 40], "map_id": name}


class ApiError(Exception):
    def __init__(self, status, message):
        self.status = status
        self.message = message


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, payload):
        content = json.dumps(payload, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.send_header("Cache-Control", "no-store")
        origin = self.headers.get("Origin", "")
        if origin == os.environ.get("LASTTRANSFER_WEB_ORIGIN", "http://localhost:3000"):
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Vary", "Origin")
        self.end_headers()
        self.wfile.write(content)

    def body(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length < 0 or length > 4096:
                raise ValueError()
            value = json.loads(self.rfile.read(length) or b"{}")
            if not isinstance(value, dict):
                raise ValueError()
            return value
        except (ValueError, json.JSONDecodeError):
            raise ApiError(400, "잘못된 요청입니다.")

    def player(self, db):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            raise ApiError(401, "인증이 필요합니다.")
        token = auth[7:]
        player = db.execute("SELECT * FROM players WHERE token_hash=?", (digest(token),)).fetchone()
        if player is None or not hmac.compare_digest(player["token_hash"], digest(token)):
            raise ApiError(401, "유효하지 않은 인증 정보입니다.")
        return player

    def do_OPTIONS(self):
        origin = self.headers.get("Origin", "")
        if origin != os.environ.get("LASTTRANSFER_WEB_ORIGIN", "http://localhost:3000"):
            self.respond(403, {"error": "허용되지 않은 출처입니다."})
            return
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", origin)
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        self.send_header("Vary", "Origin")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        self.dispatch("GET")

    def do_POST(self):
        self.dispatch("POST")

    def dispatch(self, method):
        try:
            self.respond(*self.route(method))
        except ApiError as exc:
            self.respond(exc.status, {"error": exc.message})
        except Exception as exc:
            print(f"API error: {type(exc).__name__}", flush=True)
            self.respond(500, {"error": "서버 오류가 발생했습니다."})

    def route(self, method):
        path = self.path.split("?", 1)[0].rstrip("/") or "/"
        prefix = os.environ.get("LASTTRANSFER_PATH_PREFIX", "").rstrip("/")
        if prefix and (path == prefix or path.startswith(prefix + "/")):
            path = path[len(prefix):] or "/"
        if method == "GET" and path == "/health":
            return 200, {"status": "ok"}
        if method == "GET" and path == "/v1/maps":
            return 200, {"maps": [
                {"id": name, "name": json.loads((ROOT / "design" / (name + "-stations.json")).read_text())["city"]}
                for name in MAPS]}
        if method == "GET" and path.startswith("/v1/maps/"):
            name = path.removeprefix("/v1/maps/")
            if name not in MAPS:
                raise ApiError(404, "지도를 찾을 수 없습니다.")
            return 200, json.loads((ROOT / "design" / (name + "-stations.json")).read_text())
        if method == "GET" and path == "/v1/towers":
            return 200, {"towers": [{"id": i, "name": name} for i, name in enumerate(TOWERS, 1)]}
        if method == "GET" and path == "/v1/stages":
            return 200, {"stages": [stage_info(i) for i in range(1, 161)]}
        if method == "POST" and path == "/v1/players":
            self.body()
            player_id, token, now = secrets.token_urlsafe(16), secrets.token_urlsafe(32), int(time.time())
            with closing(connect()) as db:
                db.execute("BEGIN IMMEDIATE")
                db.execute("INSERT INTO players(id,token_hash,recharge_at) VALUES(?,?,?)", (player_id, digest(token), now))
                db.executemany("INSERT INTO unlocked_towers VALUES(?,?)", [(player_id, 1), (player_id, 2)])
                db.commit()
            return 201, {"player_id": player_id, "token": token}
        if path not in ("/v1/me", "/v1/attempts") and not (
                path.startswith("/v1/attempts/") and path.endswith("/fail")):
            raise ApiError(404, "요청한 항목을 찾을 수 없습니다.")
        with closing(connect()) as db:
            db.execute("BEGIN IMMEDIATE")
            try:
                player = recharge(db, self.player(db), int(time.time()))
                if method == "GET" and path == "/v1/me":
                    unlocked = [r["tower_id"] for r in db.execute("SELECT tower_id FROM unlocked_towers WHERE player_id=? ORDER BY tower_id", (player["id"],))]
                    active = db.execute("SELECT id,stage FROM attempts WHERE player_id=? AND status='active'", (player["id"],)).fetchone()
                    payload = {"player_id": player["id"], "coins": player["coins"], "tower_coins": player["tower_coins"],
                               "next_recharge_at": player["recharge_at"] + INTERVAL, "stage": player["stage"],
                               "unlocked_towers": unlocked, "active_attempt": dict(active) if active else None}
                    db.commit()
                    return 200, payload
                if method == "POST" and path == "/v1/attempts":
                    self.body()
                    if player["stage"] > 160:
                        raise ApiError(409, "모든 스테이지를 완료했습니다.")
                    if db.execute("SELECT 1 FROM attempts WHERE player_id=? AND status='active'", (player["id"],)).fetchone():
                        raise ApiError(409, "진행 중인 도전이 있습니다.")
                    if player["tower_coins"] < 1:
                        raise ApiError(409, "타워 코인이 부족합니다.")
                    attempt_id, now = secrets.token_urlsafe(16), int(time.time())
                    db.execute("UPDATE players SET tower_coins=tower_coins-1 WHERE id=?", (player["id"],))
                    db.execute("INSERT INTO attempts VALUES(?,?,?,'active',?,NULL)", (attempt_id, player["id"], player["stage"], now))
                    db.commit()
                    return 201, {"attempt_id": attempt_id, "stage": stage_info(player["stage"])}
                if method == "POST" and path.endswith("/fail"):
                    self.body()
                    attempt_id = path.removeprefix("/v1/attempts/").removesuffix("/fail")
                    result = db.execute("UPDATE attempts SET status='failed',finished_at=? WHERE id=? AND player_id=? AND status='active'",
                                        (int(time.time()), attempt_id, player["id"]))
                    if not result.rowcount:
                        raise ApiError(404, "진행 중인 도전을 찾을 수 없습니다.")
                    db.commit()
                    return 200, {"status": "failed"}
                raise ApiError(405, "지원하지 않는 요청입니다.")
            except Exception:
                db.rollback()
                raise


if __name__ == "__main__":
    initialize()
    port = int(os.environ.get("LASTTRANSFER_PORT", "8000"))
    print(f"LastTransfer API listening on http://127.0.0.1:{port}", flush=True)
    ThreadingHTTPServer((os.environ.get("LASTTRANSFER_HOST", "127.0.0.1"), port), Handler).serve_forever()
