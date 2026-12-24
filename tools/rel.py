"""Sube la versión y añade la entrada al changelog.
Uso: python tools/rel.py VIEJA NUEVA archivo_es.txt archivo_en.txt"""
import os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
old, new, es_file, en_file = sys.argv[1:5]
for f in ["LEEME.txt", "README-EN.txt", r"StonksForever\Core.lua", r"StonksForever\StonksForever.toc", r"tools\mkzip.py", r"StonksDesktop\stonks_desktop.py",
          os.path.expanduser(r"~\.claude\projects\D--Stonks-Forever\memory\stonksforever-install.md")]:
    p = f if os.path.isabs(f) else os.path.join(root, f); b = open(p, "rb").read()
    assert b.count(old.encode()) >= 1, f
    open(p, "wb").write(b.replace(old.encode(), new.encode()))
SEP = "--------------------------------------------------------------\r\n"
def add_ch(p, body):
    p = os.path.join(root, p)
    t = open(p, encoding="utf-8", newline="").read()
    i = t.index(SEP + " v" + old + "\r\n")
    t = t[:i] + SEP + " v" + new + "\r\n" + SEP + body.replace("\r\n", "\n").replace("\n", "\r\n") + "\r\n" + t[i:]
    open(p, "w", encoding="utf-8", newline="").write(t)
add_ch("CAMBIOS.txt", open(es_file, encoding="utf-8").read())
add_ch("CHANGELOG-EN.txt", open(en_file, encoding="utf-8").read())
print("ok", old, "->", new)
