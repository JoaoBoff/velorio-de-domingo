"""Gera o boneco, o que ele veste e as pessoas da plateia (jogo/modelos/*.obj).

    pip install numpy scikit-image
    python3 arte/gerar.py            # tudo
    python3 arte/gerar.py cartola    # só algumas peças

O boneco é esculpido com formas simples que se fundem, como massinha. Ele olha para -Z,
com os pés em y = 0. Medidas em metros.
"""
import sys
from pathlib import Path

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


def corpo(p, festa=False):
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
    if festa:  # braços para cima, para quem ganha
        braco = capsula(q, (.165, .965, .01), (.30, 1.07, -.05), .056, .046)
        braco = fundir(braco, capsula(q, (.30, 1.07, -.05), (.275, 1.33, -.10), .046, .034), .03)
        braco = fundir(braco, elipsoide(q, (.272, 1.375, -.105), (.044, .052, .042)), .025)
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


def vulto(cabelo):
    """Alguém da plateia, visto só como volume. Fica cortado na altura do banco."""
    def forma(p):
        d = elipsoide(p, (0, .16, 0), (.225, .30, .15))
        d = fundir(d, elipsoide(p, (0, .34, 0), (.20, .10, .12)), .08)
        d = fundir(d, elipsoide(p, (0, .60, -.01), (.115, .145, .125)), .06)
        if cabelo == "coque":
            d = fundir(d, elipsoide(p, (0, .76, .04), (.075, .065, .075)), .03)
        elif cabelo == "chapeu":
            d = fundir(d, elipsoide(p, (0, .665, -.01), (.205, .028, .205)), .02)
            d = fundir(d, elipsoide(p, (0, .72, -.01), (.115, .085, .115)), .03)
        elif cabelo == "cheio":
            d = fundir(d, elipsoide(p, (0, .64, .03), (.18, .16, .165)), .05)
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


def rosca(p, c, raio, tubo, eixo):
    q = p - np.array(c, float)
    plano = [i for i in range(3) if i != eixo]
    return np.hypot(np.linalg.norm(q[..., plano], axis=-1) - raio, q[..., eixo]) - tubo


def touca(p, folga):
    return elipsoide(p, (0, .160, .004), (.132 + folga, .158 + folga, .138 + folga))


def cartola(p):
    aba = p.copy()
    aba[..., 1] -= 1.6 * p[..., 0] ** 2
    return fundir(elipsoide(aba, (0, .262, 0), (.215, .024, .20)), cilindro(p, .255, .475, .112, .128), .018)


def chapeu(p):
    aba = p.copy()
    aba[..., 1] -= 2.0 * p[..., 0] ** 2 - .5 * p[..., 2] ** 2
    copa = fundir(cilindro(p, .24, .385, .128, .108, .035), capsula(espelhar(p), (.045, .385, -.05), (.045, .385, .05), .038, .038), .02)
    return fundir(elipsoide(aba, (0, .245, 0), (.285, .025, .245)), copa, .02)


def capacete(p):
    copa = np.maximum(touca(p, .030), .195 - p[..., 1])
    return fundir(copa, rosca(p, (0, .205, .004), .158, .013, 1), .012)


def bone(p):
    copa = np.maximum(touca(p, .014), .205 - p[..., 1])
    aba = p.copy()
    aba[..., 1] += 2.2 * p[..., 0] ** 2
    return fundir(copa, elipsoide(aba, (0, .218, -.165), (.098, .013, .095)), .012)


def veu(p):
    casca = np.abs(elipsoide(p, (0, .13, .018), (.168, .215, .165))) - .009
    casca = np.maximum(casca, -.035 - p[..., 2] - .55 * (p[..., 1] - .1))
    casca = np.maximum(casca, -.055 - p[..., 1])
    return fundir(casca, cilindro(p, .295, .365, .098, .108, .02), .015)


def coroinha(p):
    """Cabelo só dos lados e atrás, de quem ficou careca."""
    d = np.maximum(touca(p, .018), np.abs(p[..., 1] - .145) - .062)
    return np.maximum(d, -.030 - p[..., 2])


def oculos(p):
    q = espelhar(p)
    d = rosca(q, (.050, .168, -.150), .034, .0065, 2)
    d = np.minimum(d, capsula(p, (-.018, .172, -.150), (.018, .172, -.150), .006, .006))
    return np.minimum(d, capsula(q, (.083, .172, -.148), (.136, .175, .0), .006, .006))


def bigode(p):
    q = espelhar(p)
    d = capsula(q, (.006, .104, -.138), (.050, .090, -.128), .017, .014)
    return fundir(d, capsula(q, (.050, .090, -.128), (.082, .108, -.112), .014, .006), .008)


def colar(p):
    d = None
    for i in range(18):
        a = 2 * np.pi * i / 18
        frente = .5 - .5 * np.cos(a)
        c = (.088 * np.sin(a) * (1 + .15 * frente), 1.052 - .075 * frente, .094 * np.cos(a) * (1 + .32 * frente))
        e = elipsoide(p, c, (.015,) * 3)
        d = e if d is None else np.minimum(d, e)
    return d


def flor(p):
    d = elipsoide(p, (0, .012, 0), (.020, .014, .020))
    for i in range(6):
        a = np.pi * i / 3
        d = fundir(d, elipsoide(p, (.030 * np.cos(a), .004, .030 * np.sin(a)), (.021, .011, .021)), .004)
    return d


def topete(p):
    """Cabelo de chefe: lambido para trás, com uma onda na frente."""
    cabelo = np.maximum(touca(p, .014), -elipsoide(p, (0, .100, -.135), (.140, .150, .130)))
    for x in (-.05, 0, .05):
        cabelo = fundir(cabelo, capsula(p, (x, .300, -.085), (x * 1.1, .325, .03), .030, .022), .014)
    return cabelo


def franja(p):
    """Cabelo de quem não dormiu, com pontas para todo lado."""
    d = np.maximum(touca(p, .016), -elipsoide(p, (0, .105, -.135), (.128, .125, .120)))
    for a, b in [((-.07, .29, -.06), (-.12, .36, -.09)), ((.02, .31, -.04), (.01, .40, -.06)), ((.08, .28, .0), (.15, .35, .02)),
                 ((-.04, .31, .05), (-.07, .39, .09)), ((.05, .28, .09), (.09, .33, .15)), ((.03, .29, -.10), (.055, .235, -.155)),
                 ((-.03, .29, -.10), (-.045, .240, -.155))]:
        d = fundir(d, capsula(p, a, b, .034, .007), .015)
    return d


def cabelao(p):
    d = np.maximum(elipsoide(p, (0, .20, .035), (.205, .215, .175)), -elipsoide(p, (0, .125, -.17), (.118, .135, .165)))
    for i in range(14):
        a = 2 * np.pi * i / 14
        c = (.185 * np.sin(a), .19 + .20 * np.cos(a), .03 + .03 * np.sin(3 * a))
        d = fundir(d, elipsoide(p, c, (.052,) * 3), .02)
    return np.maximum(d, -elipsoide(p, (0, .125, -.17), (.105, .125, .165)))


def lentes(p):
    """Óculos escuros."""
    q = espelhar(p)
    d = elipsoide(q, (.052, .166, -.143), (.044, .032, .014))
    d = np.minimum(d, capsula(p, (-.018, .175, -.148), (.018, .175, -.148), .007, .007))
    return np.minimum(d, capsula(q, (.088, .175, -.130), (.138, .175, .0), .007, .007))


def barba(p):
    q = espelhar(p)
    d = elipsoide(p, (0, .020, -.105), (.088, .080, .052))
    d = fundir(d, capsula(p, (0, .0, -.125), (.012, -.175, -.150), .060, .012), .04)
    d = fundir(d, capsula(q, (.085, .05, -.085), (.122, .17, -.01), .030, .012), .03)
    d = fundir(d, capsula(q, (.012, .098, -.136), (.060, .075, -.125), .020, .012), .012)
    return np.maximum(d, -elipsoide(p, (0, .070, -.160), (.030, .009, .030)))


def fone(p):
    """Microfone de palestra."""
    d = np.maximum(rosca(p, (0, .165, .01), .157, .010, 2), .165 - p[..., 1])
    d = np.minimum(d, elipsoide(p, (.150, .145, .006), (.022, .042, .036)))
    d = np.minimum(d, capsula(p, (.150, .125, -.01), (.060, .070, -.150), .006, .006))
    return np.minimum(d, elipsoide(p, (.050, .068, -.156), (.020, .016, .016)))


def mascara(p):
    q = espelhar(p)
    d = np.maximum(touca(p, .014), np.maximum(p[..., 2] + .01, np.abs(p[..., 1] - .125) - .105))
    d = fundir(d, capsula(p, (0, .080, -.12), (0, .065, -.195), .050, .044), .02)
    d = fundir(d, rosca(q, (.054, .172, -.142), .036, .011, 2), .006)
    return np.minimum(d, np.maximum(rosca(p, (0, .165, 0), .143, .010, 1), -p[..., 2] - .02))


def filtros(p):
    q = espelhar(p)
    d = capsula(q, (.050, .070, -.150), (.105, .045, -.185), .032, .034)
    return np.maximum(d, q[..., 0] - .118)


def cerebro(p):
    d = elipsoide(p, (0, .285, .005), (.092, .060, .095))
    ondas = .010 * np.sin(95 * p[..., 0] + 2.2 * np.sin(70 * p[..., 2])) * np.sin(60 * p[..., 2] + 1.0)
    return np.maximum(d + ondas, .012 - np.abs(p[..., 0]))


def casca(p):
    """A beirada do crânio aberto do zumbi."""
    return rosca(p, (0, .262, .004), .104, .017, 1) + .005 * np.sin(9 * np.arctan2(p[..., 0], p[..., 2]))


def aluminio(p):
    d = cilindro(p, .215, .470, .158, .016, .010)
    a = np.arctan2(p[..., 0], p[..., 2])
    d = d + .007 * np.sin(5 * a + 30 * p[..., 1]) + .004 * np.sin(11 * a - 45 * p[..., 1])
    return np.minimum(d, capsula(p, (0, .46, 0), (.03, .525, .01), .016, .012))


def charuto(p):
    return capsula(p, (.030, .075, -.125), (.062, .062, -.225), .013, .015)


def pa(p):
    """Pá do coveiro, atravessada nas costas."""
    d = capsula(p, (.20, .48, .20), (-.215, 1.24, .17), .017, .017)
    e = np.array([-.265, 1.33, .165])
    q = p - e
    u = np.array([-.48, .877, 0]); w = np.array([.877, .48, 0])
    a, b, c = q @ w, q @ u, q[..., 2] + 1.6 * (q @ w) ** 2
    folha = np.maximum(np.maximum(np.abs(a) - .082 + .30 * np.maximum(b, 0) ** 1.2, np.abs(b) - .115), np.abs(c) - .009)
    return d, folha


def panca(p):
    return elipsoide(p, (0, .715, -.085), (.185, .165, .150))


def toalha(p):
    d = None
    for a, b in [((.135, 1.055, .06), (.150, 1.045, -.055)), ((.150, 1.045, -.055), (.150, .84, -.165)), ((.135, 1.055, .06), (.135, .86, .150))]:
        q = p.copy()
        m = (a[0] + b[0]) / 2
        q[..., 0] = m + np.sign(q[..., 0] - m) * np.maximum(np.abs(q[..., 0] - m) - .035, 0)
        a2, b2 = (m, *a[1:]), (m, *b[1:])
        e = capsula(q, a2, b2, .014, .014)
        d = e if d is None else fundir(d, e, .01)
    return d


CAIXA = ((-.30, -.08, -.28), (.30, .52, .26))
PECAS = {
    "corpo": (corpo, (-.36, -.03, -.54), (.36, 1.24, .26), .021),
    "corpo_festa": (lambda p: corpo(p, True), (-.42, -.03, -.54), (.42, 1.48, .26), .021),
    "cabeca": (cabeca, (-.19, -.03, -.21), (.19, .36, .19), .0165),
    "cartola": (cartola, *CAIXA, .0125),
    "chapeu": (chapeu, (-.32, .18, -.28), (.32, .54, .28), .0125),
    "bone": (bone, *CAIXA, .014),
    "capacete": (capacete, *CAIXA, .014),
    "veu": (veu, *CAIXA, .013),
    "coroinha": (coroinha, *CAIXA, .015),
    "oculos": (oculos, (-.16, .10, -.18), (.16, .23, .03), .006),
    "bigode": (bigode, (-.11, .05, -.18), (.11, .14, -.08), .008),
    "topete": (topete, *CAIXA, .014),
    "franja": (franja, *CAIXA, .014),
    "cabelao": (cabelao, *CAIXA, .017),
    "lentes": (lentes, (-.16, .10, -.18), (.16, .23, .03), .008),
    "barba": (barba, (-.16, -.22, -.20), (.16, .22, .06), .014),
    "fone": (fone, (-.20, .03, -.19), (.20, .36, .07), .008),
    "mascara": (mascara, (-.19, -.02, -.27), (.19, .30, .19), .012),
    "filtros": (filtros, (-.15, -.01, -.24), (.15, .13, -.09), .012),
    "cerebro": (cerebro, (-.12, .20, -.12), (.12, .38, .13), .008),
    "casca": (casca, (-.15, .22, -.15), (.15, .31, .15), .011),
    "aluminio": (aluminio, *CAIXA, .014),
    "charuto": (charuto, (-.01, .03, -.26), (.10, .11, -.09), .008),
    "pa_cabo": (lambda p: pa(p)[0], (-.27, .42, .12), (.26, 1.30, .25), .011),
    "pa_folha": (lambda p: pa(p)[1], (-.42, 1.15, .08), (-.10, 1.50, .22), .008),
    "panca": (panca, (-.22, .52, -.27), (.22, .91, .10), .020),
    "toalha": (toalha, (.06, .78, -.22), (.24, 1.11, .21), .010),
    "colar": (colar, (-.14, .93, -.17), (.14, 1.09, .13), .009),
    "flor": (flor, (-.06, -.02, -.06), (.06, .04, .06), .010),
}

if __name__ == "__main__":
    for cabelo in ("liso", "coque", "chapeu", "cheio"):
        PECAS[f"vulto_{cabelo}"] = (vulto(cabelo), (-.33, -.06, -.33), (.33, .92, .33), .055)
    for nome in sys.argv[1:] or PECAS:
        esculpir(nome, *PECAS[nome])
