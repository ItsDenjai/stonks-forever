import os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ver = sys.argv[1]
SEP = "-" * 62

def section(fname):
    t = open(os.path.join(root, fname), encoding="utf-8").read().replace("\r\n", "\n")
    m = re.search(SEP + r"\n v" + re.escape(ver) + r"\n" + SEP + r"\n(.*?)(?:\n" + SEP + r"|\Z)", t, re.S)
    return m.group(1).strip("\n")

body = "## Español\n\n```\n" + section("CAMBIOS.txt") + "\n```\n\n## English\n\n```\n" + section("CHANGELOG-EN.txt") + "\n```\n\n" \
       "**Instalar:** descarga `StonksForever-v" + ver + ".zip`, descomprímelo y copia la carpeta `StonksForever` en " \
       "`World of Warcraft\\<carpeta de WoW Forever>\\Interface\\AddOns\\`. Instrucciones completas en `LEEME.txt` / `README-EN.txt`.\n"
out = os.path.join(os.environ.get("TEMP", root), "stonks_release_notes.md")
open(out, "w", encoding="utf-8").write(body)
print(out)
