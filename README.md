# Stonks Forever

![Stonks Forever](docs/logo.jpg)

Addon de subasta y oro para **WoW Forever**, al estilo de TSM. Interfaz en español e inglés.

- **Precios en los tooltips:** precio de mercado y mínimo de la subasta, precio de vendedor y qué hacer con cada objeto.
- **¿Vender o craftear?:** compara, por ejemplo, la mena de cobre con la barra de cobre o el bronce, descontando la comisión de la subasta.
- **Balance de oro:** ingresos y gastos por categoría, balance neto, análisis en texto y gráficas de 14 días.
- **Sesiones:** sesiones de farmeo que empiezas y terminas tú, con contador en pantalla y oro por hora.
- **Consejos:** oro por hora de cada zona y qué material te renta más recoger.
- **Ventas AH:** registro de tus operaciones en la subasta.
- **Estadísticas:** totales y récords de tu viaje monetario (mayor cantidad de oro, mejor día, mejor venta...).
- **Cuenta:** el oro y el progreso de todos tus personajes.
- **Stonks Desktop:** app de Windows para ver tu economía sin abrir el juego, con historial largo de precios y copias de seguridad.

## Descargar

Descarga el zip de la última versión en la página de **Releases** de este repositorio.
Dentro van las instrucciones completas: `LEEME.txt` (español) y `README-EN.txt` (inglés).

## Instalar

1. Cierra el juego.
2. Copia la carpeta `StonksForever` en `World of Warcraft\<carpeta de WoW Forever>\Interface\AddOns\`.
3. Abre el juego y escribe `/sf` para abrir el panel.

## Comandos

| Comando | Qué hace |
|---|---|
| `/sf` | Abrir o cerrar el panel |
| `/sf scan` | Escanear la subasta |
| `/sf auto` | Activar o desactivar el escaneo automático |
| `/sf bolsas` | Valorar tus bolsas |
| `/sf crafteos` | Ver qué crafteos dan beneficio |
| `/sf consejos` | Ver qué te renta farmear |
| `/sf sesiones` | Empezar o terminar una sesión de farmeo (`/sf sesiones pausa` para pausar) |
| `/sf <enlace>` | Informe de un objeto |
| `/sf idioma es\|en\|auto` | Cambiar el idioma |

## Estructura

| Carpeta / archivo | Qué es |
|---|---|
| `StonksForever/` | El addon |
| `StonksDesktop/` | App de escritorio (código en Python; el `.exe` va en el zip de cada versión) |
| `CAMBIOS.txt` / `CHANGELOG-EN.txt` | Novedades de cada versión |
| `LEEME.txt` / `README-EN.txt` | Instrucciones para jugadores |
| `docs/` | Logo e icono |
| `tools/` | Scripts de comprobación y para crear el `.exe`, los zips y las notas de cada versión |

Tus datos se quedan en tu PC, en la carpeta `WTF` del juego: el addon no envía nada a internet.
