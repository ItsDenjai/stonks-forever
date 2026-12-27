# Notas de trabajo: Stonks Forever

Para retomar el proyecto sin depender de la conversación. Lo mantiene Claude: se actualiza
al publicar cada versión, al tomar una decisión y antes de compactar.
El detalle de cada versión está en `CAMBIOS.txt`.

Última actualización: 2026-12-27

## Estado actual

- Versión: **0.3.31**. Instalada en el juego y publicada en GitHub. En CurseForge está la 0.3.30.
- Stonks Desktop ya es una app de Windows (`StonksDesktop.exe`, dentro del zip de GitHub).
- CurseForge (proyecto 1847397): la 0.3.30 está enviada (2026-12-26), pendiente de aprobación. La última aprobada es la 0.3.29.
  La descripción y el «Summary» están al día con la 0.3.22 y presentan el addon también como ayuda para farmear (lo pidió Den).
- `python tools/check.py` da `errores: 0` y `python tools/test_desktop.py` da `OK`.

### Visto en el juego por Den
- 0.3.18: la ruta se ve entera en el mapa de Tanaris. Falta confirmar la guía del minimapa.
- 0.3.11: la Piedra pesada recomienda Piedrafuerte y ya no la Vara de veraplata.

### Probado solo en simulación
- Nodos apagados sin Herboristería ni Minería (0.3.31): `N:Shown()` decide. Con profesión manda `settings.mapNodes` (común);
  sin ella, `charDB.mapNodes` (de ese personaje, apagado de serie). Las rutas no dependen de esto.
- Personajes por nombre y apellido (0.3.30): clave `Nombre Apellido-Reino`; `UnitName` da el apellido como segundo valor.
  Los datos antiguos (`Nombre-`) se quedan hasta que el jugador los asigna con la pregunta al entrar o `/sf personaje`.
  Den tiene cuatro «Den»: su ficha antigua mezcla al menos dos.
- Ruta en el minimapa, reajuste al recolectar y sección «Nodos y rutas» (0.3.19).
- Un círculo por sitio y recuento de golpes (0.3.17).
- Mapa de calor con lo más vendido y círculos con color y grosor (0.3.16). El selector de color del juego no está simulado.
- Mapa de calor «Mejor hora» (0.3.14) y su sección con buscador (0.3.15).
- Saqueo rápido (0.3.13).
- Correo: «Abrir todo» (rehecho en 0.3.6 porque no funcionaba).
- Sección Chollos (0.3.7) y sus filtros (0.3.8; con los datos reales, de 551 a 31).
- Tooltips que se actualizan solos y búsquedas a mano en la subasta (0.3.9).
- Protección en la venta automática de verdes (0.3.10).
- Aviso «falta…» en los crafteos (0.3.11).
- Avisos de subasta superada, inventario del banco y resumen de sesión (0.3.1 a 0.3.3).

## Pendiente

- Confirmar que CurseForge aprueba la 0.3.30. Su descripción sigue siendo la de la 0.3.22.
- Den tiene que probar en el juego lo de la lista anterior.
- Den tiene que probar la app en su PC. Sin comprobar: «Iniciar con Windows», guardar CSV desde la ventana, el
  aviso al cerrarla y restaurar una copia con datos reales.

### Ideas habladas, sin decidir
- Precios de Blizzard cada hora: la app los descarga, los escribe en un addon de datos y el juego los carga con
  `/reload`. Rellenaría solo el mapa «Mejor hora». Necesita una clave gratuita de Battle.net creada por Den
  (que no se pega en el chat). Primero para Den; para todos haría falta un repositorio público solo de precios.
  Datos de otros proyectos, sin comprobar por nosotros: `https://eu.api.blizzard.com`, namespace
  `dynamic-forever-eu`, `/data/wow/ruleset/2/auctions/` (índice), `.../{casa}` y `.../{casa}/commodities`.
  Admite `If-Modified-Since`. La casa se deduce comparando con un escaneo; los precios van en cobre.
  Fuente: `docs/ah-api/README.md` de jkc-be/goldbook.
- Stonks Desktop en Linux, en inglés, y mandar listas de la app al addon.
- Arreglar el changelog de la 0.3.9 en CurseForge (probablemente sale con los párrafos juntos).
- Volver a crear el acceso directo del escritorio.

## Decisiones

### Mapa de calor y círculos (0.3.16)
- «Lo que más vendes» = número de ventas en la subasta, no unidades. Casi todas las facturas traen solo el nombre:
  se emparejan por nombre con los objetos con precio (349 de 352 con los datos de Den).
- Los anillos son `Media/ring1.tga` a `ring5.tga`, creados con `tools/make_rings.py`. El 2 es el de serie.

### Círculos agrupados (0.3.17)
- En un punto salen filones distintos: `T.db.nodes` los guarda por separado y solo se juntan al dibujar (`N:Groups`).
- Menos de 60 s en el mismo sitio son golpes al mismo nodo y no suman. Los recuentos anteriores pueden estar inflados.

### Ruta por los nodos (0.3.18)
- `Route.lua`: vuelta cerrada por los sitios a 45 yd o más entre sí, en líneas rectas (no conoce montañas ni agua).
  No se guarda: se pierde con `/reload`.
- Lo que se dibuja en el mapa va por encima de la capa `MAP_HIGHLIGHT` (`N:PinLevel`): el terreno explorado y el de
  OpenMap lo tapaban.
- `python tools/instalar.py` deja la carpeta del juego igual que el proyecto.
- Al abrir Brave para CurseForge, en el monitor secundario, y cerrarlo al acabar (lo pidió Den).

### Nodos y rutas (0.3.19)
- Sección propia entre Sesiones y Crafteos; las opciones de los nodos ya no están en Calidad de vida.
- Reajuste: lo hecho no se toca; lo nuevo entra como hecho y lo pendiente se reordena desde Den hasta donde empezó
  la vuelta (`Replan`). Al acabar una vuelta cambiada se calcula entera otra vez (`NewLap`).
- Una parada se mantiene hasta recolectarla o pasar de largo: a menos de 60 yardas y luego alejarse 25 (`Arrived`).
- La interfaz de Den usa una fuente ancha: `Fit()` reduce la letra si un texto no cabe.

### Círculos en el minimapa (0.3.22)
- El borde negro va dentro de la propia textura (el color multiplica, así que el negro sigue negro).
- Los puntos de los nodos los pinta el minimapa por debajo de cualquier marco nuestro: por eso las líneas se cortan en
  los círculos (`R:Cut`) en vez de cambiar de capa.
- El juego no dice qué puntos de rastreo hay en el minimapa. «Nodos vistos» (0.3.24) lee el nombre del tooltip al pasar
  el ratón y pone verde el círculo que haya debajo.
- Den eligió el rojo para los filones; de serie son naranja y verde lima. No rellenar los círculos: tapan los nodos nuevos.

### Dónde sale cada nodo (0.3.25)
- `Spawns.lua`: puntos por zona de Wowhead (`g_mapperData` de cada objeto, con `uiMapId`), tomados el 2026-12-26.
  Wowhead pidió un CAPTCHA a mitad: faltan oro, Hojaplata, Flor de paz, Musgo de tumba, Vibrisa de Khadgar, Setelo,
  Flor de peste, incendicita, Petrosangre, indurio y obsidiano. Esos salen solo con las recolectas propias.
  No insistir con peticiones automáticas; si se completan, abriendo cada página a mano.
- «Aparición» = parte de los puntos conocidos de ese nodo que están en la zona.

### Ruta y contador de farmeo (0.3.26)
- Marcar una ruta empieza la sesión (`f.auto`) o reanuda la pausada; ajuste `routeFarm`. Quitar la ruta no la termina.
- La X: si la abrió una ruta, guarda la sesión sin resumen y apaga `routeFarm`; si la empezaste tú, solo la oculta (`f.hidden`).

### Skins (0.3.27)
- `Skin.lua`: lista `S.LIST` (colores por skin) y piezas (`S:Panel`, `S:Button`, `S:Title`, `S:Tint`, `S:Edge`, `S:Check`).
  Todo lo que se crea con ellas se repinta al cambiar, sin /reload. Ventanas nuevas: usar `Panel`, `Text` y `Button` de UI.lua.
- La Clásica es el aspecto de siempre. Verde/rojo (ganar/perder) y las gráficas no cambian con la skin.
- Se quedan como las del juego: cruces de cerrar, cajas de texto, barras de desplazamiento y botones del mapa del mundo.
- Texturas: `tools/make_skins.py`.

### Alejarse de la ruta (0.3.28 y 0.3.29)
- `R:Strayed`: si llegas a 60 yardas de cualquier otra pendiente, pasa a ser la que toca. También si te alejas 60 yardas de lo más cerca que has estado de la parada que toca, y hay otra pendiente
  al 60 % de esa distancia o menos, pasa a la más cercana y reordena el resto. No en vuelo ni muerto. Ajuste `routeAdapt`.

### Forma de trabajar
- Se habla con Den en español. El addon va en español e inglés.
- Cada cambio sube la versión (0.3.x) y lleva entrada en `CAMBIOS.txt` y `CHANGELOG-EN.txt`.
- Cada versión: comprobar, crear los dos zips, instalar en el juego, commit, tag, push y Release de GitHub.
- A CurseForge se sube solo cuando Den lo dice.
- El repositorio está **público** en GitHub (visto el 2026-12-24; antes se creía privado). Falta que Den diga si lo
  quiere así. Lo que se sube lo puede ver cualquiera: nada de rutas personales ni datos de la cuenta.
- La portada (`README.md`) lleva los últimos cambios: se actualiza con cada versión.
- Nunca se usa el correo real de Den ni se escriben contraseñas o tokens;
  los CAPTCHA los resuelve Den.

### Precios y recomendaciones
- **Valor de un objeto** (0.3.10): manda el mínimo recién visto (menos de 24 h), con límites respecto al valor
  del historial: no baja de la mitad ni sube más del 50 %. Con 20 unidades o más a la venta, la subida no tiene
  límite.
- **Crafteos** (0.3.11): solo se recomiendan con los materiales de las bolsas, en todos los pasos. Se elige lo
  que más da en total. No cuentan ni el banco ni lo que vende un NPC. Si no llevas el objeto que miras, se
  supone que lo tendrías; los demás materiales, no.
- **Chollos** (0.3.8): mínimo al 60 % o menos de la referencia de la última semana, con al menos 3 días de
  precios y 20 platas de ganancia por unidad. Fuera los días a más del triple de la mediana, los precios que
  varían más de 4 veces y los que ya estuvieron así de baratos (+25 %). Comprar para vender al vendedor vale
  desde 50 cobres.
- **Búsquedas a mano** (0.3.9): apuntan los mínimos de la lista. En armas y armaduras solo si bajan, porque
  tienen variantes y los filtros pueden esconder la más barata.
- **Venta automática de verdes** (0.3.10): no se vende uno que a su precio habitual compensaría subastar.
- La comisión de la subasta neutral se supone del 15 %; está sin confirmar.

### Mejor hora para comprar (0.3.14)
- `Hours.lua`: una lectura por objeto y hora, en texto compacto (`realms[...].hours`), 4 semanas y 150 como mucho.
- Solo objetos con 20 unidades o más y sin armas ni armaduras, para que no baile por azar ni engorde el archivo.
- Cada lectura se compara con la mediana de su semana (±84 h). Hora local del PC.
- Los huecos sin datos se estiman con la misma hora de otros días y se dibujan más pequeños.
- Sección «Mapa de calor» (0.3.15): busca por nombre, sin tildes ni mayúsculas, entre los objetos con precio.
- «Mejor para comprar» pide dos semanas distintas y al menos un 3 % de rebaja.

### Saqueo rápido (0.3.13)
- Apagado por defecto. Respeta el saqueo automático del juego y su tecla. No toca lo bloqueado.
- Una sola vez por ventana: con las bolsas llenas el servidor reenvía el botín y repetir sería un bucle.
- Si Leatrix Plus o EllesmereUI tienen el suyo activado, no actuamos. Den tiene activado el de Leatrix.
- El registro y los nodos leen el botín con el aviso interno `LOOT_CONTENTS`, antes de cogerlo.

### Stonks Desktop (0.3.12)
- En Python: pywebview (ventana), pystray (bandeja), SQLite (historial) y PyInstaller (`.exe`). Primero Windows.
- `stonks_desktop.py` es el motor y sigue funcionando solo en el navegador, sin librerías; `app.py` es la ventana.
- Los datos van a `%LOCALAPPDATA%\StonksDesktop` (`historial.db`, `copias`, `config.json`, `errores.log`), no junto
  al programa. La variable `STONKS_DATA` los cambia de sitio para hacer pruebas.
- Copias que se conservan: las 10 últimas, una por día durante 30 días y una por mes durante 24 meses.
- Solo se restaura con el juego cerrado, y antes se guarda una copia de lo que hay.
- El panel solo atiende a este PC y rechaza las peticiones de otras webs.

## Datos prácticos

- Proyecto: `D:\Stonks Forever`. GitHub es la copia buena: si falta la carpeta, se vuelve a clonar.
- Addon en el juego: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\StonksForever`
- `StonksDesktop (para usar)` es la copia lista para usar; no va a git.
- La app de CurseForge está instalada y casi seguro que el 2026-12-21 cambió la versión instalada por la suya, más
  antigua. Si «falta» un cambio, lo primero es mirar la versión del `.toc` del juego.
- WoW Forever: Interface 16001, Lua 5.1. Los addons no tienen acceso a internet.
- Con `/reload` basta para cargar cambios de código; las texturas nuevas piden reiniciar el juego.

### Subir a CurseForge
- Se hace con el Brave de Den (Claude in Chrome), que tiene que estar abierto y con la sesión iniciada.
- El campo del archivo se crea al pulsar «Choose File»: hay que interceptar `HTMLInputElement.prototype.click`
  para engancharlo a la página y subir ahí el zip `-curseforge`.
- Revisar que el nombre haya entrado y separar los párrafos del changelog con una línea en blanco.
- Release, versión 1.60.1 y publicación automática. El changelog va en inglés, desde la última versión subida.
- Los textos de la página están en dos sitios: pestaña Description (Markdown, con «What's new») y pestaña General
  («Summary», la frase bajo el título, máximo 256 caracteres).

### Subir de versión
1. `python tools/rel.py VIEJA NUEVA es.txt en.txt` (cambia la versión y añade las entradas a los changelogs).
2. `python tools/check.py` y `python tools/test_desktop.py`.
3. `python tools/build_app.py dist` crea el `.exe` (cómo preparar el entorno: al principio de ese archivo).
4. `python tools/mkzip.py "D:/Stonks Forever"`, copiar el addon al juego, commit, tag, push y Release.
