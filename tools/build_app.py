"""Crea StonksDesktop.exe (un solo archivo, sin necesitar Python).
Uso: python tools/build_app.py CARPETA_DE_SALIDA

La primera vez:
    python -m venv tools/venv-desktop
    tools/venv-desktop/Scripts/python -m pip install pywebview pystray pillow pyinstaller
"""
import os, subprocess, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(root, "StonksDesktop")
out = os.path.abspath(sys.argv[1])
py = os.path.join(root, "tools", "venv-desktop", "Scripts", "python.exe")
cmd = [py, "-m", "PyInstaller", "--noconfirm", "--log-level", "WARN", "--onefile", "--windowed",
       "--name", "StonksDesktop", "--icon", os.path.join(src, "stonks.ico"), "--paths", src,
       "--distpath", out, "--workpath", os.path.join(out, "build"), "--specpath", os.path.join(out, "build")]
for f in ("dashboard.html", "icon.png", "stonks.ico"):
    cmd += ["--add-data", os.path.join(src, f) + os.pathsep + "."]
subprocess.run(cmd + [os.path.join(src, "app.py")], check=True)
exe = os.path.join(out, "StonksDesktop.exe")
print(exe, os.path.getsize(exe), "bytes")
