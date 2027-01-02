"""Quem assiste ao velório: oito moldes leves, com o mesmo entalhe e a mesma pintura dos bonecos da mesa.

    python plateia.py -- lenco palha careca coque bone cheia boina palhaco

Cada molde tem uns 1.500 triângulos e uma textura só, para o jogo repetir centenas deles de uma vez. A roupa é
pintada em claro, e o jogo dá a cor de cada pessoa. A cor dos vértices diz o que cada parte é:
vermelho = roupa (recebe a cor), verde = braço (levanta e bate palma), azul = cabeça (vira e balança).
O assento é z = 0: as pernas descem para o degrau de baixo da arquibancada.
"""
import os
import sys

import bpy  # noqa: F401  (com o pacote do pip, ele precisa vir antes do bmesh)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403
from elenco import estampa, pano, pele, tinta  # noqa: E402

ALVO = 1500
CLARO = '#f4eee0'


def boca_pintada(r, jeito, larg=.19, labio='#9e1f1a'):
    """A plateia não mexe o queixo: a boca é entalhe pintado. rindo, aberta ou torta."""
    z = r.zc - .33
    escuro = tinta('goela', '#3a0f0c', .1)
    with pintura(r.p):
        if jeito == 'rindo':
            meia = [(-larg, z + .07), (larg, z + .07)] + [(larg * math.cos(-PI * k / 12), z + .06 + .17 * math.sin(-PI * k / 12)) for k in range(1, 12)]
            decal(r.surf, poly(meia), MAT['letra'], .006, 'labio')
            decal(r.surf, poly([(x * .84, z + (q - z) * .80 + .005) for x, q in meia]), escuro, .011, 'goela')
            for i in range(4):
                x = (i - 1.5) * larg * .40
                decal(r.surf, poly([(x - larg * .17, z + .052), (x + larg * .17, z + .052), (x + larg * .15, z - .008), (x - larg * .15, z - .008)]),
                      MAT['ouro' if i == 2 else 'branco'], .016, 'dente', rings=4)
        elif jeito == 'aberta':
            decal(r.surf, disc(0, z, larg * .62, .11), tinta('labio', labio, .2), .006, 'labio')
            decal(r.surf, disc(0, z, larg * .44, .077), escuro, .012, 'goela')
        else:
            ribbon(r.surf, [(-larg, z - .02), (-larg * .3, z + .015), (larg * .4, z + .01), (larg, z + .065)], [.02, .034, .034, .018], tinta('labio', labio, .2), off=.009)


def rosto(forma, tom, nariz, tom_nariz, semente, boca, olhar=(.0, .02), oculos_=None, orelhas=True, palpebra=.28, cilios=False):
    skin = pele(tom, .6)
    r = Rosto(forma, skin, semente=semente, facetas=60, queixo=False)
    if orelhas:
        r.orelhas(tam=1.1)
    r.nariz(nariz, pele(tom_nariz, .5), 1.15)
    r.olhos(tam=((.13, .115), (.118, .10)), palpebra=palpebra, olhar=olhar, pupila=.054, cilios=cilios, olheira=False)
    if oculos_:
        oculos(r, escuro=False, aro=oculos_, r=.145)
    r.bochechas(r=.10, pintas=False)
    boca_pintada(r, boca)
    return r, skin


def corpo(forma, roupa, skin, calca='#3a3f55', manga_curta=False):
    c = Corpo(forma, roupa, pregas=.05, npleat=9, pescoco=skin)
    PECAS[-2]['osso'] = 'roupa'
    for s, lado in ((-1, 'D'), (1, 'E')):
        a, b = V((s * c.ombro, 0, .97)), V((s * (c.ombro + .20), -.34, .50))
        m = V((s * .22, -.70, .56))
        with parte('manga', 620):
            tube('manga', [a, a.lerp(b, .55) + V((s * .02, 0, 0)), b], [.19, .165, .145], roupa, seg=24, steps=12)
            if not manga_curta:
                tube('manga2', [b, m], [.145, .115], roupa, seg=20, steps=6)
        with parte('braco', 420):
            if manga_curta:
                tube('ante', [b, m], [.115, .085], skin, seg=18, steps=6)
            h = sculpt('mao', [ellipsoid('palma', m + V((0, -.05, 0)), (.085, .13, .12), skin),
                               tube('polegar', [m + V((0, -.02, .07)), m + V((-s * .05, -.10, .16))], [.055, .036], skin, seg=12)], skin, voxel=.014, smooth=2)
            carve(h, 20, .014, seed=51 + s)
    pano_calca = tinta('calca', calca, .8)
    for s in (-1, 1):
        joelho, pe = V((s * .30, -.78, .06)), V((s * .32, -.82, -.62))
        with parte('perna', 300):
            tube('coxa', [V((s * .26, -.12, .10)), joelho], [.17, .125], pano_calca, seg=14, steps=5)
            tube('canela', [joelho + V((0, 0, .03)), pe], [.115, .085], pano_calca, seg=12, steps=5)
            ellipsoid('sapato', pe + V((0, -.10, -.12)), (.12, .22, .09), MAT['preto'], seg=16, rings=10)
    return c


def listrado(risca, n=24.0, fundo=CLARO):
    return fabric('listras', fundo, weave=70, sheen=.3, mottled=.15, stripes=(risca, n, 0))


def torto(objs, r, z, graus, eixo='Y'):
    transform(objs, Matrix.Translation((0, .03, r.zc + z)) @ rot_about((0, 0, 0), math.radians(graus), eixo))


def lenco():
    """A beata de lenço amarrado no queixo, que não perde um velório."""
    r, skin = rosto('redonda', '#b97a52', 'botao', '#a0583a', 301, 'aberta', orelhas=False, cilios=True)
    chita_ = estampa('chita_lenco', '#c1362c', ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8'], 21, 1.5)
    casca(r, lambda x, y, z: z > .30 - .2 * max(0, y) if y < -.1 else True, .055, chita_, tris=2600)
    with parte('cabeca', 500):
        for s in (-1, 1):
            tube('no', [(0, -.44, r.zc - .58), (s * .16, -.50, r.zc - .70), (s * .24, -.50, r.zc - .88)], [.06, .075, .03], chita_, seg=14, squash=(1, .5))
    c = corpo('pera', estampa('florzinha', CLARO, ['#9a9a9a', '#c9c2b4', '#7d7d86', '#b5aa98'], 5, 1.9), skin, '#5a2a3a')
    with parte('tronco', 500):
        contas_ = [c.surf.front(x, z, .05) for x, z in ((-.24, 1.08), (-.12, .88), (0, .80), (.12, .88), (.24, 1.08))]
        strands('colar', [contas_], .035, MAT['amarelo'])


def palha():
    """O roceiro de chapéu de palha desfiado."""
    r, skin = rosto('longa', '#c98a5e', 'cunha', '#b5633f', 302, 'rindo')
    cabelo = tinta('cabelo', '#2a1a14', .5)
    r.bigode('escova', cabelo, .9)
    c_palha = fabric('palha', '#e2b65a', weave=34, sheen=.2, mottled=.35)
    with parte('cabeca', 2600):
        aba = torno('aba', [(0, .02), (.44, .02), (.70, -.02), (.90, .05), (.90, .09), (.70, .03), (.44, .08), (0, .08)], c_palha, seg=40,
                    deforma=lambda v: V((v.x * (1.08), v.y * .92, v.z + .10 * abs(v.x) ** 2)))
        copa = torno('copa', [(.45, 0), (.44, .16), (.37, .36), (.24, .42), (0, .40)], c_palha, seg=32)
        fita = torno('fita', [(.465, .03), (.47, .05), (.463, .13), (.45, .14)], MAT['vermelho'], seg=32)
        torto([aba, copa, fita], r, .40, 9)
    corpo('saco', listrado('#8d8778', 20.0), skin, '#2c4a66')


def careca():
    """O bigodudo de careca lustrada, que veio pelo café."""
    r, skin = rosto('ovo', '#e3a782', 'batata', '#cf6a55', 303, 'rindo', palpebra=.4)
    preto = tinta('cabelo', '#241a1a', .5)
    r.bigode('retorcido', preto, .8)
    with pintura(r.p):
        decal(r.surf, disc(-.16, r.zc + .50, .08, .05, .5), tinta('lustro', '#f8d6bb', .1, .15), .008, 'lustro')
    r.sobrancelhas([(-.05, .27), (-.18, .32), (-.33, .28)], [(.05, .29), (.18, .38), (.33, .31)], preto)
    c = corpo('barriga', pano('camisa', CLARO, 80, .25, .15), skin, '#5b4634')
    with pintura(c.p):
        for s in (-1, 1):
            ribbon(c.surf, [(s * .30, 1.08), (s * .33, .70), (s * .28, .25)], [.05, .05, .05], MAT['vermelho'], off=.03)
    c.botoes(MAT['preto'])


def coque():
    """A tia de coque e óculos, que corrige o padre."""
    r, skin = rosto('pera', '#f0c29c', 'cunha', '#e0957a', 304, 'torta', oculos_=MAT['ouro'], cilios=True)
    prata = tinta('prata', '#cfc6bd', .4)
    casca(r, lambda x, y, z: z > linha_cabelo(y), .05, prata, tris=2400)
    with parte('cabeca', 1000):
        cq = ellipsoid('coque', (0, .12, r.zc + .74), (.25, .24, .21), prata, seg=24, rings=16)
        remesh(cq, .016, 1)
        carve(cq, 24, .03, seed=4)
        cyl('grampo', (-.36, .02, r.zc + .70), (.36, .16, r.zc + .78), .022, mat=MAT['vermelho'], seg=8)
    for s in (-1, 1):
        with parte('cabeca', 200):
            ellipsoid('brinco', (s * (r.lado(-.1) + .10), -.02, r.zc - .22), (.05, .05, .07), MAT['amarelo'], seg=12, rings=8)
    c = corpo('pera', pano('blusa', CLARO, 70, .35, .12), skin, '#40304f')
    with pintura(c.p):
        decal(c.surf, poly([(-.34, 1.14), (.34, 1.14), (.28, .96), (.14, .90), (0, .96), (-.14, .90), (-.28, .96)]), MAT['branco'], .03, 'renda')


def bone():
    """O rapaz de boné, que filma tudo."""
    r, skin = rosto('quadrada', '#8f5a3a', 'batata', '#7a4028', 305, 'rindo')
    preto = tinta('cabelo', '#1c1414', .4)
    casca(r, lambda x, y, z: z > linha_cabelo(y) - .04, .035, preto, tris=1500)
    casca(r, lambda x, y, z: z > .27 + .1 * y, .10, MAT['azul'], tris=1700)
    with parte('cabeca', 700):
        aba = slab('pala', [(math.sin(a) * .42, math.cos(a) * .40 + .15) for a in [(-1 + k / 8) * PI / 2 for k in range(17)]], 0, .045, MAT['vermelho'], bevel=.015)
        aba.data.transform(Matrix.Translation((.03, -.44, r.zc + .33)) @ Matrix.Rotation(math.radians(97), 4, 'X') @ Matrix.Rotation(.12, 4, 'Z'))
        ellipsoid('botao', (0, 0, r.zc + .76), (.06, .06, .05), MAT['amarelo'], seg=12, rings=8)
    c = corpo('saco', pano('camiseta', CLARO, 90, .2, .12), skin, '#27324a', manga_curta=True)
    with pintura(c.p):
        decal(c.surf, disc(0, .72, .20, .20), MAT['amarelo'], .026, 'estampa')
        decal(c.surf, poly([(x * .8, .72 + z * .8) for x, z in ((-.10, .17), (.10, .17), (.13, .05), (.07, -.19), (-.07, -.19), (-.13, .05))]), MAT['tinta'], .034, 'caixao')


def cheia():
    """A moça do cabelo cheio, com flor e argola."""
    r, skin = rosto('redonda', '#7a4a30', 'botao', '#673826', 306, 'rindo', orelhas=False, cilios=True, palpebra=.22)
    preto = tinta('cabelo', '#241613', .55)
    with parte('cabeca', 3600):
        rnd, cachos = random.Random(6), []
        for i in range(90):
            zz = 1 - 2 * (i + .5) / 90
            a, w = i * 2.399963, math.sqrt(1 - zz * zz)
            d = V((w * math.cos(a), w * math.sin(a), zz))
            if d.z < -.45 or d.y < -.42 and d.z < .52:
                continue
            cachos.append(ellipsoid('cacho', (d.x * .66, d.y * .60 + .05, r.zc + .08 + d.z * .66), (rnd.uniform(.17, .22),) * 3, preto, seg=14, rings=10))
        juba = sculpt('juba', cachos, preto, voxel=.026, smooth=1)
        carve(juba, 40, .03, seed=3)
    with parte('cabeca', 700):
        M = Matrix.Translation((.50, -.36, r.zc + .46)) @ Matrix.Rotation(.7, 4, 'Z')
        antes = snapshot()
        for k in range(6):
            ellipsoid('petala', (math.cos(k * PI / 3) * .12, 0, math.sin(k * PI / 3) * .12), (.085, .04, .085), MAT['amarelo'], seg=12, rings=8)
        ellipsoid('miolo', (0, -.03, 0), (.065, .05, .065), MAT['vermelho'], seg=12, rings=8)
        transform(list(added_since(antes)), M)
    for s in (-1, 1):
        with parte('cabeca', 260):
            torus('argola', (s * (r.lado(-.1) + .03), -.16, r.zc - .30), .12, .024, MAT['ouro'], rot=(PI / 2, 0, s * .35), seg=18, rseg=6)
    corpo('pera', estampa('florao', CLARO, ['#8c8c94', '#c4bcae', '#6f6f78', '#a59c8c'], 9, .9), skin, '#7a2a2a', manga_curta=True)


def boina():
    """O velho de boina e barba branca, que conheceu o morto."""
    r, skin = rosto('pera', '#d99a74', 'batata', '#c4604a', 307, 'torta', palpebra=.5)
    branco = tinta('barba', '#ece4d6', .35)
    with parte('cabeca', 2200):
        tufos = []
        for k in range(11):
            a = -PI * (k + .5) / 11
            x = math.cos(a) * .40
            z0 = r.zc - .10 + math.sin(a) * .40
            p = r.surf.front(x * .96, max(z0, r.zc - .52), .02)
            tufos.append(tube('tufo', [p + V((0, .06, .05)), p + V((x * .2, -.06, -.10)), p + V((x * .25, .0, -.30))], [.10, .115, .03], branco, seg=12))
        b = sculpt('barba', tufos, branco, voxel=.016, smooth=1)
        carve(b, 30, .018, seed=8)
    r.sobrancelhas([(-.04, .24), (-.18, .30), (-.34, .25)], [(.04, .26), (.18, .33), (.34, .27)], branco)
    xad = fabric('boina', '#5d4a3a', weave=40, sheen=.3, mottled=.35)
    with parte('cabeca', 1800):
        cp = ellipsoid('copa', (.05, .04, 0), (.64, .60, .17), xad, seg=32, rings=16)
        pala = ellipsoid('pala', (.0, -.50, -.06), (.36, .24, .05), xad, seg=24, rings=10)
        bt = ellipsoid('botao', (.05, .04, .17), (.06, .06, .04), xad, seg=10, rings=6)
        torto([cp, pala, bt], r, .50, -8)
    c = corpo('magro', pano('paleto', CLARO, 50, .25, .25), skin, '#4a4038')
    with pintura(c.p):
        decal(c.surf, poly([(-.17, 1.16), (.17, 1.16), (0, .62)]), MAT['creme'], .02, 'peito')
    c.gravata(MAT['vermelho'], largura=.07, fim=.66, no=False)


def palhaco():
    """O palhaço de folga, que veio ver o trabalho dos outros."""
    r, skin = rosto('redonda', '#f3ead6', 'botao', '#f3ead6', 308, 'rindo', palpebra=.1)
    with parte('cabeca', 400):
        y = r.surf.front(0, r.zc - .05).y
        ellipsoid('bolota', (0, y - .12, r.zc - .05), (.15, .14, .14), MAT['vermelho'], seg=18, rings=12)
    with pintura(r.p):
        for s in (-1, 1):
            decal(r.surf, poly([(s * .18 - .05, r.zc + .24), (s * .18, r.zc + .42), (s * .18 + .05, r.zc + .24)]), MAT['azul'], .007, 'risco')
    laranja = tinta('laranja', '#e2701e', .5)
    with parte('cabeca', 2200):
        for s in (-1, 1):
            bolas = [ellipsoid('cacho', (s * (.58 + .07 * math.cos(k * 2.1)), .05 + .16 * math.sin(k * 1.7), r.zc + .02 + .11 * (k % 3)), (.17,) * 3, laranja, seg=14, rings=10) for k in range(6)]
            t = sculpt('tufo', bolas, laranja, voxel=.022, smooth=1)
            carve(t, 18, .028, seed=12 + s)
    with parte('cabeca', 900):
        aba = torno('aba', [(0, 0), (.36, 0), (.36, .04), (0, .04)], MAT['preto'], seg=24)
        copa = torno('copa', [(.22, .03), (.24, .34), (.27, .38), (0, .38)], MAT['preto'], seg=20)
        fita = torno('fita', [(.235, .05), (.245, .06), (.245, .15), (.235, .16)], MAT['amarelo'], seg=20)
        torto([aba, copa, fita], r, .58, 15)
    c = corpo('saco', listrado('#9b948a', 15.0), skin, '#7a2030')
    with parte('tronco', 900):
        verts, faces = [], []
        for j, (rr, z) in enumerate(((.20, 1.20), (.50, 1.13), (.53, 1.09), (.22, 1.13))):
            for i in range(64):
                a = 2 * PI * i / 64
                verts.append((rr * math.cos(a), rr * math.sin(a), z + (.06 * math.sin(a * 11) if j in (1, 2) else 0)))
        for j in range(3):
            for i in range(64):
                faces.append((j * 64 + i, j * 64 + (i + 1) % 64, (j + 1) * 64 + (i + 1) % 64, (j + 1) * 64 + i))
        mesh_obj('gola', verts, faces, MAT['amarelo'])
    c.botoes(MAT['vermelho'], zs=(.86, .62, .38), r=.055)


MOLDES = (lenco, palha, careca, coque, bone, cheia, boina, palhaco)


def gerar(montar, res=512):
    nome = 'povo_' + montar.__name__
    PECAS.clear()
    clear()
    studio(False, world='#2a1c2c', world_strength=.6)
    materiais_base()
    montar()
    total = sum(p['tris'] for p in PECAS)
    for p in PECAS:
        p['tris'] = max(40, int(p['tris'] * ALVO / total))
    leve = gerar_leve(nome, res)
    leve.data.transform(Matrix.Scale(ESCALA, 4))
    # A sombra dos cantos entra na própria cor: o jogo usa uma textura só.
    nt = leve.data.materials[0].node_tree
    cor, orm = (bpy.data.images[nome + k] for k in ('_cor', '_orm'))
    a, o = pixels(cor), pixels(orm)
    for k in range(3):
        a[k::4] *= .25 + .75 * np.clip(o[0::4], 0, 1)
    cor.pixels.foreach_set(a)
    cor.update()
    cor.pack()
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    for n in [n for n in nt.nodes if n.type in ('NORMAL_MAP', 'SEPARATE_COLOR', 'GROUP') or n.type == 'TEX_IMAGE' and n.image != cor]:
        nt.nodes.remove(n)
    bsdf.inputs['Roughness'].default_value = .7
    grupos = {g.index: g.name for g in leve.vertex_groups}
    attr = leve.data.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    leve.data.color_attributes.active_color = attr
    for v in leve.data.vertices:
        g = grupos[v.groups[0].group]
        attr.data[v.index].color = (float(g in ('roupa', 'manga')), float(g in ('manga', 'braco')), float(g == 'cabeca'), 1)
    leve.vertex_groups.clear()
    destino = os.path.join(AQUI, 'glb', nome + '.glb')
    ativar(leve)
    bpy.ops.export_scene.gltf(filepath=destino, export_format='GLB', use_selection=True, export_image_format='JPEG', export_image_quality=88,
                              export_animations=False, export_vertex_color='ACTIVE')
    print('RELATORIO', nome, contar_tris(leve.data), os.path.getsize(destino) // 1024, 'kb')


if __name__ == '__main__':
    os.makedirs(os.path.join(AQUI, 'glb'), exist_ok=True)
    for pedido in sys.argv[sys.argv.index('--') + 1:]:
        gerar(next(m for m in MOLDES if m.__name__ == pedido))
