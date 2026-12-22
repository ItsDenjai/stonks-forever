"""Historial largo de precios (SQLite) y copias de seguridad de los datos del addon.

El addon solo guarda 14 días de precios para no pesar en el juego. Aquí se van
acumulando para siempre, y de paso se guarda una copia de cada archivo de datos.
"""
import gzip
import hashlib
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time


def data_dir():
    """Carpeta de datos de la app (se puede cambiar con la variable STONKS_DATA)."""
    d = os.environ.get("STONKS_DATA")
    if not d:
        if sys.platform == "win32":
            base = os.environ.get("LOCALAPPDATA") or os.path.expanduser("~\\AppData\\Local")
        else:
            base = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
        d = os.path.join(base, "StonksDesktop")
    os.makedirs(d, exist_ok=True)
    return d


def _int(v):
    return int(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else None


# ---------------------------------------------------------------------------
# Historial
# ---------------------------------------------------------------------------
class History:
    """price = valor de mercado del día (el que calcula el addon); low = último mínimo visto ese día.
    seen = cuándo se vio: un archivo antiguo (p. ej. una copia restaurada) no pisa datos más nuevos."""

    def __init__(self, path):
        self.lock = threading.Lock()
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.db.executescript("""
            PRAGMA journal_mode = WAL;
            CREATE TABLE IF NOT EXISTS realms (id INTEGER PRIMARY KEY, name TEXT UNIQUE NOT NULL);
            CREATE TABLE IF NOT EXISTS prices (
                realm INTEGER NOT NULL, item INTEGER NOT NULL, day INTEGER NOT NULL,
                price INTEGER, low INTEGER, seen INTEGER NOT NULL,
                PRIMARY KEY (realm, item, day)) WITHOUT ROWID;
            CREATE TABLE IF NOT EXISTS gold (
                account TEXT NOT NULL, char TEXT NOT NULL, day TEXT NOT NULL,
                money INTEGER NOT NULL, seen INTEGER NOT NULL,
                PRIMARY KEY (account, char, day)) WITHOUT ROWID;
        """)
        self.db.commit()

    def close(self):
        with self.lock:
            self.db.close()

    def ingest(self, db, account):
        """Añade los precios y el oro de un archivo de datos ya leído."""
        with self.lock, self.db:
            cur = self.db.cursor()
            for rk, r in (db.get("realms") or {}).items():
                if not isinstance(r, dict) or not isinstance(r.get("prices"), dict):
                    continue
                cur.execute("INSERT OR IGNORE INTO realms (name) VALUES (?)", (rk,))
                rid = cur.execute("SELECT id FROM realms WHERE name = ?", (rk,)).fetchone()[0]
                rows = []
                for iid, p in r["prices"].items():
                    if not isinstance(p, dict) or not str(iid).isdigit():
                        continue
                    item, seen = int(iid), _int(p.get("last")) or 0
                    last_day = seen // 86400
                    hist = p.get("hist")
                    hist = hist if isinstance(hist, dict) else {}
                    for day, price in hist.items():
                        if not str(day).isdigit() or not _int(price) or price <= 0:
                            continue
                        day = int(day)
                        low = _int(p.get("min")) if day == last_day else None
                        # De un día pasado, lo más que sabemos es que se vio antes de acabar
                        rows.append((rid, item, day, _int(price), low, min(seen, (day + 1) * 86400 - 1)))
                cur.executemany("""
                    INSERT INTO prices (realm, item, day, price, low, seen) VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT (realm, item, day) DO UPDATE SET
                        price = excluded.price, low = COALESCE(excluded.low, low), seen = excluded.seen
                    WHERE excluded.seen >= seen""", rows)
            for ck, c in (db.get("chars") or {}).items():
                if not isinstance(c, dict):
                    continue
                saved, money = _int(c.get("lastSave")), _int(c.get("money"))
                if saved and money is not None:
                    cur.execute("""
                        INSERT INTO gold (account, char, day, money, seen) VALUES (?, ?, ?, ?, ?)
                        ON CONFLICT (account, char, day) DO UPDATE SET money = excluded.money, seen = excluded.seen
                        WHERE excluded.seen >= seen""",
                                (account, ck, time.strftime("%Y-%m-%d", time.localtime(saved)), money, saved))

    def item(self, realm, item):
        with self.lock:
            return self.db.execute("""
                SELECT p.day, p.price, p.low FROM prices p JOIN realms r ON r.id = p.realm
                WHERE r.name = ? AND p.item = ? ORDER BY p.day""", (realm, item)).fetchall()

    def stats(self):
        with self.lock:
            first, last, days = self.db.execute("SELECT MIN(day), MAX(day), COUNT(DISTINCT day) FROM prices").fetchone()
            pages = self.db.execute("PRAGMA page_count").fetchone()[0]
            size = self.db.execute("PRAGMA page_size").fetchone()[0]
        return {"first": first, "last": last, "days": days, "bytes": pages * size}


# ---------------------------------------------------------------------------
# Copias de seguridad
# ---------------------------------------------------------------------------
KEEP_LAST = 10      # las últimas, todas
KEEP_DAYS = 30      # una por día durante un mes
KEEP_MONTHS = 24    # y una por mes durante dos años
NAME = re.compile(r"^(\d{8}-\d{6})\.lua\.gz$")


def game_running():
    """True / False, o None si no se puede saber."""
    try:
        if sys.platform == "win32":
            out = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], capture_output=True, timeout=15,
                                 creationflags=0x08000000).stdout.decode("mbcs", "replace").lower()
            return bool(re.search(r'^"wow[^"]*\.exe"', out, re.M)) if out else None
        for pid in filter(str.isdigit, os.listdir("/proc")):
            try:
                with open("/proc/%s/comm" % pid) as f:
                    if f.read().strip().lower().startswith("wow"):
                        return True
            except OSError:
                pass
        return False
    except (OSError, subprocess.SubprocessError):
        return None


class Backups:
    def __init__(self, root):
        self.root = root
        self.lock = threading.Lock()
        os.makedirs(root, exist_ok=True)

    def folder(self, path):
        parts = os.path.normpath(os.path.abspath(path)).split(os.sep)
        account = parts[-3] if len(parts) >= 3 else "cuenta"
        flavor = parts[-6] if len(parts) >= 6 and parts[-5].upper() == "WTF" else "WoW"
        tag = hashlib.sha1(os.path.normcase(os.path.abspath(path)).encode("utf-8")).hexdigest()[:6]
        return os.path.join(self.root, re.sub(r"[^\w-]+", "", "%s-%s-%s" % (flavor, account, tag)))

    def _names(self, folder):
        try:
            return sorted((n for n in os.listdir(folder) if NAME.match(n)), reverse=True)
        except OSError:
            return []

    def list(self, path):
        folder, out = self.folder(path), []
        for n in self._names(folder):
            t = time.mktime(time.strptime(NAME.match(n).group(1), "%Y%m%d-%H%M%S"))
            out.append({"id": n, "time": t, "bytes": os.path.getsize(os.path.join(folder, n))})
        return out

    def make(self, path):
        """Copia el archivo si ha cambiado desde la última copia. Devuelve el nombre o None."""
        with self.lock:
            with open(path, "rb") as f:
                data = f.read()
            folder = self.folder(path)
            os.makedirs(folder, exist_ok=True)
            names = self._names(folder)
            if names:
                try:
                    with gzip.open(os.path.join(folder, names[0]), "rb") as f:
                        if f.read() == data:
                            return None
                except (OSError, EOFError):
                    pass   # copia dañada: hacemos otra
            # Dos copias en el mismo segundo no pueden pisarse
            t = os.path.getmtime(path)
            while True:
                name = time.strftime("%Y%m%d-%H%M%S", time.localtime(t)) + ".lua.gz"
                if name not in names:
                    break
                t += 1
            tmp = os.path.join(folder, name + ".tmp")
            with gzip.open(tmp, "wb") as f:
                f.write(data)
            os.replace(tmp, os.path.join(folder, name))
            self._prune(folder)
            return name

    def _prune(self, folder):
        names = self._names(folder)
        keep, days, months = set(names[:KEEP_LAST]), {}, {}
        for n in names:                     # de la más nueva a la más vieja
            days.setdefault(n[:8], n)
            months.setdefault(n[:6], n)
        keep.update(list(days.values())[:KEEP_DAYS])
        keep.update(list(months.values())[:KEEP_MONTHS])
        for n in names:
            if n not in keep:
                os.remove(os.path.join(folder, n))

    def restore(self, path, backup_id, check):
        """Pone una copia en su sitio. Antes guarda lo que hay ahora. check(ruta) valida la copia."""
        if not NAME.match(backup_id or ""):
            raise ValueError("Esa copia no existe.")
        src = os.path.join(self.folder(path), backup_id)
        if not os.path.isfile(src):
            raise ValueError("Esa copia no existe.")
        with gzip.open(src, "rb") as f:     # se lee antes: make() podría retirarla al podar
            data = f.read()
        fd, tmp = tempfile.mkstemp(suffix=".stonks", dir=os.path.dirname(path))
        try:
            with os.fdopen(fd, "wb") as f:
                f.write(data)
            check(tmp)
            if os.path.isfile(path):
                self.make(path)
            os.replace(tmp, path)
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)


def move_old_config(old, new):
    """La configuración vivía junto al programa; ahora va con los datos."""
    if os.path.isfile(old) and not os.path.exists(new):
        try:
            shutil.copyfile(old, new)
        except OSError:
            pass
