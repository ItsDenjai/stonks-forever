"""Crea los anillos de los nodos (Media/ring1.tga a ring5.tga), del más fino al más grueso.
Blancos con un borde negro por fuera y por dentro: al darles color en el juego, el borde sigue negro
y se leen sobre cualquier fondo.
Uso: python tools/make_rings.py"""
import os, struct
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "StonksForever", "Media")
SIZE, SUB = 32, 8                       # textura pequeña: el juego la reduce poco y la línea fina no se rompe
WIDTHS = [1.6, 2.4, 3.2, 4.0, 5.6]      # en píxeles de la textura; en el minimapa se ven a la mitad
EDGE, EDGE_ALPHA = 1.8, 0.8             # borde: ancho y opacidad
R = SIZE / 2 - 0.3 - EDGE
for n, w in enumerate(WIDTHS, 1):
    px = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            hit = edge = 0
            for i in range(SUB):
                for j in range(SUB):
                    d = ((x + (i + .5) / SUB - SIZE / 2) ** 2 + (y + (j + .5) / SUB - SIZE / 2) ** 2) ** .5
                    if R - w <= d <= R: hit += 1
                    elif R - w - EDGE <= d <= R + EDGE: edge += EDGE_ALPHA
            a = hit + edge
            c = round(255 * hit / a) if a else 0
            px += bytes((c, c, c, round(255 * a / SUB ** 2)))
    with open(os.path.join(out, "ring%d.tga" % n), "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8) + px)
print("ok", len(WIDTHS), "anillos")
