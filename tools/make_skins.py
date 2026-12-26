"""Crea las texturas de las skins (Media/skin_*.tga): blancas, con el dibujo en la transparencia,
para teñirlas en el juego con el color de cada skin. Las de relleno se repiten sin que se note la unión.
Uso: python tools/make_skins.py"""
import os, random, struct
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "StonksForever", "Media")

def save(name, w, h, alpha):            # alpha(x, y) de 0 a 1, con y = 0 abajo
    px = bytearray()
    for y in range(h):
        for x in range(w):
            px += bytes((255, 255, 255, max(0, min(255, round(255 * alpha(x, y))))))
    with open(os.path.join(out, "skin_%s.tga" % name), "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + px)

rnd = random.Random(7)
N = 128
def noise(step):
    k = N // step
    g = [[rnd.random() for _ in range(k)] for _ in range(k)]
    def at(x, y):
        i, j, u, v = x // step, y // step, x % step / step, y % step / step
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b, c, d = g[j % k][i % k], g[j % k][(i + 1) % k], g[(j + 1) % k][i % k], g[(j + 1) % k][(i + 1) % k]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at
a, b, c = noise(16), noise(4), noise(2)
save("grain", N, N, lambda x, y: (0.4 * a(x, y) + 0.35 * b(x, y) + 0.25 * c(x, y) - 0.3) * 1.6)   # cuero
save("lines", 64, 64, lambda x, y: (1, 0.45, 0, 0, 0, 0, 0, 0.45)[(x + y) % 8])                       # rayas en diagonal
stars = {}
for _ in range(46):
    x, y, p = rnd.randrange(N), rnd.randrange(N), rnd.choice((0.35, 0.5, 0.7, 1))
    stars[x, y] = p
    if p == 1:
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)): stars[(x + d[0]) % N, (y + d[1]) % N] = 0.4
save("stars", N, N, lambda x, y: stars.get((x, y), 0))                                                # estrellas
save("shade", 8, 64, lambda x, y: (y / 63) ** 1.6)                                                    # brillo que baja desde arriba
print("ok")
