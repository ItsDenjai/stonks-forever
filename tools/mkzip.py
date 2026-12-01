import os, zipfile, sys
root = sys.argv[1]
out = os.path.join(root, "StonksForever-v0.2.28.zip")
skip_dirs = {"__pycache__"}
skip_files = {"config.json"}
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.write(os.path.join(root, "LEEME.txt"), "LEEME.txt")
    z.write(os.path.join(root, "README-EN.txt"), "README-EN.txt")
    z.write(os.path.join(root, "CAMBIOS.txt"), "CAMBIOS.txt")
    z.write(os.path.join(root, "CHANGELOG-EN.txt"), "CHANGELOG-EN.txt")
    for top in ("StonksForever", "StonksDesktop"):
        for d, dirs, files in os.walk(os.path.join(root, top)):
            dirs[:] = [x for x in dirs if x not in skip_dirs]
            for f in files:
                if f in skip_files or f.endswith(".pyc"): continue
                p = os.path.join(d, f)
                z.write(p, os.path.relpath(p, root).replace(os.sep, "/"))
with zipfile.ZipFile(out) as z:
    for i in z.infolist(): print(f"{i.file_size:>8}  {i.filename}")
    print("test:", z.testzip() or "OK")
print(os.path.getsize(out), "bytes")
