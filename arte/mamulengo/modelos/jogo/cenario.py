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


# ================================================================ circo, cercas e objetos do chão
def pregueado(nome, mat, larg, topo, base, x0, y, dobras, aperto=None, prof=.10, semente=1):
    """Pano pendurado, com pregas. `aperto` = (altura, quanto fecha, para que lado) é onde a cortina está amarrada."""
    rnd = random.Random(semente)
    nx, nz = dobras * 8, 22
    fase = [rnd.uniform(-.5, .5) for _ in range(dobras + 1)]
    verts, faces = [], []
    for j in range(nz + 1):
        z = topo + (base - topo) * j / nz
        fecha, lado = 0.0, 0
        if aperto:
            d = (z - aperto[0]) / (.9 if z > aperto[0] else .7)
            fecha, lado = aperto[1] * math.exp(-d * d), aperto[2]
        for i in range(nx + 1):
            u = i / nx
            onda = math.sin(u * dobras * 2 * PI + fase[int(u * dobras)] * .6) * prof * (.55 + .45 * j / nz)
            x = (u - .5) * larg
            x = x * (1 - fecha) + lado * fecha * larg * .5
            verts.append((x0 + x, y + onda, z + (.03 * math.sin(u * dobras * 2 * PI) if j == nz else 0)))
    for j in range(nz):
        for i in range(nx):
            k = j * (nx + 1) + i
            faces.append((k, k + 1, k + nx + 2, k + nx + 1))
    o = mesh_obj(nome, verts, faces, mat)
    m = o.modifiers.new('grossura', 'SOLIDIFY')
    m.thickness = .03
    evaluate(o)
    shade(o.data, True)
    return o


def sol_com_cara(x, y, z, r, pontas=32):
    """O sol das cartas de pergunta, em madeira."""
    with parte('raiz', 1100, dens=1.5) as p:
        pts = []
        for k in range(pontas):
            d = r if k % 4 == 0 else r * .82 if k % 4 == 2 else r * .58
            pts.append((x + math.sin(2 * PI * k / pontas) * d, z + math.cos(2 * PI * k / pontas) * d))
        slab('raios', pts, y + .03, .07, MAT['amarelo'], bevel=.012)
        ellipsoid('cara', (x, y, z), (r * .52, r * .22, r * .52), MAT['creme'])
    with pintura(p):
        for s in (-1, 1):
            torus('olho', (x + s * r * .19, y - r * .21, z + r * .10), r * .065, r * .022, MAT['tinta'], rot=(PI / 2, 0, 0), seg=16, rseg=6)
            ellipsoid('bochecha', (x + s * r * .29, y - r * .17, z - r * .10), (r * .08, r * .03, r * .08), MAT['vermelho'], seg=12, rings=8)
        strands('boca', [[V((x - r * .17, y - r * .20, z - r * .15)), V((x, y - r * .235, z - r * .22)), V((x + r * .17, y - r * .20, z - r * .15))]], r * .026, MAT['letra'], res=2)


def tenda():
    """A tenda de mamulengo do conceito, atrás do caixão: postes vermelhos, trave azul, cortina e saia de chita."""
    L, H = 5.3, 3.55
    veludo = fabric('cortina', '#9e1f1a', weave=60, sheen=.5, mottled=.25)
    chitao = estampa('chita_tenda', '#1f6f86', ['#f3c13a', '#f4eee0', '#e9698f', '#c1362c'], 31, .8)
    # Fundo em leque, com as réguas saindo do caixão.
    cx, cz, n = 0.0, .9, 17
    with parte('raiz', 900):
        def borda(a):
            dx, dz = math.cos(a), math.sin(a)
            t = min(abs((L / 2) / dx) if abs(dx) > 1e-6 else 99, (H - cz) / dz if dz > 1e-6 else 99)
            return (cx + dx * t, cz + dz * t)
        for k in range(n):
            a0, a1 = PI * k / n, PI * (k + 1) / n
            pts = [(cx + math.cos(a0) * .1, cz + math.sin(a0) * .1), borda(a0)]
            for canto in (math.atan2(H - cz, L / 2), PI - math.atan2(H - cz, L / 2)):
                if a0 < canto < a1:
                    pts.append(borda(canto))
            pts.append(borda(a1))
            r = slab('regua', pts, .25, .08, MAT['vermelho' if k % 2 == 0 else 'creme'], bevel=.012)
            remesh(r, .035, 0)
            carve(r, 8, .018, seed=700 + k)
    with parte('raiz', 500):
        box('baixo', (0, .25, cz / 2), (L, .08, cz), MAT['azul'], bevel=.02)
    sol_com_cara(0, .10, 2.55, .62)
    for s in (-1, 1):
        with parte('raiz', 1500, dens=1.2):
            pregueado('cortina', veludo, 1.55, H - .1, .10, s * (L / 2 - .72), -.08, 5, aperto=(1.45, .55, s), semente=3 + s)
        with parte('raiz', 200):
            torus('laco', (s * (L / 2 - .24), -.08, 1.45), .24, .045, MAT['ouro'], seg=20, rseg=8)
        # Poste com a fita creme subindo em volta, como pau de fita.
        with parte('raiz', 900) as p:
            px = s * (L / 2 + .12)
            cyl('poste', (px, -.15, 0), (px, -.15, H + .25), .15, .13, MAT['vermelho'], seg=20)
            ellipsoid('bola', (px, -.15, H + .46), (.25, .25, .25), MAT['amarelo'])
        with pintura(p):
            fita = [V((px + math.cos(t * .5) * .15, -.15 + math.sin(t * .5) * .15, .1 + t * .0455)) for t in range(80)]
            strands('fita', [fita], .030, MAT['creme'], res=2)
    with parte('raiz', 900, dens=1.2):
        pregueado('saia', chitao, L + .1, .92, .05, 0, -.28, 15, prof=.06, semente=9)
    with parte('raiz', 250):
        b = box('barra', (0, -.30, .95), (L + .2, .16, .12), MAT['amarelo'], bevel=.03)
        remesh(b, .03, 0)
        carve(b, 12, .02, seed=18)
    trave(L + .7, H + .02, .40, .34, y=-.12)
    bandeirolas(L, H - .18, -.33, 12)
    placa('raiz', (0, -.36, H + .42), 2.3, .66, [('HOJE TEM', .20, .13, MAT['tinta']), ('FINADO', .27, -.13, MAT['letra'])], giro=(0, .035, 0))
    return None


def letreiro():
    """O nome do jogo entalhado, com a moldura das lâmpadas. Centro na origem; as lâmpadas o jogo acende."""
    T = .58 / .45
    meia = (3.36 * T, 1.16 * T)
    pts = []
    for i in range(72):
        a = 2 * PI * i / 72
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** .52, c) * meia[0]
        z = math.copysign(abs(s) ** .52, s) * meia[1]
        z += (1 - (x / meia[0]) ** 2) * T * (.22 if z > 0 else -.08)
        pts.append((x, z))
    with parte('raiz', 900):
        m = slab('moldura', pts, .06, .20, MAT['amarelo'], bevel=.05)
        remesh(m, .05, 0)
        carve(m, 46, .05, seed=71)
    dentro = [(x * .955, z * .90) for x, z in pts]
    alto = max(z for _, z in dentro)
    with parte('raiz', 900):
        # Cinco tábuas deitadas, com o vão aparecendo.
        n = 5
        for k in range(n):
            z0, z1 = -alto + 2 * alto * k / n + .012, -alto + 2 * alto * (k + 1) / n - .012
            fatia = [(x, max(z0, min(z1, z))) for x, z in dentro]
            limpa = [q for i, q in enumerate(fatia) if (V((q[0], q[1], 0)) - V((fatia[i - 1][0], fatia[i - 1][1], 0))).length > 1e-4]
            b = slab('tabua', limpa, -.06, .10, MAT['letra'], bevel=.015)
            remesh(b, .045, 0)
            carve(b, 10, .02, seed=80 + k)
    osso = tinta('osso', '#f1dfb4', .05)
    # A Sansita de jogo/fontes, convertida para .ttf (fonttools), porque o Blender não lê woff2.
    fonte = bpy.data.fonts.load(os.environ['SANSITA'])
    for i, (linha, tam, z) in enumerate((('Velório', 1.62, .66), ('de Domingo', 1.50, -.68))):
        with parte('raiz', 2600, dens=1.6):
            letras(linha, tam, osso, fonte, (0, -.17, z), seed=5 + i)
    return None


def letras(corpo, tam, mat, fonte, loc, seed):
    """Letras grossas de madeira, uma por uma, com o desalinho de quem pregou no olho."""
    rnd = random.Random(seed)
    feitas, x = [], 0.0
    for ch in corpo:
        if ch == ' ':
            x += tam * .26
            continue
        cu = bpy.data.curves.new('letra', 'FONT')
        cu.body, cu.size, cu.font = ch, tam, fonte
        cu.extrude, cu.bevel_depth, cu.bevel_resolution = .055, .026, 1
        o = link(bpy.data.objects.new('letra', cu))
        o = para_malha(o)
        xs = [v.co.x for v in o.data.vertices]
        w = max(xs) - min(xs)
        o.data.transform(Matrix.Translation((x + w / 2, rnd.uniform(-.03, .03) * tam, 0)) @ Matrix.Rotation(rnd.uniform(-.05, .05), 4, 'Z')
                         @ Matrix.Translation((-min(xs) - w / 2, -tam * .28, 0)))
        o.data.materials.clear()
        o.data.materials.append(mat)
        x += w + tam * .045
        feitas.append(o)
    M = Matrix.Translation(loc) @ Euler((PI / 2, 0, 0)).to_matrix().to_4x4() @ Matrix.Translation((-x / 2, 0, 0))
    for o in feitas:
        o.data.transform(M)


# A cerca em volta do palco é feita de 24 módulos iguais. Cada um tem 1,75 de largura, olha para fora (-y)
# e começa embaixo do palco, que fica em z = ALTO_PALCO.
LARG_CERCA, ALTO_PALCO = 1.75, .67


def cerca_circo():
    """Tábuas vermelhas e creme, corrimão amarelo e uma bola em cada poste."""
    with parte('raiz', 420):
        for k in range(6):
            t = box('tabua', (-LARG_CERCA / 2 + LARG_CERCA * (k + .5) / 6, 0, .52), (LARG_CERCA / 6 - .02, .16, .96 + .03 * (k % 2)), MAT['vermelho' if k % 2 else 'creme'], bevel=.025)
            remesh(t, .03, 0)
            carve(t, 10, .022, seed=900 + k)
    with parte('raiz', 200):
        for z, alt, mat in ((1.05, .13, 'amarelo'), (.07, .16, 'azul')):
            r = box('corrimao', (0, 0, z), (LARG_CERCA + .06, .34, alt), MAT[mat], bevel=.035)
            remesh(r, .03, 0)
            carve(r, 14, .025, seed=int(z * 50))
    with parte('raiz', 260):
        cyl('poste', (-LARG_CERCA / 2, 0, 0), (-LARG_CERCA / 2, 0, 1.18), .15, .13, MAT['azul'], seg=14)
        ellipsoid('bola', (-LARG_CERCA / 2, 0, 1.28), (.17, .17, .17), MAT['amarelo'], seg=16, rings=12)
    return None


def cerca_boteco():
    """Frente de balcão: almofadas verdes com losango, tampo de madeira crua e uma tampinha em cada poste."""
    verde = tinta('verde', '#1e6b45', .9)
    with parte('raiz', 260):
        f = box('painel', (0, 0, .50), (LARG_CERCA, .16, .92), verde, bevel=.02)
        remesh(f, .03, 0)
        carve(f, 16, .02, seed=61)
    for s in (-1, 1):
        with parte('raiz', 160, dens=1.2):
            for lado in (-1, 1):
                l = .62
                slab('losango', [(lado * 0 + s * .43 + dx, .54 + dz) for dx, dz in ((0, .30), (.30, 0), (0, -.30), (-.30, 0))], lado * .10, .05, MAT['amarelo'], bevel=.014)
                slab('miolo', [(s * .43 + dx * .62, .54 + dz * .62) for dx, dz in ((0, .30), (.30, 0), (0, -.30), (-.30, 0))], lado * .125, .05, MAT['vermelho'], bevel=.012)
    with parte('raiz', 260):
        r = box('tampo', (0, 0, 1.05), (LARG_CERCA + .08, .46, .13), MAT['cru'], bevel=.035)
        remesh(r, .03, 0)
        carve(r, 18, .03, seed=44)
        box('rodape', (0, 0, .07), (LARG_CERCA + .04, .26, .15), MAT['cru'], bevel=.025)
        p = box('poste', (-LARG_CERCA / 2, 0, .52), (.20, .30, 1.0), MAT['creme'], bevel=.03)
        remesh(p, .03, 0)
        carve(p, 10, .025, seed=45)
    return None


def cerca_capela():
    """Balaústres torneados, corrimão dourado e pilar azul, como a grade da comunhão."""
    perfil = [(.07, .14), (.10, .17), (.06, .24), (.115, .42), (.125, .50), (.07, .66), (.055, .78), (.09, .84), (.07, .90)]
    with parte('raiz', 640):
        for k in range(4):
            torno('balaustre', perfil, MAT['branco' if k % 2 else 'creme'], seg=12).data.transform(
                Matrix.Translation((-LARG_CERCA / 2 + .32 + k * .37, 0, 0)) @ Matrix.Rotation(.04 * (k - 1.5), 4, 'Y'))
    with parte('raiz', 260):
        for z, prof, alt, mat in ((.98, .30, .15, 'cru'), (1.08, .22, .07, 'amarelo'), (.07, .34, .15, 'cru')):
            r = box('corrimao', (0, 0, z), (LARG_CERCA + .06, prof, alt), MAT[mat], bevel=.03)
            remesh(r, .03, 0)
            carve(r, 12, .022, seed=int(z * 70))
    with parte('raiz', 300):
        p = box('pilar', (-LARG_CERCA / 2, 0, .55), (.26, .32, 1.08), MAT['azul'], bevel=.03)
        remesh(p, .03, 0)
        carve(p, 12, .025, seed=46)
        cyl('capitel', (-LARG_CERCA / 2, 0, 1.10), (-LARG_CERCA / 2, 0, 1.17), .18, .20, MAT['amarelo'], seg=12)
        ellipsoid('pinha', (-LARG_CERCA / 2, 0, 1.28), (.11, .11, .16), MAT['amarelo'], seg=14, rings=10)
    return None


CANTO = (3.95, -3.30)  # onde ficam os objetos do chão, de cada lado, entre a mesa e a cerca


def chao_circo():
    """Um tambor com a bola em cima e a banqueta de estrela com a cartola."""
    x, y = -CANTO[0], CANTO[1]
    T = Matrix.Translation((x, y, 0))
    with parte('raiz', 900, dens=1.1) as p:
        torno('tambor', [(.52, .05), (.56, .08), (.56, .80), (.52, .83)], MAT['vermelho'], seg=24).data.transform(T)
        torno('pele', [(.50, .82), (.50, .86), (.0, .87)], MAT['branco'], seg=24).data.transform(T)
        for z in (.12, .78):
            torus('aro', (x, y, z), .57, .045, MAT['amarelo'], seg=28, rseg=8)
    with parte('raiz', 400):
        for k in range(12):
            a, b = 2 * PI * k / 12, 2 * PI * (k + .5) / 12
            for c, d in ((a, b), (b, b + PI / 12)):
                za, zb = (.15, .75) if c == a else (.75, .15)
                cyl('corda', (x + math.cos(c) * .575, y + math.sin(c) * .575, za), (x + math.cos(d) * .575, y + math.sin(d) * .575, zb), .018, mat=MAT['creme'], seg=6)
    with parte('raiz', 900, dens=1.1) as p:
        bola = ellipsoid('bola', (x, y, 1.24), (.38, .38, .38), MAT['amarelo'])
    with pintura(p):
        for k in range(3):
            torus('risco', (x, y, 1.24), .382, .034, MAT['azul' if k % 2 else 'vermelho'], rot=(PI / 2, k * PI / 3, .3), seg=36, rseg=6)
    x = CANTO[0]
    T = Matrix.Translation((x, y, 0))
    with parte('raiz', 800, dens=1.1) as p:
        torno('banqueta', [(.66, 0), (.66, .07), (.60, .09), (.44, .60), (.50, .62), (.50, .72), (.0, .73)], MAT['azul'], seg=20).data.transform(T)
        torus('aro', (x, y, .66), .50, .05, MAT['amarelo'], seg=28, rseg=8)
        torus('aro', (x, y, .05), .66, .05, MAT['amarelo'], seg=28, rseg=8)
    with parte('raiz', 300, dens=1.2):
        for k in range(7):
            a = 2 * PI * k / 7 - PI / 2
            e = estrela('estrela', 0, 0, 0, .17, MAT['amarelo'], 0)
            e.data.transform(Matrix.Translation((x + math.cos(a) * .545, y + math.sin(a) * .545, .34)) @ Matrix.Rotation(a + PI / 2, 4, 'Z') @ Matrix.Rotation(-.30, 4, 'X'))
    with parte('raiz', 700):
        T = Matrix.Translation((x + .03, y, .73)) @ Matrix.Rotation(.10, 4, 'Y')
        torno('cartola', [(.46, .0), (.48, .03), (.30, .06), (.27, .12), (.30, .55), (.33, .60), (.0, .62)], MAT['preto'], seg=20).data.transform(T)
        torno('fita', [(.285, .08), (.295, .10), (.298, .20), (.288, .22)], MAT['vermelho'], seg=20).data.transform(T)
    return None


def chao_boteco():
    """Um engradado cheio, um vazio de lado com a bola, e o tamborete com o radinho."""
    verde, ambar = tinta('verde', '#1e6b45', .7), tinta('ambar', '#8a4a1a', .5)

    def engradado(M, tom, cheio):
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
        if cheio:
            with parte('raiz', 1000):
                for i in range(4):
                    for j in range(3):
                        garrafa(-.33 + i * .22, -.25 + j * .25, .06, .70, ambar if (i + j) % 3 else verde, MAT[('creme', 'amarelo', 'vermelho')[(i * 2 + j) % 3]], 400 + i * 3 + j)
        for o in added_since(antes):
            o.data.transform(M)
    x, y = -CANTO[0], CANTO[1]
    engradado(Matrix.Translation((x, y, .0)) @ Matrix.Rotation(.35, 4, 'Z'), 'vermelho', False)
    engradado(Matrix.Translation((x, y, .54)) @ Matrix.Rotation(.18, 4, 'Z'), 'amarelo', True)
    x = CANTO[0]
    with parte('raiz', 700):
        torno('assento', [(.42, .78), (.46, .81), (.46, .88), (.42, .91), (.0, .92)], MAT['vermelho'], seg=18).data.transform(Matrix.Translation((x, y, 0)))
        for k in range(4):
            a = PI / 4 + k * PI / 2
            cyl('pe', (x + math.cos(a) * .44, y + math.sin(a) * .44, 0), (x + math.cos(a) * .28, y + math.sin(a) * .28, .80), .055, .05, MAT['cru'], seg=10)
        for k in range(4):
            a, b = PI / 4 + k * PI / 2, PI / 4 + (k + 1) * PI / 2
            cyl('travessa', (x + math.cos(a) * .38, y + math.sin(a) * .38, .30), (x + math.cos(b) * .38, y + math.sin(b) * .38, .30), .03, mat=MAT['cru'], seg=8)
    antes = snapshot()
    with parte('raiz', 500, dens=1.4) as p:
        r = box('radio', (0, 0, .24), (.74, .30, .46), MAT['azul'], bevel=.05)
        remesh(r, .025, 0)
        carve(r, 14, .02, seed=33)
        box('tela', (0, -.155, .24), (.62, .02, .34), MAT['creme'], bevel=.01)
        strands('alca', [[V((-.28, 0, .46)), V((-.22, 0, .62)), V((.22, 0, .62)), V((.28, 0, .46))]], .025, MAT['latao'], res=3)
        cyl('antena', (.30, .05, .46), (.62, .05, 1.10), .012, mat=MAT['ferro'], seg=6)
    with pintura(p):
        for k in range(4):
            torus('som', (-.13, -.168, .24), .04 + k * .034, .008, MAT['tinta'], rot=(PI / 2, 0, 0), seg=24, rseg=6)
        for z in (.15, .33):
            ellipsoid('botao', (.20, -.17, z), (.05, .03, .05), MAT['vermelho'], seg=14, rings=8)
    M = Matrix.Translation((x, y, .92)) @ Matrix.Rotation(-.30, 4, 'Z')
    for o in added_since(antes):
        o.data.transform(M)
    return None


def chao_capela():
    """Dois tocheiros dourados, um de cada lado, com a cera escorrida, e um vaso de flores de madeira."""
    rnd = random.Random(19)
    for s in (-1, 1):
        x, y = s * CANTO[0], CANTO[1]
        T = Matrix.Translation((x, y, 0))
        with parte('raiz', 1100):
            torno('tocheiro', [(.44, 0), (.46, .08), (.26, .16), (.10, .24), (.17, .40), (.09, .52), (.075, .95), (.15, 1.04), (.09, 1.14), (.08, 1.30), (.30, 1.42), (.34, 1.48), (.0, 1.49)], MAT['amarelo'], seg=18).data.transform(T)
            for z, r in ((.40, .17), (1.04, .15)):
                torus('anel', (x, y, z), r, .03, MAT['vermelho'], seg=20, rseg=8)
        with parte('raiz', 900):
            for k in range(3):
                a = 2 * PI * k / 3 + .5 * s
                px, py, h = x + math.cos(a) * .17, y + math.sin(a) * .17, .34 + .16 * ((k + s) % 3)
                cyl('vela', (px, py, 1.48), (px, py, 1.48 + h), .075, .066, MAT['branco'], seg=12)
                for g in range(3):
                    b = rnd.uniform(0, 2 * PI)
                    ellipsoid('cera', (px + math.cos(b) * .066, py + math.sin(b) * .066, 1.48 + h - rnd.uniform(.05, .18)), (.022, .022, rnd.uniform(.05, .11)), MAT['branco'], seg=8, rings=6)
                ellipsoid('chama', (px, py, 1.48 + h + .09), (.038, .038, .085), MAT['amarelo'], seg=12, rings=8)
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


def dedo():
    """O indicador esticado de quem aponta. Encaixa na mão fechada do kit, sem mexer nela: nasce na origem e vai para -Y.
    A pele é clara e neutra, e o jogo tinge com a cor de cada boneco."""
    mat = pele('#d9a27c', .5)
    with parte('raiz', 420, dens=1.3):
        h = sculpt('dedo', [tube('dedo', [V((0, .06, 0)), V((0, -.10, .012)), V((0, -.21, .006)), V((0, -.30, -.012))], [.050, .049, .043, .036], mat, seg=14)], mat, voxel=.0095, smooth=2)
        carve(h, 26, .012, seed=61)
        remesh(h, .008, 1, .35)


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
           'tenda': (tenda, 2048), 'letreiro': (letreiro, 2048), 'cerca_circo': (cerca_circo, 1024), 'cerca_boteco': (cerca_boteco, 1024),
           'cerca_capela': (cerca_capela, 1024), 'chao_circo': (chao_circo, 1024), 'chao_boteco': (chao_boteco, 1024), 'chao_capela': (chao_capela, 1024),
           'tomate': (tomate, 512), 'rosa': (rosa, 512), 'sino': (sino, 512), 'dedo': (dedo, 256), 'respingo': (respingo, 512)}

if __name__ == '__main__':
    os.makedirs(os.path.join(AQUI, 'glb'), exist_ok=True)
    for nome in sys.argv[sys.argv.index('--') + 1:]:
        if nome == 'tintas':
            tintas()
        else:
            produzir(nome, CENARIO[nome][0], res=CENARIO[nome][1], foto=False)
