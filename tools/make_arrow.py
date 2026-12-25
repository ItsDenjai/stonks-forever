"""Crea la flecha del minimapa (Media/arrow.tga), apuntando hacia arriba.
Uso: python tools/make_arrow.py"""
import os, struct
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "StonksForever", "Media", "arrow.tga")
S, SUB = 32, 6
def inside(x, y, m):                    # punta de flecha con muesca; y hacia arriba
    x = abs(x - S / 2)
    top, bottom = S - 2 - m * 2, 4 + m
    if not bottom <= y <= top: return False
    return x <= (top - y) * 0.46 and y >= bottom + max(0, 7 - x * 0.7) + m * .3
px = bytearray()
for y in range(S):                      # el TGA empieza por la fila de abajo
    for x in range(S):
        a = w = 0
        for i in range(SUB):
            for j in range(SUB):
                p = (x + (i + .5) / SUB, y + (j + .5) / SUB)
                a += inside(*p, 0); w += inside(*p, 2)
        v = round(255 * w / a) if a else 0      # borde negro, relleno blanco
        px += bytes((v, v, v, round(255 * a / SUB ** 2)))
open(out, "wb").write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, S, S, 32, 8) + px)
print("ok")
