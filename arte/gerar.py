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


# Peças que o boneco veste. Quase todas ficam nas medidas da cabeça; o colar, nas do corpo.

def espelhar(p):
    return np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)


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
    for nome in sys.argv[1:] or PECAS:
        esculpir(nome, *PECAS[nome])
