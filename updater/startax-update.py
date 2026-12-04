#!/usr/bin/env python3
# Startax OS - aktualizacje pulpitu z GitHub Releases.
# Dziala jako uzytkownik phablet, slucha tylko na 127.0.0.1:8765 (pulpit Startax pyta go przez XHR).
# Python 3.5 (Ubuntu Touch 16.04) - bez f-stringow.
import hashlib
import json
import os
import re
import shutil
import socketserver
import subprocess
import sys
import tarfile
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

REPO = "Mikolajek6572/startax-tablet"
API = "https://api.github.com/repos/" + REPO + "/releases/latest"
ME = os.path.abspath(__file__)
# ~/startax (nowy uklad) albo ~/sartax (stary uklad, sprzed migracji) - liczone od miejsca tego pliku
BASE = os.path.dirname(os.path.dirname(ME))
LEGACY = os.path.basename(BASE) == "sartax"
MAIN = "sartax.qml" if LEGACY else "startax.qml"
ASSET = "sartax-shell-" if LEGACY else "startax-shell-"
HOME = os.path.join(BASE, "shell")
CURRENT = os.path.join(HOME, "current")
BUILTIN = "0.2.0"          # wersja wbudowana w system (builtin.qml)
CHECK_EVERY = 6 * 3600
PORT = 8765
# sklep: apki z katalogu Jajferkag oznaczone "startax"
JJ_API = "https://jajferkag-api.mikolaj1657.workers.dev"
APPS = os.path.expanduser("~/startax/apps")
DESKTOP = os.path.expanduser("~/.local/share/applications")
ID_RE = re.compile(r"^[a-z0-9-]{1,40}$")

state = {"latest": None, "notes": "", "asset": None, "digest": None, "size": 0,
         "checked": 0, "error": "", "busy": False}
lock = threading.Lock()
# serwery apek w tle (np. MultiScrEEns): dzialaja poza apka, bo apki w tle sa usypiane.
# Tylko z oficjalnych apek (repo MikroStudios) - plik ".demon" w folderze apki zapisuje instalacja.
TRUSTED_OWNER = "Mikolajek6572/"
daemons = {}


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
        if v and os.path.isfile(os.path.join(HOME, v, MAIN)):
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
                if a.get("name") == ASSET + tag + ".tar.gz":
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
            if not os.path.isfile(os.path.join(work, MAIN)):
                return {"ok": False, "error": "W paczce brak " + MAIN}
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
            apply_system(dest)
            if self_update(dest):
                restart_later()
            return {"ok": True, "version": ver}
        except Exception as e:
            return {"ok": False, "error": "Blad: " + str(e)[:150]}
        finally:
            state["busy"] = False
            try:
                os.remove(tmp)
            except OSError:
                pass


# ---------- aktualizacje przez GitHub poza samym pulpitem ----------
def self_update(src_dir):
    """Paczka pulpitu niesie tez ten program: podmienia sie, jesli przyszla inna (dziala) wersja."""
    p = os.path.join(src_dir, "startax-update.py")
    try:
        with open(p, "rb") as f:
            new = f.read()
        with open(ME, "rb") as f:
            if f.read() == new:
                return False
        compile(new, p, "exec")
    except (OSError, SyntaxError, ValueError):
        return False
    with open(ME + ".nowy", "wb") as f:
        f.write(new)
    os.rename(ME + ".nowy", ME)
    return True


def restart_later():
    def go():
        time.sleep(1.5)
        os.execv(sys.executable, [sys.executable, ME])
    threading.Thread(target=go, daemon=True).start()


def apply_system(src_dir):
    """Zmiany w unity8 (pasek, ekran startowy) przez dev overlay w domu - wchodza po ponownym uruchomieniu."""
    uni = os.path.join(BASE, "dev", "unity8")
    patch = os.path.join(src_dir, "patch-unity8-v3.py")
    if not (os.path.isfile(os.path.join(uni, "Shell.qml")) and os.path.isfile(patch)):
        return
    share = "/usr/share/startax" if os.path.isdir("/usr/share/startax") else "/usr/share/sartax"
    for d in (os.path.join(BASE, "dev", "sartax"), os.path.join(BASE, "dev", "startax")):
        if os.path.isdir(d) and os.path.isfile(os.path.join(src_dir, "tapeta.png")):
            try:
                shutil.copyfile(os.path.join(src_dir, "tapeta.png"), os.path.join(d, "tapeta.png"))
            except OSError:
                pass
    try:
        subprocess.call([sys.executable, patch, uni, share], timeout=60,
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass


def safe_extract(tmp, work):
    with tarfile.open(tmp, "r:gz") as t:
        for m in t.getmembers():
            name = os.path.normpath(m.name)
            if name.startswith("..") or os.path.isabs(name) or not (m.isfile() or m.isdir()):
                raise ValueError("Podejrzana paczka: " + m.name)
        t.extractall(work)


def catalog_entry(gid):
    with http_get(JJ_API + "/games", "application/json") as r:
        games = json.loads(r.read().decode("utf-8")).get("games", [])
    for g in games:
        if g.get("id") == gid:
            return g
    return None


def app_list():
    out = []
    if os.path.isdir(APPS):
        for d in sorted(os.listdir(APPS)):
            try:
                with open(os.path.join(APPS, d, "startax-app.json")) as f:
                    m = json.load(f)
                with open(os.path.join(APPS, d, ".wersja")) as f:
                    m["version"] = f.read().strip()
                m["id"] = d
                out.append(m)
            except (OSError, ValueError):
                pass
    return {"apps": out}


upd_cache = {"t": 0, "data": None}
upd_lock = threading.Lock()


def app_updates(force=False):
    # najnowsze wersje zainstalowanych apek: katalog Jajferkag -> repo -> najnowsze wydanie na GitHubie
    # (jedno zapytanie na repo, wynik trzymany 30 min - GitHub bez logowania daje 60 zapytan na godzine)
    with upd_lock:
        if not force and upd_cache["data"] is not None and time.time() - upd_cache["t"] < 1800:
            return upd_cache["data"]
        installed = app_list()["apps"]
        latest = {}
        if installed:
            try:
                with http_get(JJ_API + "/games", "application/json") as r:
                    games = dict((g.get("id"), g) for g in json.loads(r.read().decode("utf-8")).get("games", []))
            except Exception:
                return {"latest": {}, "error": "Brak internetu"}
            rels = {}
            for a in installed:
                g = games.get(a["id"])
                if not g:
                    continue
                try:
                    pattern = json.loads(g.get("platform_assets") or "{}").get("startax")
                except ValueError:
                    pattern = None
                repo = g.get("github_repo") or ""
                if not pattern or not re.match(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", repo):
                    continue
                if repo not in rels:
                    try:
                        with http_get("https://api.github.com/repos/" + repo + "/releases/latest") as r:
                            rels[repo] = json.loads(r.read().decode("utf-8"))
                    except Exception:
                        rels[repo] = None
                rel = rels[repo]
                if not rel:
                    continue
                # nowa wersja liczy sie tylko, gdy w wydaniu jest paczka na tablet
                if any(re.match(pattern, x.get("name", "")) for x in rel.get("assets", [])):
                    latest[a["id"]] = (rel.get("tag_name") or "").lstrip("v")
        data = {"latest": latest}
        upd_cache["t"] = time.time()
        upd_cache["data"] = data
        return data


def app_install(gid):
    if not ID_RE.match(gid or ""):
        return {"ok": False, "error": "Zla apka"}
    with lock:
        state["busy"] = True
        tmp = os.path.join(APPS, ".pobieranie")
        try:
            g = catalog_entry(gid)
            if not g or "startax" not in (g.get("platforms") or "").split(","):
                return {"ok": False, "error": "Tej apki nie ma na Startax"}
            try:
                pattern = json.loads(g.get("platform_assets") or "{}").get("startax")
            except ValueError:
                pattern = None
            repo = g.get("github_repo") or ""
            if not pattern or not re.match(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", repo):
                return {"ok": False, "error": "Apka nie ma paczki na tablet"}
            with http_get("https://api.github.com/repos/" + repo + "/releases/latest") as r:
                rel = json.loads(r.read().decode("utf-8"))
            asset = None
            for a in rel.get("assets", []):
                if re.match(pattern, a.get("name", "")):
                    asset = a
            if not asset:
                return {"ok": False, "error": "W wydaniu brak paczki na tablet"}
            d = asset.get("digest") or ""
            if not d.startswith("sha256:"):
                return {"ok": False, "error": "Paczka bez sumy kontrolnej - nie instaluje"}
            os.makedirs(APPS, exist_ok=True)
            h = hashlib.sha256()
            with http_get(asset["browser_download_url"], "application/octet-stream") as r, open(tmp, "wb") as f:
                while True:
                    b = r.read(65536)
                    if not b:
                        break
                    h.update(b)
                    f.write(b)
            if h.hexdigest() != d[7:]:
                return {"ok": False, "error": "Zla suma kontrolna - paczka odrzucona"}
            dest = os.path.join(APPS, gid)
            work = dest + ".nowa"
            shutil.rmtree(work, ignore_errors=True)
            os.makedirs(work)
            safe_extract(tmp, work)
            with open(os.path.join(work, "startax-app.json")) as f:
                man = json.load(f)
            # apka QML ("main": plik .qml, przez qmlscene) albo gra/apka HTML ("web": plik .html, przez webapp-container)
            web = man.get("web")
            main = os.path.normpath(web or man.get("main") or "main.qml")
            ok_ext = main.endswith(".html") if web else main.endswith(".qml")
            if main.startswith("..") or os.path.isabs(main) or not ok_ext or not os.path.isfile(os.path.join(work, main)):
                return {"ok": False, "error": "W paczce brak pliku startowego"}
            with open(os.path.join(work, ".wersja"), "w") as f:
                f.write(rel.get("tag_name", "").lstrip("v"))
            demon = man.get("daemon")
            if demon and repo.startswith(TRUSTED_OWNER):
                with open(os.path.join(work, ".demon"), "w") as f:
                    f.write(str(demon))
            daemon_stop(gid)
            shutil.rmtree(dest, ignore_errors=True)
            os.rename(work, dest)
            daemon_start(gid)
            icon = os.path.join(dest, os.path.normpath(man.get("icon") or "icon.png"))
            name = re.sub(r"[\r\n]", " ", str(man.get("name") or g.get("title") or gid))[:60]
            os.makedirs(DESKTOP, exist_ok=True)
            url = man.get("url")
            if url:
                # apka-link do prawdziwej strony (np. YouTube): adres i wzorce bez spacji i znakow nowej linii
                pats = man.get("patterns") or ""
                if not re.match(r"^https://[A-Za-z0-9.-]+(/[A-Za-z0-9._~/?=&%-]*)?$", url) or not re.match(r"^[A-Za-z0-9?:/*.,_-]*$", pats):
                    return {"ok": False, "error": "Zly adres apki"}
                exe = ("webapp-container --app-id=startax-app-" + gid + " --store-session-cookies --enable-back-forward"
                       + (" --webappUrlPatterns=" + pats if pats else "") + " " + url)
            elif web:
                exe = ("webapp-container --app-id=startax-app-" + gid + " --store-session-cookies file://"
                       + os.path.join(dest, main))
            else:
                exe = "qmlscene " + os.path.join(dest, main)
            with open(os.path.join(DESKTOP, "startax-app-" + gid + ".desktop"), "w") as f:
                f.write("[Desktop Entry]\nVersion=1.0\nType=Application\nTerminal=false\n"
                        "Name=" + name + "\nExec=" + exe + "\n"
                        "Icon=" + icon + "\nPath=" + dest + "\nX-Ubuntu-Touch=true\n"
                        "X-Ubuntu-Single-Instance=true\nX-Startax-App=" + gid + "\n")
            return {"ok": True, "id": gid, "version": rel.get("tag_name", "").lstrip("v")}
        except Exception as e:
            return {"ok": False, "error": "Blad: " + str(e)[:150]}
        finally:
            state["busy"] = False
            try:
                os.remove(tmp)
            except OSError:
                pass


def daemon_pid(gid):
    # dzialajacy serwer apki (tez taki, ktory zostal po poprzednim programie aktualizacji po samopodmianie)
    try:
        with open(os.path.join(APPS, gid, "demon.pid")) as f:
            pid = int(f.read().strip())
        with open("/proc/%d/cmdline" % pid, "rb") as f:
            if os.path.join(APPS, gid).encode() in f.read():
                return pid
    except (OSError, ValueError):
        pass
    return None


def daemon_stop(gid):
    pid = daemon_pid(gid)
    if pid:
        try:
            os.kill(pid, 15)
        except OSError:
            pass
    p = daemons.pop(gid, None)
    if p and p.poll() is None:
        try:
            p.terminate()
            p.wait(5)
        except Exception:
            try:
                p.kill()
            except OSError:
                pass


def daemon_start(gid):
    d = os.path.join(APPS, gid)
    try:
        with open(os.path.join(d, ".demon")) as f:
            name = os.path.normpath(f.read().strip())
    except OSError:
        return
    path = os.path.join(d, name)
    if name.startswith("..") or os.path.isabs(name) or not name.endswith(".py") or not os.path.isfile(path):
        return
    p = daemons.get(gid)
    if (p and p.poll() is None) or daemon_pid(gid):
        return
    try:
        log = open(os.path.join(d, "demon.log"), "w")
        daemons[gid] = subprocess.Popen([sys.executable, path], cwd=d, stdout=log, stderr=log,
                                        stdin=subprocess.DEVNULL, start_new_session=True)
        with open(os.path.join(d, "demon.pid"), "w") as f:
            f.write(str(daemons[gid].pid))
    except OSError:
        pass


def daemons_loop():
    # start po uruchomieniu tabletu i wznawianie, gdyby serwer apki padl
    while True:
        if os.path.isdir(APPS):
            for gid in os.listdir(APPS):
                if ID_RE.match(gid):
                    daemon_start(gid)
        time.sleep(60)


def app_remove(gid):
    if not ID_RE.match(gid or ""):
        return {"ok": False, "error": "Zla apka"}
    daemon_stop(gid)
    shutil.rmtree(os.path.join(APPS, gid), ignore_errors=True)
    try:
        os.remove(os.path.join(DESKTOP, "startax-app-" + gid + ".desktop"))
    except OSError:
        pass
    return {"ok": True}


def rollback():
    # powrot do wersji wbudowanej w system
    try:
        os.remove(CURRENT)
    except OSError:
        pass
    return {"ok": True, "version": BUILTIN}


class Server(socketserver.ThreadingMixIn, HTTPServer):
    # osobny watek na zapytanie: sprawdzanie aktualizacji apek nie blokuje pulpitu
    daemon_threads = True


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
        elif self.path == "/apps":
            self.send(app_list())
        elif self.path in ("/apps/updates", "/apps/updates?force=1"):
            self.send(app_updates(self.path.endswith("force=1")))
        else:
            self.send({"error": "?"}, 404)

    def do_POST(self):
        if self.path.startswith("/app/"):
            # tylko pulpit Startax: wlasny naglowek, ktorego strona w przegladarce nie wysle bez zgody CORS
            if self.headers.get("X-Startax") != "1":
                self.send({"error": "?"}, 403)
                return
            parts = self.path.split("/")
            if len(parts) == 4 and parts[2] == "install":
                self.send(app_install(parts[3]))
            elif len(parts) == 4 and parts[2] == "remove":
                self.send(app_remove(parts[3]))
            else:
                self.send({"error": "?"}, 404)
            return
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
    cur = os.path.join(HOME, current_version())
    if os.path.isdir(cur):
        apply_system(cur)
        if self_update(cur):
            os.execv(sys.executable, [sys.executable, ME])
    threading.Thread(target=loop, daemon=True).start()
    threading.Thread(target=daemons_loop, daemon=True).start()
    Server(("127.0.0.1", PORT), H).serve_forever()
