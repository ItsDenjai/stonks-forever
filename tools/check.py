"""Comprobación del addon antes de publicar:
  1) compila cada .lua con un Lua 5.1 real (errores de sintaxis),
  2) carga el addon en tools/harness.lua, que imita la API de WoW, y recorre
     sus caminos principales (inicio, panel, escaneo, nodos, comandos...).

Necesita lupa (un Lua dentro de Python). Instálalo una vez, sin tocar tu Python:
    python -m pip install --target tools/pylibs lupa
Uso:
    python tools/check.py
"""
import os, sys, glob
tools = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(tools)
sys.path.insert(0, os.path.join(tools, "pylibs"))
try:
    import lupa.lua51 as lupa
except ImportError:
    sys.exit("Falta lupa: python -m pip install --target tools/pylibs lupa")

addon = os.path.join(root, "StonksForever")
L = lupa.LuaRuntime()
compile_ = L.eval("function(src, name) local f, err = loadstring(src, '@' .. name); return err end")
bad = 0
for p in sorted(glob.glob(os.path.join(addon, "*.lua"))):
    err = compile_(open(p, encoding="utf-8").read(), os.path.basename(p))
    if err:
        bad += 1
        print("SINTAXIS:", err)
print(f"sintaxis: {'OK' if not bad else str(bad) + ' archivos con errores'}")
if bad:
    sys.exit(1)

H = lupa.LuaRuntime()
src = open(os.path.join(tools, "harness.lua"), encoding="utf-8").read()
run = H.execute("return function(src, dir) local f, e = loadstring(src, '@harness'); if not f then error(e) end; return f(dir) end")
run(src, addon.replace("\\", "/"))
