#!/usr/bin/env python3
# Startax OS - aktualizacje pulpitu z GitHub Releases.
# Dziala jako uzytkownik phablet, slucha tylko na 127.0.0.1:8765 (pulpit Startax pyta go przez XHR).
# Python 3.5 (Ubuntu Touch 16.04) - bez f-stringow.
import hashlib
import json
import os
import shutil
import tarfile
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

REPO = "Mikolajek6572/startax-tablet"
API = "https://api.github.com/repos/" + REPO + "/releases/latest"
HOME = os.path.expanduser("~/startax/shell")
CURRENT = os.path.join(HOME, "current")
BUILTIN = "0.2.0"          # wersja wbudowana w system (builtin.qml)
CHECK_EVERY = 6 * 3600
PORT = 8765

state = {"latest": None, "notes": "", "asset": None, "digest": None, "size": 0,
         "checked": 0, "error": "", "busy": False}
lock = threading.Lock()


def ver_tuple(v):
    out = []
    for p in (v or "0").lstrip("v").split("."):
        try:
            out.append(int(p))
        except ValueError:
            out.append(0)
    return tuple(out)


def current_version():
    try:
        with open(CURRENT) as f:
            v = f.read().strip()
        if v and os.path.isfile(os.path.join(HOME, v, "startax.qml")):
            return v
    except OSError:
        pass
    return BUILTIN


def http_get(url, accept="application/vnd.github+json"):
    req = urllib.request.Request(url, headers={"User-Agent": "Startax-OS-updater", "Accept": accept})
    return urllib.request.urlopen(req, timeout=30)


def check():
    with lock:
        try:
            with http_get(API) as r:
                rel = json.loads(r.read().decode("utf-8"))
            tag = rel.get("tag_name", "").lstrip("v")
            asset = None
            for a in rel.get("assets", []):
                if a.get("name") == "startax-shell-" + tag + ".tar.gz":
                    asset = a
            state["latest"] = tag
            state["notes"] = (rel.get("body") or "")[:600]
            state["asset"] = asset["browser_download_url"] if asset else None
            d = (asset or {}).get("digest") or ""
            state["digest"] = d[7:] if d.startswith("sha256:") else None
            state["size"] = (asset or {}).get("size", 0)
            state["error"] = "" if asset else "Wydanie bez paczki"
        except Exception as e:  # brak sieci itp.
            state["error"] = "Nie moge sprawdzic: " + str(e)[:120]
        state["checked"] = int(time.time())


def status():
    cur = current_version()
    lat = state["latest"]
    return {"current": cur, "latest": lat, "notes": state["notes"], "error": state["error"],
            "checked": state["checked"], "busy": state["busy"],
            "available": bool(lat and state["asset"] and ver_tuple(lat) > ver_tuple(cur))}


def install():
    with lock:
        st = status()
        if not st["available"]:
            return {"ok": False, "error": "Brak nowszej wersji"}
        if not state["digest"]:
            return {"ok": False, "error": "Wydanie bez sumy kontrolnej - nie instaluje"}
        state["busy"] = True
        ver = state["latest"]
        tmp = os.path.join(HOME, ".pobieranie")
        try:
            os.makedirs(HOME, exist_ok=True)
            h = hashlib.sha256()
            with http_get(state["asset"], "application/octet-stream") as r, open(tmp, "wb") as f:
                while True:
                    b = r.read(65536)
                    if not b:
                        break
                    h.update(b)
                    f.write(b)
            if h.hexdigest() != state["digest"]:
                return {"ok": False, "error": "Zla suma kontrolna - paczka odrzucona"}
            dest = os.path.join(HOME, ver)
            work = dest + ".nowa"
            shutil.rmtree(work, ignore_errors=True)
            os.makedirs(work)
            with tarfile.open(tmp, "r:gz") as t:
                for m in t.getmembers():
                    name = os.path.normpath(m.name)
                    if name.startswith("..") or os.path.isabs(name) or not (m.isfile() or m.isdir()):
                        return {"ok": False, "error": "Podejrzana paczka: " + m.name}
                t.extractall(work)
            if not os.path.isfile(os.path.join(work, "startax.qml")):
                return {"ok": False, "error": "W paczce brak startax.qml"}
            shutil.rmtree(dest, ignore_errors=True)
            os.rename(work, dest)
            with open(CURRENT + ".tmp", "w") as f:
                f.write(ver)
            os.rename(CURRENT + ".tmp", CURRENT)
            # sprzatanie starych wersji (zostaje aktualna)
            for d in os.listdir(HOME):
                p = os.path.join(HOME, d)
                if os.path.isdir(p) and d != ver:
                    shutil.rmtree(p, ignore_errors=True)
            return {"ok": True, "version": ver}
        except Exception as e:
            return {"ok": False, "error": "Blad: " + str(e)[:150]}
        finally:
            state["busy"] = False
            try:
                os.remove(tmp)
            except OSError:
                pass


def rollback():
    # powrot do wersji wbudowanej w system
    try:
        os.remove(CURRENT)
    except OSError:
        pass
    return {"ok": True, "version": BUILTIN}


class H(BaseHTTPRequestHandler):
    def send(self, obj, code=200):
        b = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        if self.path == "/status":
            self.send(status())
        else:
            self.send({"error": "?"}, 404)

    def do_POST(self):
        if self.path == "/check":
            check()
            self.send(status())
        elif self.path == "/install":
            self.send(install())
        elif self.path == "/rollback":
            self.send(rollback())
        else:
            self.send({"error": "?"}, 404)

    def log_message(self, *a):
        pass


def loop():
    time.sleep(20)
    while True:
        check()
        time.sleep(CHECK_EVERY)


if __name__ == "__main__":
    threading.Thread(target=loop, daemon=True).start()
    HTTPServer(("127.0.0.1", PORT), H).serve_forever()
