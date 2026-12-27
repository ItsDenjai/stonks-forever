# Stonks Forever

![Stonks Forever](docs/logo.jpg)

Addon de subasta y oro para **WoW Forever**, al estilo de TSM. Interfaz en español e inglés.

## Qué hace

**Subasta y precios**
- **Precios en los tooltips:** precio de mercado y mínimo de la subasta, precio de vendedor y qué hacer con cada objeto. Se actualizan solos al escanear o al buscar.
- **¿Vender o craftear?:** compara, por ejemplo, la mena de cobre con la barra de cobre o el bronce, descontando la comisión de la subasta. Solo recomienda lo que puedes hacer con los materiales que llevas y te dice para cuántos te da.
- **Chollos:** lo que está muy por debajo de su precio normal, sin precios inflados ni raros, y avisos para los objetos que sigues.
- **Mapa de calor:** mira a qué horas de la semana suele estar más barato lo que más vendes, o busca cualquier objeto. Se rellena con tus escaneos y búsquedas.
- **Ventas AH:** registro de tus operaciones en la subasta.

**Tu oro**
- **Balance:** ingresos y gastos por categoría, balance neto, análisis en texto y gráficas de 14 días.
- **Sesiones:** sesiones de farmeo que empiezas y terminas tú, con contador en pantalla y oro por hora.
- **Consejos:** oro por hora de cada zona y qué material te renta más recoger.
- **Estadísticas y Cuenta:** totales y récords de tu viaje monetario, y el oro y el progreso de todos tus personajes.

**Calidad de vida** (todo opcional)
- Vender la basura y los verdes, reparar y saqueo rápido.
- Colores en las bolsas según lo que conviene hacer con cada objeto y aviso de bolsas casi llenas.
- Los nodos que recolectas, marcados en el mapa y en el minimapa, con el color y el grosor que elijas.
- **Hacer ruta:** un botón en el mapa que une tus nodos de la zona en la vuelta más corta y te guía de uno a otro, también en el minimapa. Si recolectas algo que no estaba en ella o te vas hacia otro lado, se reajusta.
- **Dónde sale:** busca un mineral o una planta y mira en qué zonas aparece más.

**Stonks Desktop** (app de Windows, no necesita instalación)
- Tu economía en una ventana, sin abrir el juego. Se actualiza sola cuando el juego guarda los datos.
- Historial de precios sin límite de días y copias de seguridad automáticas de tus datos.

## Últimos cambios

- **0.3.31:** sin Herboristería ni Minería, los nodos del mapa y del minimapa empiezan apagados.
- **0.3.30:** los personajes se distinguen por nombre y apellido; antes, los que se llaman igual compartían los datos.
- **0.3.29:** si vas a otra parada de la ruta, sea la que sea, cuenta como hecha y se recalcula desde ahí.
- **0.3.28:** si te alejas de la parada que toca, la ruta se recalcula desde el nodo pendiente más cercano.
- **0.3.27:** 8 skins para cambiar el aspecto de todas las ventanas, con el botón «Skin» del panel.
- **0.3.26:** al marcar una ruta se abre solo el contador de farmeo, y ahora tiene una X para cerrarlo.
- **0.3.25:** buscador en «Nodos y rutas»: en qué zonas sale más cada mineral o planta.
- **0.3.24:** pasa el ratón por un nodo del minimapa y su círculo se pone verde.
- **0.3.23:** las líneas de la ruta ya no tapan los nodos en el minimapa.
- **0.3.22:** los círculos de los nodos se ven mejor: borde oscuro, tamaño propio en el minimapa y, con una ruta, lo que ya no toca se apaga.
- **0.3.21:** si pasas por una parada de la ruta sin recolectar, te lleva a la siguiente.
- **0.3.20:** corregido el tooltip de los círculos, que salía con la información repetida.
- **0.3.19:** sección «Nodos y rutas»; la ruta sale en el minimapa y se reajusta al recolectar algo nuevo.
- **0.3.18:** botón «Hacer ruta» en el mapa, para recorrer tus nodos por el camino más corto.
- **0.3.17:** un solo círculo por sitio, con las veces de cada filón.
- **0.3.16:** el mapa de calor se abre con lo que más vendes; círculos de los nodos más finos, con color y grosor a elegir.
- **0.3.15:** sección «Mapa de calor» con buscador por objeto.
- **0.3.14:** mejores horas para comprar en la ficha de cada objeto.
- **0.3.13:** saqueo rápido.
- **0.3.12:** Stonks Desktop pasa a ser una app de Windows, con historial largo y copias de seguridad.
- **0.3.11:** solo se recomiendan crafteos con los materiales que llevas.

La lista completa está en [CAMBIOS.txt](CAMBIOS.txt) (español) y [CHANGELOG-EN.txt](CHANGELOG-EN.txt) (inglés).

## Descargar

Descarga el zip de la última versión en la página de [**Releases**](https://github.com/ItsDenjai/stonks-forever/releases/latest).
Dentro van las instrucciones completas: `LEEME.txt` (español) y `README-EN.txt` (inglés).

## Instalar

1. Cierra el juego.
2. Copia la carpeta `StonksForever` en `World of Warcraft\<carpeta de WoW Forever>\Interface\AddOns\`.
3. Abre el juego y escribe `/sf` para abrir el panel.
4. Para la app de escritorio, abre `StonksDesktop.exe`, en la carpeta `StonksDesktop` del zip.

Al actualizar, cierra el juego del todo y vuelve a entrar: con `/reload` pueden no cargarse los archivos nuevos.

## Comandos

| Comando | Qué hace |
|---|---|
| `/sf` | Abrir o cerrar el panel |
| `/sf scan` | Escanear la subasta |
| `/sf auto` | Activar o desactivar el escaneo automático |
| `/sf bolsas` | Valorar tus bolsas |
| `/sf crafteos` | Ver qué crafteos dan beneficio |
| `/sf consejos` | Ver qué te renta farmear |
| `/sf chollos` | Ver los chollos y los objetos que sigues |
| `/sf calor` | Ver a qué horas está más barato cada objeto |
| `/sf donde hierro` | Ver en qué zonas sale más un mineral o una planta |
| `/sf skin` | Cambiar el aspecto de las ventanas |
| `/sf personaje` | Pasar a este personaje los datos guardados sin apellido |
| `/sf rutas` | Abrir la sección Nodos y rutas |
| `/sf ruta` | Hacer o quitar la ruta por tus nodos de la zona |
| `/sf qol` | Opciones de calidad de vida |
| `/sf sesiones` | Empezar o terminar una sesión de farmeo (`/sf sesiones pausa` para pausar) |
| `/sf <enlace>` | Precio, gráfica, mejores horas y aviso de un objeto |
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

Tus datos se quedan en tu PC, en la carpeta `WTF` del juego: ni el addon ni la app envían nada a internet.
