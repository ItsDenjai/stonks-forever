# Stonks Forever

Addon para WoW Forever en la línea de TSM:

- **Tasación del botín**: precio de subasta (mercado y mínimo), precio de vendedor y la mejor opción para cada objeto.
- **¿Vender o craftear?**: compara, por ejemplo, la mena de cobre con la barra de cobre o el bronce. Sigue cadenas de hasta 2 pasos y descuenta la comisión de la subasta (5 %).
- **Dashboard de oro**: ingresos y gastos por categoría, balance neto, oro por hora, gráfica de 14 días y el oro de todos tus personajes.

## Instalación
Copia la carpeta `StonksForever` en `World of Warcraft\<carpeta de WoW Forever>\Interface\AddOns\`.
Si el juego marca el addon como "desactualizado", mira tu número de interfaz con
`/dump select(4, GetBuildInfo())` y ponlo en la línea `## Interface:` del archivo `StonksForever.toc`.

## Uso
1. Abre la casa de subastas: con **Auto** activado escanea sola al abrirla y repite cada 15 min mientras siga abierta (límite del servidor). También puedes pulsar **Stonks Forever: Escanear**. Los precios también se actualizan solos cuando buscas objetos.
2. Abre tus profesiones una vez para que el addon aprenda tus recetas.
3. `/sf` abre el panel. En el menú lateral tienes: Balance, Botín y bolsas, Sesiones, Crafteos, Ventas AH, Consejos, Chollos, Mapa de calor, Estadísticas, Calidad de vida y, abajo, Cuenta.

| Comando | Acción |
|---|---|
| `/sf` | Abrir o cerrar el panel |
| `/sf scan` | Escanear la subasta |
| `/sf auto` | Activar o desactivar el escaneo automático (activado por defecto) |
| `/sf bolsas` | Analizar tus bolsas |
| `/sf crafteos` | Ver qué crafteos dan beneficio |
| `/sf <enlace>` | Informe de un objeto |
| `/sf reset sesion` · `minimapa` · `tooltip` | Opciones |

## Categorías de oro
**Ingresos:** botín, ventas a vendedor, ventas en subasta (leídas del correo), devoluciones de subasta, misiones, correo, comercio, banco de hermandad.
**Gastos:** reparaciones, compras a vendedor, compras en subasta, depósitos de subasta, entrenamiento, vuelos, correo, comercio, banco de hermandad, barbería.

Puedes añadir recetas propias en `StonksForeverDB.customRecipes`:
`{ name = "Mi receta", reagents = { [2770] = 1 }, output = 2840, yield = 1 }`

## Stonks Desktop (ver tu economía sin abrir el juego)
En la carpeta `StonksDesktop` hay una app para Windows. Haz doble clic en
**`StonksDesktop.exe`** (no hay que instalar nada). Guarda un historial largo de precios y copias
de seguridad de tus datos, y enseña:
oro de todos tus personajes, ingresos y gastos por categoría, balance diario, valor del botín,
recomendaciones de vender o craftear, objetos en tus bolsas y un buscador de precios.

- Busca solo el archivo `WTF\Account\<CUENTA>\SavedVariables\StonksForever.lua`. Si no lo encuentra,
  pega la ruta en el propio panel.
- El juego guarda los datos al **cerrar sesión o hacer `/reload`**. El panel se actualiza solo
  cuando eso pasa.
- Todo funciona en local (127.0.0.1): no se envía nada a internet.
