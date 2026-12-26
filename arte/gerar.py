"""Gera o boneco (jogo/modelos/*.obj) e a sombra das folhas (jogo/texturas/folhas.png).

    pip install numpy scikit-image pillow
    python3 arte/gerar.py

O boneco é esculpido com formas simples que se fundem, como massinha. Ele olha para -Z,
com os pés em y = 0. Medidas em metros.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from skimage import measure

JOGO = Path(__file__).resolve().parent.parent / "jogo"


def capsula(p, a, b, ra, rb):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - (a + t[..., None] * (b - a)), axis=-1) - (ra + (rb - ra) * t)


def elipsoide(p, c, r):
    r = np.array(r, float)
    q = p - np.array(c, float)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def fundir(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def corpo(p):
    p = p.copy()
    lado = np.abs(p[..., 0])
    q = np.stack([lado, p[..., 1], p[..., 2]], -1)
    d = capsula(p, (0, .60, .02), (0, .93, .01), .185, .125)
    d = fundir(d, elipsoide(p, (0, .66, -.05), (.17, .17, .16)), .08)
    d = fundir(d, capsula(q, (0, .99, .01), (.13, .975, .01), .07, .066), .07)
    d = fundir(d, capsula(p, (0, 1.0, .01), (0, 1.13, -.005), .058, .05), .05)
    braco = capsula(q, (.165, .965, .01), (.255, .80, -.10), .056, .046)
    braco = fundir(braco, capsula(q, (.255, .80, -.10), (.105, .925, -.32), .046, .034), .03)
    braco = fundir(braco, elipsoide(q, (.088, .945, -.35), (.044, .055, .040)), .025)
    braco = fundir(braco, capsula(q, (.075, .95, -.372), (.045, .985, -.392), .018, .015), .012)
    d = fundir(d, braco, .045)
    perna = capsula(q, (.09, .54, .02), (.125, .55, -.33), .092, .068)
    perna = fundir(perna, capsula(q, (.125, .54, -.34), (.125, .08, -.33), .062, .042), .04)
    perna = fundir(perna, elipsoide(q, (.128, .04, -.39), (.052, .042, .105)), .04)
    return fundir(d, perna, .06)


def cabeca(p):
    d = elipsoide(p, (0, .155, 0), (.132, .158, .138))
    d = fundir(d, elipsoide(p, (0, .085, -.035), (.088, .075, .088)), .06)
    d = fundir(d, elipsoide(p, (0, .135, -.142), (.021, .028, .030)), .022)
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    return fundir(d, elipsoide(q, (.134, .135, .006), (.017, .034, .024)), .014)


def esculpir(nome, forma, minimo, maximo, passo):
    eixos = [np.arange(a, b + passo, passo) for a, b in zip(minimo, maximo)]
    p = np.stack(np.meshgrid(*eixos, indexing="ij"), -1)
    v, f, _, _ = measure.marching_cubes(forma(p), 0, spacing=(passo,) * 3)
    v += np.array([e[0] for e in eixos])
    e = 1e-4
    n = np.stack([forma(v + d) - forma(v - d) for d in np.eye(3) * e], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    # Todas as faces viradas para fora.
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    avesso = np.einsum("ij,ij->i", np.cross(b - a, c - a), n[f[:, 0]]) < 0
    f[avesso] = f[avesso][:, ::-1]
    linhas = [f"o {nome}"]
    linhas += ["v %.4f %.4f %.4f" % tuple(x) for x in v]
    linhas += ["vn %.3f %.3f %.3f" % tuple(x) for x in n]
    linhas += ["f " + " ".join(f"{i}//{i}" for i in t) for t in f + 1]
    (JOGO / "modelos" / f"{nome}.obj").write_text("\n".join(linhas) + "\n")
    print(nome, len(v), "vértices", len(f), "faces")


def folhas(lado=512, escala=2):
    """Galhos com folhas, em textura que se repete. Branco é sol, preto é sombra."""
    sorte = np.random.default_rng(11)
    t = lado * escala
    img = Image.new("L", (t, t), 255)
    d = ImageDraw.Draw(img)

    def folha(x, y, ang, comp):
        s = np.linspace(0, 1, 14)
        larg = comp * .24 * np.sin(np.pi * s ** .8)
        eixo = np.stack([s * comp, comp * .10 * np.sin(np.pi * s)], -1)
        pts = np.concatenate([eixo + np.stack([0 * s, larg], -1), (eixo - np.stack([0 * s, larg], -1))[::-1]])
        c, k = np.cos(ang), np.sin(ang)
        pts = pts @ np.array([[c, k], [-k, c]]) + (x, y)
        for ox in (-t, 0, t):
            for oy in (-t, 0, t):
                d.polygon([(a + ox, b + oy) for a, b in pts], fill=0)

    for _ in range(9):
        x, y = sorte.random(2) * t
        ang = sorte.normal(.7, .5)
        for i in range(sorte.integers(7, 12)):
            comp = t * sorte.uniform(.075, .12)
            folha(x, y, ang + sorte.normal(.95, .2) * (1 if i % 2 else -1), comp)
            ang += sorte.normal(0, .1)
            x += np.cos(ang) * t * .032
            y += np.sin(ang) * t * .032
    # Borra com as bordas emendadas.
    grande = Image.new("L", (t * 3, t * 3))
    for i in range(9):
        grande.paste(img, (i % 3 * t, i // 3 * t))
    grande = grande.filter(ImageFilter.GaussianBlur(t * .006)).crop((t, t, 2 * t, 2 * t))
    grande.resize((lado, lado), Image.LANCZOS).save(JOGO / "texturas" / "folhas.png")


if __name__ == "__main__":
    esculpir("corpo", corpo, (-.36, -.03, -.54), (.36, 1.24, .26), .021)
    esculpir("cabeca", cabeca, (-.19, -.03, -.21), (.19, .36, .19), .0165)
    folhas()
