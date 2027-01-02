"""Peças de cenário do jogo, feitas com o mesmo kit dos bonecos: a roleta, o pódio, o bar, o altar
e o que a plateia joga (tomate, rosa e o respingo).

    python cenario.py -- roleta roda podio bar altar tomate rosa respingo tintas

Roda no Blender 5.3 ou com o pacote `bpy` do pip. Os GLB saem em glb/ e vão para jogo/bonecos;
`tintas` gera as texturas das fatias da roleta (tintas_cor.png e tintas_normal.png).
A referência é a tenda do conceito aprovado: postes vermelhos, bola amarela, trave azul e saia de chita.
"""
import os
import sys

import bpy  # noqa: F401  (com o pacote do pip, ele precisa vir antes do bmesh)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403
from elenco import estampa, pele, tinta  # noqa: E402

RAIO = 2.0


def estrela(nome, x, y, z, r, mat, giro=0.0):
    pontos = [(x + math.sin(giro + PI * i / 5) * r * (1 if i % 2 == 0 else .45),
               z + math.cos(giro + PI * i / 5) * r * (1 if i % 2 == 0 else .45)) for i in range(10)]
    return slab(nome, pontos, y, .03, mat, bevel=.006)


def trave(larg, z, alt=.30, prof=.22, y=0.0, estrelas=True):
    """Viga azul com dois frisos amarelos e estrelas, como a da tenda."""
    with parte('raiz', 900, dens=1.5) as p:
        v = box('trave', (0, y, z), (larg, prof, alt), MAT['azul'], bevel=.03)
        remesh(v, .03, 0)
        carve(v, 26, .03, seed=int(larg * 10))
        for s in (-1, 1):
            box('friso', (0, y - prof / 2, z + s * (alt / 2 - .035)), (larg - .04, .05, .045), MAT['amarelo'], bevel=.012)
    if estrelas:
        with pintura(p):
            for s in (-1, 1):
                for k in range(2):
                    estrela('estrela', s * (larg / 2 - .30 - k * .26), y - prof / 2 - .012, z, .085, MAT['vermelho'], .1 * s + k)
    return p


def bandeirolas(larg, z, y, n, mats=('vermelho', 'amarelo')):
    """Meias-luas penduradas na trave."""
    passo = larg / n
    with parte('raiz', 90 * n):
        for i in range(n):
            x = -larg / 2 + passo * (i + .5)
            r = passo * .49
            meia = [(x + math.cos(-PI * k / 12) * r, z + math.sin(-PI * k / 12) * r) for k in range(13)]
            slab('meia-lua', meia, y, .035, MAT[mats[i % len(mats)]], bevel=.008)


def roleta():
    """A armação, que fica parada: trave, cordas, seta e a cara no meio. O eixo passa pela origem."""
    osso = pele('#f3ead6', .9)
    r = Rosto('redonda', osso, zc=0, boca=-.33, larg=.44, abertura=.15, semente=207, facetas=90)
    r.orelhas(tam=.9)
    r.nariz('batata', pele('#c1362c', .7), 1.0)
    r.olhos(x=.19, z=.10, dz=.02, tam=((.135, .125), (.11, .10)), palpebra=.12, olhar=(.0, .045))
    r.sobrancelhas([(-.05, .27), (-.19, .36), (-.34, .31)], [(.05, .25), (.19, .30), (.34, .24)], MAT['preto'])
    r.bochechas(x=.37, z=-.10, r=.10)
    r.boca(labio=tinta('labio', '#9e1f1a'), ouro=(1,), n=4, baixo=3)
    for p in PECAS:
        for o in (*p['base'], *p['extra']):
            o.data.transform(Matrix.Translation((0, -.30, .02)) @ Matrix.Scale(.80, 4))

    # A trave fica por cima da roda, com a seta descendo até os pinos.
    alto = RAIO + .62
    trave(4.3, alto, .40, .34, y=.05)
    with parte('raiz', 900, dens=2.2) as p:
        chapa = box('chapa', (0, -.16, alto + .02), (2.30, .06, .36), MAT['creme'], bevel=.03)
    with pintura(p):
        text('QUE REGRA VEM?', .215, MAT['letra'], (0, -.20, alto + .01), jitter=.04, seed=9, bold=.03)
    with parte('raiz', 500, dens=1.5):
        seta = [(-.17, alto - .22), (.19, alto - .20), (.13, RAIO + .16), (.01, RAIO - .17), (-.12, RAIO + .15)]
        slab('seta', seta, -.20, .12, MAT['vermelho'], bevel=.03)
        cyl('prego', (.01, -.30, alto - .30), (.01, -.2, alto - .30), .05, mat=MAT['ouro'], seg=16)
    with parte('raiz', 1500):
        for s in (-1, 1):
            x = s * 1.85
            # Corda torcida em dois fios, que some na lona.
            for f in (0, PI):
                pts = [(x + math.cos(f + k * .55) * .034, .05 + math.sin(f + k * .55) * .034, alto + .15 + k * .085) for k in range(75)]
                strands('corda', [pts], .034, MAT['cru'], res=2)
            ellipsoid('bola', (s * 2.2, .05, alto), (.20, .20, .20), MAT['amarelo'])
            torus('no', (x, .05, alto + .22), .07, .035, MAT['cru'], seg=24, rseg=10)
    with parte('raiz', 400):
        box('espinha', (0, .30, alto / 2), (.34, .10, alto + .5), MAT['vermelho'], bevel=.03)
    return None


def roda():
    """O que gira: fundo de tábuas, aro vermelho e os pinos. As fatias são pintadas pelo jogo."""
    with parte('raiz', 1600):
        cyl('disco', (0, .02, 0), (0, .16, 0), RAIO - .02, mat=MAT['cru'], seg=96)
    gira = (PI / 2, 0, 0)
    with parte('raiz', 4200, dens=1.3) as p:
        perfil = [(RAIO - .09, .17), (RAIO - .09, -.10), (RAIO - .05, -.14), (RAIO + .07, -.14), (RAIO + .11, -.10), (RAIO + .11, .17)]
        aro = torno('aro', perfil + perfil[:1], MAT['vermelho'], seg=104, deforma=lambda v: V((v.x, v.z, v.y)))
        # O torno fecha as tampas; aqui o aro precisa do furo no meio.
        bm = bmesh.new()
        bm.from_mesh(aro.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if len(f.verts) > 8], context='FACES')
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(aro.data)
        bm.free()
    with parte('raiz', 1500):
        for raio in (RAIO - .10, RAIO + .10):
            torus('friso', (0, -.135, 0), raio, .022, MAT['amarelo'], rot=gira, seg=96, rseg=8)
    with parte('raiz', 2000):
        for k in range(26):
            a = 2 * PI * k / 26
            x, z = math.sin(a) * RAIO, math.cos(a) * RAIO
            cyl('pino', (x, -.12, z), (x, -.27, z), .034, .026, MAT['ouro'], seg=10, bevel=.006)
    with parte('raiz', 500):
        torus('cubo', (0, -.03, 0), .56, .06, MAT['amarelo'], rot=gira, seg=48, rseg=10)
    return None


# Cada degrau: centro em x, meia largura, altura, número e a cor da chita.
DEGRAUS = ((0, .98, 1.45, '1', '#b4232a', 41), (-2.06, 1.0, .98, '2', '#14487a', 42), (2.06, 1.0, .62, '3', '#5b2a6e', 43))


def podio():
    """Três degraus com saia de chita. A frente é -Y, o chão é z = 0."""
    for x, meia, alto, numero, fundo, semente in DEGRAUS:
        pano_ = estampa('chita_%s' % numero, fundo, ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8' if numero != '2' else '#e5483a'], semente, .55)
        with parte('raiz', 500):
            tampo = box('tampo', (x, 0, alto - .07), (meia * 2, 2.0, .14), MAT['cru'], bevel=.03)
            remesh(tampo, .035, 0)
            carve(tampo, 30, .025, seed=semente)
        # A saia dá a volta na frente e nos lados, em pregas.
        with parte('raiz', 1500, dens=1.3):
            n, linhas, verts, faces = 150, 8, [], []
            for j in range(linhas + 1):
                t = j / linhas
                for i in range(n + 1):
                    u = i / n * (2 * meia + 3.6)
                    if u < 1.8:
                        px, py, nx, ny = -meia, .9 - u, -1, 0
                    elif u < 1.8 + 2 * meia:
                        px, py, nx, ny = -meia + (u - 1.8), -.9, 0, -1
                    else:
                        px, py, nx, ny = meia, -.9 + (u - 1.8 - 2 * meia), 1, 0
                    onda_ = (.035 * math.sin(u * 14 + semente) + .02 * math.sin(u * 23)) * (.25 + t)
                    verts.append((x + px * .965 + nx * onda_, py + ny * onda_, (alto - .16) * (1 - t) + .02))
            for j in range(linhas):
                for i in range(n):
                    a = j * (n + 1) + i
                    faces.append((a, a + 1, a + n + 2, a + n + 1))
            mesh_obj('saia', verts, faces, pano_)
        with parte('raiz', 700, dens=1.4):
            v = box('trave', (x, -.99, alto - .10), (meia * 2 + .02, .12, .24), MAT['azul'], bevel=.025)
            remesh(v, .028, 0)
            carve(v, 16, .022, seed=semente + 7)
            for s in (-1, 1):
                box('friso', (x, -1.055, alto - .10 + s * .085), (meia * 2, .03, .036), MAT['amarelo'], bevel=.01)
        passo = meia * 2 / 7
        with parte('raiz', 600):
            for i in range(7):
                cx = x - meia + passo * (i + .5)
                meia_lua = [(cx + math.cos(-PI * k / 12) * passo * .49, alto - .22 + math.sin(-PI * k / 12) * passo * .49) for k in range(13)]
                slab('meia-lua', meia_lua, -.985, .035, MAT[('vermelho', 'amarelo')[i % 2]], bevel=.008)
        if numero == '1':
            placa('raiz', (x, -1.10, .60), 1.28, .84, [('CAMPEÃO', .20, .20, MAT['letra']), ('DO VELÓRIO', .145, -.02, MAT['tinta']),
                                                       ('MEUS PÊSAMES', .095, -.23, MAT['letra'])], giro=(0, .035, 0))
        else:
            placa('raiz', (x, -1.10, alto * .40), .48, min(.56, alto * .62), [(numero, .34 if numero == '2' else .26, 0, MAT['letra'])],
                  giro=(0, -.07 if numero == '2' else .06, 0), pregos=False)
    with parte('raiz', 1200):
        for x, alto in ((-3.06, .98), (-1.02, 1.45), (1.02, 1.45), (3.06, .62)):
            cyl('poste', (x, -1.0, 0), (x, -1.0, alto + .02), .085, .075, MAT['vermelho'], seg=14)
            ellipsoid('bola', (x, -1.0, alto + .11), (.13, .13, .13), MAT['amarelo'])
    return None


def garrafa(x, y, z, alt, corpo, rotulo, semente):
    """Garrafa torneada em madeira, com rótulo pintado. Cada uma sai um pouco torta."""
    rnd = random.Random(semente)
    r = alt * rnd.uniform(.15, .19)
    M = Matrix.Translation((x, y, z)) @ Euler((rnd.uniform(-.03, .03), rnd.uniform(-.05, .05), rnd.uniform(-.5, .5))).to_matrix().to_4x4()
    g = torno('garrafa', [(r * .9, 0), (r, .03), (r, alt * .55), (r * .85, alt * .64), (r * .36, alt * .76), (r * .32, alt * .93), (r * .42, alt * .94), (r * .42, alt)], corpo, seg=14)
    f = torno('rotulo', [(r * 1.03, alt * .16), (r * 1.05, alt * .18), (r * 1.05, alt * .44), (r * 1.03, alt * .46)], rotulo, seg=14)
    for o in (g, f):
        o.data.transform(M)


def bar():
    """A prateleira do boteco, que fica atrás do caixão, com um barril e uma pilha de engradados. Chão em z = 0."""
    verde, ambar = tinta('verde', '#1e6b45', .7), tinta('ambar', '#8a4a1a', .5)
    vidros = [verde, ambar, MAT['azul'], MAT['vermelho'], MAT['branco'], MAT['preto']]
    rotulos = [MAT['creme'], MAT['amarelo'], MAT['vermelho'], MAT['creme']]
    rnd = random.Random(51)
    L, H = 5.5, 3.5
    with parte('raiz', 700):
        for k in range(11):
            t = box('fundo', (-L / 2 + L * (k + .5) / 11, .22, H / 2), (L / 11 - .015, .08, H), verde, bevel=.015)
            remesh(t, .035, 0)
            carve(t, 8, .018, seed=300 + k)
    with parte('raiz', 900):
        for z in (.12, 1.15, 2.05, 2.90):
            p = box('tabua', (0, -.06, z), (L, .56, .09), MAT['cru'], bevel=.02)
            remesh(p, .035, 0)
            carve(p, 16, .02, seed=int(z * 100))
    for z in (1.15, 2.05, 2.90):
        with parte('raiz', 300, dens=1.3):
            box('friso', (0, -.35, z), (L, .04, .10), MAT['amarelo'], bevel=.015)
    n = 0
    for z, maior, passo in ((1.20, .78, .37), (2.10, .74, .36)):
        x = -L / 2 + .32
        while x < L / 2 - .25:
            if rnd.random() > .08:
                with parte('raiz', 230):
                    garrafa(x, -.08 + rnd.uniform(-.06, .06), z, maior * rnd.uniform(.72, 1.0), rnd.choice(vidros), rnd.choice(rotulos), n)
            n += 1
            x += passo * rnd.uniform(.85, 1.15)
    placa('raiz', (0, -.42, 3.10), 2.15, .72, [('FIADO', .27, .13, MAT['letra']), ('SÓ AMANHÃ', .19, -.17, MAT['tinta'])], giro=(0, -.04, 0))
    trave(L + .5, H + .05, .34, .34, y=-.05)
    bandeirolas(L, H - .12, -.26, 14)
    with parte('raiz', 900):
        for s in (-1, 1):
            p = cyl('poste', (s * (L / 2 + .08), -.1, 0), (s * (L / 2 + .08), -.1, H + .25), .13, .11, MAT['vermelho'], seg=18)
            ellipsoid('bola', (s * (L / 2 + .08), -.1, H + .40), (.20, .20, .20), MAT['amarelo'])
    # Barril, com a torneira virada para a mesa.
    bx = -3.72
    with parte('raiz', 900, dens=1.2):
        b = torno('barril', [(.46, 0), (.50, .04), (.60, .42), (.63, .70), (.60, .98), (.50, 1.36), (.46, 1.40)], MAT['cru'], seg=18)
        b.data.transform(Matrix.Translation((bx, -.3, 0)))
    with parte('raiz', 700):
        for z, r in ((.20, .565), (.50, .625), (.90, .625), (1.20, .565)):
            torus('arco', (bx, -.3, z), r, .03, MAT['ferro'], seg=32, rseg=6)
        cyl('torneira', (bx + .1, -.9, .32), (bx + .1, -1.1, .32), .05, mat=MAT['latao'], seg=12)
    placa('raiz', (bx, -.97, .72), .80, .40, [('CACHAÇA', .125, .05, MAT['letra']), ('DO FINADO', .085, -.10, MAT['tinta'])], giro=(0, .06, 0), pregos=False)
    for k in range(3):
        with parte('raiz', 230):
            garrafa(bx - .25 + k * .25, -.3 + .12 * (k % 2), 1.40, .62, vidros[k % 2], rotulos[k], 90 + k)
    # Engradados empilhados, cada um mais torto que o outro.
    for k, (ang, tom) in enumerate(((.05, 'vermelho'), (-.14, 'amarelo'), (.10, 'vermelho'))):
        M = Matrix.Translation((3.75 + .04 * k, -.35, .04 + k * .56)) @ Matrix.Rotation(ang, 4, 'Z')
        antes = snapshot()
        with parte('raiz', 800):
            for sy in (-1, 1):
                for z in (.10, .27, .44):
                    box('ripa', (0, sy * .42, z), (1.05, .05, .13), MAT[tom], bevel=.014)
            for sx in (-1, 1):
                for z in (.10, .27, .44):
                    box('ripa', (sx * .50, 0, z), (.05, .80, .13), MAT[tom], bevel=.014)
                for sy in (-1, 1):
                    box('canto', (sx * .47, sy * .39, .27), (.08, .08, .52), MAT['cru'], bevel=.012)
            box('chao', (0, 0, .03), (1.0, .8, .05), MAT['cru'], bevel=.01)
        if k == 2:
            with parte('raiz', 1100):
                for i in range(4):
                    for j in range(2):
                        garrafa(-.33 + i * .22, -.17 + j * .34, .06, .62, verde if (i + j) % 3 else ambar, rotulos[(i + j) % 4], 200 + i * 2 + j)
        for o in added_since(antes):
            o.data.transform(M)
    # O caixão serve de balcão: o que está em cima dele fica à frente e na altura da tampa.
    for x, alt, v in ((-1.30, .62, ambar), (-1.02, .55, verde), (.95, .60, verde), (1.28, .46, MAT['azul'])):
        with parte('raiz', 230):
            garrafa(x, -.82, 2.09, alt, v, rotulos[int(alt * 100) % 4], int(x * 100) + 500)
    with parte('raiz', 600):
        for x in (-.62, .58, .78):
            torno('copo', [(.055, 2.09), (.075, 2.25), (.065, 2.25), (.05, 2.11)], MAT['branco'], seg=12).data.transform(Matrix.Translation((x, -.88, 0)))
    return None


def altar():
    """O retábulo da capela: talha dourada, colunas torcidas e o nicho vazio. Chão em z = 0."""
    ceu = tinta('ceu', '#14487a', .5)
    L = 2.55
    toalha = estampa('chita_altar', '#9e1f1a', ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8'], 77, .55)
    with parte('raiz', 900):
        b = box('degrau', (0, -.15, .14), (L * 2 + .5, 1.2, .28), MAT['cru'], bevel=.04)
        remesh(b, .04, 0)
        carve(b, 24, .03, seed=5)
    with parte('raiz', 900, dens=1.2):
        box('mesa', (0, -.20, .72), (L * 2 + .1, .80, .90), toalha, bevel=.03)
    with parte('raiz', 500, dens=1.4):
        t = box('tampo', (0, -.20, 1.20), (L * 2 + .3, .95, .12), MAT['creme'], bevel=.03)
        remesh(t, .035, 0)
        carve(t, 14, .02, seed=8)
        box('friso', (0, -.69, 1.20), (L * 2 + .2, .03, .05), MAT['ouro'], bevel=.01)
    # Fundo com o topo em arco, no contorno de igrejinha do interior.
    arco = [(-L, 1.2), (L, 1.2), (L, 2.85)]
    for k in range(25):
        a = PI * k / 24
        arco.append((math.cos(a) * 1.55, 2.95 + math.sin(a) * 1.10))
    arco.append((-L, 2.85))
    with parte('raiz', 1100):
        f = slab('fundo', arco, .18, .16, MAT['vermelho'], bevel=.03)
        remesh(f, .035, 0)
        carve(f, 30, .03, seed=12)
    with parte('raiz', 900, dens=1.2):
        curva = [V((math.cos(PI * k / 30) * 1.55, .06, 2.95 + math.sin(PI * k / 30) * 1.10)) for k in range(31)]
        strands('moldura', [curva], .085, MAT['ouro'], res=3)
        for s in (-1, 1):
            strands('voluta', [[V((s * (1.62 + math.cos(k * .42) * (.46 - k * .028)), .04, 3.02 + math.sin(k * .42) * (.40 - k * .024))) for k in range(16)]], .055, MAT['ouro'], res=3)
        box('cornija', (0, 0, 2.86), (L * 2 + .25, .42, .15), MAT['ouro'], bevel=.04)
        box('cornija2', (0, -.02, 2.74), (L * 2 + .05, .34, .08), MAT['azul'], bevel=.02)
    # Nicho azul estrelado, sem santo nenhum.
    nicho = [(-.78, 1.28), (.78, 1.28)] + [(math.cos(PI * k / 16) * .78, 2.05 + math.sin(PI * k / 16) * .58) for k in range(17)]
    with parte('raiz', 400, dens=1.8) as p:
        slab('nicho', nicho, .06, .08, ceu, bevel=.01)
    with pintura(p):
        rnd = random.Random(7)
        for k in range(16):
            a, r = rnd.uniform(0, PI), rnd.uniform(.25, .68)
            estrela('estrela', math.cos(a) * r, .012, 2.0 + math.sin(a) * r * .8, rnd.uniform(.035, .065), MAT['amarelo'], a)
    with parte('raiz', 700, dens=1.2):
        borda = [V((.80, .0, 1.30)), V((.80, .0, 1.7))] + [V((math.cos(PI * k / 16) * .80, .0, 2.05 + math.sin(PI * k / 16) * .60)) for k in range(17)] + [V((-.80, .0, 1.7)), V((-.80, .0, 1.30))]
        strands('borda', [borda], .055, MAT['ouro'], res=3)
    with parte('raiz', 400):
        cyl('pedestal', (0, -.10, 1.26), (0, -.10, 1.44), .30, .24, MAT['ouro'], seg=12)
        cyl('prego', (0, -.02, 2.34), (0, -.12, 2.34), .025, mat=MAT['latao'], seg=8)
        strands('barbante', [[V((-.30, -.09, 2.05)), V((0, -.11, 2.34)), V((.32, -.09, 2.07))]], .012, MAT['cru'], res=1)
    placa('raiz', (.01, -.10, 1.87), .92, .42, [('VOLTO JÁ', .19, 0, MAT['letra'])], giro=(0, .07, 0), pregos=False)
    # Colunas torcidas, com um fio de ouro na volta.
    for s in (-1, 1):
        for x in (1.06, 2.30):
            with parte('raiz', 1000):
                def torce(v, x=x):
                    a = math.atan2(v.y, v.x)
                    f = 1 + .20 * math.sin(2 * a + (v.z - 1.3) * 11)
                    return V((v.x * f, v.y * f, v.z))
                c = torno('coluna', [(.13, 1.28 + k * .0365) for k in range(39)], MAT['azul' if x > 2 else 'branco'], seg=20, deforma=torce)
                c.data.transform(Matrix.Translation((s * x, -.13, 0)))
                for z in (1.30, 2.68):
                    cyl('base', (s * x, -.13, z - .05), (s * x, -.13, z + .05), .20, mat=MAT['ouro'], seg=14, bevel=.02)
    # Um sol no alto, como o das cartas de pergunta.
    with parte('raiz', 1200, dens=1.5) as p:
        pts = []
        for k in range(32):
            r = .46 if k % 2 == 0 else .27
            r = .38 if k % 4 == 2 else r
            pts.append((math.sin(PI * k / 16) * r, 3.48 + math.cos(PI * k / 16) * r))
        slab('raios', pts, -.02, .07, MAT['ouro'], bevel=.012)
        ellipsoid('cara', (0, -.05, 3.48), (.24, .11, .24), MAT['amarelo'])
    with pintura(p):
        for s in (-1, 1):
            torus('olho', (s * .085, -.145, 3.53), .030, .010, MAT['tinta'], rot=(PI / 2, 0, 0), seg=16, rseg=6)
            ellipsoid('bochecha', (s * .13, -.135, 3.43), (.035, .012, .035), MAT['vermelho'], seg=12, rings=8)
        strands('boca', [[V((-.08, -.145, 3.41)), V((0, -.165, 3.375)), V((.08, -.145, 3.41))]], .012, MAT['letra'], res=2)
    # Velas.
    with parte('raiz', 1400):
        for x, h in ((-1.98, .42), (-1.68, .60), (-1.38, .36), (1.38, .50), (1.68, .36), (1.98, .55)):
            cyl('castical', (x, -.42, 1.26), (x, -.42, 1.34), .10, .06, MAT['latao'], seg=12)
            cyl('vela', (x, -.42, 1.34), (x, -.42, 1.34 + h), .05, .045, MAT['branco'], seg=10)
    # O retábulo sobe num pedestal, para o nicho aparecer por cima do caixão.
    for p in PECAS:
        for o in (*p['base'], *p['extra']):
            o.data.transform(Matrix.Translation((0, 0, .85)))
    with parte('raiz', 500):
        for k in range(3):
            e = box('escada', (0, -.15, .14 + k * .285), (L * 2 + 1.1 - k * .25, 1.5 - k * .12, .28), MAT['cru'], bevel=.03)
            remesh(e, .045, 0)
            carve(e, 14, .025, seed=60 + k)
    with parte('raiz', 300):
        box('cofre', (3.35, -.45, .55), (.72, .50, 1.1), MAT['azul'], bevel=.04)
        box('fenda', (3.35, -.45, 1.10), (.30, .07, .03), MAT['preto'], bevel=.005)
        cyl('pia', (-3.35, -.45, 0), (-3.35, -.45, .95), .20, .15, MAT['creme'], seg=12)
        torno('bacia', [(.16, .92), (.42, 1.05), (.46, 1.20), (.38, 1.20), (.30, 1.10)], MAT['creme'], seg=16).data.transform(Matrix.Translation((-3.35, -.45, 0)))
    placa('raiz', (3.35, -.74, .62), .62, .50, [('ESMOLA', .115, .09, MAT['letra']), ('SÓ NO PIX', .09, -.09, MAT['tinta'])], giro=(0, -.05, 0), pregos=False)
    return None


def tomate():
    """Tomate entalhado, para a plateia jogar. O centro fica na origem."""
    casca = tinta('tomate', '#c1362c', .75)
    verde = tinta('talo', '#2e6b44', .18)
    with parte('raiz', 620):
        gomos = [ellipsoid('gomo', (math.cos(a) * .10, math.sin(a) * .10, 0), (.25, .25, .255), casca, seg=24, rings=16)
                 for a in (2 * PI * k / 5 + .2 for k in range(5))]
        t = sculpt('tomate', gomos, casca, voxel=.02, smooth=2)
        carve(t, 46, .022, seed=31)
    with parte('raiz', 150):
        for k in range(5):
            a = 2 * PI * k / 5 + .5
            x, y = math.cos(a), math.sin(a)
            tube('sepala', [(0, 0, .25), (x * .11, y * .11, .285), (x * .22, y * .22, .22 + .03 * (k % 2))], [.03, .035, .006], verde, seg=6, steps=3)
        cyl('talo', (0, 0, .24), (.03, .01, .37), .028, .022, mat=verde, seg=7, bevel=0)


def sino():
    """Sino de mesa do juiz: base de madeira, campânula dourada e o botão de bater. Apoia no chão (z = 0)."""
    with parte('raiz', 620):
        base = cyl('base', (0, 0, 0), (0, 0, .07), .30, .27, mat=MAT['vermelho'], seg=20, bevel=.015)
        carve(base, 26, .012, seed=41)
        cyl('friso', (0, 0, .07), (0, 0, .095), .255, .25, mat=MAT['creme'], seg=20, bevel=.006)
    with parte('raiz', 620):
        perfil = [(.235, .10), (.245, .115), (.225, .17), (.185, .235), (.115, .285), (.03, .305)]
        for (r0, z0), (r1, z1) in zip(perfil, perfil[1:]):
            cyl('campanula', (0, 0, z0), (0, 0, z1), r0, r1, mat=MAT['ouro'], seg=24, bevel=0)
    with parte('raiz', 150):
        cyl('haste', (0, 0, .29), (0, 0, .36), .022, .022, mat=MAT['ouro'], seg=8, bevel=0)
        ellipsoid('botao', (0, 0, .375), (.05, .05, .03), MAT['vermelho'], seg=12, rings=8)


def rosa():
    """A rosa da Dona Perpétua, com cabo, para a plateia jogar."""
    petala = tinta('rosa', '#c81e30', .45)
    verde = tinta('folha', '#2e6b44', .5)
    with parte('raiz', 560):
        for volta, (n, r, z, t) in enumerate(((6, .17, .30, .125), (4, .085, .35, .10))):
            for k in range(n):
                a = 2 * PI * k / n + volta * .4
                ellipsoid('petala', (math.cos(a) * r, math.sin(a) * r, z + .015 * (k % 2)), (t, t, .06), petala,
                          rot=(math.sin(a) * .5, -math.cos(a) * .5, 0), seg=14, rings=8)
        ellipsoid('miolo', (0, 0, .385), (.062, .062, .045), MAT['amarelo'], seg=12, rings=8)
    with parte('raiz', 130):
        tube('cabo', [(0, 0, .28), (.02, .01, -.05), (-.01, 0, -.42)], [.026, .024, .020], verde, seg=7, steps=4)
        for s in (-1, 1):
            ellipsoid('folha', (s * .11, 0, -.05 - .07 * s), (.11, .05, .018), verde, rot=(0, -s * .5, 0), seg=12, rings=6)


def respingo():
    """O que sobra do tomate na mesa: uma mancha entalhada, com sementes."""
    casca = tinta('polpa', '#c1362c', .5)
    rnd = random.Random(5)
    pontas = []
    for k in range(22):
        a = 2 * PI * k / 22
        r = (.50 if k % 2 == 0 else .27) * rnd.uniform(.78, 1.15)
        pontas.append((math.cos(a) * r, math.sin(a) * r))
    with parte('raiz', 420) as p:
        m = slab('mancha', pontas, 0, .035, casca, bevel=.012)
        remesh(m, .018, 3)
        for k in range(5):
            a = 2 * PI * k / 5 + .3
            cyl('gota', (math.cos(a) * .62, .0, math.sin(a) * .62), (math.cos(a) * .62, -.02, math.sin(a) * .62), .035 + .02 * (k % 2), mat=casca, seg=9, bevel=.005)
        ellipsoid('resto', (.05, -.03, .03), (.15, .07, .13), casca, seg=14, rings=8)
    with pintura(p):
        for k in range(13):
            a, r = rnd.uniform(0, 2 * PI), rnd.uniform(.12, .33)
            ellipsoid('semente', (math.cos(a) * r, -.022, math.sin(a) * r), (.022, .012, .014), MAT['amarelo'], rot=(0, a, 0), seg=8, rings=6)


def tintas(res=2048):
    """Quatro tampos de tábua, um de cada tinta, assados num quadrado só: vermelho, creme, azul e amarelo."""
    PECAS.clear()
    clear()
    studio(False, world='#2a1c2c', world_strength=.6)
    materiais_base()
    tabuas = []
    for q, nome in enumerate(('vermelho', 'creme', 'azul', 'amarelo')):
        cx, cy = (-1 if q % 2 == 0 else 1), (1 if q < 2 else -1)
        for k in range(5):
            b = box('tabua', (cx - .8 + k * .4, cy, 0), (.396, 2.0, .06), MAT[nome], bevel=.012)
            remesh(b, .016, 0)
            carve(b, 10, .008, seed=q * 10 + k)
            tabuas.append(b)
    cheia = juntar(tabuas)
    plano = mesh_obj('plano', [(-2, -2, .035), (2, -2, .035), (2, 2, .035), (-2, 2, .035)], [(0, 1, 2, 3)])
    uv = plano.data.uv_layers.new(name='UVMap')
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c
    mat = bpy.data.materials.new('plano')
    mat.use_nodes = True
    plano.data.materials.append(mat)
    alvo = mat.node_tree.nodes.new('ShaderNodeTexImage')
    mat.node_tree.nodes.active = alvo
    bpy.context.scene.cycles.samples = 8
    ativar(plano, [cheia])
    for modo, tipo in (('cor', 'EMIT'), ('normal', 'NORMAL')):
        religar(cheia.data.materials, modo)
        img = alvo.image = nova_imagem('tintas_' + modo, res, modo != 'cor')
        bpy.ops.object.bake(type=tipo, use_selected_to_active=True, cage_extrusion=.05, max_ray_distance=.15, margin=0)
        img.filepath_raw = os.path.join(AQUI, 'glb', 'tintas_%s.png' % modo)
        img.file_format = 'PNG'
        img.save()


CENARIO = {'roleta': (roleta, 2048), 'roda': (roda, 1024), 'podio': (podio, 2048), 'bar': (bar, 2048), 'altar': (altar, 2048),
           'tomate': (tomate, 512), 'rosa': (rosa, 512), 'sino': (sino, 512), 'respingo': (respingo, 512)}

if __name__ == '__main__':
    os.makedirs(os.path.join(AQUI, 'glb'), exist_ok=True)
    for nome in sys.argv[sys.argv.index('--') + 1:]:
        if nome == 'tintas':
            tintas()
        else:
            produzir(nome, CENARIO[nome][0], res=CENARIO[nome][1], foto=False)
