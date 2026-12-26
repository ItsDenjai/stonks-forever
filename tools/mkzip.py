import os, zipfile, sys
root = sys.argv[1]
VERSION = "0.3.26"
skip_dirs = {"__pycache__"}
skip_files = {"config.json"}

def add_tree(z, top):
    for d, dirs, files in os.walk(os.path.join(root, top)):
        dirs[:] = [x for x in dirs if x not in skip_dirs]
        for f in files:
            if f in skip_files or f.endswith(".pyc"): continue
            p = os.path.join(d, f)
            z.write(p, os.path.relpath(p, root).replace(os.sep, "/"))

def check(out, show):
    with zipfile.ZipFile(out) as z:
        if show:
            for i in z.infolist(): print(f"{i.file_size:>8}  {i.filename}")
        print(os.path.basename(out), "test:", z.testzip() or "OK", os.path.getsize(out), "bytes")

# La app tiene que ser de esta versión y posterior al último cambio de su código
desk = os.path.join(root, "StonksDesktop")
exe = os.path.join(root, "dist", "StonksDesktop.exe")
assert 'VERSION = "%s"' % VERSION in open(os.path.join(desk, "stonks_desktop.py"), encoding="utf-8").read(), "versión de stonks_desktop.py"
newest = max(os.path.getmtime(os.path.join(desk, f)) for f in os.listdir(desk) if f.endswith((".py", ".html", ".png", ".ico")))
assert os.path.getmtime(exe) >= newest, "falta crear la app: python tools/build_app.py dist"

# Zip completo (GitHub): addon, Stonks Desktop e instrucciones
full = os.path.join(root, "StonksForever-v%s.zip" % VERSION)
with zipfile.ZipFile(full, "w", zipfile.ZIP_DEFLATED) as z:
    for f in ("LEEME.txt", "README-EN.txt", "CAMBIOS.txt", "CHANGELOG-EN.txt"):
        z.write(os.path.join(root, f), f)
    for top in ("StonksForever", "StonksDesktop"):
        add_tree(z, top)
    z.write(exe, "StonksDesktop/StonksDesktop.exe")
check(full, True)

# Zip para CurseForge: solo la carpeta del addon en la raíz
cf = os.path.join(root, "StonksForever-v%s-curseforge.zip" % VERSION)
with zipfile.ZipFile(cf, "w", zipfile.ZIP_DEFLATED) as z:
    add_tree(z, "StonksForever")
with zipfile.ZipFile(cf) as z:
    tops = {n.split("/")[0] for n in z.namelist()}
    assert tops == {"StonksForever"}, tops
    assert "StonksForever/StonksForever.toc" in z.namelist()
check(cf, False)
