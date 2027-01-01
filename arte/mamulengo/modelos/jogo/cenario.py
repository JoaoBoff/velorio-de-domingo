"""Peças de cenário do jogo, feitas com o mesmo kit dos bonecos: a roleta e o pódio.

    python cenario.py -- roleta roda podio tintas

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


CENARIO = {'roleta': (roleta, 2048), 'roda': (roda, 1024), 'podio': (podio, 2048)}

if __name__ == '__main__':
    os.makedirs(os.path.join(AQUI, 'glb'), exist_ok=True)
    for nome in sys.argv[sys.argv.index('--') + 1:]:
        if nome == 'tintas':
            tintas()
        else:
            produzir(nome, CENARIO[nome][0], res=CENARIO[nome][1], foto=False)
