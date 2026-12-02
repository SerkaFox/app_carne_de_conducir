#!/usr/bin/env python3
"""Accounts + progress sync for coche.listoya.es (stdlib only).

Sign-in options:
  * personal code  — POST /api/code/new creates a profile and returns a code like
                     K7Q-29XB-M4; POST /api/code/login exchanges it for a session.
  * Google         — GET /api/google/start → Google → /api/google/callback, which
                     redirects to /#token=<session>.
Profile:
  GET /api/me, PUT /api/me {progress?, name?, lang?}, DELETE /api/me (erases everything),
  POST /api/logout.
Only hashes of codes and session tokens are stored.

Anonymous usage counter:
  POST /api/ev {d: random device id, p: web|android, v: version, e: [[type, item], ...]}
  Stored in a separate DB (COCHE_USAGE_DB): day, device id, platform, version, type, item.
  No IP, no account, no names. Small bodies only, rate-limited per IP in memory.
  Always answers 204 so the client never has anything to handle.

Config via environment (see coche-api.service):
  COCHE_DB, COCHE_PORT, COCHE_PUBLIC_URL, GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET
"""
import hashlib
import json
import os
import secrets
import sqlite3
import threading
import time
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DB = os.environ.get("COCHE_DB", os.path.expanduser("~/coche-data/coche.db"))
PORT = int(os.environ.get("COCHE_PORT", "8795"))
PUBLIC = os.environ.get("COCHE_PUBLIC_URL", "https://coche.listoya.es")
G_ID = os.environ.get("GOOGLE_CLIENT_ID", "")
G_SECRET = os.environ.get("GOOGLE_CLIENT_SECRET", "")
ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # no 0/O, 1/I/L
MAX_BODY = 2_000_000
USAGE_DB = os.environ.get("COCHE_USAGE_DB", os.path.join(os.path.dirname(DB), "usage.db"))
EV_MAX_BODY = 4096
EV_MAX_PER_POST = 20
EV_TYPES = {"app_open", "textbook_open", "section_open", "lesson_open", "lesson_quiz",
            "practice_open", "practice_start", "practice_finish", "exam_start", "exam_finish"}
_ev_hits = {}  # "ip"/"dev:<id>" -> [timestamps], memory only
_ev_lock = threading.Lock()
_lock = threading.Lock()
_attempts = {}  # ip -> [timestamps] for code logins / creations


def h(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def db():
    con = sqlite3.connect(DB, timeout=10)
    con.row_factory = sqlite3.Row
    return con


def init_db():
    os.makedirs(os.path.dirname(DB), exist_ok=True)
    with db() as con:
        con.executescript("""
        CREATE TABLE IF NOT EXISTS users (
          id INTEGER PRIMARY KEY,
          code_hash TEXT UNIQUE,
          google_sub TEXT UNIQUE,
          email TEXT,
          name TEXT DEFAULT '',
          lang TEXT DEFAULT '',
          progress TEXT DEFAULT '',
          created REAL, updated REAL);
        CREATE TABLE IF NOT EXISTS sessions (
          token_hash TEXT PRIMARY KEY,
          user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
          created REAL);
        CREATE TABLE IF NOT EXISTS oauth_states (state TEXT PRIMARY KEY, created REAL);
        """)


def init_usage_db():
    os.makedirs(os.path.dirname(USAGE_DB), exist_ok=True)
    with sqlite3.connect(USAGE_DB, timeout=10) as con:
        con.executescript("""
        PRAGMA journal_mode=WAL;
        CREATE TABLE IF NOT EXISTS events (
          id INTEGER PRIMARY KEY,
          day TEXT NOT NULL,
          device TEXT NOT NULL,
          platform TEXT NOT NULL,
          version TEXT NOT NULL,
          type TEXT NOT NULL,
          item TEXT NOT NULL DEFAULT '');
        CREATE INDEX IF NOT EXISTS events_day ON events(day);
        """)


def _clean(v, n, allowed="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-"):
    v = str(v)[:n]
    return v if v and all(c in allowed for c in v) else ""


def ev_limited(key: str, limit: int, window=600) -> bool:
    now = time.time()
    with _ev_lock:
        if len(_ev_hits) > 20000:  # keep memory bounded
            for k in [k for k, ts in _ev_hits.items() if not ts or now - ts[-1] > window]:
                del _ev_hits[k]
        hits = [t for t in _ev_hits.get(key, []) if now - t < window]
        hits.append(now)
        _ev_hits[key] = hits
        return len(hits) > limit


def store_events(raw: bytes, ip: str):
    """Validate and store a usage batch. Silently drops anything odd."""
    try:
        data = json.loads(raw)
        dev = _clean(data.get("d", ""), 40)
        plat = data.get("p") if data.get("p") in ("web", "android") else ""
        ver = _clean(data.get("v", ""), 16)
        evs = data.get("e")
        if len(dev) < 8 or not plat or not isinstance(evs, list):
            return
        rows = []
        for e in evs[:EV_MAX_PER_POST]:
            if not isinstance(e, list) or not e or e[0] not in EV_TYPES:
                continue
            item = _clean(e[1], 64) if len(e) > 1 and e[1] is not None else ""
            rows.append((time.strftime("%Y-%m-%d"), dev, plat, ver, e[0], item))
        if not rows or ev_limited("ip:" + ip, 300) or ev_limited("dev:" + dev, 150):
            return
        with sqlite3.connect(USAGE_DB, timeout=5) as con:
            con.executemany("INSERT INTO events(day,device,platform,version,type,item) VALUES (?,?,?,?,?,?)", rows)
    except Exception:
        pass


def new_code() -> str:
    raw = "".join(secrets.choice(ALPHABET) for _ in range(9))
    return f"{raw[:3]}-{raw[3:7]}-{raw[7:]}"


def norm_code(code: str) -> str:
    c = "".join(ch for ch in code.upper() if ch.isalnum())
    return f"{c[:3]}-{c[3:7]}-{c[7:]}" if len(c) == 9 else ""


def new_session(con, user_id: int) -> str:
    token = secrets.token_urlsafe(32)
    con.execute("INSERT INTO sessions VALUES (?,?,?)", (h(token), user_id, time.time()))
    return token


def rate_limited(ip: str, limit=20, window=600) -> bool:
    now = time.time()
    with _lock:
        hits = [t for t in _attempts.get(ip, []) if now - t < window]
        hits.append(now)
        _attempts[ip] = hits
        return len(hits) > limit


def user_json(row) -> dict:
    return {
        "name": row["name"] or "",
        "lang": row["lang"] or "",
        "progress": json.loads(row["progress"]) if row["progress"] else None,
        "method": "google" if row["google_sub"] else "code",
        "email": row["email"] or "",
    }


class Handler(BaseHTTPRequestHandler):
    server_version = "coche-api"

    def log_message(self, fmt, *args):  # keep logs short, no tokens
        pass

    # ---------- helpers ----------
    def ip(self):
        return self.headers.get("CF-Connecting-IP") or self.headers.get("X-Real-IP") or self.client_address[0]

    def send(self, status, payload=None, headers=None):
        body = b"" if payload is None else json.dumps(payload, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def redirect(self, url):
        self.send_response(302)
        self.send_header("Location", url)
        self.send_header("Cache-Control", "no-store")
        self.end_headers()

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        if n > MAX_BODY:
            raise ValueError("too large")
        return json.loads(self.rfile.read(n) or b"{}") if n else {}

    def current_user(self, con):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return None
        return con.execute(
            "SELECT u.* FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token_hash=?",
            (h(auth[7:].strip()),)).fetchone()

    # ---------- routes ----------
    def do_GET(self):
        path, _, query = self.path.partition("?")
        if path == "/api/config":
            return self.send(200, {"google": bool(G_ID and G_SECRET)})
        if path == "/api/google/start":
            return self.google_start()
        if path == "/api/google/callback":
            return self.google_callback(urllib.parse.parse_qs(query))
        if path == "/api/me":
            with db() as con:
                u = self.current_user(con)
                return self.send(200, user_json(u)) if u else self.send(401, {"error": "auth"})
        self.send(404, {"error": "not found"})

    def do_POST(self):
        if self.path == "/api/ev":
            try:
                n = int(self.headers.get("Content-Length") or 0)
                if 0 < n <= EV_MAX_BODY:
                    store_events(self.rfile.read(n), self.ip())
            except Exception:
                pass
            self.send_response(204)
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "close")
            self.end_headers()
            self.close_connection = True
            return
        try:
            data = self.body()
        except Exception:
            return self.send(400, {"error": "bad body"})
        if self.path == "/api/code/new":
            if rate_limited("new:" + self.ip(), limit=10, window=3600):
                return self.send(429, {"error": "slow down"})
            with db() as con:
                for _ in range(5):
                    code = new_code()
                    try:
                        cur = con.execute(
                            "INSERT INTO users(code_hash,created,updated,lang) VALUES (?,?,?,?)",
                            (h(code), time.time(), time.time(), str(data.get("lang", ""))[:5]))
                        break
                    except sqlite3.IntegrityError:
                        continue
                token = new_session(con, cur.lastrowid)
            return self.send(200, {"token": token, "code": code})
        if self.path == "/api/code/login":
            if rate_limited("login:" + self.ip()):
                return self.send(429, {"error": "slow down"})
            code = norm_code(str(data.get("code", "")))
            with db() as con:
                row = con.execute("SELECT id FROM users WHERE code_hash=?", (h(code),)).fetchone() if code else None
                if not row:
                    return self.send(404, {"error": "unknown code"})
                return self.send(200, {"token": new_session(con, row["id"])})
        if self.path == "/api/logout":
            auth = self.headers.get("Authorization", "")
            with db() as con:
                con.execute("DELETE FROM sessions WHERE token_hash=?", (h(auth[7:].strip()),))
            return self.send(200, {"ok": True})
        self.send(404, {"error": "not found"})

    def do_PUT(self):
        if self.path != "/api/me":
            return self.send(404, {"error": "not found"})
        try:
            data = self.body()
        except Exception:
            return self.send(400, {"error": "bad body"})
        with db() as con:
            u = self.current_user(con)
            if not u:
                return self.send(401, {"error": "auth"})
            fields, vals = [], []
            if "progress" in data:
                fields.append("progress=?"); vals.append(json.dumps(data["progress"]))
            if "name" in data:
                fields.append("name=?"); vals.append(str(data["name"])[:60])
            if "lang" in data:
                fields.append("lang=?"); vals.append(str(data["lang"])[:5])
            if fields:
                con.execute(f"UPDATE users SET {', '.join(fields)}, updated=? WHERE id=?", (*vals, time.time(), u["id"]))
        self.send(200, {"ok": True})

    def do_DELETE(self):
        if self.path != "/api/me":
            return self.send(404, {"error": "not found"})
        with db() as con:
            u = self.current_user(con)
            if not u:
                return self.send(401, {"error": "auth"})
            con.execute("DELETE FROM sessions WHERE user_id=?", (u["id"],))
            con.execute("DELETE FROM users WHERE id=?", (u["id"],))
        self.send(200, {"deleted": True})

    # ---------- Google OAuth (server-side code flow) ----------
    def google_start(self):
        if not (G_ID and G_SECRET):
            return self.send(503, {"error": "google not configured"})
        state = secrets.token_urlsafe(24)
        with db() as con:
            con.execute("DELETE FROM oauth_states WHERE created < ?", (time.time() - 900,))
            con.execute("INSERT INTO oauth_states VALUES (?,?)", (state, time.time()))
        q = urllib.parse.urlencode({
            "client_id": G_ID, "redirect_uri": PUBLIC + "/api/google/callback",
            "response_type": "code", "scope": "openid email", "state": state, "prompt": "select_account"})
        self.redirect("https://accounts.google.com/o/oauth2/v2/auth?" + q)

    def google_callback(self, qs):
        state = (qs.get("state") or [""])[0]
        code = (qs.get("code") or [""])[0]
        with db() as con:
            ok = con.execute("DELETE FROM oauth_states WHERE state=? AND created > ?",
                             (state, time.time() - 900)).rowcount
        if not ok or not code:
            return self.redirect(PUBLIC + "/#login_error=google")
        try:
            req = urllib.request.Request("https://oauth2.googleapis.com/token", data=urllib.parse.urlencode({
                "code": code, "client_id": G_ID, "client_secret": G_SECRET,
                "redirect_uri": PUBLIC + "/api/google/callback", "grant_type": "authorization_code"}).encode())
            tok = json.load(urllib.request.urlopen(req, timeout=15))
            info = json.load(urllib.request.urlopen(
                "https://oauth2.googleapis.com/tokeninfo?" + urllib.parse.urlencode({"id_token": tok["id_token"]}), timeout=15))
            if info.get("aud") != G_ID or not info.get("sub"):
                raise ValueError("bad token")
        except Exception:
            return self.redirect(PUBLIC + "/#login_error=google")
        with db() as con:
            row = con.execute("SELECT id FROM users WHERE google_sub=?", (info["sub"],)).fetchone()
            if row:
                uid = row["id"]
            else:
                uid = con.execute("INSERT INTO users(google_sub,email,created,updated) VALUES (?,?,?,?)",
                                  (info["sub"], info.get("email", ""), time.time(), time.time())).lastrowid
            token = new_session(con, uid)
        self.redirect(PUBLIC + "/#token=" + token)


if __name__ == "__main__":
    init_db()
    init_usage_db()
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
