"""Deja la carpeta del addon en el juego igual que la del proyecto (o la de otra carpeta).
Uso: python tools/instalar.py ["carpeta AddOns/StonksForever"]"""
import os, shutil, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(root, "StonksForever")
dst = sys.argv[1] if len(sys.argv) > 1 else r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\StonksForever"
assert os.path.basename(os.path.normpath(dst)) == "StonksForever" and os.path.isfile(os.path.join(dst, "StonksForever.toc")), dst
def tree(d): return {os.path.relpath(os.path.join(a, f), d) for a, _, fs in os.walk(d) for f in fs}
a, b = tree(src), tree(dst)
for f in a:
    os.makedirs(os.path.dirname(os.path.join(dst, f)), exist_ok=True)
    shutil.copyfile(os.path.join(src, f), os.path.join(dst, f))
for f in b - a:                         # lo que ya no está en el proyecto
    os.remove(os.path.join(dst, f)); print("quitado", f)
print("instalados", len(a), "archivos")
