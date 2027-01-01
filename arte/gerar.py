"""Gera o boneco, o que ele veste e as pessoas da plateia (jogo/modelos/*.obj).

    pip install numpy scikit-image fast-simplification
    python3 arte/gerar.py            # tudo
    python3 arte/gerar.py cartola    # só algumas peças

O boneco é esculpido com formas simples que se fundem, como massinha. Ele olha para -Z,
com os pés em y = 0. Medidas em metros.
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


def mao(q, aberta):
    """Palma, três dedos e o polegar. Fechada, segura as cartas; aberta, comemora."""
    if aberta:
        d = elipsoide(q, (.272, 1.365, -.105), (.038, .044, .026))
        for a, b in [((.248, 1.39, -.105), (.232, 1.447, -.112)), ((.272, 1.40, -.105), (.274, 1.465, -.112)), ((.296, 1.39, -.105), (.316, 1.443, -.112))]:
            d = fundir(d, capsula(q, a, b, .0165, .014), .010)
        return fundir(d, capsula(q, (.245, 1.36, -.11), (.205, 1.385, -.125), .016, .0135), .012)
    d = elipsoide(q, (.096, .940, -.352), (.036, .046, .036))
    for i in range(3):
        y = .918 + .027 * i
        d = fundir(d, capsula(q, (.112 - .004 * i, y, -.375), (.066, y + .008, -.413), .0165, .0135), .008)
    return fundir(d, capsula(q, (.085, .970, -.350), (.046, .998, -.368), .0165, .0135), .012)


def manga(q, a, b, ra, rb):
    """Antebraço com o punho da manga e umas dobras perto do cotovelo."""
    a, b = np.array(a), np.array(b)
    t = ((q - a) @ (b - a)) / ((b - a) @ (b - a))
    d = capsula(q, a, b, ra, rb)
    d = d - .0045 * np.sin(t * 34) * np.exp(-((t - .18) / .22) ** 2)
    return fundir(d, capsula(q, a + (b - a) * .74, a + (b - a) * .80, rb + .008, rb + .010), .008)


def tronco(p):
    q = espelhar(p)
    d = capsula(p, (0, .60, .02), (0, .93, .01), .185, .125)
    d = fundir(d, elipsoide(p, (0, .66, -.05), (.17, .17, .16)), .08)
    d = fundir(d, capsula(q, (0, .99, .01), (.13, .975, .01), .07, .066), .07)
    d = fundir(d, capsula(p, (0, 1.0, .01), (0, 1.13, -.005), .058, .05), .04)
    # Dobras do pano na cintura, tortas de propósito.
    dobra = np.sin(p[..., 1] * 95 + 5 * np.sin(p[..., 0] * 9) + 3 * p[..., 2])
    return d - .0035 * dobra * np.exp(-((p[..., 1] - .72) / .075) ** 2)


def corpo(p, festa=False):
    q = espelhar(p)
    d = tronco(p)
    if festa:  # braços para cima, para quem ganha
        braco = capsula(q, (.165, .965, .01), (.30, 1.07, -.05), .058, .048)
        braco = fundir(braco, manga(q, (.30, 1.07, -.05), (.275, 1.33, -.10), .048, .034), .03)
    else:
        braco = capsula(q, (.165, .965, .01), (.255, .80, -.10), .058, .048)
        braco = fundir(braco, manga(q, (.255, .80, -.10), (.105, .925, -.32), .048, .034), .03)
    braco = fundir(braco, mao(q, festa), .010)
    d = fundir(d, braco, .035)
    perna = capsula(q, (.09, .54, .02), (.125, .55, -.33), .092, .068)
    perna = fundir(perna, capsula(q, (.125, .54, -.34), (.125, .08, -.33), .062, .042), .04)
    perna = fundir(perna, elipsoide(q, (.128, .04, -.39), (.052, .042, .105)), .025)
    return fundir(d, perna, .05)


def cabeca(p):
    q = espelhar(p)
    d = elipsoide(p, (0, .160, .002), (.131, .155, .137))
    d = fundir(d, elipsoide(p, (0, .078, -.030), (.096, .074, .092)), .05)
    # Maçãs do rosto, nariz de batata e orelhas com dobra.
    d = fundir(d, elipsoide(q, (.062, .108, -.100), (.036, .030, .026)), .03)
    d = fundir(d, elipsoide(p, (0, .134, -.150), (.027, .027, .031)), .012)
    d = fundir(d, elipsoide(q, (.136, .140, .008), (.016, .036, .027)), .010)
    return -fundir(-d, elipsoide(q, (.150, .143, -.003), (.010, .020, .013)), .006)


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


def fios(p, quantos, fundo, torto=0.):
    """Sulcos de cabelo penteado, do alto da cabeça para baixo."""
    a = np.arctan2(p[..., 0], -p[..., 2] - .01)
    return fundo * np.abs(np.sin(a * quantos + torto * np.sin(p[..., 1] * 38)))


def frente_do_tronco(x, y):
    """O z da superfície do peito, para pregar botões e gravata."""
    z = np.linspace(-.28, 0, 600)
    d = tronco(np.stack([np.full_like(z, x), np.full_like(z, y), z], -1))
    return z[np.argmax(d < 0)]


def costurar(p, altura, regiao, canto=.006):
    """Pano por cima do tronco, com a mesma curva dele: `regiao` é negativa onde há pano."""
    return -fundir(-(tronco(p) - altura), -np.maximum(regiao, p[..., 2] - .2), canto)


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
    copa = cilindro(p, .255, .485, .110, .132, .010)
    copa = copa + .004 * np.sin(p[..., 1] * 60 + 4 * np.arctan2(p[..., 0], p[..., 2]))  # já foi sentada
    return fundir(elipsoide(aba, (0, .262, 0), (.215, .019, .200)), copa, .012)


def fita(p):
    return cilindro(p, .272, .318, .119, .1225, .004)


def chapeu(p):
    aba = p.copy()
    aba[..., 1] -= 2.0 * p[..., 0] ** 2 - .5 * p[..., 2] ** 2
    copa = cilindro(p, .24, .400, .128, .106, .035)
    copa = -fundir(-copa, capsula(p, (0, .415, -.09), (0, .410, .09), .034, .026), .03)
    copa = -fundir(-copa, elipsoide(espelhar(p), (.120, .385, -.070), (.030, .045, .040)), .025)
    return fundir(elipsoide(aba, (0, .245, 0), (.285, .017, .245)), copa, .014)


def fita_chapeu(p):
    return cilindro(p, .262, .290, .133, .129, .004)


def capacete(p):
    copa = np.maximum(touca(p, .032), .195 - p[..., 1])
    d = fundir(copa, rosca(p, (0, .202, .004), .164, .012, 1), .010)
    d = fundir(d, rosca(p, (0, .225, .004), .158, .010, 1), .004)
    return d


def bone(p):
    copa = np.maximum(touca(p, .016), .205 - p[..., 1])
    a = np.arctan2(p[..., 0], p[..., 2])
    copa = copa + .0035 * np.exp(-(np.sin(a * 3) / .10) ** 2)  # costuras dos gomos
    copa = fundir(copa, elipsoide(p, (0, .337, .004), (.016, .009, .016)), .004)
    aba = p.copy()
    aba[..., 1] += 2.2 * p[..., 0] ** 2
    return fundir(copa, elipsoide(aba, (0, .216, -.170), (.102, .010, .098)), .008)


def veu(p):
    a = np.arctan2(p[..., 0], p[..., 2])
    prega = .007 * np.sin(a * 13) * np.clip((.30 - p[..., 1]) / .2, 0, 1)
    casca = np.abs(elipsoide(p, (0, .13, .018), (.168, .215, .165)) + prega) - .008
    casca = np.maximum(casca, -.035 - p[..., 2] - .55 * (p[..., 1] - .1))
    casca = np.maximum(casca, -.065 - p[..., 1] + .010 * np.cos(a * 13))
    return fundir(casca, cilindro(p, .295, .365, .098, .112, .015), .012)


def coroinha(p):
    """Cabelo só dos lados e atrás, de quem ficou careca."""
    d = None
    for i in range(17):
        a = np.pi * (-.60 + 1.20 * i / 16)
        for y, tam in ((.185, .026), (.140, .032), (.095, .027)):
            e = elipsoide(p, (.128 * np.sin(a), y, .004 + .134 * np.cos(a)), (tam, tam * 1.1, tam))
            d = e if d is None else fundir(d, e, .010)
    return d + .002 * np.sin(p[..., 1] * 330 + 40 * p[..., 0])


def aureola(p):
    """Santidade de arame: o aro fica torto, e a haste aparece."""
    q = p.copy()
    q[..., 1] -= .16 * p[..., 0]
    d = rosca(q, (0, .415, .01), .098, .0105, 1)
    return np.minimum(d, np.minimum(capsula(p, (.0, .10, .150), (.0, .30, .175), .0055, .0055), capsula(p, (0, .30, .175), (0, .415, .108), .0055, .0055)))


def oculos(p):
    q = espelhar(p)
    d = rosca(q, (.050, .168, -.150), .034, .0065, 2)
    d = np.minimum(d, capsula(p, (-.018, .172, -.150), (.018, .172, -.150), .006, .006))
    return np.minimum(d, capsula(q, (.083, .172, -.148), (.136, .175, .0), .006, .006))


def bigode(p):
    q = espelhar(p)
    d = capsula(q, (.008, .104, -.146), (.050, .090, -.132), .020, .017)
    d = fundir(d, capsula(q, (.050, .090, -.132), (.088, .114, -.112), .016, .005), .008)
    return d + .0025 * np.sin(q[..., 0] * 330 + p[..., 1] * 260)


def sobrancelha(p):
    """Uma só, no meio. Cada boneco põe duas, na altura e na inclinação dele."""
    d = capsula(p, (-.024, 0, 0), (.004, .006, -.003), .0075, .0095)
    d = fundir(d, capsula(p, (.004, .006, -.003), (.027, -.002, .004), .0095, .0055), .004)
    return d + .0012 * np.sin(p[..., 0] * 520 + p[..., 1] * 300)


def colar(p):
    d = None
    for i in range(18):
        a = 2 * np.pi * i / 18
        frente = .5 - .5 * np.cos(a)
        c = (.088 * np.sin(a) * (1 + .15 * frente), 1.052 - .075 * frente, .094 * np.cos(a) * (1 + .32 * frente))
        if frente > .5:  # na frente, as contas descansam no peito
            c = (c[0], c[1], frente_do_tronco(c[0], c[1]) - .006)
        e = elipsoide(p, c, (.0145,) * 3)
        d = e if d is None else np.minimum(d, e)
    return d


def flor(p):
    d = elipsoide(p, (0, .020, 0), (.015, .012, .015))
    for volta, (n, raio, y, tam) in enumerate([(5, .018, .012, .017), (7, .034, .0, .021)]):
        for i in range(n):
            a = 2 * np.pi * (i + volta * .5) / n
            c = np.array([raio * np.cos(a), y, raio * np.sin(a)])
            d = np.minimum(d, elipsoide(p, c, (tam, .008, tam)) + .25 * 0)
    return d


def nuca(d, p):
    """Corta o cabelo na altura da orelha, mais comprido atrás."""
    return -fundir(-d, p[..., 1] - .085 + .42 * p[..., 2], .008)


def topete(p):
    """Cabelo de chefe: lambido para trás, com uma onda na frente."""
    cabelo = np.maximum(touca(p, .016), -elipsoide(p, (0, .100, -.135), (.136, .150, .130)))
    cabelo = nuca(cabelo, p)
    for x in (-.066, -.022, .022, .066):
        cabelo = fundir(cabelo, capsula(p, (x, .292 - 1.5 * x * x, -.098), (x * 1.1, .330 - 3 * x * x, .02), .030, .020), .006)
    return cabelo + .0028 * np.sin(p[..., 0] * 210) * np.clip((p[..., 1] - .16) * 8, 0, 1)


def franja(p):
    """Cabelo de quem não dormiu, com pontas para todo lado."""
    d = np.maximum(touca(p, .018), -elipsoide(p, (0, .100, -.135), (.128, .120, .120)))
    d = nuca(d, p)
    sorte = np.random.default_rng(4)
    for i in range(30):
        t = (i + .5) / 30
        a = i * 2.39996
        y = 1 - .95 * t
        u = np.array([np.sqrt(1 - y * y) * np.sin(a), y, np.sqrt(1 - y * y) * np.cos(a)])
        if (u[2] < -.55 and y < .55) or y < .05 - .3 * u[2]:
            continue
        raiz = np.array([0, .160, .004]) + u * np.array([.128, .150, .132])
        ponta = raiz + (u + sorte.uniform(-.55, .55, 3)) * sorte.uniform(.050, .085)
        d = fundir(d, capsula(p, raiz, ponta, .027, .004), .010)
    for x in (-.07, -.03, .015, .055):
        d = fundir(d, capsula(p, (x, .285, -.100), (x + .018, .222, -.146), .022, .004), .006)
    return d


def cabelao(p):
    oco = elipsoide(p, (0, .118, -.17), (.108, .130, .165))
    d = np.maximum(elipsoide(p, (0, .20, .035), (.185, .195, .155)), -oco)
    for i in range(90):
        y = 1 - 2 * (i + .5) / 90
        a = i * 2.39996
        u = np.array([np.sqrt(1 - y * y) * np.sin(a), y, np.sqrt(1 - y * y) * np.cos(a)])
        c = np.array([0, .20, .035]) + u * np.array([.192, .205, .160])
        if c[2] < -.045 and abs(c[0]) < .115 and c[1] < .275:
            continue
        d = fundir(d, elipsoide(p, c, (.036,) * 3), .005)
    return d


def brincos(p):
    return rosca(espelhar(p), (.142, .062, .004), .032, .0065, 0)


def lentes(p):
    """Óculos escuros."""
    q = espelhar(p)
    d = elipsoide(q, (.052, .166, -.143), (.044, .032, .014))
    d = np.minimum(d, capsula(p, (-.018, .175, -.148), (.018, .175, -.148), .007, .007))
    return np.minimum(d, capsula(q, (.088, .175, -.130), (.138, .175, .0), .007, .007))


def barba(p):
    q = espelhar(p)
    d = elipsoide(p, (0, .020, -.105), (.092, .080, .054))
    for x, y, z in ((0, -.185, -.150), (.032, -.150, -.140), (.060, -.100, -.125), (.085, -.045, -.105)):
        d = fundir(d, capsula(q, (x * .8, .02, -.115), (x, y, z), .036, .006), .012)
    d = fundir(d, capsula(q, (.088, .05, -.085), (.124, .17, -.01), .030, .012), .02)
    d = fundir(d, capsula(q, (.012, .100, -.146), (.066, .072, -.128), .021, .010), .008)
    d = d + .0035 * np.sin(p[..., 0] * 190 + 2 * np.sin(p[..., 1] * 30))
    return np.maximum(d, -elipsoide(p, (0, .068, -.165), (.026, .009, .030)))


def fone(p):
    """Microfone de palestra."""
    d = np.maximum(rosca(p, (0, .165, .01), .157, .010, 2), .165 - p[..., 1])
    d = np.minimum(d, elipsoide(p, (.150, .145, .006), (.022, .042, .036)))
    d = np.minimum(d, capsula(p, (.150, .125, -.01), (.060, .070, -.150), .006, .006))
    return np.minimum(d, elipsoide(p, (.050, .068, -.156), (.020, .016, .016)))


def mascara(p):
    q = espelhar(p)
    d = np.maximum(touca(p, .020), np.maximum(p[..., 2] + .005, np.abs(p[..., 1] - .110) - .125))
    d = fundir(d, elipsoide(p, (0, .085, -.120), (.085, .085, .062)), .02)
    d = fundir(d, capsula(p, (0, .085, -.13), (0, .070, -.205), .052, .046), .02)
    d = fundir(d, elipsoide(p, (0, .130, -.155), (.036, .036, .038)), .02)
    d = fundir(d, rosca(q, (.054, .172, -.150), .038, .012, 2), .006)
    return np.minimum(d, np.maximum(rosca(p, (0, .165, 0), .147, .011, 1), -p[..., 2] - .02))


def vidros(p):
    return elipsoide(espelhar(p), (.054, .172, -.146), (.037, .037, .014))


def filtros(p):
    q = espelhar(p)
    d = capsula(q, (.050, .070, -.150), (.105, .045, -.185), .032, .034)
    return np.maximum(d, q[..., 0] - .118)


def cerebro(p):
    d = elipsoide(p, (0, .285, .005), (.096, .066, .099))
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ondas = np.sin(62 * np.abs(x) + 2.6 * np.sin(48 * z + 1) + 20 * y) + .7 * np.sin(55 * z + 2.4 * np.sin(50 * np.abs(x)))
    return np.maximum(d + .0065 * np.abs(ondas) ** .7, .007 - np.abs(x))


def casca(p):
    """A beirada do crânio aberto do zumbi."""
    return rosca(p, (0, .262, .004), .104, .017, 1) + .005 * np.sin(9 * np.arctan2(p[..., 0], p[..., 2]))


def aluminio(p):
    d = cilindro(p, .215, .470, .160, .014, .004)
    a = np.arctan2(p[..., 0], p[..., 2])
    y = p[..., 1]
    # Amassado em facetas, não em ondas.
    dobra = np.abs((a * 2.1 + 9 * y) % 1 - .5) + np.abs((a * 1.3 - 14 * y + .3) % 1 - .5) + np.abs((a * 3.3 + 23 * y) % 1 - .5) * .5
    d = d * .8 + .016 * (dobra - .6)
    return np.minimum(d, capsula(p, (0, .46, 0), (.03, .530, .01), .014, .010))


def charuto(p):
    return capsula(p, (.030, .075, -.125), (.062, .062, -.225), .013, .015)


def pa(p):
    """Pá do coveiro, atravessada nas costas."""
    d = capsula(p, (.20, .48, .20), (-.215, 1.24, .17), .017, .017)
    q = p - np.array([-.265, 1.33, .165])
    u = np.array([-.48, .877, 0]); w = np.array([.877, .48, 0])
    a, b, c = q @ w, q @ u, q[..., 2] + 1.6 * (q @ w) ** 2
    contorno = np.maximum(np.abs(a) - .082 + .30 * np.maximum(b, 0) ** 1.2, np.abs(b) - .115)
    folha = -fundir(-contorno, -(np.abs(c) - .011), .008)
    return d, fundir(folha, capsula(np.stack([a, b, c], -1), (0, -.13, 0), (0, .02, 0), .021, .010), .012)


def panca(p):
    return fundir(tronco(p) - .004, elipsoide(p, (0, .715, -.085), (.185, .165, .150)), .05)


# Roupa com espessura. Fica no corpo e segue a curva do tronco.

def lapela(p):
    x, y = np.abs(p[..., 0]), p[..., 1]
    abre = (y - .74) * .36
    larga = np.where(y < .945, .010 + .30 * np.clip(y - .76, 0, 1), .034 + .25 * np.clip(y - .945, 0, 1))
    frente = np.maximum(np.maximum(abre - x, x - abre - larga), np.maximum(.745 - y, p[..., 2] + .0))
    gola = np.maximum(np.abs(y - 1.030 - .10 * p[..., 2]) - .028, np.hypot(p[..., 0], p[..., 2]) - .125)
    gola = np.maximum(gola, -p[..., 2] - .02)
    return costurar(p, .012, np.minimum(frente, gola), .005)


def colarinho(p):
    """Gola de camisa com duas pontas."""
    q = espelhar(p)
    d = rosca(p, (0, 1.052, .002), .078, .0, 1) - .0135
    z = frente_do_tronco(.045, .995)
    for x in (.030, .048):
        d = fundir(d, capsula(q, (x, 1.045, -.066), (.050, .992, z - .004), .012, .006), .008)
    return -fundir(-d, -(np.abs(p[..., 1] - 1.030) - .040), .004)


def gravata(p):
    x, y = np.abs(p[..., 0]), p[..., 1]
    pano = costurar(p, .010, np.maximum(x - .012 - .022 * np.clip((1.0 - y) / .2, 0, 1), np.maximum(.800 - y - 0 * x + .9 * x, y - 1.005)), .006)
    z = frente_do_tronco(0, 1.018)
    return fundir(pano, elipsoide(p, (0, 1.018, z - .006), (.021, .019, .014)), .004)


def botoes(p):
    d = None
    for y in (.80, .865, .93, .990):
        e = elipsoide(p, (0, y, frente_do_tronco(0, y) - .002), (.0115, .0115, .0065))
        d = e if d is None else np.minimum(d, e)
    return d


def bolso(p):
    x, y = p[..., 0], p[..., 1]
    return costurar(p, .008, np.maximum(np.abs(x - .092) - .030, np.maximum(np.abs(y - .885) - .034, p[..., 2])), .005)


def lenco(p):
    """O que sai do bolso: lenço do chefe, canetas do estagiário."""
    z = frente_do_tronco(.092, .925)
    d = None
    for x, y in ((.076, .938), (.092, .950), (.108, .936)):
        e = capsula(p, (x, .905, z - .002), (x, y, z - .006), .0085, .005)
        d = e if d is None else np.minimum(d, e)
    return d


def cracha(p):
    z = frente_do_tronco(0, .80) - .010
    e = np.abs(p - np.array([0, .790, z])) - np.array([.040, .050, .001])
    return np.linalg.norm(np.maximum(e, 0), axis=-1) + np.minimum(e.max(-1), 0) - .006


def foto(p):
    """A foto e o nome no crachá."""
    z = frente_do_tronco(0, .80) - .017
    d = np.minimum(elipsoide(p, (0, .815, z), (.013, .015, .004)), elipsoide(p, (0, .789, z), (.022, .013, .004)))
    return np.minimum(d, capsula(p, (-.024, .760, z), (.024, .760, z), .004, .004))


def cordao(p):
    x, y = np.abs(p[..., 0]), p[..., 1]
    return costurar(p, .008, np.maximum(np.abs(x - (y - .83) * .36) - .007, np.maximum(.835 - y, p[..., 2] - .03)), .004)


def boa(p):
    """Estola de plumas da diva."""
    d = None
    sorte = np.random.default_rng(2)
    for i in range(46):
        a = 2 * np.pi * i / 46
        frente = (.5 - .5 * np.cos(a)) ** 2
        c = np.array([.142 * np.sin(a), 1.035 - .080 * frente, .118 * np.cos(a) - .030 * frente]) + sorte.uniform(-.012, .012, 3)
        e = elipsoide(p, c, (sorte.uniform(.022, .032),) * 3)
        d = e if d is None else fundir(d, e, .003)
    return d + .003 * np.sin(p[..., 0] * 240) * np.sin(p[..., 1] * 230) * np.sin(p[..., 2] * 235)


def violao(p):
    """Atravessado nas costas do sertanejo. Devolve caixa, braço."""
    a, b = np.array([.13, .62, .185]), np.array([-.27, 1.36, .165])
    u = (b - a) / np.linalg.norm(b - a)
    w = np.array([u[1], -u[0], 0])
    q = p - a
    x, y, z = q @ w, q @ u, q[..., 2]
    plano = fundir(np.hypot(x, y) - .135, np.hypot(x, y - .175) - .098, .05)
    caixa = -fundir(-plano, -(np.abs(z) - .034), .012)
    cabo = np.maximum(np.maximum(np.abs(x) - .019, np.abs(z + .034) - .012), np.maximum(.20 - y, y - .76))
    mao_ = np.maximum(np.maximum(np.abs(x) - .034, np.abs(z + .030) - .011), np.abs(y - .80) - .060)
    d = fundir(cabo, mao_, .008)
    for k in (-1, 1):
        for j in range(3):
            d = np.minimum(d, np.linalg.norm(np.stack([x - k * .044, y - .765 - j * .034, z + .030], -1), axis=-1) - .012)
    return caixa, d


def mochila(p):
    """Mochila do sobrevivente, com as alças na frente."""
    e = np.abs(p - np.array([0, .84, .185])) - np.array([.120, .150, .045])
    d = np.linalg.norm(np.maximum(e, 0), axis=-1) + np.minimum(e.max(-1), 0) - .030
    x = np.abs(p[..., 0])
    return np.minimum(d, costurar(p, .012, np.maximum(np.abs(x - .098) - .018, .74 - p[..., 1]), .005))


def rolo(p):
    """O bem mais valioso do fim do mundo: papel higiênico."""
    q = p - np.array([0, 1.090, .190])
    r = np.hypot(q[..., 1], q[..., 2])
    return -fundir(-np.maximum(np.maximum(r - .062, np.abs(q[..., 0]) - .060), .020 - r), -(np.abs(q[..., 0]) - .060), .004)


def palito(p):
    return capsula(p, (.022, .078, -.135), (.060, .070, -.215), .0042, .0025)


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


CAIXA = ((-.30, -.08, -.28), (.30, .56, .28))
TORSO = ((-.20, .70, -.27), (.20, 1.12, .17))


def cabeca_no_corpo(p):
    return cabeca(p - np.array([0, 1.09, -.01]))


def corpo_na_cabeca(p):
    return tronco(p + np.array([0, 1.09, -.01]))


# nome: forma, caixa onde ela cabe, passo da escultura, máximo de faces e quem faz sombra nela.
NA_CABECA = (cabeca,)
NO_CORPO = (corpo, cabeca_no_corpo)
PECAS = {
    "corpo": (corpo, (-.36, -.03, -.54), (.36, 1.24, .26), .009, 11000, (cabeca_no_corpo,)),
    "corpo_festa": (lambda p: corpo(p, True), (-.42, -.03, -.54), (.42, 1.52, .26), .009, 11000, (cabeca_no_corpo,)),
    "cabeca": (cabeca, (-.19, -.03, -.22), (.19, .36, .19), .006, 5000, (corpo_na_cabeca,)),
    "cartola": (cartola, *CAIXA, .0055, 4500, NA_CABECA),
    "fita": (fita, *CAIXA, .006, 1200),
    "chapeu": (chapeu, (-.32, .18, -.28), (.32, .56, .28), .005, 6000, NA_CABECA),
    "fita_chapeu": (fita_chapeu, *CAIXA, .006, 1200),
    "bone": (bone, *CAIXA, .005, 4500, NA_CABECA),
    "capacete": (capacete, *CAIXA, .007, 3500, NA_CABECA),
    "veu": (veu, *CAIXA, .0065, 5000, NA_CABECA),
    "coroinha": (coroinha, *CAIXA, .0065, 3000, NA_CABECA),
    "aureola": (aureola, (-.13, .08, -.12), (.13, .46, .20), .0035, 2500),
    "oculos": (oculos, (-.16, .10, -.18), (.16, .23, .03), .0035, 3000),
    "bigode": (bigode, (-.12, .05, -.19), (.12, .14, -.08), .0035, 1800, NA_CABECA),
    "sobrancelha": (sobrancelha, (-.04, -.02, -.02), (.04, .02, .02), .0025, 500),
    "topete": (topete, *CAIXA, .0065, 4000, NA_CABECA),
    "franja": (franja, *CAIXA, .0065, 5000, NA_CABECA),
    "cabelao": (cabelao, *CAIXA, .0075, 8000, NA_CABECA),
    "brincos": (brincos, (-.16, .01, -.05), (.16, .11, .06), .0035, 1600),
    "lentes": (lentes, (-.16, .10, -.18), (.16, .23, .03), .0035, 2200),
    "barba": (barba, (-.17, -.22, -.21), (.17, .22, .06), .0055, 5000, NA_CABECA),
    "fone": (fone, (-.20, .03, -.19), (.20, .36, .07), .0045, 2600),
    "mascara": (mascara, (-.19, -.02, -.27), (.19, .30, .19), .0055, 4000, NA_CABECA),
    "vidros": (vidros, (-.11, .12, -.18), (.11, .23, -.11), .004, 900),
    "filtros": (filtros, (-.15, -.01, -.24), (.15, .13, -.09), .005, 1500, (mascara,)),
    "cerebro": (cerebro, (-.12, .20, -.12), (.12, .38, .13), .0045, 5000),
    "casca": (casca, (-.15, .22, -.15), (.15, .31, .15), .006, 2000, (cerebro,)),
    "aluminio": (aluminio, *CAIXA, .006, 3500, NA_CABECA),
    "charuto": (charuto, (-.01, .03, -.26), (.10, .11, -.09), .0045, 600),
    "palito": (palito, (-.01, .05, -.23), (.08, .10, -.12), .002, 300),
    "pa_cabo": (lambda p: pa(p)[0], (-.27, .42, .12), (.26, 1.30, .25), .007, 600),
    "pa_folha": (lambda p: pa(p)[1], (-.42, 1.15, .08), (-.10, 1.50, .22), .004, 2200),
    "violao_caixa": (lambda p: violao(p)[0], (-.25, .45, .12), (.32, 1.05, .25), .007, 2500),
    "violao_braco": (lambda p: violao(p)[1], (-.42, .74, .08), (.12, 1.50, .22), .0045, 2200),
    "mochila": (mochila, (-.20, .62, -.20), (.20, 1.14, .30), .008, 3500, (corpo,)),
    "rolo": (rolo, (-.08, 1.01, .11), (.08, 1.17, .27), .005, 1200, (mochila,)),
    "panca": (panca, (-.22, .52, -.27), (.22, .91, .12), .009, 3000, (corpo,)),
    "toalha": (toalha, (.06, .78, -.22), (.24, 1.11, .21), .006, 2000, (corpo,)),
    "lapela": (lapela, *TORSO, .005, 4000, NO_CORPO),
    "colarinho": (colarinho, *TORSO, .005, 2200, NO_CORPO),
    "gravata": (gravata, *TORSO, .005, 1500, NO_CORPO),
    "botoes": (botoes, *TORSO, .003, 1000, (corpo,)),
    "bolso": (bolso, *TORSO, .005, 800, (corpo,)),
    "lenco": (lenco, (.06, .88, -.20), (.13, .97, -.05), .003, 700),
    "cracha": (cracha, *TORSO, .004, 800, (corpo,)),
    "foto": (foto, (-.04, .74, -.22), (.04, .84, -.12), .0025, 700),
    "cordao": (cordao, *TORSO, .0045, 1800, (corpo,)),
    "boa": (boa, (-.22, .88, -.22), (.22, 1.12, .19), .0065, 7000, NO_CORPO),
    "colar": (colar, (-.14, .93, -.17), (.14, 1.09, .13), .005, 4500, NO_CORPO),
    "flor": (flor, (-.06, -.02, -.06), (.06, .04, .06), .004, 1500),
}

if __name__ == "__main__":
    for cabelo in ("liso", "coque", "chapeu", "cheio"):
        PECAS[f"vulto_{cabelo}"] = (vulto(cabelo), (-.33, -.06, -.33), (.33, .92, .33), .014, 1500)
    for nome in sys.argv[1:] or PECAS:
        esculpir(nome, *PECAS[nome])
