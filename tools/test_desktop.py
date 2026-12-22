"""Pruebas de Stonks Desktop (historial, copias y servidor) con datos inventados.
Uso: python tools/test_desktop.py"""
import gzip, json, os, shutil, sys, tempfile, threading, time, urllib.error, urllib.request
tmp = tempfile.mkdtemp(prefix="stonks-test-")
os.environ["STONKS_DATA"] = os.path.join(tmp, "data")
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "StonksDesktop"))
import historial, stonks_desktop as core

sv = os.path.join(tmp, "_forever_", "WTF", "Account", "CUENTA", "SavedVariables", "StonksForever.lua")
os.makedirs(os.path.dirname(sv))
D = int(time.time()) // 86400 - 20

def write(day, price, low, money, t=None, hour=10):
    seen = day * 86400 + hour * 3600
    hist = ", ".join("[%d] = %d" % (d, p) for d, p in price.items())
    with open(sv, "w", encoding="utf-8") as f:
        f.write('StonksForeverDB = { ["chars"] = { ["Den-R"] = { ["money"] = %d, ["lastSave"] = %d } }, ["realms"] = { ["R-Horde"] = '
                '{ ["prices"] = { [2770] = { ["min"] = %d, ["last"] = %d, ["market"] = 1, ["hist"] = { %s } } }, '
                '["names"] = { [2770] = "1Cobre" } } } }\n' % (money, seen, low, seen, hist))
    os.utime(sv, (t or seen, t or seen))

store = core.Store([sv]); k = core.Keeper(store)
def tick(): k.tick(); k.tick(); assert k.error is None, k.error
get = lambda: [tuple(r) for r in k.history.item("R-Horde", 2770)]
try:
    write(D, {D - 1: 90, D: 100}, 95, 5000); tick()
    assert get() == [(D - 1, 90, None), (D, 100, 95)], get()
    # Más tarde el mismo día: cambia el precio. Y el addon olvida días: el historial no
    write(D, {D: 120}, 110, 6000, hour=20); tick()
    assert get() == [(D - 1, 90, None), (D, 120, 110)], get()
    write(D + 15, {D + 15: 200}, 190, 7000); tick()
    assert get() == [(D - 1, 90, None), (D, 120, 110), (D + 15, 200, 190)], get()
    assert k.history.stats()["days"] == 3
    b = k.backups.list(sv); assert len(b) == 3, b
    # Sin cambios no hay copia nueva
    os.utime(sv, (time.time(), time.time())); tick(); assert len(k.backups.list(sv)) == 3
    # Con el juego abierto no se restaura; cerrado sí, y lo de ahora queda guardado
    write(D + 16, {D + 16: 300}, 290, 8000)      # aún sin copia
    now = open(sv, "rb").read(); oldest = b[-1]["id"]
    for running in (True, None):
        core.game_running = lambda: running
        try: k.restore(0, oldest); raise SystemExit("restauró con el juego abierto")
        except ValueError: pass
    assert open(sv, "rb").read() == now
    core.game_running = lambda: False
    for bad in ("../../x.lua.gz", "20000101-000000.lua.gz", None):
        try: k.restore(0, bad); raise SystemExit("aceptó una copia inventada")
        except ValueError: pass
    k.restore(0, oldest)
    assert b"5000" in open(sv, "rb").read()
    folder = k.backups.folder(sv)
    assert any(gzip.open(os.path.join(folder, x["id"])).read() == now for x in k.backups.list(sv)), "no guardó lo de ahora"
    assert os.listdir(os.path.dirname(sv)) == ["StonksForever.lua"], "dejó temporales"
    # Una copia antigua restaurada no pisa el historial nuevo
    tick(); assert (D, 120, 110) in get(), get()
    # Copia dañada: se rechaza sin tocar el archivo
    with gzip.open(os.path.join(folder, "20010101-000000.lua.gz"), "wb") as f: f.write(b"basura {{{")
    now = open(sv, "rb").read()
    try: k.restore(0, "20010101-000000.lua.gz"); raise SystemExit("restauró basura")
    except ValueError: pass
    assert open(sv, "rb").read() == now
    # Poda: 10 últimas + una por día (30) + una por mes (24)
    f2 = os.path.join(tmp, "poda"); os.makedirs(f2)
    for i in range(400):
        for h in (8, 20):
            n = time.strftime("%Y%m%d", time.localtime(time.time() - i * 86400)) + "-%02d0000.lua.gz" % h
            open(os.path.join(f2, n), "w").close()
    k.backups._prune(f2); left = len(os.listdir(f2)); assert 35 <= left <= 65, left
    # Servidor
    srv = core.start_server(store, k, 18765); threading.Thread(target=srv.serve_forever, daemon=True).start()
    base = "http://127.0.0.1:%d" % srv.server_address[1]
    def req(path, data=None, **h):
        try:
            with urllib.request.urlopen(urllib.request.Request(base + path, data=data, headers={x.replace("_", "-"): v for x, v in h.items()})) as r: return r.status, r.read()
        except urllib.error.HTTPError as e: return e.code, e.read()
    assert json.loads(req("/api/history?realm=R-Horde&item=2770")[1])[0] == [D - 1, 90, None]
    assert json.loads(req("/api/history?realm=R-Horde&item=x")[1]) == []
    assert json.loads(req("/api/status")[1])["files"][0]["backups"]
    assert json.loads(req("/api/data")[1])["realms"]["R-Horde"]["items"]["2770"]["n"] == "Cobre"
    assert req("/")[0] == 200 and req("/icon.png")[0] == 200
    assert req("/api/data", Host="malo.example")[0] == 403, "otra web podría leer los datos"
    assert req("/api/restore", b"{}")[0] == 403, "otra web podría restaurar"
    srv.shutdown(); srv.server_close()
    print("Stonks Desktop: OK")
finally:
    k.history.close(); shutil.rmtree(tmp, ignore_errors=True)
