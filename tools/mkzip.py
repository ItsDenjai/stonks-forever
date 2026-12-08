import os, zipfile, sys
root = sys.argv[1]
VERSION = "0.2.42"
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

# Zip completo (GitHub): addon, Stonks Desktop e instrucciones
full = os.path.join(root, "StonksForever-v%s.zip" % VERSION)
with zipfile.ZipFile(full, "w", zipfile.ZIP_DEFLATED) as z:
    for f in ("LEEME.txt", "README-EN.txt", "CAMBIOS.txt", "CHANGELOG-EN.txt"):
        z.write(os.path.join(root, f), f)
    for top in ("StonksForever", "StonksDesktop"):
        add_tree(z, top)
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
