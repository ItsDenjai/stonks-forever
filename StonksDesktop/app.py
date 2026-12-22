"""Stonks Desktop: la app, con ventana propia e icono en la bandeja (junto al reloj).

Al cerrar la ventana la app sigue en la bandeja, guardando el historial y las copias.
Se sale desde el menú del icono.
"""
import json
import os
import sys
import threading
import traceback
import urllib.request

import stonks_desktop as core

TITLE = "Stonks Desktop"
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"


def log(text):
    try:
        with open(os.path.join(core.DATA, "errores.log"), "a", encoding="utf-8") as f:
            f.write(text.rstrip() + "\n")
    except OSError:
        pass


def already_open():
    """Si la app ya está abierta, enseña su ventana y devuelve True."""
    # Sin proxy: es este mismo PC
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for port in range(8765, 8775):
        base = "http://127.0.0.1:%d" % port
        try:
            with opener.open(base + "/api/ping", timeout=0.4) as r:
                info = json.load(r)
            if info.get("app") == "StonksDesktop" and info.get("window"):
                req = urllib.request.Request(base + "/api/show", data=b"{}", headers={"X-Stonks": "1"})
                opener.open(req, timeout=2).close()
                return True
        except (OSError, ValueError, AttributeError):
            continue
    return False


# --- Iniciar con Windows (solo la app empaquetada) --------------------------
def can_autostart():
    return sys.platform == "win32" and getattr(sys, "frozen", False)


def autostart():
    import winreg
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY) as k:
            return winreg.QueryValueEx(k, "StonksDesktop")[0] == '"%s" --tray' % sys.executable
    except OSError:
        return False


def set_autostart(on):
    import winreg
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, RUN_KEY) as k:
        if on:
            winreg.SetValueEx(k, "StonksDesktop", 0, winreg.REG_SZ, '"%s" --tray' % sys.executable)
        else:
            try:
                winreg.DeleteValue(k, "StonksDesktop")
            except OSError:
                pass


class Api:
    """Lo que el panel puede pedirle a la ventana."""

    def __init__(self):
        self._window = None

    def save_text(self, name, text):
        import webview
        dest = self._window.create_file_dialog(webview.FileDialog.SAVE, save_filename=os.path.basename(name))
        if not dest:
            return False
        dest = dest if isinstance(dest, str) else dest[0]
        with open(dest, "w", encoding="utf-8", newline="") as f:
            f.write(text)
        return True


class App:
    def __init__(self, hidden=False):
        self.hidden = hidden
        self.quitting = False
        self.window = self.tray = None
        self.store = core.Store()
        self.keeper = core.Keeper(self.store)
        self.server = core.start_server(self.store, self.keeper, on_show=self.show)
        self.url = "http://127.0.0.1:%d/" % self.server.server_address[1]

    def show(self, *_):
        if self.window:
            self.window.show()
            self.window.restore()

    def quit(self, *_):
        self.quitting = True
        if self.tray:
            self.tray.stop()
        if self.window:
            self.window.destroy()

    def on_closing(self):
        if self.quitting or not self.tray:
            return True
        # Ocultar desde otro hilo: aquí la ventana está ocupada cerrándose
        threading.Thread(target=self.window.hide, daemon=True).start()
        cfg = core.load_config()
        if not cfg.get("trayTold"):
            cfg["trayTold"] = True
            core.save_config(cfg)
            try:
                self.tray.notify("Sigo aquí, junto al reloj. Para salir del todo: clic derecho > Salir.", TITLE)
            except Exception:  # noqa: BLE001 - el aviso es opcional
                pass
        return False

    def start_tray(self):
        try:
            import pystray
            from PIL import Image
            item = pystray.MenuItem
            menu = [item("Abrir", self.show, default=True),
                    item("Abrir carpeta de datos y copias", lambda *_: core.open_folder(core.DATA))]
            if can_autostart():
                menu.append(item("Iniciar con Windows", lambda *_: set_autostart(not autostart()),
                                 checked=lambda _: autostart()))
            menu += [pystray.Menu.SEPARATOR, item("Salir", self.quit)]
            self.tray = pystray.Icon("StonksDesktop", Image.open(os.path.join(core.HERE, "icon.png")),
                                     TITLE, pystray.Menu(*menu))
            self.tray.run_detached()
        except Exception:  # noqa: BLE001 - sin bandeja, la app funciona igual y se cierra con la X
            self.tray = None
            log(traceback.format_exc())

    def run(self):
        import webview
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.keeper.start()
        self.start_tray()
        api = Api()
        self.window = webview.create_window(TITLE, self.url, js_api=api, width=1280, height=860, min_size=(760, 520),
                                            background_color="#121211", hidden=self.hidden and self.tray is not None)
        api._window = self.window
        self.window.events.closing += self.on_closing
        webview.start()
        if self.tray:
            self.tray.stop()
        self.server.shutdown()
        self.keeper.history.close()


def main():
    if already_open():
        return
    try:
        App(hidden="--tray" in sys.argv).run()
    except Exception:
        log(traceback.format_exc())
        raise


if __name__ == "__main__":
    main()
