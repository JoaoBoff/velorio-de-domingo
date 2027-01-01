"""Gera as flores das coroas e as pessoas da plateia (jogo/modelos/*.obj).

    pip install numpy scikit-image fast-simplification
    python3 arte/gerar.py            # tudo
    python3 arte/gerar.py flor       # só algumas peças

Os bonecos da mesa não saem daqui: são do pacote Mamulengo, em arte/mamulengo.
Aqui tudo é esculpido com formas simples que se fundem. Medidas em metros.
"""
import sys
from pathlib import Path

import fast_simplification
import numpy as np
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


def sombra(formas, v, n):
    """Quanto cada ponto é tapado pelo que está em volta: 1 é aberto, 0 é fundo de dobra."""
    claro = np.ones(len(v))
    for dist, peso in ((.012, .35), (.030, .35), (.065, .40)):
        perto = np.min([f(v + n * dist) for f in formas], axis=0)
        claro *= 1 - peso * np.clip((dist - perto) / dist, 0, 1)
    return claro


def esculpir(nome, forma, minimo, maximo, passo, faces=4000, vizinhos=()):
    eixos = [np.arange(a, b + passo, passo) for a, b in zip(minimo, maximo)]
    p = np.stack(np.meshgrid(*eixos, indexing="ij"), -1)
    v, f, _, _ = measure.marching_cubes(forma(p), 0, spacing=(passo,) * 3)
    v += np.array([e[0] for e in eixos])
    # Esculpe fino e depois junta os triângulos onde a forma é lisa.
    if len(f) > faces:
        v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=faces)
        v = v.astype(float)
    e = 4e-4
    for _ in range(2):
        n = np.stack([forma(v + d) - forma(v - d) for d in np.eye(3) * e], -1)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        v = v - n * np.clip(forma(v), -passo * .15, passo * .15)[:, None]
    claro = sombra([forma, *vizinhos], v, n)
    # Todas as faces viradas para fora.
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    if np.einsum("ij,ij->i", np.cross(b - a, c - a), n[f[:, 0]]).sum() < 0:
        f = f[:, ::-1]
    linhas = [f"o {nome}"]
    linhas += ["v %.4f %.4f %.4f %.2f %.2f %.2f" % (*x, k, k, k) for x, k in zip(v, claro)]
    linhas += ["vn %.3f %.3f %.3f" % tuple(x) for x in n]
    linhas += ["f " + " ".join(f"{i}//{i}" for i in t) for t in f + 1]
    (JOGO / "modelos" / f"{nome}.obj").write_text("\n".join(linhas) + "\n")
    print(nome, len(v), "vértices", len(f), "faces")


def vulto(cabelo):
    """Alguém da plateia, visto só como volume. Fica cortado na altura do banco."""
    def forma(p):
        q = espelhar(p)
        d = elipsoide(p, (0, .18, 0), (.175, .30, .13))
        d = fundir(d, capsula(q, (0, .41, 0), (.155, .385, 0), .075, .068), .05)
        d = fundir(d, capsula(q, (.190, .37, 0), (.235, .17, -.05), .060, .048), .03)
        d = fundir(d, capsula(q, (.235, .17, -.05), (.10, .10, -.19), .048, .042), .03)
        d = fundir(d, capsula(p, (0, .42, 0), (0, .54, -.01), .055, .052), .03)
        d = fundir(d, elipsoide(p, (0, .635, -.015), (.105, .130, .115)), .02)
        d = fundir(d, elipsoide(q, (.108, .625, -.005), (.016, .030, .022)), .01)
        d = fundir(d, elipsoide(p, (0, .615, -.130), (.020, .020, .024)), .012)
        if cabelo == "coque":
            d = fundir(d, elipsoide(p, (0, .675, .02), (.118, .115, .115)), .008)
            d = fundir(d, elipsoide(p, (0, .805, .035), (.062, .056, .062)), .012)
        elif cabelo == "chapeu":
            d = fundir(d, elipsoide(p, (0, .700, -.01), (.190, .018, .190)), .008)
            d = fundir(d, cilindro(p, .69, .815, .112, .100, .03), .012)
        elif cabelo == "cheio":
            for i in range(26):
                t = i / 25
                a = i * 2.39996
                raio = np.sqrt(1 - (1 - 1.5 * t) ** 2)
                d = fundir(d, elipsoide(p, (.120 * raio * np.sin(a), .675 + .125 * (1 - 1.5 * t), .035 + .110 * raio * np.cos(a)), (.050,) * 3), .008)
        return np.maximum(d, -p[..., 1])
    return forma


# Peças que o boneco veste. Quase todas ficam nas medidas da cabeça; o colar, nas do corpo.

def espelhar(p):
    return np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)


def cilindro(p, y0, y1, r0, r1, canto=.012):
    """Tronco de cone em pé, de quinas arredondadas."""
    t = np.clip((p[..., 1] - y0) / (y1 - y0), 0, 1)
    a = np.linalg.norm(p[..., [0, 2]], axis=-1) - (r0 + (r1 - r0) * t) + canto
    b = np.abs(p[..., 1] - (y0 + y1) / 2) - (y1 - y0) / 2 + canto
    return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - canto


def flor(p):
    d = elipsoide(p, (0, .020, 0), (.015, .012, .015))
    for volta, (n, raio, y, tam) in enumerate([(5, .018, .012, .017), (7, .034, .0, .021)]):
        for i in range(n):
            a = 2 * np.pi * (i + volta * .5) / n
            c = np.array([raio * np.cos(a), y, raio * np.sin(a)])
            d = np.minimum(d, elipsoide(p, c, (tam, .008, tam)) + .25 * 0)
    return d


# Roupa com espessura. Fica no corpo e segue a curva do tronco.

# nome: forma, caixa onde ela cabe, passo da escultura, máximo de faces e quem faz sombra nela.
PECAS = {
    "flor": (flor, (-.06, -.02, -.06), (.06, .04, .06), .004, 1500),
}

if __name__ == "__main__":
    for cabelo in ("liso", "coque", "chapeu", "cheio"):
        PECAS[f"vulto_{cabelo}"] = (vulto(cabelo), (-.33, -.06, -.33), (.33, .92, .33), .014, 1500)
    for nome in sys.argv[1:] or PECAS:
        esculpir(nome, *PECAS[nome])
