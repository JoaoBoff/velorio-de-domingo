"""O que fica em volta da plateia em cada cenário, para o lugar não parecer vazio: duas peças grandes nas pontas
da arquibancada e quatro painéis na parede do fundo.

    python entorno.py -- pipoca canhao mural_circo vitrola geladeira mural_boteco confessionario orgao mural_capela

As peças têm o chão em z = 0 e a frente em -Y. Os murais já saem curvados, para encaixar na parede redonda.
"""
import os
import sys

import bpy  # noqa: F401  (com o pacote do pip, ele precisa vir antes do bmesh)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cenario import *  # noqa: E402,F403
from cenario import estrela, garrafa  # noqa: E402

PAREDE = 17.0  # distância do meio do picadeiro até os painéis, nas unidades do kit
LUGARES = (-52, -27, 27, 52)  # em graus, a partir do fundo


def entalhar(o, n=14, fundo=.02, semente=1, voxel=.035):
    remesh(o, voxel, 0)
    carve(o, n, fundo, seed=semente)
    return o


def roda_de_raios(x, y, z, r, mat, aro):
    gira = (PI / 2, 0, 0)
    torus('aro', (x, y, z), r, r * .10, aro, rot=gira, seg=28, rseg=6)
    for k in range(5):
        a = PI * k / 5
        d = V((math.cos(a), 0, math.sin(a))) * r
        cyl('raio', V((x, y, z)) - d, V((x, y, z)) + d, r * .05, mat=mat, seg=8)
    cyl('cubo', (x, y - .08, z), (x, y + .08, z), r * .18, mat=MAT['amarelo'], seg=12)


def pipoca():
    """Carrinho de pipoca com toldo listrado."""
    with parte('raiz', 700, dens=1.2):
        entalhar(box('caixa', (0, 0, 1.05), (2.1, 1.3, 1.0), MAT['vermelho'], bevel=.05), semente=1)
        entalhar(box('tampo', (0, 0, 1.60), (2.3, 1.5, .12), MAT['cru'], bevel=.03), semente=2)
    with parte('raiz', 500):
        for s in (-1, 1):
            roda_de_raios(s * .62, -.78, .44, .42, MAT['creme'], MAT['azul'])
    with parte('raiz', 500):
        for x in (-.98, .98):
            for y in (-.58, .58):
                cyl('poste', (x, y, 1.6), (x, y, 3.1), .055, mat=MAT['amarelo'], seg=10)
    milho = tinta('pipoca', '#fbf1cf', .15, .6)
    with parte('raiz', 1400):
        rnd = random.Random(4)
        gr = [ellipsoid('p', (rnd.uniform(-.80, .80), rnd.uniform(-.42, .42), 1.72 + rnd.uniform(0, .42)), (rnd.uniform(.09, .14),) * 3, milho, seg=10, rings=8) for _ in range(110)]
        entalhar(sculpt('monte', gr, milho, voxel=.02, smooth=0), 30, .02, 5, .022)
    lona = fabric('toldo', '#f3ead6', weave=60, sheen=.3, mottled=.15, stripes=('#c1362c', 9.0, 0))
    with parte('raiz', 600, dens=1.2):
        torno('toldo', [(1.62, 3.05), (1.60, 3.12), (.85, 3.60), (.10, 3.92), (0, 3.92)], lona, seg=16, deforma=lambda v: V((v.x, v.y * .72, v.z)))
        ellipsoid('bola', (0, 0, 4.0), (.15, .15, .15), MAT['amarelo'], seg=14, rings=10)
    with parte('raiz', 600):
        for k in range(9):
            a = PI + PI * (k + .5) / 9
            x, y = math.cos(a) * 1.58, math.sin(a) * 1.58 * .72
            meia = [(x + math.cos(-PI * i / 8) * .27, 3.08 + math.sin(-PI * i / 8) * .27) for i in range(9)]
            slab('lua', meia, y, .035, MAT[('vermelho', 'amarelo')[k % 2]], bevel=.006)
    placa('raiz', (0, -.72, 1.22), 1.66, .62, [('PIPOCA', .30, .07, MAT['letra']), ('DE ONTEM', .13, -.18, MAT['tinta'])], giro=(0, -.03, 0))


def canhao():
    """O canhão do homem-bala, apontado para o palco."""
    M = Matrix.Translation((0, 0, 1.25)) @ Matrix.Rotation(math.radians(62), 4, 'X')
    with parte('raiz', 1300, dens=1.3):
        o = torno('tubo', [(0, -1.25), (.42, -1.20), (.62, -.95), (.62, -.60), (.56, -.2), (.50, .9), (.50, 1.55), (.62, 1.60), (.62, 1.82), (.44, 1.82), (.42, 1.2), (0, 1.1)], MAT['azul'], seg=26)
        o.data.transform(M)
    with parte('raiz', 700):
        for z, r in ((-.78, .64), (.05, .56), (1.05, .52), (1.71, .645)):
            t = torus('arco', (0, 0, z), r, .05, MAT['amarelo'], seg=28, rseg=6)
            t.data.transform(M)
        b = ellipsoid('culatra', (0, 0, -1.34), (.16, .16, .16), MAT['amarelo'], seg=12, rings=8)
        b.data.transform(M)
    with parte('raiz', 400):
        for k in range(5):
            a = 2 * PI * k / 5
            e = estrela('estrela', 0, 0, 0, .17, MAT['vermelho'])
            e.data.transform(M @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((0, -.56, .5)))
    with parte('raiz', 900):
        for s in (-1, 1):
            a = box('carreta', (s * .74, .10, .95), (.16, 2.2, .42), MAT['vermelho'], bevel=.03)
            entalhar(a, 10, .02, 8 + s)
        cyl('eixo', (-1.05, 0, .72), (1.05, 0, .72), .07, mat=MAT['ferro'], seg=12)
    with parte('raiz', 800):
        antes = snapshot()
        for s in (-1, 1):
            roda_de_raios(0, s * .98, .72, .70, MAT['creme'], MAT['vermelho'])
        transform(list(added_since(antes)), Matrix.Rotation(PI / 2, 4, 'Z'))
    # As botas de quem ficou entalado.
    with parte('raiz', 500):
        for s in (-1, 1):
            t = tube('perna', [(s * .17, 0, 1.5), (s * .22, .05, 2.25), (s * .24, 0, 2.55)], [.13, .11, .10], MAT['branco'], seg=12, steps=5)
            p = ellipsoid('bota', (s * .24, -.10, 2.66), (.14, .26, .13), MAT['preto'], seg=14, rings=10)
            for o in (t, p):
                o.data.transform(M)
    placa('raiz', (.98, -1.35, .55), 1.25, .72, [('HOMEM-BALA', .145, .12, MAT['letra']), ('OCUPADO', .16, -.13, MAT['tinta'])], giro=(-.12, .05, .25))
    with parte('raiz', 200):
        cyl('pe', (.98, -1.30, 0), (.98, -1.30, .3), .05, mat=MAT['cru'], seg=10)


def painel(graus, fazer):
    """Monta um painel de frente para -Y e leva para o lugar dele na parede redonda."""
    antes = snapshot()
    fazer()
    ang = math.radians(graus)
    M = Matrix.Rotation(-ang, 4, 'Z') @ Matrix.Translation((0, PAREDE, 0))
    for o in added_since(antes):
        o.data.transform(M)


def quadro(fundo, semente, moldura='amarelo', larg=2.5, alt=3.1):
    with parte('raiz', 420, dens=1.3) as p:
        f = entalhar(box('fundo', (0, 0, 0), (larg, .12, alt), fundo, bevel=.03), 14, .02, semente, .045)
    with parte('raiz', 360):
        for s in (-1, 1):
            entalhar(box('lado', (s * larg / 2, -.05, 0), (.18, .22, alt + .22), MAT[moldura], bevel=.04), 8, .03, semente + s, .05)
            entalhar(box('topo', (0, -.05, s * alt / 2), (larg + .22, .22, .18), MAT[moldura], bevel=.04), 8, .03, semente + 4 + s, .05)
    return p, f


def dizeres(p, linhas, y=-.09):
    with pintura(p):
        for t, tam, z, mat in linhas:
            text(t, tam, mat, (0, y, z), jitter=.03, seed=len(t), bold=.02)


def mural_circo():
    """Os cartazes das atrações que não vieram."""
    def magico():
        p, _ = quadro(MAT['azul'], 11)
        with parte('raiz', 420):
            antes = snapshot()
            torno('cartola', [(0, 0), (.62, 0), (.62, .07), (.38, .08), (.42, .78), (0, .78)], MAT['preto'], seg=20)
            torno('fita', [(.39, .09), (.40, .10), (.41, .26), (.38, .27)], MAT['vermelho'], seg=20)
            transform(list(added_since(antes)), Matrix.Translation((0, -.15, -.25)) @ Matrix.Rotation(.18, 4, 'Y') @ Matrix.Scale(.45, 4, (0, 1, 0)))
        dizeres(p, [('O MÁGICO', .34, 1.05, MAT['amarelo']), ('SUMIU COM', .24, -.72, MAT['branco']), ('O PIX', .36, -1.12, MAT['amarelo'])])

    def vidente():
        p, _ = quadro(tinta('roxo', '#5b2a6e', .9), 12)
        with parte('raiz', 420):
            ellipsoid('bola', (0, -.16, .10), (.52, .24, .52), tinta('cristal', '#8fc7d8', .2, .12), seg=20, rings=14)
            torno('base', [(0, 0), (.44, 0), (.34, .22), (0, .22)], MAT['ouro'], seg=18, deforma=lambda v: V((v.x, v.y * .5 - .12, v.z - .58)))
        with pintura(p):
            for s in (-1, 1):
                estrela('e', s * .85, -.08, .55 * s, .14, MAT['amarelo'])
        dizeres(p, [('A VIDENTE', .32, 1.05, MAT['amarelo']), ('JÁ SABIA', .30, -.95, MAT['branco'])])

    def faquir():
        p, _ = quadro(MAT['vermelho'], 13)
        caixao = [(-.20, .72), (.20, .72), (.40, .36), (.22, -.62), (-.22, -.62), (-.40, .36)]
        with parte('raiz', 420):
            slab('caixao', caixao, -.13, .12, MAT['cru'], bevel=.03)
            for k in range(5):
                a = k * 1.3
                h, b = V((math.cos(a) * .85, -.32, .05 + math.sin(a) * .75)), V((math.cos(a) * .12, -.18, .05 + math.sin(a) * .12))
                cyl('espada', h, b, .035, .012, MAT['ferro'], seg=6)
                cyl('punho', h, h + (h - b) * .22, .045, mat=MAT['amarelo'], seg=8)
        dizeres(p, [('O FAQUIR', .34, 1.10, MAT['amarelo']), ('ERROU', .38, -1.05, MAT['branco'])])

    def leao():
        p, _ = quadro(MAT['creme'], 14, 'vermelho')
        sol_com_cara(0, -.10, .08, .78, 20)
        dizeres(p, [('O LEÃO', .36, 1.08, MAT['letra']), ('VIROU VEGANO', .215, -1.05, MAT['tinta'])])

    for graus, f in zip(LUGARES, (magico, vidente, leao, faquir)):
        painel(graus, f)


def vitrola():
    """A vitrola de ficha, que só toca sofrência."""
    arco = lambda w, h, z0: [(-w, z0), (w, z0), (w, h)] + [(math.cos(PI * k / 14) * w, h + math.sin(PI * k / 14) * w * .85) for k in range(1, 14)] + [(-w, h)]  # noqa: E731
    with parte('raiz', 800):
        o = slab('corpo', arco(1.05, 2.1, .12), 0, .95, MAT['cru'], bevel=.06)
        entalhar(o, 24, .03, 3, .045)
    with parte('raiz', 900, dens=1.2):
        for r, mat in ((.98, 'amarelo'), (.80, 'vermelho'), (.64, 'amarelo')):
            pts = [V((-r, -.52, .55)), V((-r, -.52, 1.4)), V((-r, -.52, 2.1))] + [V((-math.cos(PI * k / 12) * r, -.52, 2.1 + math.sin(PI * k / 12) * r * .85)) for k in range(1, 12)] + [V((r, -.52, 2.1)), V((r, -.52, 1.4)), V((r, -.52, .55))]
            strands('tubo', [pts], .065, MAT[mat], res=2)
    with parte('raiz', 420, dens=1.6) as p:
        slab('vidro', arco(.52, 2.05, 1.45), -.47, .05, MAT['azul'], bevel=.01)
    with pintura(p):
        cyl('disco', (0, -.51, 2.02), (0, -.515, 2.02), .36, mat=MAT['preto'], seg=32)
        cyl('selo', (0, -.52, 2.02), (0, -.525, 2.02), .13, mat=MAT['vermelho'], seg=20)
    with parte('raiz', 500):
        for k in range(7):
            box('grade', (-.45 + k * .15, -.50, .72), (.05, .06, .85), MAT['ouro'], bevel=.01)
        for s in (-1, 1):
            for z in (.06,):
                box('pe', (s * .8, 0, z), (.3, .8, .12), MAT['preto'], bevel=.03)
    placa('raiz', (0, -.58, 1.28), 1.45, .34, [('SÓ SOFRÊNCIA', .17, 0, MAT['letra'])], giro=(0, .03, 0), pregos=False)


def geladeira():
    """A geladeira do boteco, de porta amarrada, com garrafas em cima e engradados do lado."""
    with parte('raiz', 900, dens=1.1):
        entalhar(box('corpo', (0, 0, 1.75), (1.75, 1.2, 3.1), MAT['amarelo'], bevel=.12), 22, .03, 6, .05)
    with parte('raiz', 400):
        entalhar(box('porta', (0, -.64, 1.45), (1.60, .12, 2.2), MAT['amarelo'], bevel=.05), 12, .02, 7, .045)
        entalhar(box('porta2', (0, -.64, 2.93), (1.60, .12, .62), MAT['amarelo'], bevel=.05), 8, .02, 8, .045)
    with parte('raiz', 300):
        for z, h in ((1.9, .6), (2.9, .3)):
            cyl('puxador', (-.62, -.80, z - h / 2), (-.62, -.80, z + h / 2), .05, mat=MAT['ferro'], seg=10)
        for s in (-1, 1):
            box('pe', (s * .65, 0, .1), (.22, .9, .2), MAT['preto'], bevel=.03)
        strands('corda', [[V((-.95, -.35, 1.05)), V((-.5, -.76, 1.0)), V((.3, -.76, 1.06)), V((.95, -.35, 1.0))]], .045, MAT['cru'], res=2)
    placa('raiz', (.10, -.73, 2.05), 1.15, .55, [('GELADA', .24, .07, MAT['letra']), ('MAIS OU MENOS', .105, -.15, MAT['tinta'])], giro=(0, .05, 0))
    verde, ambar = tinta('verde', '#1e6b45', .7), tinta('ambar', '#8a4a1a', .5)
    for k in range(5):
        with parte('raiz', 150):
            garrafa(-.62 + k * .30, .05 * (-1) ** k, 3.30, .72, (verde, ambar)[k % 2], MAT[('creme', 'vermelho')[k % 2]], 70 + k)
    with parte('raiz', 700):
        for k in range(2):
            z = .06 + k * .58
            for s in (-1, 1):
                for h in (.10, .28, .46):
                    box('ripa', (1.72, s * .40 - .1, z + h), (1.0, .05, .14), MAT[('vermelho', 'azul')[k]], bevel=.012)
                    box('ripa', (1.72 + s * .48, -.1, z + h), (.05, .78, .14), MAT[('vermelho', 'azul')[k]], bevel=.012)


def mural_boteco():
    """As placas do boteco."""
    def garcom():
        p, _ = quadro(MAT['creme'], 21, 'vermelho')
        with parte('raiz', 400):
            antes = snapshot()
            torno('prato', [(0, 0), (.66, .04), (.70, .09), (.40, .05), (0, .05)], MAT['branco'], seg=22)
            for k in range(5):
                ellipsoid('comida', (math.cos(k * 1.3) * .26, math.sin(k * 1.3) * .26, .12), (.20, .20, .12), MAT[('vermelho', 'amarelo', 'cru')[k % 3]], seg=10, rings=8)
            transform(list(added_since(antes)), Matrix.Translation((0, -.12, .12)) @ Matrix.Rotation(math.radians(65), 4, 'X'))
        dizeres(p, [('PF DO', .28, 1.15, MAT['tinta']), ('FINADO', .36, .82, MAT['letra']), ('SOBROU UM', .25, -1.05, MAT['tinta'])])

    def karaoke():
        p, _ = quadro(MAT['azul'], 22)
        with parte('raiz', 400):
            antes = snapshot()
            torno('cabo', [(0, -.8), (.12, -.8), (.17, .05), (.20, .10), (0, .10)], MAT['preto'], seg=14)
            ellipsoid('globo', (0, 0, .30), (.28, .28, .28), MAT['ferro'], seg=16, rings=12)
            torus('aro', (0, 0, .12), .22, .04, MAT['amarelo'], seg=18, rseg=6)
            transform(list(added_since(antes)), Matrix.Translation((.05, -.22, .10)) @ Matrix.Rotation(.6, 4, 'Y'))
        dizeres(p, [('KARAOKÊ', .36, 1.08, MAT['amarelo']), ('ATÉ A VIÚVA', .21, -.85, MAT['branco']), ('CHORAR', .30, -1.16, MAT['amarelo'])])

    def torresmo():
        p, _ = quadro(tinta('verde', '#1e6b45', .9), 23)
        with parte('raiz', 400):
            antes = snapshot()
            torno('caneca', [(0, -.5), (.40, -.5), (.43, .38), (.36, .38), (0, .3)], MAT['amarelo'], seg=18)
            torus('asa', (.52, 0, -.06), .24, .07, MAT['amarelo'], rot=(PI / 2, 0, 0), seg=18, rseg=8)
            for k in range(7):
                ellipsoid('espuma', (math.cos(k * .9) * .24, math.sin(k * .9) * .24, .42 + .03 * (k % 2)), (.20, .20, .16), MAT['branco'], seg=10, rings=8)
            transform(list(added_since(antes)), Matrix.Translation((-.10, -.28, .08)) @ Matrix.Rotation(-.1, 4, 'Y') @ Matrix.Scale(.6, 4, (0, 1, 0)))
        dizeres(p, [('PROMOÇÃO', .31, 1.10, MAT['amarelo']), ('BEBA DUAS', .25, -.82, MAT['branco']), ('PAGUE TRÊS', .25, -1.14, MAT['branco'])])

    def time():
        p, _ = quadro(MAT['vermelho'], 24)
        with parte('raiz', 400):
            torno('taca', [(0, -.6), (.32, -.6), (.30, -.45), (.08, -.35), (.08, -.10), (.40, .15), (.48, .62), (.40, .62), (0, .2)], MAT['ouro'], seg=18, deforma=lambda v: V((v.x, v.y * .5 - .22, v.z + .05)))
            for s in (-1, 1):
                torus('alca', (s * .55, -.22, .40), .19, .045, MAT['ouro'], rot=(PI / 2, 0, 0), seg=16, rseg=6)
        dizeres(p, [('CAMPEÃO', .32, 1.10, MAT['amarelo']), ('DE FIADO', .27, -.86, MAT['branco']), ('1987', .30, -1.18, MAT['amarelo'])])

    for graus, f in zip(LUGARES, (garcom, karaoke, torresmo, time)):
        painel(graus, f)


def confessionario():
    """O confessionário com fila e horário."""
    with parte('raiz', 900):
        entalhar(box('corpo', (0, .15, 1.75), (2.9, 1.1, 3.3), MAT['cru'], bevel=.06), 26, .03, 31, .05)
        entalhar(box('base', (0, .05, .12), (3.2, 1.5, .24), MAT['cru'], bevel=.04), 10, .02, 32, .05)
    veludo = fabric('cortina', '#7a1a2a', weave=60, sheen=.5, mottled=.25)
    with parte('raiz', 900, dens=1.2):
        for s in (-1, 1):
            pregueado('cortina', veludo, .86, 2.9, .35, s * .88, -.50, 4, semente=5 + s, prof=.06)
    with parte('raiz', 500):
        entalhar(box('porta', (0, -.44, 1.55), (.74, .12, 2.5), MAT['azul'], bevel=.03), 8, .02, 33)
        for k in range(4):
            box('ripa', (0, -.52, 2.05 + k * .17), (.52, .05, .07), MAT['ouro'], bevel=.01)
        for x in (-1.40, -.42, .42, 1.40):
            torno('coluna', [(.11, .25), (.13, .32), (.08, .42), (.10, 1.6), (.08, 2.9), (.13, 3.02), (.12, 3.1)], MAT['creme'], seg=12).data.transform(Matrix.Translation((x, -.52, 0)))
    with parte('raiz', 700, dens=1.2):
        topo = [(-1.65, 3.35), (1.65, 3.35), (1.65, 3.55), (.9, 3.85), (0, 4.45), (-.9, 3.85), (-1.65, 3.55)]
        entalhar(slab('frontao', topo, -.15, .9, MAT['vermelho'], bevel=.04), 14, .03, 34, .05)
        box('cornija', (0, -.28, 3.38), (3.45, 1.1, .14), MAT['ouro'], bevel=.04)
        box('cruz', (0, -.15, 4.78), (.11, .10, .70), MAT['ouro'], bevel=.02)
        box('cruz2', (0, -.15, 4.88), (.40, .10, .11), MAT['ouro'], bevel=.02)
    placa('raiz', (.05, -.68, 3.78), 1.30, .42, [('PEQUE ANTES', .135, .07, MAT['letra']), ('PAGUE DEPOIS', .115, -.11, MAT['tinta'])], giro=(0, .03, 0), pregos=False)


def orgao():
    """O órgão de tubos, desafinado desde a inauguração."""
    with parte('raiz', 800):
        entalhar(box('movel', (0, .1, .85), (2.9, 1.3, 1.6), MAT['cru'], bevel=.05), 20, .03, 41, .05)
        entalhar(box('ombro', (0, .30, 1.85), (3.1, .8, .5), MAT['azul'], bevel=.05), 10, .03, 42, .05)
    with parte('raiz', 1700):
        for k in range(11):
            x = (k - 5) * .262
            h = 1.15 + 1.15 * abs(k - 5) / 5
            cyl('tubo', (x, .18, 2.05), (x, .18, 2.05 + h), .115, mat=MAT['ouro'], seg=12, bevel=.02)
            cyl('boca', (x, .05, 2.28), (x, .07, 2.42), .06, mat=MAT['tinta'], seg=8)
    with parte('raiz', 500, dens=1.3) as p:
        box('teclado', (0, -.72, 1.30), (2.1, .50, .09), MAT['branco'], bevel=.02)
    with pintura(p):
        for k in range(13):
            box('preta', (-.94 + k * .157, -.66, 1.36), (.07, .30, .03), MAT['tinta'], bevel=.005)
    with parte('raiz', 500):
        for s in (-1, 1):
            torno('vela', [(.16, 1.65), (.17, 1.70), (.05, 1.74), (.05, 2.12), (0, 2.13)], MAT['creme'], seg=10).data.transform(Matrix.Translation((s * 1.28, -.35, 0)))
        entalhar(box('banco', (0, -1.45, .62), (1.5, .5, .12), MAT['vermelho'], bevel=.04), 8, .02, 43)
        for s in (-1, 1):
            box('pe', (s * .6, -1.45, .28), (.10, .36, .56), MAT['cru'], bevel=.02)
    placa('raiz', (0, -.16, 1.86), 1.55, .46, [('ACEITAMOS', .13, .09, MAT['tinta']), ('MARCHA FÚNEBRE', .135, -.10, MAT['letra'])], giro=(0, -.04, 0), pregos=False)


def mural_capela():
    """Nichos com os santos que ninguém canonizou."""
    def santo(nome, manto, pele_, semente, objeto):
        def f():
            nicho = [(-1.05, -1.25), (1.05, -1.25), (1.05, .55)] + [(math.cos(PI * k / 14) * 1.05, .55 + math.sin(PI * k / 14) * .95) for k in range(1, 14)] + [(-1.05, .55)]
            with parte('raiz', 400, dens=1.3):
                slab('fundo', nicho, .06, .10, tinta('ceu', '#14487a', .6), bevel=.02)
            with parte('raiz', 420):
                borda = [V((x, -.02, z)) for x, z in nicho[1:]] + [V((-1.05, -.02, -1.25))]
                strands('borda', [borda], .09, MAT['ouro'], res=2)
                entalhar(box('prateleira', (0, -.25, -1.30), (2.5, .75, .17), MAT['cru'], bevel=.03), 8, .02, semente)
            with parte('raiz', 700, dens=1.3):
                torno('manto', [(0, -1.2), (.44, -1.2), (.40, -.9), (.27, -.2), (.30, .10), (.14, .30), (0, .30)], tinta('manto', manto, .7), seg=16).data.transform(Matrix.Translation((0, -.28, 0)))
                ellipsoid('cabeca', (0, -.30, .50), (.22, .21, .26), pele(pele_, .5), seg=16, rings=12)
                torus('aura', (0, -.20, .55), .40, .045, MAT['ouro'], rot=(PI / 2, 0, 0), seg=24, rseg=6)
                for s in (-1, 1):
                    tube('braco', [(s * .26, -.28, .08), (s * .36, -.45, -.18), (s * .10, -.60, -.10)], [.10, .09, .07], tinta('manto', manto, .7), seg=10, steps=4)
                    ellipsoid('olho', (s * .08, -.49, .53), (.028, .02, .035), MAT['tinta'], seg=8, rings=6)
                ellipsoid('nariz', (0, -.53, .47), (.045, .06, .05), MAT['vermelho'], seg=8, rings=6)
                objeto()
            with parte('raiz', 200, dens=2.0) as p:
                box('faixa', (0, -.62, -1.52), (2.35, .06, .36), MAT['creme'], bevel=.03)
            dizeres(p, [(nome, .22, -1.52, MAT['letra'])], y=-.67)
        return f

    def antena():
        for r in (.14, .24, .34):
            strands('onda', [[V((math.cos(a) * r, -.62, .0 + math.sin(a) * r)) for a in [PI * .25 + PI * .5 * k / 6 for k in range(7)]]], .028, MAT['amarelo'], res=1)

    def boleto():
        box('boleto', (0, -.66, .0), (.46, .03, .30), MAT['branco'], bevel=.01, rot=(0, .15, 0))
        for k in range(6):
            box('barra', (-.15 + k * .06, -.68, .0), (.025, .02, .18), MAT['tinta'], bevel=.002, rot=(0, .15, 0))

    def ampulheta():
        torno('ampulheta', [(0, -.2), (.15, -.2), (.15, -.16), (.03, 0), (.15, .16), (.15, .2), (0, .2)], MAT['amarelo'], seg=12).data.transform(Matrix.Translation((0, -.66, .02)))

    def travesseiro():
        ellipsoid('travesseiro', (0, -.64, .02), (.32, .10, .19), MAT['branco'], seg=14, rings=10)

    # Entre um vitral e outro.
    for graus, f in zip((-40, -20, 20, 40), (santo('SÃO WI-FI', '#1f6f86', '#d99a74', 51, antena), santo('SANTA PACIÊNCIA', '#9e1f1a', '#8f5a3a', 52, ampulheta),
                           santo('SÃO BOLETO', '#5b4634', '#e3a782', 53, boleto), santo('SANTA SONECA', '#5b2a6e', '#b97a52', 54, travesseiro))):
        painel(graus, f)


PECAS_DO_ENTORNO = {'pipoca': (pipoca, 1024), 'canhao': (canhao, 1024), 'mural_circo': (mural_circo, 2048), 'vitrola': (vitrola, 1024), 'geladeira': (geladeira, 1024),
                    'mural_boteco': (mural_boteco, 2048), 'confessionario': (confessionario, 1024), 'orgao': (orgao, 1024), 'mural_capela': (mural_capela, 2048)}

if __name__ == '__main__':
    os.makedirs(os.path.join(AQUI, 'glb'), exist_ok=True)
    for nome in sys.argv[sys.argv.index('--') + 1:]:
        produzir(nome, lambda: PECAS_DO_ENTORNO[nome][0]() and None, res=PECAS_DO_ENTORNO[nome][1], foto=False)
