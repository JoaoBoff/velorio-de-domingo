"""Os 12 personagens da mesa refeitos em mamulengo, mais o Seu Adalberto.

Uso: blender --background --factory-startup --python elenco.py -- coveiro viuva ...
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403


# ================================================================ estampas e adereços
def imagem(nome, rgb):
    size = rgb.shape[0]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = rgb
    im = bpy.data.images.new(nome, size, size, alpha=True)
    im.pixels.foreach_set(rgba.ravel())
    im.pack()
    return im


def cor(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def grade(size):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    return xx, yy


def xadrez(base, faixa, fio, size=512, n=4):
    img = np.empty((size, size, 3), np.float32)
    img[:] = cor(base)
    for c in grade(size):
        m = (c * n) % 1 < .42
        img[m] = img[m] * .45 + cor(faixa) * .55
        img[np.abs((c * n) % 1 - .72) < .035] = cor(fio)
    return image_cloth('xadrez', imagem('xadrez', img), scale=1.5)


def camuflado(size=512, seed=3):
    rng = np.random.default_rng(seed)

    def ruido(celulas):
        g = rng.random((celulas, celulas))
        xx, yy = grade(size)
        x, y = xx * celulas, yy * celulas
        i, j = x.astype(int), y.astype(int)
        fx, fy = x - i, y - j
        a = g[j % celulas, i % celulas] * (1 - fx) + g[j % celulas, (i + 1) % celulas] * fx
        b = g[(j + 1) % celulas, i % celulas] * (1 - fx) + g[(j + 1) % celulas, (i + 1) % celulas] * fx
        return a * (1 - fy) + b * fy

    img = np.empty((size, size, 3), np.float32)
    img[:] = cor('#6b6b35')
    img[ruido(6) + .4 * ruido(17) > .82] = cor('#3f4a26')
    img[ruido(7) + .4 * ruido(19) > .90] = cor('#8a7a48')
    img[ruido(8) + .4 * ruido(23) > .96] = cor('#262517')
    return image_cloth('camuflado', imagem('camuflado', img), scale=1.2)


def oncinha(size=512, seed=8):
    rnd = random.Random(seed)
    img = np.empty((size, size, 3), np.float32)
    img[:] = cor('#d9a14e')
    xx, yy = grade(size)
    for _ in range(90):
        cx, cy, r = rnd.random(), rnd.random(), rnd.uniform(.028, .048)
        dx, dy = (xx - cx + .5) % 1 - .5, (yy - cy + .5) % 1 - .5
        d = np.sqrt(dx * dx + dy * dy)
        img[d < r * .55] = cor('#9a5a24')
        img[(d > r * .62) & (d < r) & (np.sin(np.arctan2(dy, dx) * 3 + cx * 9) > -.35)] = cor('#2a160c')
    return image_cloth('oncinha', imagem('oncinha', img), scale=2.2)


def estampa(nome, fundo, petalas, seed, scale=1.05):
    return image_cloth(nome, chita(nome, fundo, petalas, size=768, seed=seed), scale=scale)


def contas(caminho, raio, mat, passo=1.9):
    """Colar ou terço: bolinhas ao longo de um caminho."""
    P = [V(p) for p in caminho]
    m = len(P) - 1
    dense = [catmull(P, m * i / (m * 60)) for i in range(m * 60 + 1)]
    acc = raio * passo
    for a, b in zip(dense, dense[1:]):
        acc += (b - a).length
        if acc >= raio * passo:
            acc = 0
            ellipsoid('conta', b, (raio,) * 3, mat, seg=12, rings=8)


def tira(caminho, larg, mat, esp=.035, eixo=(1, 0, 0), steps=16):
    """Faixa de pano que segue um caminho: toalha, estola, alça."""
    P = [V(p) for p in caminho]
    m = len(P) - 1
    lado = V(eixo).normalized() * larg / 2
    rows = [[catmull(P, m * i / (m * steps)) + lado * k for k in (-1, -.5, 0, .5, 1)] for i in range(m * steps + 1)]
    verts = [v for r in rows for v in r]
    faces = [(i * 5 + k, i * 5 + k + 1, (i + 1) * 5 + k + 1, (i + 1) * 5 + k)
             for i in range(len(rows) - 1) for k in range(4)]
    o = mesh_obj('tira', verts, faces, mat)
    m_ = o.modifiers.new('e', 'SOLIDIFY')
    m_.thickness, m_.offset = esp, 0
    evaluate(o)
    shade(o.data, True, 45)
    return o


def faixa_tronco(corpo, z0, z1, mat, folga=.018, seg=120, linhas=24):
    """Camada de roupa por cima do tronco, entre duas alturas."""
    sec = TRONCOS[corpo.forma]
    u0, u1 = (float(np.interp(z, [s[0] for s in sec], range(len(sec)))) for z in (z0, z1))
    verts = []
    for i in range(linhas + 1):
        for j in range(seg):
            p = corpo.loft.at(u0 + (u1 - u0) * i / linhas, 2 * PI * j / seg)
            verts.append(p + V((p.x, p.y, 0)).normalized() * folga)
    faces = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j)
             for i in range(linhas) for j in range(seg)]
    return mesh_obj('faixa', verts, faces, mat)


def pele(c, lascas=.75):
    return painted_wood('pele', c, chips=lascas)


def tinta(nome, c, lascas=.7, brilho=.38):
    return painted_wood(nome, c, chips=lascas, rough=brilho)


def pano(nome, c, trama=70.0, brilho=.3, manchado=.22):
    return fabric(nome, c, weave=trama, sheen=brilho, mottled=manchado)


def pontilhar(rosto_surf, peca, centro_x, z, larg, alt, mat, n=46, seed=1):
    """Barba por fazer."""
    rnd = random.Random(seed)
    with pintura(peca):
        for _ in range(n):
            x, dz = centro_x + rnd.uniform(-larg, larg), rnd.uniform(-alt, alt)
            decal(rosto_surf, disc(x, z + dz, .008, .008), mat, .006, 'pelo', rings=2, seg=8)


# ================================================================ 1. coveiro
def coveiro():
    skin = pele('#c9a98c', .9)
    sombra = tinta('olheira', '#85657a', .4)
    cabelo = tinta('cabelo', '#6f675f', .6)
    terno = pano('terno', '#4b3a2b', 55, .2, .3)
    r = Rosto('longa', skin, zc=1.86, boca=-.44, larg=.36, abertura=.085, semente=11)
    r.orelhas(tam=1.15, z=-.03)
    r.nariz('gancho', pele('#b8826c'), 1.05)
    r.olhos(x=.168, z=.075, dz=0, tam=((.096, .078), (.096, .078)), palpebra=.52, olhar=(0, -.022), pupila=.040,
            sombra=sombra)
    r.sobrancelhas([(-.04, .245), (-.17, .20), (-.31, .115)], [(.04, .245), (.17, .20), (.31, .115)], cabelo,
                   raios=((.046, .056, .024), (.046, .056, .024)))
    r.bochechas(sombra, x=.27, z=-.19, r=.07, pintas=False)
    r.boca(labio=tinta('labio', '#8d5a52'), ouro=(), falta=(1, 2), n=5, baixo=2)
    r.bigode('morsa', cabelo, .96)
    mechas(r, cabelo, z0=.22, comp=.58, grossura=.85)
    with parte('cabeca', 1000):
        feltro = tinta('cartola', '#1d1a1e', .55, .5)
        aba = torno('cartola', [(0, 0), (.58, -.01), (.61, .025), (.58, .052), (.385, .055), (.355, .10), (.335, .46),
                                (.385, .64), (.36, .68), (0, .69)], feltro)
        fita = torus('fita', (0, 0, .15), .36, .036, tinta('fita', '#6b3f7a', .3), seg=48, rseg=8)
        flor = [ellipsoid('petala', (.36 * math.cos(-1.1) + .05 * math.cos(a), .36 * math.sin(-1.1) - .02,
                                     .17 + .05 * math.sin(a)), (.036, .018, .036), tinta('murcha', '#a8603c', .4),
                          seg=12, rings=8) for a in [i * 2 * PI / 5 for i in range(5)]]
        M = Matrix.Translation((0, .03, r.zc + .46)) @ rot_about((0, 0, 0), math.radians(9), 'Y') \
            @ rot_about((0, 0, 0), math.radians(-6), 'X')
        transform([aba, fita, *flor], M)
    c = Corpo('magro', terno, pregas=.03, npleat=9, pescoco=skin)
    with pintura(c.p):
        lapela = pano('lapela', '#2c2118', 60)
        for s in (-1, 1):
            decal(c.surf, poly([(s * .05, 1.10), (s * .27, 1.02), (s * .17, .84), (s * .23, .78), (s * .015, .40)]),
                  lapela, .024, 'lapela')
        decal(c.surf, disc(.22, .30, .10, .09, .3), tinta('terra', '#7a5a38', .2, .8), .02, 'terra')
    c.gola(pano('gola', '#d9ceb4', 90), .22)
    c.gravata(MAT['tinta'], .085, .64)
    c.botoes(MAT['latao'], zs=(.34, .22), r=.03)
    bracos(c, terno, skin, punho=pano('punho', '#d9ceb4', 90), grossura=.92)
    with parte('braco_D', 200):
        ellipsoid('remendo', ombros(c, -1)[1] + V((-.08, -.04, 0)), (.07, .11, .12),
                  estampa('chita_remendo', '#b4232a', ['#f3c13a', '#f4eee0', '#2d74b8'], 5, 2.4))
    pernas(tinta('calca', '#35291f', .9), 'bota', sapato=tinta('bota', '#1f1915', .8, .3))
    with parte('tronco', 900):
        a, b = V((-.05, .56, .10)), V((.80, .50, 2.08))
        d = (b - a).normalized()
        cyl('cabo', a, b, .045, mat=MAT['cru'], seg=16)
        pa = slab('pa', [(-.17, 0), (.17, 0), (.20, .28), (.13, .46), (0, .55), (-.13, .46), (-.20, .28)], 0, .05,
                  MAT['ferro'], bevel=.014)
        colo = cyl('colo', (0, 0, -.10), (0, 0, .10), .062, mat=MAT['ferro'], seg=16)
        terra = lumps(ellipsoid('terra', (0, -.015, .44), (.13, .05, .11), tinta('barro', '#5a4028', .15, .85),
                                seg=24, rings=16), .035, 14, 2)
        transform([pa, colo, terra], Matrix.Translation(b) @ V((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4())
        tira([(-.47, -.20, 1.13), (-.18, -.50, .88), (.16, -.49, .52), (.50, -.18, .28)], .085, MAT['couro'], .03,
             eixo=(.7, 0, .7))
    return c.ombro, r.zc, r.mt


# ================================================================ 2. viúva
def viuva():
    skin = pele('#dcaa86', .55)
    preto = tinta('cabelo', '#1e1620', .5, .25)
    vestido = estampa('chita_viuva', '#241527', ['#7a46a0', '#9a62b8', '#53307a', '#c49ad6'], 21)
    r = Rosto('redonda', skin, zc=1.74, boca=-.335, larg=.34, abertura=.085, semente=23, facetas=70)
    r.orelhas(tam=.9, z=-.04)
    r.nariz('botao', pele('#cf8f74', .4), .95)
    r.olhos(x=.185, z=.07, dz=0, tam=((.115, .092), (.115, .092)), palpebra=.52, olhar=(.036, -.022), cilios=True,
            sombra=tinta('sombra', '#8f5a9e', .35), olheira=False)
    r.sobrancelhas([(-.05, .235), (-.19, .31), (-.33, .245)], [(.05, .235), (.19, .31), (.33, .245)], preto,
                   raios=((.018, .030, .010), (.018, .030, .010)))
    r.bochechas(x=.36, z=-.09, r=.085)
    r.boca(labio=tinta('batom', '#b0162c', .25, .22), ouro=(), n=4, baixo=3, labio_cima=True)
    with pintura(r.p):
        decal(r.surf, disc(.20, r.mt + .09, .020, .020), MAT['tinta'], .016, 'pinta', rings=3, seg=14)
    cap, pc = casca(r, lambda x, y, z: z > linha_cabelo(y, ((-.55, .42), (-.25, .34), (0, .06), (.25, -.24),
                                                          (.55, -.36))) + .05 * (abs(x) < .05), .05, preto)
    riscos(cap, pc, tinta('brilho', '#4a3a52', .1), [[(s * .03, -.36), (s * .22, -.18), (s * .36, .06), (s * .40, .24)]
                                                     for s in (-1, 1)]
           + [[(s * .02, -.20), (s * .14, 0), (s * .22, .22), (s * .20, .40)] for s in (-1, 1)])
    with parte('cabeca', 1400):
        coque = ellipsoid('coque', (0, .20, r.zc + .68), (.26, .25, .22), preto)
        remesh(coque, .012, 0)
        carve(coque, 30, .016, seed=4)
        torus('amarra', (0, .20, r.zc + .54), .20, .04, tinta('laco', '#5b2a66', .3), seg=40, rseg=8)
        pente = [(-.25, 0)] + [(math.cos(PI - PI * i / 14) * .27, math.sin(PI * i / 14) * (.30 + .045 * (i % 2)))
                               for i in range(1, 14)] + [(.25, 0)]
        slab('pente', [(x, z + r.zc + .66) for x, z in pente], .40, .04, MAT['ouro'], bevel=.01)
    with parte('cabeca', 700):
        centro = V((-.30, -.22, r.zc + .57))
        petala = tinta('rosa', '#c81e30', .45)
        for k in range(7):
            a = 2 * PI * k / 7
            ellipsoid('petala', centro + V((math.cos(a) * .10, -.01 * (k % 2), math.sin(a) * .10)),
                      (.085, .04, .085), petala, seg=18, rings=12)
        ellipsoid('miolo', centro + V((0, -.05, 0)), (.062, .045, .062), MAT['amarelo'], seg=18, rings=12)
        for s in (-1, 1):
            ellipsoid('folha', centro + V((s * .15, .03, -.09)), (.09, .022, .045), tinta('folha', '#2e6b44', .5),
                      rot=(0, s * .6, 0), seg=16, rings=10)
    for s in (-1, 1):
        with parte('cabeca', 200):
            x = r.lado(-.08, .02) + .035
            cyl('brinco', (s * x, -.02, r.zc - .19), (s * x, -.02, r.zc - .14), .012, mat=MAT['ouro'], seg=8, bevel=0)
            ellipsoid('perola', (s * x, -.02, r.zc - .225), (.048, .048, .055), MAT['branco'], seg=16, rings=12)
    c = Corpo('pera', vestido, pregas=.09, npleat=13, pescoco=skin)
    renda = pano('renda', '#e9e0d0', 110, .4, .1)
    with pintura(c.p):
        decal(c.surf, poly([(-.30, 1.145), (.30, 1.145), (.22, 1.04), (.12, 1.01), (0, .93), (-.12, 1.01),
                            (-.22, 1.04)]), renda, .028, 'gola', rings=16)
    with parte('tronco', 900):
        contas([c.surf.front(x, z, .07) for x, z in ((-.27, 1.06), (-.20, .86), (0, .76), (.20, .86), (.27, 1.06))],
               .036, MAT['branco'])
        cam = c.surf.front(0, .93, .055)
        ellipsoid('camafeu', cam, (.075, .03, .095), MAT['ouro'], seg=24, rings=16)
        ellipsoid('retrato', cam + V((0, -.028, 0)), (.048, .012, .064), tinta('retrato', '#3a2a3a', .1), seg=20,
                  rings=12)
    c.cinto(tinta('faixa', '#140d17', .2, .3), z=.40, raio=.05)
    bracos(c, vestido, skin, punho=renda, grossura=.9, aneis=(6, 1))
    with parte('antebraco_E', 500):
        p = V((.30, -.80, .54))
        o = slab('lenco', [(-.13, .0), (.07, .04), (.12, -.20), (.02, -.17), (-.03, -.29), (-.09, -.18)], 0, .022,
                 renda, bevel=.006)
        o.data.transform(Matrix.Translation(p) @ Matrix.Rotation(math.radians(-12), 4, 'Y'))
    pernas(tinta('meia-preta', '#241b28', .4, .45), 'sapato', sapato=tinta('sapato', '#17101a', .6, .2),
           sola=MAT['tinta'])
    return c.ombro, r.zc, r.mt


# ================================================================ 3. padre
def padre():
    skin = pele('#dd9b74', .6)
    grisalho = tinta('grisalho', '#b9b3aa', .35)
    batina = pano('batina', '#231e29', 60, .25, .25)
    r = Rosto('ovo', skin, zc=1.74, boca=-.345, larg=.34, abertura=.085, semente=31, facetas=70)
    r.orelhas(tam=1.1, z=-.02)
    r.nariz('batata', pele('#c85748', .5), 1.1)
    oculos(r, escuro=True, x=.185, z=.10, r=.125, aro=MAT['latao'])
    r.sobrancelhas([(-.05, .285), (-.18, .325), (-.33, .275)], [(.05, .305), (.18, .385), (.33, .30)], grisalho,
                   raios=((.036, .056, .028), (.036, .056, .028)))
    r.bochechas(x=.35, z=-.085, r=.11)
    r.boca(labio=tinta('labio', '#a84a44'), ouro=(3,), n=4, baixo=3)
    with pintura(r.p):
        for z, w in ((.34, .20), (.40, .15)):
            strands('ruga', [[r.surf.front(x, r.zc + z + .012 * math.cos(x * 14), .006) for x in (-w, -w / 2, 0, w / 2, w)]],
                    .006, MAT['vermelho'])
        decal(r.surf, disc(-.14, r.zc + .52, .07, .045, .5), tinta('lustro', '#f0c4a4', .1, .15), .008, 'lustro')
    mechas(r, grisalho, n=5, z0=.20, comp=.40, grossura=.95, semente=8)
    c = Corpo('barriga', batina, pregas=.035, npleat=12, pescoco=skin)
    branco = pano('colarinho', '#f1ecdf', 100, .3, .05)
    with parte('tronco', 300):
        torus('colarinho', (0, -.01, 1.185), .165, .036, branco, seg=40, rseg=8)
        box('aba', (0, -.185, 1.155), (.085, .03, .07), branco, bevel=.008)
    with pintura(c.p):
        for z in (.92, .80, .68, .56, .44, .32, .20):
            decal(c.surf, disc(0, z, .022, .022), tinta('botao', '#8a2030', .2), .022, 'botao', rings=3, seg=16)
    estola = estampa('chita_estola', '#b4232a', ['#f3c13a', '#f4eee0', '#f3c13a', '#2d74b8'], 13, 2.6)
    with pintura(c.p):
        for s in (-1, 1):
            decal(c.surf, poly([(s * .15, 1.12), (s * .31, 1.10), (s * .37, .62), (s * .36, .16), (s * .20, .16),
                                (s * .22, .62)]), estola, .040, 'estola', rings=24, seg=140)
    with parte('tronco', 700):
        y = c.surf.front(0, .66, .10).y
        strands('corrente', [[c.surf.front(x, z, .07) for x, z in ((-.16, 1.09), (-.08, .92), (0, .82))],
                             [c.surf.front(x, z, .07) for x, z in ((.16, 1.09), (.08, .92), (0, .82))]], .014, MAT['ouro'])
        box('cruz', (0, y, .64), (.068, .05, .34), MAT['cru'], bevel=.012)
        box('braco', (0, y, .71), (.22, .05, .068), MAT['cru'], bevel=.012)
        for x, z in ((0, .80), (-.10, .71), (.10, .71), (0, .48)):
            ellipsoid('ponteira', (x, y, z), (.034, .034, .034), MAT['ouro'], seg=12, rings=8)
    with parte('tronco', 700):
        vidro = plain('vidro', '#1f4a2c', .08)
        a = V((.62, -.44, .34))
        d = V((.30, -.10, 1)).normalized()
        cyl('garrafa', a, a + d * .34, .105, mat=vidro, seg=24, bevel=.04)
        cyl('ombro-g', a + d * .33, a + d * .44, .095, .04, vidro, seg=24)
        cyl('gargalo', a + d * .43, a + d * .58, .038, mat=vidro, seg=16)
        cyl('rolha', a + d * .57, a + d * .65, .036, mat=MAT['cru'], seg=16)
        cyl('rotulo', a + d * .08, a + d * .24, .109, mat=MAT['creme'], seg=24, bevel=.004)
    bracos(c, batina, skin, punho=branco, aneis=(0, 1))
    with parte('antebraco_E', 900):
        madeira_escura = tinta('terco', '#5a2a1a', .4, .25)
        contas([(.28, -.80, .66), (.34, -.82, .48), (.24, -.86, .34), (.14, -.84, .46), (.17, -.80, .66)], .027,
               madeira_escura)
        box('cruzinha', (.24, -.87, .25), (.032, .025, .13), MAT['latao'], bevel=.006)
        box('cruzinha', (.24, -.87, .27), (.09, .025, .03), MAT['latao'], bevel=.006)
    pernas(batina, 'sapato', sapato=tinta('sapato', '#1a1518', .6, .25), sola=MAT['tinta'])
    return c.ombro, r.zc, r.mt


# ================================================================ 4. executivo
def executivo():
    skin = pele('#e0a37c', .6)
    cabelo = tinta('cabelo', '#2c1a10', .35, .18)
    terno = pano('terno', '#27406a', 65, .35, .2)
    r = Rosto('quadrada', skin, zc=1.74, boca=-.345, larg=.44, abertura=.09, semente=41)
    r.orelhas(tam=.95)
    r.nariz('cunha', pele('#c87660', .5), 1.18)
    r.olhos(x=.19, z=.10, dz=.012, tam=((.122, .122), (.122, .122)), palpebra=.2, olhar=(.012, -.008), pupila=.030)
    r.sobrancelhas([(-.04, .215), (-.18, .305), (-.35, .34)], [(.04, .215), (.18, .305), (.35, .34)], cabelo,
                   raios=((.040, .062, .022), (.040, .062, .022)))
    r.bochechas(x=.35, z=-.10, r=.08)
    r.boca(labio=tinta('labio', '#a2463c'), ouro=(1, 3), n=5, baixo=3)
    pontilhar(r.jsurf, r.pq, 0, r.mt - r.abertura - .14, .17, .05, tinta('barba', '#7a5a50', .1), 50, 4)
    with parte('cabeca', 500):
        a = V((.13, -.44, r.mt - .075))
        d = V((.55, -.80, -.16)).normalized()
        cyl('charuto', a, a + d * .40, .046, .052, tinta('tabaco', '#6b3d1e', .5, .6), seg=20)
        cyl('anilha', a + d * .10, a + d * .18, .055, mat=MAT['ouro'], seg=20, bevel=.004)
        cyl('brasa', a + d * .39, a + d * .43, .052, .046, tinta('brasa', '#ff6a1c', 0, .6), seg=20)
        cyl('cinza', a + d * .425, a + d * .48, .044, .030, tinta('cinza', '#b8b2aa', .0, .9), seg=20)
    cap, pc = casca(r, lambda x, y, z: z > linha_cabelo(y, ((-.55, .42), (-.28, .38), (0, .22), (.25, -.06),
                                                          (.55, -.20))) - .04 * (abs(x) < .06)
                    + .05 * (.12 < abs(x) < .30 and y < -.2), .052, cabelo)
    riscos(cap, pc, tinta('brilho', '#6a4630', .1), [[(x, -.40), (x * 1.08, -.12), (x * 1.12, .16), (x, .38)]
                                                     for x in (-.28, -.18, -.09, .02, .13, .23, .32)], .006)
    with parte('cabeca', 400):
        for s in (-1, 1):
            x = r.lado(-.02, -.08)
            tube('costeleta', [(s * (x - .005), -.10, r.zc + .16), (s * (x + .005), -.11, r.zc - .02),
                               (s * (x - .01), -.15, r.zc - .15)], [.05, .045, .02], cabelo, seg=12, squash=(0, .45))
    c = Corpo('barriga', terno, pregas=.02, npleat=8, pescoco=skin)
    camisa = pano('camisa', '#f2eee4', 110, .3, .04)
    lapela = pano('lapela', '#162544', 60, .4)
    with pintura(c.p):
        decal(c.surf, poly([(-.20, 1.145), (.20, 1.145), (.06, .62), (0, .54), (-.06, .62)]), camisa, .022, 'peito',
              rings=20, seg=110)
        for s in (-1, 1):
            decal(c.surf, poly([(s * .17, 1.15), (s * .36, 1.04), (s * .24, .90), (s * .32, .84), (s * .03, .52)]),
                  lapela, .032, 'lapela', rings=16, seg=110)
        decal(c.surf, poly([(.28, .80), (.36, .86), (.40, .80), (.45, .85), (.46, .74), (.29, .72)]),
              estampa('chita_lenco', '#c1362c', ['#f3c13a', '#f4eee0', '#2d74b8'], 3, 3.0), .030, 'lenco')
    c.gola(camisa, .22, .6)
    c.gravata(pano('gravata', '#c4202c', 90, .6), .10, .56)
    c.botoes(MAT['ouro'], zs=(.40, .26), r=.036)
    with parte('tronco', 600):
        strands('corrente', [[c.surf.front(x, z, .055) for x, z in ((.02, .38), (.16, .27), (.32, .29), (.46, .42))]],
                .020, MAT['ouro'])
        p = c.surf.front(.46, .42, .06)
        torus('relogio', p, .06, .018, MAT['ouro'], rot=(PI / 2, 0, .6), seg=24, rseg=8)
        ellipsoid('mostrador', p, (.05, .022, .05), MAT['branco'], seg=16, rings=10)
    bracos(c, terno, skin, punho=camisa, grossura=1.08, aneis=(1, 2))
    pernas(terno, 'sapato', sapato=tinta('verniz', '#14100e', .4, .12), meia=MAT['tinta'])
    return c.ombro, r.zc, r.mt


# ================================================================ 5. atendente
def atendente():
    skin = pele('#c88761', .55)
    loiro = tinta('loiro', '#e08a26', .45, .3)
    blusa = fabric('trico', '#ea7420', weave=38, sheen=.5, mottled=.2, bump_strength=.9)
    r = Rosto('redonda', skin, zc=1.74, boca=-.305, larg=.52, abertura=.12, semente=53, facetas=70)
    r.orelhas(tam=.9, z=-.02)
    r.nariz('botao', pele('#b56c4c', .4), 1.05)
    r.olhos(x=.19, z=.105, dz=0, tam=((.125, .118), (.125, .118)), palpebra=.18, olhar=(0, -.01), pupila=.038,
            cilios=True, olheira=False)
    with pintura(r.p):
        for s in (-1, 1):
            strands('olheira', [[r.surf.front(s * x, r.zc + z, .007) for x, z in ((.10, -.045), (.19, -.07), (.28, -.04))]],
                    .012, tinta('cansaco', '#7a4a66', .1))
    r.sobrancelhas([(-.06, .285), (-.19, .33), (-.32, .275)], [(.06, .285), (.19, .33), (.32, .275)],
                   tinta('sob', '#8a4a1c', .3), raios=((.022, .030, .012), (.022, .030, .012)))
    r.bochechas(x=.40, z=-.07, r=.085)
    r.boca(labio=tinta('batom', '#d63a68', .25, .22), ouro=(), n=6, baixo=5, labio_cima=True)
    cap, pc = casca(r, lambda x, y, z: z > linha_cabelo(y, ((-.55, .40), (-.28, .34), (0, .10), (.25, -.18),
                                                          (.55, -.30))) + .06 * (x < 0), .055, loiro)
    riscos(cap, pc, tinta('mecha', '#a95812', .1), [[(-.05, -.38), (.14, -.30), (.34, -.14), (.46, .06)],
                                                     [(-.02, -.24), (.16, -.14), (.32, .04), (.36, .24)],
                                                     [(-.18, -.30), (-.32, -.12), (-.40, .10), (-.34, .30)]], .007)
    with parte('cabeca', 1200):
        for k, (dx, dz, rr) in enumerate(((0, 0, .22), (.09, .13, .13), (-.08, .11, .12))):
            b = ellipsoid('coque', (dx, .10 + .02 * k, r.zc + .70 + dz), (rr, rr * .95, rr * .85), loiro, seg=32,
                          rings=20)
            remesh(b, .012, 0)
            carve(b, 22, .016, seed=60 + k)
        tube('franja', [(-.22, -.43, r.zc + .40), (.02, -.52, r.zc + .40), (.26, -.47, r.zc + .28),
                        (.42, -.32, r.zc + .10)], [.05, .085, .06, .012], loiro, seg=16, squash=(1, .7))
        a = V((-.24, .08, r.zc + .62))
        b = V((.30, .06, r.zc + .96))
        cyl('lapis', a, b, .022, mat=MAT['amarelo'], seg=10)
        cyl('ponta', b, b + (b - a).normalized() * .07, .022, .004, MAT['cru'], seg=10, bevel=0)
    with parte('cabeca', 1100):
        preto = tinta('fone', '#1c1a22', .3, .25)
        x = r.lado(0, .03) + .06
        topo = r.zc + .70
        tube('arco', [(-x, .04, r.zc + .02), (-x * .86, .02, r.zc + .46), (0, -.02, topo - .04),
                      (x * .86, .02, r.zc + .46), (x, .04, r.zc + .02)], .032, preto, seg=12)
        for s in (-1, 1):
            cyl('concha', (s * (x - .02), .03, r.zc), (s * (x + .09), .03, r.zc), .115, .10, preto, seg=24, bevel=.03)
            torus('anel-fone', (s * (x + .085), .03, r.zc), .07, .016, MAT['vermelho'], rot=(0, PI / 2, 0), seg=24, rseg=8)
        boca_p = V((.33, -.62, r.mt - .02))
        tube('haste', [(x + .04, 0, r.zc - .06), (x * .90, -.36, r.zc - .26), boca_p], .018, preto, seg=10)
        e = lumps(ellipsoid('espuma', boca_p, (.065, .065, .065), preto, seg=20, rings=14), .008, 30, 1)
    c = Corpo('magro', blusa, pregas=.02, npleat=8, pescoco=skin)
    with parte('tronco', 400):
        torus('gola-trico', (0, -.01, 1.175), .17, .045, blusa, seg=40, rseg=10)
    with pintura(c.p):
        for z in (.10, .17):
            strands('barra', [c.anel(z, .012, 60)], .012, tinta('barra', '#a84a10', .1))
    M, _ = placa('tronco', (.31, c.surf.front(.31, .86, .06).y, .86), .30, .19,
                 [('SAC', .085, .020, MAT['letra']), ('0800', .048, -.052, MAT['tinta'])], giro=(0, .08, .22),
                 pregos=False)
    bracos(c, blusa, skin, grossura=.92)
    with parte('tronco', 900):
        pts = []
        a, b = V((x + .08, .02, r.zc - .10)), V((.52, -.22, .26))
        for i in range(0, 161):
            t = i / 160
            p = a.lerp(b, t) + V((math.sin(t * PI) * .18, -math.sin(t * PI) * .10, 0))
            pts.append(p + V((math.cos(t * 100) * .038, math.sin(t * 100) * .038, 0)))
        strands('fio-espiral', [pts[::1]], .013, preto, res=1)
        box('aparelho', (.54, -.22, .22), (.16, .11, .22), preto, bevel=.025)
        box('visor', (.54, -.282, .25), (.11, .012, .07), tinta('visor', '#7fd08a', .1, .15), bevel=.005)
    pernas(tinta('jeans', '#2f3f68', .8), 'tenis', sapato=tinta('tenis', '#e9e4da', .5), sola=tinta('sola', '#d63a68', .4))
    return c.ombro, r.zc, r.mt


# ================================================================ 6. estagiário
def estagiario():
    skin = pele('#e9b796', .45)
    castanho = tinta('cabelo', '#5a3218', .45)
    moletom = pano('moletom', '#9aa5b0', 80, .45, .16)
    r = Rosto('pontuda', skin, zc=1.74, boca=-.345, larg=.31, abertura=.085, semente=61, facetas=75)
    r.orelhas(tam=1.25, z=-.02)
    r.nariz('botao', pele('#d68f76', .35), .92)
    r.olhos(x=.185, z=.085, dz=0, tam=((.108, .112), (.108, .112)), palpebra=.16, olhar=(-.004, .004), pupila=.028,
            sombra=skin)
    oculos(r, escuro=False, x=.185, z=.085, r=.148, aro=tinta('armacao', '#241a1e', .2, .2))
    r.sobrancelhas([(-.04, .36), (-.18, .315), (-.32, .255)], [(.04, .36), (.18, .315), (.32, .255)], castanho,
                   raios=((.032, .034, .016), (.032, .034, .016)))
    r.bochechas(x=.31, z=-.12, r=.062, pintas=False)
    with pintura(r.p):
        for x, z, rr in ((-.35, -.06, .018), (-.27, -.17, .013), (.34, -.13, .016), (.09, .36, .017), (-.13, -.42, .012)):
            decal(r.surf, disc(x, r.zc + z, rr, rr), MAT['vermelho'], .012, 'espinha', rings=3, seg=12)
    r.boca(labio=tinta('labio', '#b86a60'), ouro=(), n=4, baixo=3)
    with parte('cabeca', 300):
        y = r.surf.front(0, r.mt + .035).y + .022
        strands('aparelho', [[(-.125, y + .03, r.mt - .030), (0, y - .006, r.mt - .030), (.125, y + .03, r.mt - .030)]],
                .008, MAT['ferro'])
        for i in range(4):
            box('braquete', (-.115 + i * .077, y + (.018 if i in (0, 3) else .004), r.mt - .030), (.022, .018, .022),
                MAT['ferro'], bevel=.004)
    cap, pc = casca(r, lambda x, y, z: z > linha_cabelo(y, ((-.55, .42), (-.28, .36), (0, .14), (.25, -.10),
                                                          (.55, -.22))), .05, castanho)
    with parte('cabeca', 1500):
        s = Surf(cap)
        rnd = random.Random(12)
        tufos = []
        for x, y, lean in ((-.30, -.22, -1), (-.08, -.32, -.4), (.16, -.28, .6), (.34, -.12, 1), (-.36, .05, -1),
                           (-.12, -.04, -.2), (.14, -.02, .3), (.36, .14, 1), (-.22, .24, -.6), (.06, .22, .2)):
            base = s.top(x, y, -.02)
            alto = .22 + rnd.uniform(0, .13)
            tufos.append(tube('tufo', [base, base + V((lean * .07, -.03, alto * .65)),
                                       base + V((lean * .18, -.05 + rnd.uniform(-.04, .04), alto))],
                              [.095, .06, .006], castanho, seg=14))
        o = sculpt('espetado', tufos, castanho, voxel=.011, smooth=1)
        carve(o, 30, .012, seed=8)
    with parte('cabeca', 200):
        x = r.lado(.04, .02) + .07
        a, b = V((x - .03, .18, r.zc + .14)), V((x + .02, -.28, r.zc + .22))
        cyl('lapis', a, b, .022, mat=MAT['amarelo'], seg=10)
        cyl('ponta', b, b + (b - a).normalized() * .07, .022, .004, MAT['cru'], seg=10, bevel=0)
    c = Corpo('magro', moletom, pregas=.015, npleat=7, pescoco=skin)
    with parte('tronco', 500):
        torus('gola', (0, -.01, 1.17), .175, .045, moletom, seg=40, rseg=10)
    with pintura(c.p):
        escuro = pano('bolso', '#7d8894', 80)
        decal(c.surf, poly([(-.22, .42), (.22, .42), (.31, .14), (-.31, .14)]), escuro, .018, 'bolso')
        cafe = tinta('cafe', '#7a4a22', .1, .5)
        decal(c.surf, disc(-.17, .66, .11, .085, -.5), cafe, .022, 'mancha')
        for x, z, rr in ((-.06, .60, .03), (-.22, .54, .022), (-.14, .50, .014)):
            decal(c.surf, disc(x, z, rr, rr * 1.4), cafe, .022, 'pingo', rings=3, seg=12)
    y = c.surf.front(.31, .90, .09).y
    with parte('tronco', 500):
        strands('cordao', [[c.surf.front(x, z, .04) for x, z in ((s * .16, 1.13), (.15 + s * .06, 1.07), (.33 + s * .04, 1.01))]
                           + [V((.33 + s * .02, y, .96))] for s in (-1, 1)], .022, tinta('cordao', '#c4202c', .2))
        box('presilha', (.33, y, .965), (.08, .04, .055), MAT['ferro'], bevel=.01)
    placa('tronco', (.345, y - .01, .80), .36, .28, [('ESTAGIÁRIO', .046, -.005, MAT['tinta']),
                                                      ('não remunerado', .032, -.078, MAT['letra'])],
          giro=(0, -.07, 0), moldura=MAT['azul'], pregos=False)
    bracos(c, moletom, skin, grossura=.88)
    pernas(tinta('jeans', '#3a5a86', .9), 'tenis', sapato=tinta('tenis', '#c1362c', .6), meia=MAT['branco'])
    return c.ombro, r.zc, r.mt


# ================================================================ 7. tio do churrasco
def tio():
    skin = pele('#b8774e', .6)
    cabelo = tinta('cabelo', '#33201a', .5)
    regata = pano('regata', '#2f8250', 85, .25, .2)
    r = Rosto('pera', skin, zc=1.72, boca=-.355, larg=.41, abertura=.095, semente=71)
    r.orelhas(tam=1.05, z=0)
    r.nariz('batata', pele('#a85a3e', .4), 1.12)
    r.olhos(x=.175, z=.10, dz=0, tam=((.09, .072), (.09, .072)), palpebra=.58, olhar=(.014, -.018), pupila=.036)
    r.sobrancelhas([(-.04, .20), (-.16, .255), (-.30, .215)], [(.04, .20), (.16, .255), (.30, .215)], cabelo,
                   raios=((.045, .058, .024), (.045, .058, .024)))
    r.bochechas(x=.39, z=-.10, r=.095)
    r.boca(labio=tinta('labio', '#9a463a'), ouro=(2,), falta=(), n=4, baixo=3)
    r.bigode('escova', cabelo, 1.18)
    pontilhar(r.jsurf, r.pq, 0, r.mt - r.abertura - .16, .24, .06, tinta('barba', '#6a4636', .1), 70, 5)
    with parte('cabeca', 200):
        a = V((-.08, -.46, r.mt - .075))
        cyl('palito', a, a + V((-.24, -.30, -.07)), .012, .006, MAT['cru'], seg=8, bevel=0)
    mechas(r, cabelo, n=5, z0=.22, comp=.36, grossura=.8, semente=5)
    bone = tinta('bone', '#c8241f', .6)
    casca(r, lambda x, y, z: z > linha_cabelo(y, ((-.55, .36), (0, .24), (.55, .10))), .07, bone, tris=1200)
    with parte('cabeca', 900):
        aba = [(math.cos(a) * .37, -math.sin(a) * .36) for a in [PI * i / 20 for i in range(21)]]
        o = slab('aba', aba, 0, .04, bone, bevel=.012)
        o.data.transform(Matrix.Rotation(PI / 2, 4, 'X'))
        o.data.transform(Matrix.Translation((0, -.38, r.zc + .37)) @ Matrix.Rotation(math.radians(-6), 4, 'X'))
        ellipsoid('botao', (0, -.02, r.zc + .72), (.055, .055, .03), bone, seg=16, rings=10)
        y = r.surf.front(0, r.zc + .52, .085).y
        cyl('escudo', (0, y, r.zc + .52), (0, y - .025, r.zc + .52), .085, mat=MAT['branco'], seg=24, bevel=.006)
        text('10', .095, MAT['letra'], (0, y - .03, r.zc + .52), jitter=0, seed=2, bold=.03)
    c = Corpo('barriga', skin, pregas=0, npleat=0, pescoco=skin)
    with pintura(c.p):
        faixa_tronco(c, .36, 1.13, regata, .016)
        for s in (-1, 1):
            decal(c.surf, poly([(s * .34, 1.15), (s * .66, 1.08), (s * .70, .78), (s * .46, .74), (s * .35, .92)]),
                  skin, .034, 'cava')
        decal(c.surf, disc(0, .22, .030, .040), tinta('umbigo', '#5a2a1c', .1), .012, 'umbigo')
        strands('barra-regata', [c.anel(.37, .028, 60)], .012, tinta('barra', '#1d5c36', .1))
        rnd = random.Random(3)
        strands('pelos', [[c.surf.front(x, z, .02), c.surf.front(x + rnd.uniform(-.03, .03), z + .045, .05)]
                          for x, z in [(rnd.uniform(-.14, .14), rnd.uniform(1.00, 1.10)) for _ in range(30)]],
                .006, cabelo, res=1)
    with parte('tronco', 500):
        contas([c.surf.front(x, z, .05) for x, z in ((-.20, 1.10), (-.11, .96), (0, .90), (.11, .96), (.20, 1.10))],
               .022, MAT['ouro'], 1.6)
    toalha = pano('toalha', '#f0b422', 30, .6, .15)
    with parte('tronco', 900):
        tira([(.36, -.58, .42), (.38, -.52, .78), (.38, -.34, 1.10), (.38, -.06, 1.22), (.38, .24, 1.12),
              (.38, .46, .84)], .25, toalha, .055)
        for z in (.52, .59):
            tira([(.36, -.615, z), (.36, -.605, z + .035)], .26, MAT['branco'], .012, steps=4)
    bracos(c, skin, skin, curta=True, grossura=1.1, pelos=cabelo, aneis=(1, 0))
    pernas(tinta('bermuda', '#2a5a8a', .8), 'chinelo', sapato=MAT['azul'], pele=skin, canela=skin)
    return c.ombro, r.zc, r.mt


# ================================================================ 8. peão
def peao():
    skin = pele('#c98a60', .7)
    cabelo = tinta('cabelo', '#4a2c16', .5)
    camisa = xadrez('#b9302a', '#5a1218', '#f3dfae')
    r = Rosto('quadrada', skin, zc=1.72, boca=-.345, larg=.42, abertura=.085, semente=81)
    r.orelhas(tam=1.0, z=-.02)
    r.nariz('cunha', pele('#b0674a', .5), 1.05)
    oculos(r, escuro=True, x=.18, z=.09, r=.12, aro=MAT['ferro'])
    r.sobrancelhas([(-.04, .235), (-.17, .25), (-.31, .235)], [(.04, .255), (.17, .33), (.31, .27)], cabelo,
                   raios=((.036, .048, .02), (.036, .048, .02)))
    r.bochechas(x=.35, z=-.10, r=.075)
    r.boca(labio=tinta('labio', '#a04c40'), ouro=(1,), n=4, baixo=3)
    pontilhar(r.jsurf, r.pq, 0, r.mt - r.abertura - .15, .22, .065, tinta('barba', '#6a4430', .1), 80, 9)
    pontilhar(r.surf, r.p, 0, r.mt + .06, .17, .025, tinta('barba', '#6a4430', .1), 30, 10)
    with parte('cabeca', 500):
        a = V((.10, -.47, r.mt - .075))
        b = a + V((.40, -.28, .02))
        strands('capim', [[a, (a + b) / 2 + V((0, 0, .04)), b]], .012, tinta('capim', '#c9b23c', .2))
        for k in range(6):
            t = .02 + k * .028
            p = b + V((t, -t * .6, -t * .35))
            ellipsoid('semente', p + V((0, 0, .02 * (-1) ** k)), (.032, .016, .016), MAT['amarelo'], seg=10, rings=8)
    mechas(r, cabelo, n=5, z0=.28, comp=.46, grossura=.85, semente=14)
    palha = fabric('palha', '#d5a95a', weave=22, sheen=.15, mottled=.3, bump_strength=1.0)
    with parte('cabeca', 2200):
        def enrolar(v):
            rr = math.hypot(v.x, v.y)
            if rr > .45:
                k = (rr - .45) / .45
                v.z += .30 * k * abs(v.x) / .9 - .07 * k * max(0, -v.y) / .9
            return v

        chapeu = torno('chapeu', [(0, -.01), (.52, -.015), (.72, -.012), (.90, -.005), (.93, .018), (.90, .040),
                                  (.72, .038), (.52, .040), (.43, .05), (.40, .12), (.38, .34), (.28, .42), (.14, .40),
                                  (0, .36)], palha, seg=64, deforma=enrolar)
        fita = torus('fita', (0, 0, .12), .405, .038, MAT['vermelho'], seg=48, rseg=8)
        estrela = slab('estrela', [(math.cos(PI / 2 + i * PI / 5) * (.085 if i % 2 == 0 else .036),
                                    .13 + math.sin(PI / 2 + i * PI / 5) * (.085 if i % 2 == 0 else .036))
                                   for i in range(10)], -.445, .03, MAT['ouro'], bevel=.006)
        M = Matrix.Translation((0, .05, r.zc + .46)) @ rot_about((0, 0, 0), math.radians(-9), 'X')
        transform([chapeu, fita, estrela], M)
    c = Corpo('saco', camisa, pregas=.025, npleat=9, pescoco=skin)
    lenco = estampa('chita_lenco', '#f0b422', ['#c1362c', '#f4eee0', '#2d74b8'], 19, 3.0)
    with pintura(c.p):
        decal(c.surf, poly([(-.34, 1.14), (.34, 1.14), (.03, .76), (-.03, .76)]), lenco, .032, 'lenco', rings=18, seg=110)
        decal(c.surf, disc(0, .58, .012, .34), tinta('vista', '#4a0e12', .1), .02, 'vista')
    with parte('tronco', 400):
        ellipsoid('no', (0, c.surf.front(0, 1.06, .06).y, 1.065), (.095, .06, .07), lenco, seg=20, rings=14)
    c.botoes(MAT['branco'], zs=(.68, .52, .40), r=.028)
    c.cinto(MAT['couro'], z=.23, raio=.06)
    with parte('tronco', 700):
        y = c.surf.front(0, .23, .095).y
        ellipsoid('fivela', (0, y, .23), (.19, .045, .14), MAT['ouro'], seg=40, rings=24)
        torus('borda', (0, y - .03, .23), .12, .016, MAT['latao'], rot=(PI / 2, 0, 0), seg=32, rseg=8)
        slab('boi', [(-.085, .285), (-.04, .255), (.04, .255), (.085, .285), (.05, .235), (.03, .175), (-.03, .175),
                     (-.05, .235)], y - .045, .02, MAT['latao'], bevel=.004)
    bracos(c, camisa, skin, pelos=cabelo, grossura=1.02)
    couro_bota = tinta('bota', '#6a3418', .9, .35)
    pernas(tinta('jeans', '#2c4a78', 1.0), 'bota', sapato=couro_bota)
    for s, lado in ((-1, 'D'), (1, 'E')):
        with parte('canela_' + lado, 300):
            torus('espora', (s * .38, -.70, -.70), .055, .012, MAT['ferro'], rot=(0, PI / 2, 0), seg=16, rseg=8)
    return c.ombro, r.zc, r.mt


# ================================================================ 9. perua
def perua():
    skin = pele('#e8ae87', .45)
    ruivo = tinta('ruivo', '#c23c16', .55, .32)
    listras = fabric('listras', '#e0458a', weave=70, sheen=.5, mottled=.14, stripes=('#f9c3d8', 34.0, 2))
    r = Rosto('redonda', skin, zc=1.74, boca=-.325, larg=.40, abertura=.095, semente=91, facetas=70)
    r.nariz('botao', pele('#dc9276', .35), 1.0)
    r.olhos(x=.19, z=.08, dz=0, tam=((.115, .10), (.115, .10)), palpebra=.46, olhar=(-.032, -.018), cilios=True,
            sombra=tinta('sombra', '#2f9bc4', .25, .25), olheira=False)
    r.sobrancelhas([(-.06, .25), (-.20, .335), (-.34, .26)], [(.06, .27), (.20, .38), (.34, .29)],
                   tinta('sob', '#7a2a10', .3), raios=((.016, .026, .010), (.016, .026, .010)))
    r.bochechas(x=.37, z=-.085, r=.10)
    r.boca(labio=tinta('batom', '#cc0f2e', .2, .18), ouro=(), n=5, baixo=4, labio_cima=True)
    with pintura(r.p):
        decal(r.surf, disc(-.22, r.mt + .085, .022, .022), MAT['tinta'], .016, 'pinta', rings=3, seg=14)
    with parte('cabeca', 4200):
        s = r.surf
        cachos = []
        rnd = random.Random(17)
        n = 170
        for i in range(n):
            zz = 1 - 2 * (i + .5) / n
            th = i * 2.399963
            d = V((math.sqrt(1 - zz * zz) * math.cos(th), math.sqrt(1 - zz * zz) * math.sin(th), zz))
            if d.z < (-.35 if d.y > .15 else .10 if d.y > -.35 else .62) or (d.y < -.55 and abs(d.x) < .5 and d.z < .75):
                continue
            hit = s.tree.ray_cast(V((0, 0, r.zc)), d)[0]
            if hit is None:
                continue
            rr = rnd.uniform(.115, .165)
            cachos.append(ellipsoid('cacho', hit + d * rr * .75, (rr,) * 3, ruivo, seg=20, rings=14))
        for sx in (-1, 1):
            for k, (z, y) in enumerate(((.02, .05), (-.20, .10), (-.36, .16))):
                cachos.append(ellipsoid('cacho', (sx * (.62 - k * .03), y, r.zc + z), (.145 - k * .012,) * 3, ruivo,
                                        seg=20, rings=14))
        juba = sculpt('juba', cachos, ruivo, voxel=.018, smooth=2)
        carve(juba, 40, .02, seed=3)
    js = Surf(juba)
    with pintura(PECAS[-1]):
        escuro = tinta('cacho-sombra', '#84200a', .1)
        for i in range(26):
            d = V((math.cos(i * 2.4) * .8, math.sin(i * 2.4) * .8, -.1 + (i % 7) * .16)).normalized()
            p = js.near(V((0, 0, r.zc)) + d * 1.4)
            if p.y < -.30 and abs(p.x) < .36 and p.z < r.zc + .45:
                continue
            t = d.orthogonal().normalized()
            b = d.cross(t)
            strands('espiral', [[js.near(p + (t * math.cos(a) + b * math.sin(a)) * (.014 + .011 * a), .006)
                                 for a in [k * .75 for k in range(9)]]], .0065, escuro, res=1)
    for sx in (-1, 1):
        with parte('cabeca', 400):
            x = r.lado(-.12, -.05) + .04
            torus('argola', (sx * x, -.12, r.zc - .30), .12, .020, MAT['ouro'], rot=(PI / 2, 0, sx * .35), seg=32, rseg=8)
    c = Corpo('pera', listras, pregas=.05, npleat=11, pescoco=skin)
    with pintura(c.p):
        decal(c.surf, poly([(-.24, 1.15), (.24, 1.15), (.10, .93), (0, .86), (-.10, .93)]), skin, .020, 'decote')
    with parte('tronco', 1200):
        contas([c.surf.front(x, z, .07) for x, z in ((-.22, 1.10), (-.14, .92), (0, .84), (.14, .92), (.22, 1.10))],
               .046, MAT['ouro'], 1.8)
        ellipsoid('pingente', c.surf.front(0, .74, .075), (.07, .045, .085), tinta('rubi', '#b0102c', .0, .1), seg=24,
                  rings=16)
    c.cinto(tinta('cinto', '#b0186a', .3, .2), z=.40, raio=.05)
    bracos(c, listras, skin, grossura=.88, aneis=(3, 2))
    for sx, lado in ((-1, 'D'), (1, 'E')):
        with parte('antebraco_' + lado, 500):
            a, b, cc = ombros(c, sx)
            d = (cc - b).normalized()
            for k in range(3):
                torus('pulseira', cc - d * (.02 + k * .05), .122, .018, MAT['ouro'] if k != 1 else MAT['vermelho'],
                      rot=d.to_track_quat('Z', 'Y').to_euler(), seg=28, rseg=8)
    onca = oncinha()
    with parte('tronco', 900):
        box('bolsa', (-.76, -.34, .18), (.34, .18, .30), onca, bevel=.07)
        box('tampa', (-.76, -.44, .27), (.33, .03, .12), onca, bevel=.012)
        ellipsoid('fecho', (-.76, -.47, .22), (.035, .025, .035), MAT['ouro'], seg=12, rings=8)
        torus('alca', (-.76, -.34, .37), .11, .022, MAT['ouro'], rot=(PI / 2, 0, 0), seg=28, rseg=8)
    pernas(tinta('legging', '#c4247a', .6, .25), 'sapato', sapato=tinta('salto', '#e0102e', .5, .15), sola=MAT['tinta'],
           canela=tinta('legging', '#c4247a', .6, .25))
    return c.ombro, r.zc, r.mt


# ================================================================ 10. zumbi
def zumbi():
    skin = pele('#95ad63', 1.0)
    ferida = tinta('ferida', '#8a1f2c', .4, .25)
    camisa = pano('trapo', '#716b7a', 40, .1, .4)
    r = Rosto('redonda', skin, zc=1.74, boca=-.33, larg=.42, abertura=.115, semente=101, facetas=95)
    r.orelhas(tam=1.05, lados=(-1,), z=-.03)
    r.nariz('batata', pele('#7d9350', .8), .9)
    r.olhos(x=.185, z=.09, dz=0, tam=((.118, .11), (.11, .10)), palpebra=.48, olhar=(.044, -.014), pupila=.032,
            lados=(-1,), sombra=pele('#6f8446', .5))
    sx, sz = .19, r.zc + .075
    with pintura(r.p):
        decal(r.surf, disc(sx, sz, .125, .115), tinta('orbita', '#2a1014', .0), .008, 'orbita')
        torus('borda-orbita', r.surf.front(sx, sz, .004), .12, .022, ferida, rot=(PI / 2, 0, 0))
    with parte('cabeca', 900):
        a = r.surf.front(sx, sz, -.02)
        fim = V((.33, a.y - .24, r.zc - .16))
        eixo = fim - a
        u = eixo.orthogonal().normalized()
        w = eixo.normalized().cross(u)
        pts = [a + eixo * (i / 90) + (u * math.cos(i * .55) + w * math.sin(i * .55)) * (.045 if 4 < i < 84 else .0)
               for i in range(91)]
        strands('mola', [pts], .014, MAT['ferro'], res=2)
        ellipsoid('olho-solto', fim, (.118, .118, .118), MAT['branco'], seg=32, rings=24)
        d = V((-.15, -1, -.25)).normalized()
        ellipsoid('iris', fim + d * .103, (.052, .03, .052), MAT['amarelo'], seg=20, rings=14)
        ellipsoid('pupila-solta', fim + d * .128, (.026, .016, .026), MAT['tinta'], seg=14, rings=10)
    r.sobrancelhas([(-.04, .30), (-.18, .235), (-.33, .255)], [(.07, .24), (.19, .285), (.31, .23)],
                   tinta('sob', '#3d4a26', .5), raios=((.028, .040, .016), (.024, .036, .014)))
    r.boca(labio=tinta('labio', '#5a3a4a'), ouro=(), falta=(1, 3), n=5, baixo=3, lingua=True,
           dente=tinta('dente-podre', '#d6cb8c', .6))
    linha = MAT['linha']
    with pintura(r.p):
        stitches(r.surf, [r.surf.front(x, r.zc + z) for x, z in ((-.40, .33), (-.20, .40), (.02, .35), (.20, .42))],
                 linha, spacing=.08, width=.09, r=.010, off=.014)
        strands('corte', [[r.surf.front(x, r.zc + z, .008) for x, z in ((-.40, .33), (-.20, .40), (.02, .35), (.20, .42))]],
                .009, ferida)
        guia = [r.surf.front(x, r.zc + z) for x, z in ((-.44, -.02), (-.35, -.16), (-.27, -.30))]
        stitches(r.surf, guia, linha, spacing=.075, width=.085, r=.009, off=.014)
        strands('corte', [[r.surf.front(p.x, p.z, .008) for p in guia]], .009, ferida)
    miolo = tinta('miolo', '#dd8a94', .35, .22)
    with parte('cabeca', 2200):
        rnd = random.Random(5)
        dobras = [ellipsoid('base', (0, .03, r.zc + .54), (.34, .34, .17), miolo, seg=32, rings=20)]
        s = Surf(dobras[0])
        for sx_ in (-1, 1):
            for k in range(6):
                y = -.24 + k * .10
                pts = [s.top(sx_ * x, y + rnd.uniform(-.06, .06), .022) for x in (.035, .11, .18, .25)]
                dobras.append(tube('dobra', pts, [.05, .056, .054, .038], miolo, seg=12, steps=8))
        sculpt('cerebro', dobras, miolo, voxel=.012, smooth=1)
        dentes = []
        for i in range(36):
            a = 2 * PI * i / 36
            rx = .40 + .012 * (i % 3)
            dentes.append(ellipsoid('lasca', (math.cos(a) * rx, .02 + math.sin(a) * rx, r.zc + .47 + .035 * (i % 2)),
                                    (.055, .055, .06 + .03 * rnd.random()), skin, seg=10, rings=8))
        sculpt('borda-cranio', dentes, skin, voxel=.012, smooth=1)
    c = Corpo('magro', camisa, pregas=.03, npleat=10, pescoco=skin)
    osso = tinta('osso', '#e6dcc0', .4)
    with pintura(c.p):
        decal(c.surf, poly([(.05, .86), (.30, .90), (.34, .74), (.40, .66), (.30, .52), (.18, .58), (.06, .50),
                            (.10, .68)]), tinta('buraco', '#33101a', .0), .018, 'buraco')
        for z in (.80, .71, .62):
            strands('costela', [[c.surf.front(x, z + dz, .03) for x, dz in ((.09, -.015), (.19, .012), (.30, -.01))]],
                    .022, osso)
        for x, z, rx, rz in ((-.22, .56, .09, .11), (-.06, .26, .11, .08), (.28, .30, .06, .07)):
            decal(c.surf, disc(x, z, rx, rz, .6), ferida, .016, 'mancha')
        decal(c.surf, poly([(-.30, .92), (-.12, .94), (-.10, .76), (-.28, .74)]),
              estampa('chita_remendo', '#14487a', ['#e5483a', '#f3c13a', '#f4eee0'], 9, 2.6), .022, 'remendo')
        stitches(c.surf, [c.surf.front(x, z) for x, z in ((-.31, .93), (-.11, .95), (-.09, .75), (-.29, .73), (-.31, .93))],
                 osso, spacing=.06, width=.04, r=.008, off=.03)
    with parte('tronco', 700):
        for i in range(30):
            p = c.anel(.10, .012, 30)[i]
            d = V((p.x, p.y, 0)).normalized()
            t = V((-d.y, d.x, 0))
            verts = [p + t * .07 + V((0, 0, .06)), p - t * .07 + V((0, 0, .06)), p + d * .03 + V((0, 0, -.08 - .05 * (i % 3)))]
            o = mesh_obj('farrapo', verts, [(0, 1, 2)], camisa, False)
            m = o.modifiers.new('e', 'SOLIDIFY')
            m.thickness, m.offset = .025, 0
            evaluate(o)
    bracos(c, camisa, skin, curta=True, grossura=.95)
    for s_, lado in ((-1, 'D'), (1, 'E')):
        with parte('braco_' + lado, 250):
            a, b, _ = ombros(c, s_)
            p = a.lerp(b, .45)
            for i in range(8):
                ang = i * PI / 4
                d = (b - a).normalized()
                u = d.orthogonal().normalized()
                q = p + (u * math.cos(ang) + d.cross(u) * math.sin(ang)) * .13
                cyl('farrapo', q, q + d * (.10 + .06 * (i % 3)), .05, .006, camisa, seg=8, bevel=0)
    pernas(tinta('calca', '#4e3f34', 1.0), 'descalco', pele=skin)
    return c.ombro, r.zc, r.mt


# ================================================================ 11. soldado de máscara
def soldado():
    skin = pele('#c99069', .6)
    oliva = tinta('oliva', '#6f7432', .85)
    borracha = tinta('borracha', '#26292a', .35, .3)
    laranja = tinta('filtro', '#e4731c', .75)
    farda = camuflado()
    r = Rosto('redonda', skin, zc=1.74, queixo=False, semente=111, facetas=70)
    r.orelhas(tam=1.15, z=0)
    zc = r.zc
    with parte('cabeca', 2400):
        casco = [ellipsoid('face', (0, -.28, zc - .10), (.47, .34, .42), borracha),
                 ellipsoid('focinho', (0, -.55, zc - .24), (.24, .20, .21), borracha)]
        m = sculpt('mascara', casco, borracha, voxel=.012, smooth=4)
        carve(m, 34, .016, seed=6)
    ms = Surf(m)
    for s in (-1, 1):
        cx, cz = s * .205, zc + .07
        y = ms.front(cx, cz).y - .045
        with parte('cabeca', 900):
            cyl('copo', (cx, y + .10, cz), (cx, y - .005, cz), .18, .17, oliva, seg=40, bevel=.02)
            torus('aro', (cx, y - .012, cz), .162, .030, MAT['latao'], rot=(PI / 2, 0, 0), seg=40, rseg=10)
            cyl('lente', (cx, y + .01, cz), (cx, y - .014, cz), .140, mat=MAT['branco'], seg=40, bevel=.006)
            ellipsoid('pupila', (cx - s * .018, y - .022, cz - .030), (.048, .014, .052), MAT['tinta'], seg=20, rings=12)
            ellipsoid('brilho', (cx - s * .002, y - .036, cz - .010), (.014, .006, .014), MAT['branco'], seg=10, rings=8)
            palpebra = [(cx + math.cos(a) * .140, cz + math.sin(a) * .140) for a in [PI * (.12 + .76 * i / 16) for i in range(17)]]
            slab('palpebra', palpebra, y - .022, .014, oliva, bevel=.003)
        with parte('cabeca', 500):
            tube('sobrancelha', [(s * .07, y - .02, zc + .24), (s * .20, y - .03, zc + .27), (s * .35, y + .05, zc + .30)],
                 [.022, .034, .016], MAT['tinta'], seg=12)
    with parte('queixo', 1800):
        for s in (-1, 1):
            a = V((s * .17, -.60, zc - .28))
            d = V((s * .80, -.52, -.30)).normalized()
            cyl('bocal', a, a + d * .10, .085, mat=MAT['ferro'], seg=24)
            cyl('filtro', a + d * .08, a + d * .27, .145, mat=laranja, seg=32, bevel=.025)
            for k in (.12, .175, .23):
                torus('friso', a + d * k, .148, .012, MAT['latao'], rot=d.to_track_quat('Z', 'Y').to_euler(), seg=32, rseg=8)
            cyl('tampa', a + d * .265, a + d * .30, .085, mat=MAT['ferro'], seg=24)
        cyl('valvula', (0, -.70, zc - .30), (0, -.80, zc - .33), .095, .082, MAT['ferro'], seg=28)
        torus('aro-valvula', (0, -.80, zc - .33), .06, .016, MAT['latao'], rot=(PI / 2 - .25, 0, 0), seg=24, rseg=8)
    with parte('cabeca', 800):
        for s in (-1, 1):
            x = r.lado(0, .05)
            for z0, z1 in ((.18, .30), (-.18, -.02)):
                strands('correia', [[(s * .40, -.34, zc + z0), (s * (x + .045), -.06, zc + (z0 + z1) / 2),
                                     (s * (x - .03), .32, zc + z1)]], .030, MAT['couro'], res=2)
    with parte('cabeca', 2200):
        elmo = torno('capacete', [(0, 0), (.50, -.02), (.66, -.035), (.685, .0), (.65, .035), (.60, .05), (.585, .14),
                                  (.52, .30), (.38, .43), (.20, .50), (0, .52)], oliva, seg=56)
        fita = torus('fita', (0, 0, .12), .588, .034, borracha, seg=56, rseg=8)
        rolo_c = V((-.44, -.47, .17))
        eixo = V((-.73, .68, 0)).normalized()
        papel = tinta('papel', '#f4f0e6', .0, .8)
        rolo = cyl('rolo', rolo_c - eixo * .12, rolo_c + eixo * .12, .125, mat=papel, seg=28, bevel=.02)
        tubo = cyl('tubo', rolo_c - eixo * .126, rolo_c + eixo * .126, .048, mat=MAT['cru'], seg=20, bevel=.004)
        folha = tira([rolo_c + V((-.03, -.12, 0)), rolo_c + V((-.06, -.16, -.16)), rolo_c + V((-.03, -.13, -.30))], .19, papel,
                     .012, eixo=tuple(eixo), steps=6)
        M = Matrix.Translation((0, .03, zc + .34)) @ rot_about((0, 0, 0), math.radians(-7), 'X') \
            @ rot_about((0, 0, 0), math.radians(6), 'Y')
        transform([elmo, fita, rolo, tubo, folha], M)
    es = Surf(elmo)
    with pintura(PECAS[-1]):
        rede = tinta('rede', '#3a3d1c', .1)
        for k in (-.36, -.18, 0, .18, .36):
            strands('rede', [[es.top(k * math.sqrt(1 - (t / .62) ** 2), t, .006) for t in (-.5, -.25, 0, .25, .5)],
                             [es.top(t, k * math.sqrt(1 - (t / .62) ** 2) + .03, .006) for t in (-.5, -.25, 0, .25, .5)]],
                    .007, rede, res=1)
    c = Corpo('saco', farda, pregas=.02, npleat=9, pescoco=borracha)
    with pintura(c.p):
        for s in (-1, 1):
            decal(c.surf, poly([(s * .14, .90), (s * .38, .90), (s * .38, .72), (s * .26, .69), (s * .14, .72)]),
                  pano('bolso', '#555a2a', 60), .022, 'bolso')
            decal(c.surf, disc(s * .26, .86, .025, .025), MAT['latao'], .03, 'botao', rings=3, seg=14)
    c.gola(pano('gola-farda', '#454a22', 70), .30)
    c.cinto(tinta('cinto', '#3a3520', .5, .5), z=.24, raio=.055)
    with parte('tronco', 800):
        for x in (-.44, -.22, .22, .44):
            p = c.surf.front(x, .22, .09)
            box('bolsinha', p, (.15, .11, .19), pano('lona', '#6a6232', 40), bevel=.03, rot=(0, 0, x * .9))
        y = c.surf.front(0, .80, .07).y
        strands('corrente', [[c.surf.front(x, z, .04) for x, z in ((s * .15, 1.12), (s * .07, .94))] + [V((0, y, .84))]
                             for s in (-1, 1)], .010, MAT['ferro'])
        for i, (x, giro) in enumerate(((-.035, .25), (.04, -.15))):
            box('plaquinha', (x, y - .012 * i, .76), (.085, .018, .135), MAT['ferro'], bevel=.028, rot=(0, giro, 0))
    bracos(c, farda, skin, punho=pano('punho-farda', '#454a22', 70), grossura=1.04)
    pernas(farda, 'bota', sapato=tinta('coturno', '#1c1a16', .8, .3), canela=farda)
    return c.ombro, r.zc, zc - .30


# ================================================================ 12. profeta
def profeta():
    skin = pele('#c48c67', .85)
    alvo = tinta('barba', '#e4ded0', .4, .42)
    sombra_barba = tinta('fio', '#b9b0a0', .1)
    saco = fabric('estopa', '#80603a', weave=26, sheen=.15, mottled=.38, bump_strength=1.0)
    r = Rosto('longa', skin, zc=1.86, boca=-.40, larg=.36, abertura=.09, semente=121)
    r.orelhas(tam=1.2, z=-.02)
    r.nariz('comprido', pele('#b06a50', .6), .92)
    r.olhos(x=.175, z=.095, dz=.022, tam=((.128, .124), (.086, .082)), palpebra=0, olhar=(.004, -.004), pupila=.026)
    r.sobrancelhas([(-.035, .265), (-.19, .375), (-.44, .34)], [(.035, .235), (.19, .275), (.43, .39)], alvo,
                   raios=((.045, .068, .012), (.045, .068, .012)))
    r.bochechas(x=.30, z=-.11, r=.07)
    r.boca(labio=tinta('labio', '#9a5048'), ouro=(), falta=(0, 2), n=4, baixo=2)
    r.bigode('morsa', alvo, 1.04, sombra_barba)
    with parte('queixo', 2400):
        rnd = random.Random(9)
        fios = []
        topo = r.mt - r.abertura - .10
        for i, x in enumerate((-.30, -.21, -.12, -.04, .04, .12, .21, .30)):
            comp = .90 - abs(x) * 1.5 + rnd.uniform(-.06, .06)
            fios.append(tube('barba', [(x * .95, -.34 + abs(x) * .45, topo + .04 + abs(x) * .28),
                                       (x * 1.15, -.58 + abs(x) * .30, topo - comp * .25),
                                       (x * .90, -.66 + abs(x) * .25, topo - comp * .60),
                                       (x * .55 + rnd.uniform(-.05, .05), -.68 + abs(x) * .2, topo - comp)],
                             [.085, .10, .075, .008], alvo, seg=16))
        fios.append(tube('base', [(-.38, -.20, topo + .14), (0, -.46, topo - .03), (.38, -.20, topo + .14)],
                         [.07, .10, .07], alvo, seg=16))
        barba = sculpt('barba', fios, alvo, voxel=.012, smooth=2)
        carve(barba, 40, .012, seed=9)
    bs = Surf(barba)
    with pintura(PECAS[-1]):
        linhas = []
        for x in (-.24, -.15, -.07, .01, .09, .17, .25):
            topo = r.mt - r.abertura - .14
            linhas.append([bs.front(x * k, topo - d, .003) for k, d in ((.9, .02), (1.1, .18), (.9, .36), (.65, .52))])
        strands('fios', linhas, .006, sombra_barba, res=1)
    with parte('cabeca', 2600):
        rnd = random.Random(10)
        tufos = []
        s = r.surf
        for x, y, dx, h in ((-.24, -.12, -.16, .34), (-.08, -.20, -.04, .48), (.10, -.18, .08, .44), (.25, -.08, .20, .30),
                            (-.20, .12, -.10, .42), (.02, .08, .02, .58), (.21, .14, .14, .40), (-.06, .28, -.02, .34),
                            (.12, .30, .10, .30)):
            base = s.top(x, y, -.05)
            tufos.append(tube('tufo', [base, base + V((dx * .35, 0, h * .6)), base + V((dx, rnd.uniform(-.07, .07), h))],
                              [.12, .078, .006], alvo, seg=14))
        o = sculpt('topete', tufos, alvo, voxel=.012, smooth=2)
        carve(o, 40, .014, seed=12)
    mechas(r, alvo, n=7, z0=.30, comp=.80, grossura=1.1, semente=6)
    c = Corpo('saco', saco, pregas=.08, npleat=10, pescoco=skin)
    with pintura(c.p):
        remendo = estampa('chita_remendo', '#b4232a', ['#f3c13a', '#f4eee0', '#2d74b8'], 25, 2.4)
        for pts in ([(-.52, .80), (-.32, .84), (-.30, .66), (-.50, .62)], [(.28, .44), (.46, .42), (.48, .24), (.30, .22)]):
            decal(c.surf, poly(pts), remendo, .022, 'remendo')
            stitches(c.surf, [c.surf.front(x, z) for x, z in pts + [pts[0]]], MAT['creme'], spacing=.06, width=.045,
                     r=.008, off=.03)
    corda = tinta('corda', '#c9a46a', .2, .7)
    c.cinto(corda, z=.30, raio=.042)
    with parte('tronco', 500):
        p = c.surf.front(.24, .30, .08)
        ellipsoid('no', p, (.085, .06, .07), corda, seg=20, rings=14)
        for dx in (-.03, .06):
            strands('ponta', [[p, p + V((dx, -.04, -.17)), p + V((dx * 1.6, -.05, -.34))]], .034, corda, res=2)
    bracos(c, saco, skin, grossura=.95)
    with parte('tronco', 300):
        cyl('vara', (-.30, .52, .10), (-1.06, .40, 2.32), .042, mat=MAT['cru'], seg=14)
    placa('tronco', (-1.07, .34, 2.46), .92, .62, [('O FIM', .17, .135, MAT['letra']), ('ESTÁ PRÓXIMO', .088, -.03, MAT['tinta']),
                                                   ('(depois desta rodada)', .064, -.185, MAT['tinta'])],
          giro=(0, -.13, -.06), fundo=tinta('papelao', '#caa46a', .35, .75), moldura=tinta('risco', '#8a6a40', .1, .7))
    pernas(saco, 'descalco', pele=skin, canela=skin)
    return c.ombro, r.zc, r.mt


# ================================================================ 13. síndico
def sindico():
    skin = pele('#cd8f6a', .9)
    preto = tinta('cabelo', '#221a1c', .8, .3)
    camisa = estampa('chita_sindico', '#b4232a', ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8'], 7)
    r = Rosto('pera', skin, zc=1.72, boca=-.355, larg=.40, abertura=.11, semente=5)
    r.orelhas()
    r.nariz('cunha', pele('#c2604a', .9), 1.1)
    r.olhos(x=.18, z=.095, dz=.02, tam=((.125, .10), (.108, .084)), palpebra=.5, olhar=(.028, -.028))
    r.sobrancelhas([(-.035, .185), (-.18, .228), (-.37, .285)], [(.04, .235), (.18, .365), (.34, .295)], preto)
    r.bochechas(x=.37, z=-.085, r=.095)
    r.boca(ouro=(2,), n=4, baixo=3)
    r.bigode('retorcido', preto, 1.0, tinta('sulco', '#54403c', .1))
    with pintura(r.p):
        for y0 in (-.37, -.28, -.18, -.07, .06):
            ribbon(r.surf, [(-.43, y0 + .04), (-.20, y0 - .015), (.08, y0 + .015), (.30, y0 + .07), (.41, y0 + .15)],
                   [.008, .024, .020, .016, .004], preto, off=.008, name='fio', top=True)
    mechas(r, preto, n=6, z0=.33, comp=.35, semente=2)
    with parte('cabeca', 900):
        nuca = ellipsoid('nuca', (0, .33, r.zc + .04), (.46, .20, .30), preto)
        remesh(nuca, .013, 0)
        carve(nuca, 40, .03, seed=41)
    c = Corpo('saco', camisa, pregas=.085, npleat=11, pescoco=MAT['cru'])
    c.gola(pano('gola', '#efe6d2', 90), .33)
    c.gravata(pano('gravata', '#1f1a22', 90, .3), .14, .52)
    c.botoes(MAT['amarelo'], x=.24, zs=(.86, .72), r=.035)
    c.cinto(MAT['couro'], z=.28, raio=.045)
    with parte('tronco', 1400):
        a = c.surf.front(-.25, .42, .10)
        torus('argola', a + V((0, -.01, -.09)), .10, .018, MAT['latao'], rot=(PI / 2, 0, .15), seg=32, rseg=8)
        for k in range(7):
            ang = math.radians(-54 + k * 18)
            topo = a + V((math.sin(ang) * .10, -.015 - .012 * (k % 3), -.09 - math.cos(ang) * .10))
            d = V((math.sin(ang) * .8, 0, -math.cos(ang))).normalized()
            mat = MAT['latao'] if k % 3 else MAT['ouro']
            torus('chave', topo + d * .04, .040, .014, mat, rot=(PI / 2, 0, 0), seg=20, rseg=8)
            fim = topo + d * (.20 + .025 * (k % 2))
            cyl('haste', topo + d * .075, fim, .015, mat=mat, seg=10, bevel=.003)
            lado = V((d.z, 0, -d.x))
            for j in (0, 1):
                box('dente-chave', fim - d * (.012 + j * .035) + lado * .024, (.040, .022, .022), mat, bevel=.003,
                    rot=(0, -ang * .8, 0))
    bracos(c, camisa, skin, punho=pano('punho', '#efe6d2', 90))
    with parte('tronco', 300):
        cyl('cabo', (.42, .46, .18), (1.02, .30, 1.86), .040, mat=MAT['cru'], seg=14)
    placa('tronco', (1.06, .26, 2.05), .80, .56, [('MULTA', .185, .055, MAT['letra']),
                                                  ('POR RESPIRAR', .077, -.13, MAT['tinta'])], giro=(0, .14, .07))
    pernas(tinta('calca', '#6a4a33', 1.0), 'chinelo', sapato=MAT['azul'], meia=preto)
    return c.ombro, r.zc, r.mt


# ================================================================ cenário
def banco():
    with parte('raiz', 1600):
        banquinho()
    return None


def mesa():
    toalha = estampa('chita_mesa', '#14487a', ['#e5483a', '#f3c13a', '#f4eee0', '#e9698f'], 31, .55)
    R = 3.15
    with parte('raiz', 5000):
        torno('tampo', [(0, .24), (R - .06, .24), (R, .27), (R, .33), (R - .06, .36), (0, .36)], MAT['cru'], seg=96)

        def babado(v):
            a = math.atan2(v.y, v.x)
            if v.z < .30:
                f = 1 + .012 * math.sin(a * 44)
                v.x *= f
                v.y *= f
                v.z += .05 * abs(math.sin(a * 22)) if v.z < .02 else 0
            return v

        torno('toalha', [(0, .372), (R - .45, .372), (R - .02, .38), (R + .035, .35), (R + .05, .24), (R + .06, .02)],
              toalha, seg=176, deforma=babado)
        torus('barrado', (0, 0, .372), R - .50, .016, MAT['amarelo'], seg=96, rseg=8)
        for k in range(6):
            a = 2 * PI * k / 6
            cyl('pe', (math.cos(a) * 2.1, math.sin(a) * 2.1, .25), (math.cos(a) * 2.35, math.sin(a) * 2.35, -.86), .15, .11,
                MAT['azul'], seg=20)
    return None


ELENCO = {f.__name__: f for f in (coveiro, viuva, padre, executivo, atendente, estagiario, tio, peao, perua, zumbi,
                                  soldado, profeta, sindico, banco, mesa)}

if __name__ == '__main__':
    for nome in sys.argv[sys.argv.index('--') + 1:]:
        cenario = nome in ('banco', 'mesa')
        produzir(nome, ELENCO[nome], res=1024 if nome == 'banco' else 2048, foto=not cenario)
