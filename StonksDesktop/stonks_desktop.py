"""
Stonks Desktop - mira tu economía de WoW Forever sin abrir el juego.

Lee el archivo SavedVariables del addon StonksForever y lo muestra como un
dashboard en tu navegador (servidor local en 127.0.0.1, sin internet).

Uso:
    python stonks_desktop.py                  # busca el archivo automáticamente
    python stonks_desktop.py --file "RUTA\\StonksForever.lua"
    python stonks_desktop.py --wow "D:\\Games\\World of Warcraft"

El juego sólo escribe el archivo al cerrar sesión o al hacer /reload.
"""
import argparse
import glob
import json
import os
import re
import string
import sys
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
CONFIG = os.path.join(HERE, "config.json")
DASHBOARD = os.path.join(HERE, "dashboard.html")
# Logo de la página (cabecera) e icono de la pestaña del navegador
STATIC = {
    "/icon.png": (os.path.join(HERE, "icon.png"), "image/png"),
    "/favicon.ico": (os.path.join(HERE, "stonks.ico"), "image/x-icon"),
}
SV_NAME = "StonksForever.lua"


# ---------------------------------------------------------------------------
# Lector de SavedVariables (subconjunto de Lua que escribe WoW)
# ---------------------------------------------------------------------------
TOKEN = re.compile(
    r"""(?P<ws>\s+)
      | (?P<comment>--[^\n]*)
      | "(?P<str>(?:[^"\\]|\\.)*)"
      | (?P<num>-?(?:0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?))
      | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
      | (?P<sym>[\[\]{}=,;])
    """,
    re.S | re.X,
)
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "\n": "\n", "a": "\a", "b": "\b"}


def unescape(s):
    if "\\" not in s:
        return s
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        nxt = s[i + 1]
        if nxt.isdigit():
            j = i + 1
            while j < len(s) and j < i + 4 and s[j].isdigit():
                j += 1
            out.append(chr(int(s[i + 1:j])))
            i = j
        else:
            out.append(ESCAPES.get(nxt, nxt))
            i += 2
    return "".join(out)


def tokenize(text):
    toks = []
    pos, n = 0, len(text)
    while pos < n:
        m = TOKEN.match(text, pos)
        if not m:
            raise ValueError("carácter inesperado en la posición %d: %r" % (pos, text[pos:pos + 20]))
        pos = m.end()
        kind = m.lastgroup
        if kind in ("ws", "comment"):
            continue
        if kind == "str":
            toks.append(("str", unescape(m.group("str"))))
        elif kind == "num":
            v = m.group("num")
            if v.lower().startswith(("0x", "-0x")):
                toks.append(("num", int(v, 16)))
            else:
                f = float(v)
                toks.append(("num", int(f) if f.is_integer() and "." not in v and "e" not in v.lower() else f))
        elif kind == "name":
            toks.append(("name", m.group("name")))
        else:
            toks.append(("sym", m.group("sym")))
    return toks


class Parser:
    def __init__(self, toks):
        self.t = toks
        self.i = 0

    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else (None, None)

    def take(self, sym=None):
        tok = self.peek()
        if sym is not None and tok != ("sym", sym):
            raise ValueError("se esperaba %r y llegó %r" % (sym, tok))
        self.i += 1
        return tok

    def value(self):
        kind, v = self.take()
        if kind in ("str", "num"):
            return v
        if kind == "name":
            return {"true": True, "false": False, "nil": None}.get(v, v)
        if (kind, v) == ("sym", "{"):
            return self.table()
        raise ValueError("valor inesperado %r" % ((kind, v),))

    def table(self):
        d, implicit = {}, 1
        while True:
            tok = self.peek()
            if tok == ("sym", "}"):
                self.take()
                break
            if tok == ("sym", "["):
                self.take()
                key = self.value()
                self.take("]")
                self.take("=")
                d[key] = self.value()
            elif tok[0] == "name" and self.t[self.i + 1] == ("sym", "="):
                self.take()
                self.take("=")
                d[tok[1]] = self.value()
            else:
                d[implicit] = self.value()
                implicit += 1
            if self.peek() in (("sym", ","), ("sym", ";")):
                self.take()
        # Tablas tipo array -> lista
        if d and all(isinstance(k, int) for k in d) and sorted(d) == list(range(1, len(d) + 1)):
            return [d[k] for k in range(1, len(d) + 1)]
        return {str(k) if not isinstance(k, str) else k: v for k, v in d.items()}

    def assignments(self):
        out = {}
        while self.i < len(self.t):
            kind, name = self.take()
            if kind != "name":
                raise ValueError("se esperaba un nombre de variable")
            self.take("=")
            out[name] = self.value()
        return out


def parse_saved_variables(path):
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    return Parser(tokenize(text)).assignments()


# ---------------------------------------------------------------------------
# Búsqueda del archivo
# ---------------------------------------------------------------------------
def wow_roots():
    roots = []
    drives = ["%s:\\" % d for d in string.ascii_uppercase if os.path.exists("%s:\\" % d)]
    rel = [
        "Program Files (x86)\\World of Warcraft",
        "Program Files\\World of Warcraft",
        "World of Warcraft",
        "Games\\World of Warcraft",
        "Juegos\\World of Warcraft",
        "Battle.net\\World of Warcraft",
    ]
    for d in drives:
        for r in rel:
            p = os.path.join(d, r)
            if os.path.isdir(p):
                roots.append(p)
    return roots


def find_files(wow_dir=None):
    roots = [wow_dir] if wow_dir else wow_roots()
    found = []
    for root in roots:
        # <root>\<_flavor_>\WTF\Account\<CUENTA>\SavedVariables\StonksForever.lua
        found += glob.glob(os.path.join(root, "*", "WTF", "Account", "*", "SavedVariables", SV_NAME))
        found += glob.glob(os.path.join(root, "WTF", "Account", "*", "SavedVariables", SV_NAME))
    return sorted(set(found), key=lambda p: os.path.getmtime(p), reverse=True)


def find_accounts(wow_dir=None):
    """Cuentas de WoW encontradas aunque el addon aún no haya guardado nada."""
    roots = [wow_dir] if wow_dir else wow_roots()
    accs = []
    for root in roots:
        for p in glob.glob(os.path.join(root, "*", "WTF", "Account", "*", "SavedVariables")):
            parts = os.path.normpath(p).split(os.sep)
            accs.append({"account": parts[-2], "flavor": parts[-5], "path": os.path.dirname(p)})
    return accs


def load_config():
    try:
        with open(CONFIG, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_config(cfg):
    with open(CONFIG, "w", encoding="utf-8") as f:
        json.dump(cfg, f, indent=2, ensure_ascii=False)


# ---------------------------------------------------------------------------
# Construcción de los datos para el dashboard
# ---------------------------------------------------------------------------
class Store:
    def __init__(self, files_override=None, wow_dir=None):
        self.lock = threading.Lock()
        self.files_override = files_override
        self.wow_dir = wow_dir
        self.cache = {}  # path -> (mtime, parsed)
        self.error = None

    def files(self):
        if self.files_override:
            return [f for f in self.files_override if os.path.isfile(f)]
        cfg = load_config()
        if cfg.get("files"):
            fs = [f for f in cfg["files"] if os.path.isfile(f)]
            if fs:
                return fs
        return find_files(self.wow_dir or cfg.get("wow"))

    def version(self):
        fs = self.files()
        return "|".join("%s:%s" % (f, os.path.getmtime(f)) for f in fs)

    def _parsed(self, path):
        mtime = os.path.getmtime(path)
        hit = self.cache.get(path)
        if hit and hit[0] == mtime:
            return hit[1]
        sv = parse_saved_variables(path)
        db = sv.get("StonksForeverDB") or sv.get("StronksForeverDB") or {}
        self.cache[path] = (mtime, db)
        return db

    def build(self):
        with self.lock:
            fs = self.files()
            out = {"files": [], "chars": [], "realms": {}, "version": self.version(), "error": None}
            for path in fs:
                account = os.path.basename(os.path.dirname(os.path.dirname(path)))
                # <versión>\WTF\Account\<CUENTA>\SavedVariables\archivo
                parts = os.path.normpath(path).split(os.sep)
                flavor = parts[-6] if len(parts) >= 6 and parts[-5].upper() == "WTF" else "WoW"
                try:
                    db = self._parsed(path)
                except Exception as e:  # noqa: BLE001 - mostramos el error en el panel
                    out["error"] = "No pude leer %s: %s" % (path, e)
                    continue
                out["files"].append({"path": path, "account": account, "flavor": flavor,
                                     "mtime": os.path.getmtime(path)})
                for ck, c in (db.get("chars") or {}).items():
                    out["chars"].append({
                        "key": ck, "account": account,
                        "realmKey": c.get("realmKey"), "class": c.get("class"),
                        "money": c.get("money") or 0, "lastSave": c.get("lastSave"),
                        "days": c.get("days") or {}, "bags": c.get("bags") or {},
                    })
                for rk, r in (db.get("realms") or {}).items():
                    prices = r.get("prices") or {}
                    items = r.get("items") or {}
                    # Nombres compactos (desde la versión 0.3): "1Hierro" = calidad + nombre
                    for iid, nm in (r.get("names") or {}).items():
                        if iid not in items and isinstance(nm, str) and len(nm) > 1:
                            q = int(nm[0]) if nm[0].isdigit() else 1
                            items[iid] = {"n": nm[1:], "q": q}
                    for iid, it in items.items():
                        p = prices.get(iid)
                        if isinstance(p, dict) and p.get("hist"):
                            it["hist"] = p["hist"]
                        if isinstance(p, dict):
                            it.setdefault("market", p.get("market"))
                            it.setdefault("min", p.get("min"))
                            it.setdefault("last", p.get("last"))
                            it.setdefault("qty", p.get("qty"))
                    out["realms"][rk] = {
                        "lastFullScan": r.get("lastFullScan"), "scanCount": r.get("scanCount"),
                        "priceCount": len(prices), "items": items,
                        "craft": r.get("craft") if isinstance(r.get("craft"), list) else [],
                    }
                out["ahCut"] = (db.get("settings") or {}).get("ahCut", 0.05)
            if not fs:
                out["error"] = "notfound"
                out["accounts"] = find_accounts(self.wow_dir or load_config().get("wow"))
            return out


# ---------------------------------------------------------------------------
# Servidor web local
# ---------------------------------------------------------------------------
def make_handler(store):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send(self, code, body, ctype="application/json; charset=utf-8"):
            data = body if isinstance(body, bytes) else body.encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            route = urlparse(self.path).path
            if route in ("/", "/index.html"):
                with open(DASHBOARD, "rb") as f:
                    self.send(200, f.read(), "text/html; charset=utf-8")
            elif route in STATIC:
                path, ctype = STATIC[route]
                if os.path.exists(path):
                    with open(path, "rb") as f:
                        self.send(200, f.read(), ctype)
                else:
                    self.send(404, json.dumps({"error": "no existe"}))
            elif route == "/api/version":
                self.send(200, json.dumps({"version": store.version()}))
            elif route == "/api/data":
                self.send(200, json.dumps(store.build(), ensure_ascii=False))
            else:
                self.send(404, json.dumps({"error": "no existe"}))

        def do_POST(self):
            if urlparse(self.path).path != "/api/path":
                return self.send(404, "{}")
            length = int(self.headers.get("Content-Length") or 0)
            try:
                body = json.loads(self.rfile.read(length) or b"{}")
            except ValueError:
                return self.send(400, json.dumps({"ok": False, "msg": "JSON inválido"}))
            p = (body.get("path") or "").strip().strip('"')
            cfg = load_config()
            if os.path.isfile(p):
                cfg["files"] = [p]
            elif os.path.isdir(p):
                fs = find_files(p)
                if not fs:
                    if find_accounts(p):
                        # WoW correcto, pero el addon todavía no ha guardado: lo recordamos y esperamos
                        cfg["wow"] = p
                        cfg.pop("files", None)
                        save_config(cfg)
                        return self.send(200, json.dumps({"ok": False, "msg":
                            "Carpeta de WoW correcta, pero el addon aún no ha guardado datos. "
                            "Entra al juego con el addon activado y haz /reload: el panel se rellenará solo."}))
                    return self.send(200, json.dumps({"ok": False, "msg": "No encontré %s en esa carpeta" % SV_NAME}))
                cfg["wow"] = p
                cfg.pop("files", None)  # buscar siempre dentro de esa carpeta (detecta cuentas nuevas)
            else:
                return self.send(200, json.dumps({"ok": False, "msg": "Esa ruta no existe"}))
            save_config(cfg)
            self.send(200, json.dumps({"ok": True}))

    return Handler


def main():
    ap = argparse.ArgumentParser(description="Dashboard de Stonks Forever fuera del juego")
    ap.add_argument("--file", action="append", help="ruta a StonksForever.lua (se puede repetir)")
    ap.add_argument("--wow", help="carpeta de World of Warcraft")
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true", help="no abrir el navegador")
    args = ap.parse_args()
    try:  # la consola de Windows no siempre admite todos los caracteres
        sys.stdout.reconfigure(errors="replace")
    except AttributeError:
        pass

    store = Store(args.file, args.wow)
    fs = store.files()
    if fs:
        print("Leyendo:")
        for f in fs:
            print("  ", f)
    else:
        print("No encontré %s automáticamente. Indica la ruta desde el panel o con --file." % SV_NAME)

    server = None
    for port in range(args.port, args.port + 10):
        try:
            server = ThreadingHTTPServer(("127.0.0.1", port), make_handler(store))
            break
        except OSError:
            continue
    if not server:
        sys.exit("No hay puertos libres entre %d y %d" % (args.port, args.port + 9))

    url = "http://127.0.0.1:%d/" % server.server_address[1]
    print("\nStonks Desktop en %s  (Ctrl+C para salir)" % url)
    if not args.no_browser:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nHasta luego.")


if __name__ == "__main__":
    main()
