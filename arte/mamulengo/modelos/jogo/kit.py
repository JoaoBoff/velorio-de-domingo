"""Kit de mamulengo para jogo.

Cada boneco é montado em peças ligadas a um osso. Depois o kit gera a versão leve, assa as texturas,
cria o esqueleto e as animações, fotografa o resultado e exporta um GLB.

Unidades de montagem: assento em z = 0, frente do boneco em -Y. O GLB sai em metros (escala ESCALA).
"""
import json
import math
import os
import random
import sys
from contextlib import contextmanager

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(AQUI))
from lib import *  # noqa: E402,F403
from mathutils import Quaternion  # noqa: E402

ESCALA = .36
PEGADA = (.22, -.76, .68)  # onde a mão esquerda segura as cartas
PECAS = []
MAT = {}


# ================================================================ peças
@contextmanager
def parte(osso, tris=2000, dens=1.0):
    """dens > 1 dá mais pixels de textura à peça (rosto, letreiros)."""
    antes = snapshot()
    p = {'osso': osso, 'tris': tris, 'dens': dens, 'base': [], 'extra': []}
    PECAS.append(p)
    yield p
    p['base'] += [o for o in added_since(antes) if o not in p['extra']]


@contextmanager
def pintura(p):
    """Detalhes que viram só textura: não entram na geometria leve."""
    antes = snapshot()
    yield
    p['extra'] += added_since(antes)


def materiais_base():
    MAT.clear()
    MAT.update(
        preto=painted_wood('preto', '#221a1c', chips=.6, rough=.3),
        branco=painted_wood('branco', '#f3ead6', chips=.5, rough=.32),
        vermelho=painted_wood('vermelho', '#c1362c', chips=.8),
        amarelo=painted_wood('amarelo', '#efb62c', chips=.7),
        azul=painted_wood('azul', '#1f6f86', chips=.9),
        creme=painted_wood('creme', '#f1dfb4', chips=.8),
        letra=painted_wood('letra', '#9e1f1a', chips=.1),
        tinta=painted_wood('tinta', '#231a1c', chips=.08),
        cru=painted_wood('madeira', '#a96f3e', chips=.2, rough=.6),
        oco=plain('oco', '#1a0b08', .9),
        ouro=metal('ouro', '#e0ac3c', .24),
        latao=metal('latao', '#b9913f', .4),
        ferro=metal('ferro', '#8e9298', .45),
        couro=fabric('couro', '#43261a', weave=45, sheen=.1),
        linha=plain('linha', '#2a1a14', .8),
    )


# ================================================================ formas de cabeça e tronco
FORMAS = {
    'pera': HEAD,
    'longa': [(-.68, .10, .10, -.08, 2.0), (-.62, .28, .26, -.07, 2.4), (-.48, .38, .36, -.04, 2.6),
              (-.28, .43, .42, -.01, 2.4), (-.05, .43, .45, 0, 2.3), (.20, .41, .45, 0, 2.3),
              (.42, .40, .43, 0, 2.3), (.58, .34, .37, 0, 2.2), (.68, .22, .23, 0, 2.0), (.72, .03, .04, 0, 2.0)],
    'redonda': [(-.55, .10, .10, -.06, 2.0), (-.50, .31, .28, -.05, 2.3), (-.38, .47, .41, -.03, 2.4),
                (-.20, .55, .49, -.01, 2.3), (0, .58, .52, 0, 2.2), (.20, .55, .51, 0, 2.2), (.38, .47, .45, 0, 2.2),
                (.52, .34, .34, 0, 2.1), (.60, .20, .21, 0, 2.0), (.635, .03, .04, 0, 2.0)],
    'ovo': [(-.55, .10, .10, -.08, 2.0), (-.50, .27, .24, -.07, 2.3), (-.38, .43, .37, -.04, 2.5),
            (-.18, .47, .45, -.01, 2.3), (.05, .49, .49, 0, 2.3), (.28, .52, .52, 0, 2.2), (.46, .47, .48, 0, 2.2),
            (.60, .33, .34, 0, 2.1), (.68, .19, .20, 0, 2.0), (.715, .03, .04, 0, 2.0)],
    'quadrada': [(-.57, .16, .14, -.08, 2.4), (-.53, .40, .34, -.07, 3.4), (-.40, .52, .44, -.05, 3.6),
                 (-.22, .50, .46, -.02, 3.0), (0, .48, .47, 0, 2.7), (.22, .47, .47, 0, 2.7), (.40, .45, .45, 0, 2.7),
                 (.52, .38, .39, 0, 2.5), (.60, .24, .25, 0, 2.2), (.635, .03, .04, 0, 2.0)],
    'pontuda': [(-.60, .06, .06, -.13, 2.0), (-.54, .19, .18, -.11, 2.1), (-.40, .36, .34, -.06, 2.2),
                (-.20, .46, .43, -.02, 2.2), (.02, .52, .49, 0, 2.2), (.24, .54, .52, 0, 2.2), (.44, .48, .47, 0, 2.2),
                (.57, .34, .35, 0, 2.1), (.65, .20, .21, 0, 2.0), (.685, .03, .04, 0, 2.0)],
}
TRONCOS = {
    'saco': [(-.04, .66, .48, 0, 2.2), (.18, .74, .52, 0, 2.2), (.42, .63, .46, -.01, 2.3),
             (.68, .60, .45, -.02, 2.4), (.90, .63, .45, -.02, 2.5), (1.05, .54, .38, 0, 2.5),
             (1.15, .30, .24, 0, 2.2), (1.19, .15, .14, 0, 2.0)],
    'barriga': [(-.04, .62, .50, -.02, 2.2), (.18, .78, .60, -.09, 2.2), (.40, .80, .62, -.11, 2.2),
                (.66, .66, .52, -.06, 2.3), (.90, .64, .45, -.02, 2.5), (1.05, .54, .38, 0, 2.5),
                (1.15, .30, .24, 0, 2.2), (1.19, .15, .14, 0, 2.0)],
    'magro': [(-.04, .50, .40, 0, 2.2), (.18, .54, .42, 0, 2.2), (.45, .42, .34, 0, 2.3), (.72, .44, .35, 0, 2.4),
              (.92, .51, .36, 0, 2.5), (1.05, .45, .31, 0, 2.5), (1.15, .24, .20, 0, 2.2), (1.19, .13, .12, 0, 2.0)],
    'pera': [(-.04, .72, .52, 0, 2.2), (.18, .80, .58, -.02, 2.2), (.42, .60, .46, -.02, 2.3),
             (.64, .46, .37, -.02, 2.3), (.90, .55, .43, -.05, 2.3), (1.05, .46, .34, 0, 2.4),
             (1.15, .26, .22, 0, 2.2), (1.19, .14, .13, 0, 2.0)],
}
OMBRO = {'saco': .50, 'barriga': .52, 'magro': .42, 'pera': .44}


# ================================================================ rosto
class Rosto:
    """Cabeça entalhada com queixo articulado."""

    def __init__(self, forma, pele, zc=1.74, boca=-.355, larg=.40, abertura=.10, facetas=85, semente=5,
                 queixo=True):
        self.zc, self.mt, self.larg, self.abertura, self.pele = zc, zc + boca, larg, abertura, pele
        with parte('cabeca', 5200, dens=1.7) as p:
            cab = Loft(FORMAS[forma], zc=zc, n_add=.45).mesh('cabeca', pele)
            remesh(cab, .018, 0)
            carve(cab, facetas, .030, seed=semente, keep=lambda d: d.z > -.72)
            remesh(cab, .0105, 1, .5)
        self.cab, self.p = cab, p
        self.pq = None
        if queixo:
            with parte('queixo', 800, dens=1.5) as pq:
                jaw = duplicate(cab)
                boolean(jaw, box('c1', (0, -.52, self.mt - .165), (larg, .66, .30), MAT['cru'], bevel=0), 'INTERSECT')
                jaw.data.transform(Matrix.Translation((0, -.015, -abertura)))
            boolean(cab, box('c2', (0, -.52, self.mt - .155), (larg + .075, .68, .31), MAT['oco'], bevel=0))
            self.pq, self.jaw = pq, jaw
            self.jsurf = Surf(jaw)
        self.surf = Surf(cab)

    def lado(self, dz=0.0, y=0.0):
        """Meia largura da cabeça numa altura."""
        return abs(self.surf.near((2.5, y, self.zc + dz)).x)

    def orelhas(self, mat=None, tam=1.0, lados=(-1, 1), z=.01):
        mat = mat or self.pele
        with parte('cabeca', 700):
            for s in lados:
                x = self.lado(z, .02) + .03 * tam
                ear = ellipsoid('orelha', (s * x, .02, self.zc + z), (.07 * tam, .12 * tam, .17 * tam), mat,
                                rot=(0, s * .12, s * -.25))
                remesh(ear, .01, 0)
                carve(ear, 20, .022 * tam, seed=20 + s)
                strands('vinco', [[(s * (x + .066 * tam), -.03, self.zc + z + .08 * tam),
                                   (s * (x + .078 * tam), .05, self.zc + z + .02),
                                   (s * (x + .068 * tam), .01, self.zc + z - .08 * tam)]], .016 * tam, MAT['vermelho'])

    def nariz(self, tipo, mat, tam=1.0):
        zc = self.zc
        y0 = self.surf.front(0, zc - .05).y
        with parte('cabeca', 650):
            if tipo == 'cunha':
                o = tube('nariz', [(0, y0 + .08, zc + .17), (0, y0 - .09 * tam, zc + .02),
                                   (0, y0 - .17 * tam, zc - .13)], [.05, .085 * tam, .125 * tam], mat)
            elif tipo == 'gancho':
                o = tube('nariz', [(0, y0 + .07, zc + .19), (0, y0 - .14 * tam, zc + .09),
                                   (0, y0 - .21 * tam, zc - .08), (0, y0 - .12 * tam, zc - .17)],
                         [.045, .082 * tam, .072 * tam, .032], mat)
            elif tipo == 'comprido':
                o = tube('nariz', [(0, y0 + .07, zc + .15), (0, y0 - .15 * tam, zc),
                                   (0, y0 - .31 * tam, zc - .12)], [.05, .07 * tam, .058 * tam], mat)
            elif tipo == 'batata':
                parts = [ellipsoid('n', (0, y0 - .09 * tam, zc - .07), (.15 * tam, .14 * tam, .125 * tam), mat),
                         tube('ponte', [(0, y0 + .07, zc + .14), (0, y0 - .07, zc - .03)], [.05, .09 * tam], mat)]
                for s in (-1, 1):
                    parts.append(ellipsoid('asa', (s * .10 * tam, y0 - .05, zc - .11), (.08 * tam,) * 3, mat))
                o = sculpt('nariz', parts, mat, voxel=.011, smooth=3)
            else:  # botão arrebitado
                parts = [ellipsoid('n', (0, y0 - .045 * tam, zc - .06), (.095 * tam, .095 * tam, .08 * tam), mat),
                         tube('ponte', [(0, y0 + .06, zc + .10), (0, y0 - .02, zc - .03)], [.03, .055 * tam], mat)]
                o = sculpt('nariz', parts, mat, voxel=.01, smooth=3)
            remesh(o, .01, 1)
            carve(o, 30, .026 * tam, seed=9)
            remesh(o, .008, 1, .4)

    def olhos(self, x=.18, z=.095, dz=.02, tam=((.125, .10), (.108, .084)), palpebra=.5, olhar=(.028, -.026),
              pupila=.046, cilios=False, sombra=None, olheira=True, lados=(-1, 1)):
        with pintura(self.p):
            for s in lados:
                rx, rz = tam[0] if s < 0 else tam[1]
                cx, cz = s * x, self.zc + z + (dz if s > 0 else 0)
                decal(self.surf, disc(cx, cz, rx + .018, rz + .018), MAT['preto'], .004, 'aro')
                decal(self.surf, disc(cx, cz, rx, rz), MAT['branco'], .009, 'olho')
                px, pz = cx + olhar[0], cz + olhar[1]
                decal(self.surf, disc(px, pz, pupila, pupila * 1.05), MAT['preto'], .014, 'pupila')
                decal(self.surf, disc(px + .015, pz + .016, .013, .013), MAT['branco'], .018, 'brilho')
                if palpebra:
                    corte = (rz + .004) * (1 - 2 * palpebra)
                    a0 = math.asin(max(-.98, min(.98, corte / (rz + .004))))
                    pts = [(cx + (rx + .012) * math.cos(a), cz + (rz + .004) * math.sin(a))
                           for a in [a0 + (PI - 2 * a0) * i / 16 for i in range(17)]]
                    decal(self.surf, poly(pts), sombra or self.pele, .022, 'palpebra')
                    meia = (rx + .02) * math.cos(a0)
                    borda = [self.surf.front(cx + k * meia, cz + corte - .006 * (1 - k * k), .03)
                             for k in (-1, -.5, 0, .5, 1)]
                    tube('borda', borda, [.012, .020, .022, .020, .012], MAT['preto'], seg=10)
                if cilios:
                    for a in (.55, .95, 1.35):
                        ang = a if s > 0 else PI - a
                        b = (cx + (rx + .01) * math.cos(ang), cz + (rz + .01) * math.sin(ang))
                        t = (cx + (rx + .075) * math.cos(ang), cz + (rz + .07) * math.sin(ang))
                        strands('cilio', [[self.surf.front(*b, .028), self.surf.front(*t, .036)]], .011, MAT['preto'])
                if olheira:
                    strands('olheira', [[self.surf.front(cx + k * rx, cz - rz - .028 - .016 * (1 - k * k), .007)
                                         for k in (-.75, -.28, .28, .75)]], .007, MAT['vermelho'])

    def sobrancelhas(self, esq, dir_, mat, raios=((.056, .072, .028), (.045, .062, .022))):
        with parte('cabeca', 500):
            for i, (pts, r) in enumerate(zip((esq, dir_), raios)):
                brow = tube('sobrancelha', [self.surf.front(x, self.zc + z, .022) for x, z in pts], list(r), mat,
                            seg=16)
                remesh(brow, .008, 0)
                carve(brow, 12, .012, seed=i + 3)

    def bochechas(self, mat=None, x=.37, z=-.085, r=.095, pintas=True):
        with pintura(self.p):
            for s in (-1, 1):
                decal(self.surf, disc(s * x, self.zc + z, r, r * .86), mat or MAT['vermelho'], .006, 'bochecha')
                if pintas:
                    for dx, dz in ((-.028, .018), (.025, .022), (.002, -.028)):
                        decal(self.surf, disc(s * x + dx, self.zc + z + dz, .011, .011), MAT['branco'], .010, 'pinta',
                              rings=3, seg=16)

    def boca(self, labio=None, ouro=(2,), falta=(), n=4, dente=None, baixo=3, labio_cima=False, lingua=False):
        mt, larg, ab = self.mt, self.larg, self.abertura
        labio = labio or MAT['vermelho']
        dente = dente or MAT['branco']
        passo = larg * .74 / max(1, n - 1)
        with parte('cabeca', 500):
            for i in range(n):
                if i in falta:
                    continue
                x = -larg * .37 + i * passo
                y = min(self.surf.front(x, mt + .035).y + .055, -.34)
                box('dente', (x, y, mt - .030), (passo * .84, .05, .085 if i != 1 else .097),
                    MAT['ouro'] if i in ouro else dente, bevel=.015, rot=(0, (i - (n - 1) / 2) * .05, 0))
        with parte('queixo', 400):
            for i in range(baixo):
                x = (i - (baixo - 1) / 2) * larg * .27 + .006
                y = min(self.jsurf.front(x, mt - ab - .07).y + .055, -.34)
                box('dente-baixo', (x, y, mt - ab + .004), (larg * .17, .045, .062), dente, bevel=.013)
            if lingua:
                tube('lingua', [(.02, -.34, mt - ab - .01), (.05, -.52, mt - ab - .005), (.08, -.60, mt - ab - .14)],
                     [.08, .075, .05], MAT['vermelho'], seg=20, squash=(2, .55))
        with pintura(self.pq):
            ribbon(self.jsurf, [(-larg * .42, mt - ab - .035), (-larg * .17, mt - ab - .052),
                                (larg * .15, mt - ab - .052), (larg * .42, mt - ab - .033)],
                   [.028, .052, .052, .028], labio, off=.007)
        if labio_cima:
            with pintura(self.p):
                ribbon(self.surf, [(-larg * .48, mt + .015), (-larg * .17, mt + .052), (0, mt + .036),
                                   (larg * .17, mt + .052), (larg * .48, mt + .015)],
                       [.012, .045, .034, .045, .012], labio, off=.009)

    def bigode(self, tipo, mat, esc=1.0, sulco=None):
        mt = self.mt
        y0 = self.surf.front(0, mt + .09).y
        desenho = {
            'retorcido': ([(0, -.10, .09), (.21, -.10, .045), (.45, -.02, .06), (.63, .07, .16), (.65, .09, .29),
                           (.56, .07, .28), (.565, .06, .22)], [.085, .112, .09, .058, .038, .026, .012]),
            'morsa': ([(0, -.09, .105), (.17, -.10, .055), (.31, -.05, -.05), (.39, .0, -.20), (.40, .02, -.32)],
                      [.095, .135, .115, .072, .018]),
            'escova': ([(0, -.08, .085), (.15, -.085, .072), (.31, -.01, .032)], [.09, .102, .040]),
            'fino': ([(0, -.035, .07), (.12, -.04, .082), (.28, .0, .052), (.37, .05, .10)],
                     [.024, .032, .019, .007]),
        }[tipo]
        with parte('cabeca', 1500):
            lobes = []
            for s in (-1, 1):
                path = [(s * x * esc, y0 + dy, mt + z) for x, dy, z in desenho[0]]
                lobes.append(tube('bigode', path, [r * esc for r in desenho[1]], mat, squash=(1, .78)))
            m = sculpt('bigode', lobes, mat, voxel=.0095, smooth=2)
            if tipo != 'fino':
                carve(m, 30, .012, seed=3)
                remesh(m, .0085, 1, .35)
        if tipo != 'fino':
            ms = Surf(m)
            with pintura(PECAS[-1]):
                fios = []
                for s in (-1, 1):
                    for dz in (-.045, 0, .045):
                        pts = []
                        for (x, dy, z), r in list(zip(desenho[0], desenho[1]))[:4]:
                            pts.append(ms.front(s * max(.04, x) * esc, mt + z + dz * min(1, r * 11), .002))
                        fios.append(pts)
                strands('sulcos', fios, .006, sulco or MAT['linha'])


# ================================================================ cabelos e chapéus
def casca(rosto, regra, esp, mat, voxel=.013, tris=1800):
    """Camada sobre a cabeça: cabelo, gorro. regra(x, y, z) em coordenadas locais da cabeça."""
    zc = rosto.zc
    with parte('cabeca', tris) as p:
        bm = bmesh.new()
        bm.from_mesh(rosto.cab.data)
        fora = [v for v in bm.verts if not regra(v.co.x, v.co.y, v.co.z - zc)]
        bmesh.ops.delete(bm, geom=fora, context='VERTS')
        bm.normal_update()
        for v, n in [(v, v.normal.copy()) for v in bm.verts]:
            v.co += n * esp
        me = bpy.data.meshes.new('casca')
        bm.to_mesh(me)
        bm.free()
        me.materials.clear()
        me.materials.append(mat)
        for poly_ in me.polygons:
            poly_.material_index = 0
        o = link(bpy.data.objects.new('casca', me))
        m = o.modifiers.new('espessura', 'SOLIDIFY')
        m.thickness = esp * 1.25
        m.offset = -1
        evaluate(o)
        remesh(o, voxel, 3)
    return o, p


def linha_cabelo(y, pontos=((-.55, .44), (-.25, .36), (0, .14), (.22, -.08), (.55, -.20))):
    return float(np.interp(y, [a for a, _ in pontos], [b for _, b in pontos]))


def riscos(o, peca, mat, linhas, raio=.007, cima=True):
    """Fios pintados sobre uma peça de cabelo. linhas: listas de (x, y) vistas de cima."""
    s = Surf(o)
    with pintura(peca):
        strands('risco', [[s.top(x, y, .002) for x, y in ln] for ln in linhas], raio, mat)


def mechas(rosto, mat, n=6, z0=.33, comp=.35, lados=(-1, 1), grossura=1.0, semente=2):
    """Tufos entalhados dos lados da cabeça."""
    rnd = random.Random(semente)
    zc = rosto.zc
    with parte('cabeca', 1300):
        for s in lados:
            locks = []
            for k in range(n):
                y = -.02 + k * (.51 / n)
                x = rosto.lado(z0 - .15, min(y, .3))
                locks.append(tube('mecha', [(s * (x - .10), y, zc + z0 - k * .015),
                                            (s * (x + .045), y + .05, zc + z0 - .16),
                                            (s * (x + .06 + rnd.uniform(0, .05)), y + .11,
                                             zc + z0 - comp - rnd.uniform(0, .07))],
                                  [.06 * grossura, .078 * grossura, .016], mat, seg=14))
            tuft = sculpt('tufo', locks, mat, voxel=.0095, smooth=1)
            carve(tuft, 26, .016, seed=30 + s)


def torno(nome, perfil, mat, seg=56, deforma=None):
    """Sólido de revolução em torno de Z. perfil: lista de (raio, z)."""
    verts, faces = [], []
    for r, z in perfil:
        for j in range(seg):
            a = 2 * PI * j / seg
            v = V((max(r, .004) * math.cos(a), max(r, .004) * math.sin(a), z))
            verts.append(deforma(v) if deforma else v)
    for i in range(len(perfil) - 1):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    faces.append(tuple(reversed(range(seg))))
    faces.append(tuple(range((len(perfil) - 1) * seg, len(perfil) * seg)))
    return mesh_obj(nome, verts, faces, mat, True, 40)


def oculos(rosto, escuro=True, x=.18, z=.095, r=.135, aro=None, lente=None, dz=0.0):
    zc = rosto.zc + z
    y = min(rosto.surf.front(s * x, zc).y for s in (-1, 1)) - .055
    aro = aro or MAT['preto']
    with parte('cabeca', 900):
        for s in (-1, 1):
            cz = zc + (dz if s > 0 else 0)
            if escuro:
                cyl('lente', (s * x, y - .012, cz), (s * x, y + .022, cz), r, mat=lente or
                    plain('lente', '#14121c', .12), seg=40)
            torus('aro', (s * x, y - .008, cz), r, .022, aro, rot=(PI / 2, 0, 0), seg=40, rseg=8)
        strands('ponte', [[(-x + r, y, zc + .02), (0, y - .03, zc + .06), (x - r, y, zc + .02)]], .016, aro)
        for s in (-1, 1):
            lx = rosto.lado(z, .02)
            strands('haste', [[(s * (x + r), y, zc + .03), (s * (lx + .05), y + .22, zc + .05),
                               (s * (lx + .06), .06, zc + .03)]], .016, aro)


# ================================================================ corpo
class Corpo:
    def __init__(self, forma, mat, pregas=.07, npleat=11, pescoco=None, tris=3200):
        self.forma, self.ombro = forma, OMBRO[forma]
        self.loft = Loft(TRONCOS[forma], pleats=pregas, npleat=npleat)
        with parte('tronco', tris) as p:
            o = self.loft.mesh('corpo', mat, rings=90, seg=176)
        with parte('tronco', 200):
            cyl('pescoco', (0, -.0, 1.08), (0, -.02, 1.38), .15, .135, pescoco or MAT['cru'], seg=24)
        self.o, self.p, self.surf = o, p, Surf(o)

    def gola(self, mat, larg=.33, queda=1.0):
        with pintura(self.p):
            for s in (-1, 1):
                decal(self.surf, poly([(s * .015, 1.165), (s * larg, 1.135), (s * larg * .76, 1.135 - .205 * queda),
                                       (s * .055, 1.055)]), mat, .030, 'gola')

    def gravata(self, mat, largura=.14, fim=.54, no=True):
        with pintura(self.p):
            decal(self.surf, poly([(-.075, 1.09), (.075, 1.09), (.048, .985), (largura, .66), (0, fim),
                                   (-largura, .66), (-.048, .985)]), mat, .046, 'gravata', rings=20, seg=110)
        if no:
            with parte('tronco', 200):
                ellipsoid('no', (0, self.surf.front(0, 1.05, .055).y, 1.055), (.082, .045, .06), mat)

    def botoes(self, mat, x=0.0, zs=(.92, .76, .60, .44), r=.033):
        with pintura(self.p):
            for z in zs:
                decal(self.surf, disc(x, z, r, r), mat, .052 if x == 0 else .022, 'botao', rings=4, seg=22)

    def anel(self, u_z, folga=.03, n=60):
        """Pontos em volta do tronco numa altura, para cintos e cordões."""
        sec = TRONCOS[self.forma]
        u = float(np.interp(u_z, [s[0] for s in sec], range(len(sec))))
        pts = []
        for i in range(n + 1):
            p = self.loft.at(u, 2 * PI * i / n)
            pts.append(p + V((p.x, p.y, 0)).normalized() * folga)
        return pts

    def cinto(self, mat, z=.26, raio=.045):
        with parte('tronco', 500):
            strands('cinto', [self.anel(z, .035, 48)], raio, mat, res=2)


def ombros(corpo, s):
    return (V((s * corpo.ombro, 0, .97)), V((s * (corpo.ombro + .30), -.24, .53)), V((s * .31, -.69, .65)))


def mao(lado, s, mat, aneis=0, unha=None):
    """Mão em posição de segurar cartas: polegar por cima, dedos fechando por trás."""
    P = V((s * .22, -.76, .68))
    with parte('antebraco_' + lado, 1500):
        parts = [ellipsoid('palma', P, (.085, .115, .125), mat)]
        for i in range(3):
            z = .040 - i * .066
            parts.append(tube('dedo', [P + V((s * .02, -.05, z)), P + V((-s * .045, -.135, z)),
                                       P + V((-s * .125, -.10, z))], [.046, .042, .035], mat, seg=14))
        parts.append(tube('polegar', [P + V((0, -.01, .09)), P + V((-s * .055, -.075, .145)),
                                      P + V((-s * .135, -.085, .11))], [.056, .047, .037], mat, seg=14))
        h = sculpt('mao', parts, mat, voxel=.0095, smooth=2)
        carve(h, 44, .015, seed=51 + s)
        remesh(h, .008, 1, .35)
    if aneis:
        with parte('antebraco_' + lado, 300):
            for i in range(aneis):
                z = .040 - (i % 3) * .066
                torus('anel', P + V((-s * (.035 + .045 * (i // 3)), -.128, z)), .047, .013, MAT['ouro'],
                      rot=(0, PI / 2, 0), seg=24, rseg=8)
    return P


def bracos(corpo, manga, pele, punho=None, curta=False, grossura=1.0, aneis=(0, 0), pelos=None):
    for i, (s, lado) in enumerate(((-1, 'D'), (1, 'E'))):
        a, b, c = ombros(corpo, s)
        g = grossura
        with parte('braco_' + lado, 600):
            if curta:
                m = a.lerp(b, .45)
                tube('ombro', [a, m], [.19 * g, .15 * g], manga, seg=32)
                tube('braco', [m, b], [.125 * g, .11 * g], pele, seg=28)
            else:
                tube('manga', [a, a.lerp(b, .55) + V((s * .02, 0, 0)), b], [.19 * g, .162 * g, .145 * g], manga,
                     seg=40, steps=30, wrinkle=lambda t: 1 + .07 * math.sin(t * 46) * math.exp(-((t - .6) / .17) ** 2))
        with parte('antebraco_' + lado, 550):
            d = (c - b).normalized()
            if curta:
                tube('ante', [b, b.lerp(c, .5), c], [.115 * g, .12 * g, .075], pele, seg=28)
            else:
                tube('manga2', [b, c - d * .05], [.142 * g, .112 * g], manga, seg=32)
                cyl('punho', c - d * .09, c + d * .03, .122, .132, punho or manga, seg=32, bevel=.018)
        if pelos:
            with parte('antebraco_' + lado, 300):
                rnd = random.Random(7 + s)
                paths = []
                for _ in range(12):
                    t = rnd.uniform(.2, .8)
                    p = b.lerp(c, t) + V((rnd.uniform(-.06, .06), rnd.uniform(-.06, .06), .10))
                    paths.append([p, p + V((rnd.uniform(-.03, .03), rnd.uniform(-.03, .03), .055))])
                strands('pelo', paths, .006, pelos, res=1)
        mao(lado, s, pele, aneis=aneis[i])


def pernas(calca, pe, sapato=None, pele=None, meia=None, sola=None, canela=None):
    sapato = sapato or MAT['preto']
    sola = sola or MAT['branco']
    for s, lado in ((-1, 'D'), (1, 'E')):
        quadril, joelho = V((s * .30, -.18, .11)), V((s * .35, -.80, .08))
        tornozelo = V((s * .38, -.84, -.60))
        with parte('raiz', 500):
            o = tube('coxa', [quadril, joelho], [.135, .10], calca, seg=20)
            remesh(o, .012, 0)
            carve(o, 24, .014, seed=61 + s)
        with parte('canela_' + lado, 1500):
            o = tube('canela', [joelho + V((0, 0, -.045)), tornozelo], [.094, .074], canela or calca, seg=20)
            remesh(o, .012, 0)
            carve(o, 22, .013, seed=62 + s)
            cyl('pino', joelho + V((-.118, 0, -.01)), joelho + V((.118, 0, -.01)), .036, mat=MAT['cru'], seg=16)
            meio = joelho.lerp(tornozelo, .6)
            if meia:
                tube('meia', [meio, tornozelo], [.090, .084], meia, seg=24)
                torus('elastico', meio, .090, .015, MAT['branco'], seg=24, rseg=8)
            f = tornozelo + V((0, -.09, -.055))
            if pe == 'sapato':
                ellipsoid('sapato', f + V((0, -.015, 0)), (.115, .20, .085), sapato)
                box('salto', f + V((0, .06, -.085)), (.17, .11, .05), MAT['preto'], bevel=.015)
                box('sola', f + V((0, -.055, -.082)), (.19, .27, .028), sola, bevel=.012)
            elif pe == 'tenis':
                ellipsoid('tenis', f + V((0, -.02, .005)), (.125, .205, .10), sapato)
                box('sola', f + V((0, -.025, -.085)), (.25, .40, .06), sola, bevel=.028)
                torus('cano', tornozelo + V((0, 0, .02)), .083, .022, sola, seg=24, rseg=8)
            elif pe == 'bota':
                tube('cano', [joelho.lerp(tornozelo, .45), tornozelo, f + V((0, .03, 0))], [.10, .105, .10], sapato,
                     seg=24)
                tube('bico', [f + V((0, .03, -.005)), f + V((0, -.14, -.02)), f + V((0, -.27, .005))],
                     [.105, .085, .022], sapato, seg=20)
                box('salto', f + V((0, .08, -.105)), (.16, .10, .07), MAT['tinta'], bevel=.012)
            elif pe == 'chinelo':
                ellipsoid('pe', f, (.095, .17, .075), meia or pele)
                box('chinelo', f + V((0, -.005, -.085)), (.22, .40, .055), sola, bevel=.026)
                box('sola2', f + V((0, -.005, -.118)), (.23, .41, .03), sapato, bevel=.012)
                dedo = f + V((0, -.155, .055))
                strands('tira', [[f + V((-.10, .01, -.04)), f + V((-.06, -.08, .065)), dedo],
                                 [f + V((.10, .01, -.04)), f + V((.06, -.08, .065)), dedo]], .019, sapato)
            else:  # descalço, pé de madeira com dedos
                parts = [ellipsoid('pe', f + V((0, -.02, -.035)), (.11, .185, .07), pele),
                         tube('t', [tornozelo, f], [.07, .085], pele, seg=20)]
                for k in range(4):
                    parts.append(ellipsoid('dedao', f + V(((k - 1.5) * .052, -.195 + abs(k - 1) * .014, -.055)),
                                           (.034 - k * .003, .05, .033), pele))
                h = sculpt('pe', parts, pele, voxel=.01, smooth=2)
                carve(h, 30, .012, seed=70 + s)


# ================================================================ letreiros
def placa(osso, centro, larg, alt, linhas, giro=(0, 0, 0), fundo=None, moldura=None, pregos=True):
    """linhas: (texto, tamanho, z relativo, material)."""
    M = Matrix.Translation(centro) @ Euler(giro).to_matrix().to_4x4()
    with parte(osso, 400, dens=2.4) as p:
        chapa = box('placa', (0, 0, 0), (larg, .055, alt), fundo or MAT['creme'], bevel=.022)
    with pintura(p):
        for z in (-alt / 2 + .035, alt / 2 - .035):
            box('moldura', (0, -.033, z), (larg - .045, .02, .030), moldura or MAT['vermelho'], bevel=.008)
        for x in (-larg / 2 + .032, larg / 2 - .032):
            box('moldura', (x, -.033, 0), (.030, .02, alt - .06), moldura or MAT['vermelho'], bevel=.008)
        for i, (corpo, tam, z, mat) in enumerate(linhas):
            text(corpo, tam, mat, (0, -.038, z), jitter=.035, seed=4 + i, bold=.026)
        if pregos:
            for x in (-larg / 2 + .10, larg / 2 - .10):
                cyl('prego', (x, -.055, alt / 2 - .09), (x, -.02, alt / 2 - .09), .018, mat=MAT['latao'], seg=12,
                    bevel=.004)
    chapa.data.transform(M)
    for o in p['extra']:
        o.data.transform(M)
    return M, p


# ================================================================ produção
def ativar(o, outros=()):
    bpy.ops.object.select_all(action='DESELECT')
    for x in (*outros, o):
        x.select_set(True)
    bpy.context.view_layer.objects.active = o


def para_malha(o):
    if o.type == 'MESH':
        return o
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    novo = link(bpy.data.objects.new(o.name, me))
    bpy.data.objects.remove(o, do_unlink=True)
    shade(me, True, 40)
    return novo


def juntar(objs):
    if len(objs) > 1:
        ativar(objs[0], objs[1:])
        bpy.ops.object.join()
    return objs[0]


def contar_tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def dizimar(o, alvo):
    n = contar_tris(o.data)
    if n > alvo:
        m = o.modifiers.new('dizimar', 'DECIMATE')
        m.ratio = alvo / n
        evaluate(o)
    shade(o.data, True, 38)


def religar(mats, modo):
    for m in mats:
        if m is None:
            continue
        nt = m.node_tree
        saida = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
        bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
        if modo == 'normal':
            nt.links.new(bsdf.outputs[0], saida.inputs['Surface'])
            continue
        em = nt.nodes.get('assar')
        if em is None:
            em = nt.nodes.new('ShaderNodeEmission')
            em.name = 'assar'
        cor = em.inputs['Color']
        for ln in list(cor.links):
            nt.links.remove(ln)

        def levar(entrada, destino):
            if entrada.is_linked:
                nt.links.new(entrada.links[0].from_socket, destino)
            else:
                destino.default_value = entrada.default_value

        if modo == 'cor':
            levar(bsdf.inputs['Base Color'], cor)
        else:
            junta = nt.nodes.new('ShaderNodeCombineColor')
            junta.inputs[0].default_value = 1.0
            levar(bsdf.inputs['Roughness'], junta.inputs[1])
            levar(bsdf.inputs['Metallic'], junta.inputs[2])
            nt.links.new(junta.outputs[0], cor)
        nt.links.new(em.outputs[0], saida.inputs['Surface'])


def nova_imagem(nome, res, dados):
    img = bpy.data.images.new(nome, res, res, alpha=False)
    if dados:
        img.colorspace_settings.name = 'Non-Color'
    return img


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(a)
    return a


def gerar_leve(nome, res):
    """Junta as peças em uma malha leve com um único material de texturas assadas."""
    sc = bpy.context.scene
    leves, cheias = [], []
    for i, p in enumerate(PECAS):
        base = [para_malha(o) for o in p['base']]
        extra = [para_malha(o) for o in p['extra']]
        if not base:
            continue
        copias = [duplicate(o) for o in base]
        for c in copias:
            c.data.materials.clear()
            while c.data.uv_layers:
                c.data.uv_layers.remove(c.data.uv_layers[0])
        leve = juntar(copias)
        dizimar(leve, p['tris'])
        cheia = juntar(base + extra)
        longe = Matrix.Translation((i * 6.0, 0, 0))
        leve.data.transform(longe)
        cheia.data.transform(longe)
        leve.vertex_groups.clear()
        grupo = leve.vertex_groups.new(name=p['osso'])
        grupo.add(range(len(leve.data.vertices)), 1.0, 'REPLACE')
        attr = leve.data.attributes.new('peca', 'INT', 'POINT')
        attr.data.foreach_set('value', [i] * len(leve.data.vertices))
        leves.append(leve)
        cheias.append(cheia)
    leve, cheia = juntar(leves), juntar(cheias)
    leve.name = leve.data.name = nome

    me = leve.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name='UVMap')
    ids = np.empty(len(me.vertices), np.int32)
    me.attributes['peca'].data.foreach_get('value', ids)
    original = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get('co', original)
    inflado = original.reshape(-1, 3).copy()
    for i, p in enumerate(PECAS):
        m = ids == i
        if p['dens'] != 1.0 and m.any():
            centro = inflado[m].mean(axis=0)
            inflado[m] = centro + (inflado[m] - centro) * p['dens']
    me.vertices.foreach_set('co', inflado.ravel())
    me.update()
    ativar(leve)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.0035)
    bpy.ops.object.mode_set(mode='OBJECT')
    me.vertices.foreach_set('co', original)
    me.update()

    mat = bpy.data.materials.new(nome)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    alvo = nt.nodes.new('ShaderNodeTexImage')
    me.materials.clear()
    me.materials.append(mat)
    for poly_ in me.polygons:
        poly_.material_index = 0

    cor = nova_imagem(nome + '_cor', res, False)
    orm = nova_imagem(nome + '_orm', res, True)
    nrm = nova_imagem(nome + '_normal', res, True)
    sc.cycles.samples = 6
    ativar(leve, [cheia])
    for img, modo, tipo in ((cor, 'cor', 'EMIT'), (orm, 'orm', 'EMIT'), (nrm, 'normal', 'NORMAL')):
        religar(cheia.data.materials, modo)
        alvo.image = img
        nt.nodes.active = alvo
        bpy.ops.object.bake(type=tipo, use_selected_to_active=True, cage_extrusion=.045, max_ray_distance=.11,
                            margin=6, use_clear=True)
    bpy.data.objects.remove(cheia, do_unlink=True)

    pecas = np.empty(len(me.vertices), np.int32)
    me.attributes['peca'].data.foreach_get('value', pecas)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get('co', co)
    co[0::3] -= pecas * 6.0
    me.vertices.foreach_set('co', co)
    me.attributes.remove(me.attributes['peca'])
    me.update()

    sombra = nova_imagem(nome + '_ao', res // 2, True)
    sc.cycles.samples = 48
    sc.world.light_settings.distance = .35
    alvo.image = sombra
    nt.nodes.active = alvo
    ativar(leve)
    bpy.ops.object.bake(type='AO', use_selected_to_active=False, margin=6, use_clear=True)
    sombra.scale(res, res)
    a, o = pixels(sombra), pixels(orm)
    o[0::4] = .35 + .65 * a[0::4]
    orm.pixels.foreach_set(o)
    orm.update()
    bpy.data.images.remove(sombra)
    for img in (cor, orm, nrm):
        img.pack()

    alvo.image = cor
    nt.links.new(alvo.outputs['Color'], bsdf.inputs['Base Color'])
    t_orm = nt.nodes.new('ShaderNodeTexImage')
    t_orm.image = orm
    sep = nt.nodes.new('ShaderNodeSeparateColor')
    nt.links.new(t_orm.outputs['Color'], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs['Roughness'])
    nt.links.new(sep.outputs[2], bsdf.inputs['Metallic'])
    t_nrm = nt.nodes.new('ShaderNodeTexImage')
    t_nrm.image = nrm
    mapa = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(t_nrm.outputs['Color'], mapa.inputs['Color'])
    nt.links.new(mapa.outputs['Normal'], bsdf.inputs['Normal'])
    grupo = bpy.data.node_groups.get('glTF Material Output')
    if grupo is None:
        grupo = bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
        grupo.interface.new_socket(name='Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
    saida_gltf = nt.nodes.new('ShaderNodeGroup')
    saida_gltf.node_tree = grupo
    nt.links.new(sep.outputs[0], saida_gltf.inputs['Occlusion'])
    return leve


# ---------------------------------------------------------------- esqueleto e animação
def ossos_de(corpo_ombro, rosto_zc, boca_mt):
    o = {'raiz': ((0, 0, 0), (0, 0, .25), None),
         'tronco': ((0, 0, .08), (0, 0, .85), 'raiz'),
         'cabeca': ((0, -.01, 1.17), (0, -.01, rosto_zc + .35), 'tronco'),
         'queixo': ((0, -.22, boca_mt - .08), (0, -.52, boca_mt - .18), 'cabeca')}
    for s, lado in ((-1, 'D'), (1, 'E')):
        a = (s * corpo_ombro, 0, .97)
        b = (s * (corpo_ombro + .30), -.24, .53)
        c = (s * .31, -.69, .65)
        o['braco_' + lado] = (a, b, 'tronco')
        o['antebraco_' + lado] = (b, c, 'braco_' + lado)
        o['canela_' + lado] = ((s * .35, -.80, .08), (s * .38, -.84, -.60), 'raiz')
    o['cartas'] = (PEGADA, (PEGADA[0], PEGADA[1], PEGADA[2] + .22), 'antebraco_E')
    return o


def esqueleto(nome, ossos, leve):
    arm = bpy.data.armatures.new(nome + '_esqueleto')
    obj = link(bpy.data.objects.new(nome + '_esqueleto', arm))
    ativar(obj)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, (h, t, pai) in ossos.items():
        b = arm.edit_bones.new(n)
        b.head, b.tail = V(h) * ESCALA, V(t) * ESCALA
        if pai:
            b.parent = arm.edit_bones[pai]
    bpy.ops.object.mode_set(mode='OBJECT')
    leve.parent = obj
    m = leve.modifiers.new('esqueleto', 'ARMATURE')
    m.object = obj
    return obj


def onda(t, vezes=1.0, fase=0.0):
    return math.sin(2 * PI * (vezes * t + fase))


def suave(t, sobe=.2, desce=.8):
    """0 → 1 → 0, com entrada e saída amaciadas."""
    if t < sobe:
        k = t / sobe
    elif t > desce:
        k = (1 - t) / (1 - desce)
    else:
        k = 1.0
    k = max(0.0, min(1.0, k))
    return k * k * (3 - 2 * k)


# cada clipe devolve {osso: ([(eixo, graus)], deslocamento)} para t entre 0 e 1
def clipe_parado(t):
    return {'tronco': ([('X', 1.3 * onda(t))], (0, 0, .008 * onda(t))),
            'cabeca': ([('Y', 3.5 * onda(t, 1, .2)), ('X', 2.0 * onda(t, 2))], None),
            'queixo': ([], (0, 0, .012 * onda(t, 2))),
            'canela_D': ([('X', 9 * onda(t))], None),
            'canela_E': ([('X', 9 * onda(t, 1, .5))], None),
            'antebraco_D': ([('X', 2.0 * onda(t, 1, .3))], None),
            'antebraco_E': ([('X', 2.0 * onda(t, 1, .55))], None)}


def clipe_falando(t):
    abre = max(0, onda(t, 4)) * .8 + max(0, onda(t, 3, .1)) * .4
    return {'queixo': ([], (0, 0, .045 - .085 * abre)),
            'cabeca': ([('X', 4 * onda(t, 2)), ('Z', 5 * onda(t))], None),
            'tronco': ([('Y', 2 * onda(t))], None),
            'antebraco_D': ([('X', -9 * max(0, onda(t, 2)))], None)}


def clipe_rindo(t):
    k = suave(t, .15, .82)
    bate = abs(onda(t, 5))
    return {'queixo': ([], (0, 0, -.075 * k * bate + .01)),
            'cabeca': ([('X', -17 * k + 4 * k * onda(t, 5)), ('Y', 7 * k * onda(t, 2.5))], None),
            'tronco': ([('X', -5 * k)], (0, 0, .055 * k * bate)),
            'braco_D': ([('Y', 6 * k * bate)], None),
            'braco_E': ([('Y', -6 * k * bate)], None),
            'canela_D': ([('X', 24 * k * onda(t, 4))], None),
            'canela_E': ([('X', 24 * k * onda(t, 4, .5))], None)}


def clipe_venceu(t):
    k = suave(t, .22, .78)
    return {'_v': (k, .28 * onda(t, 4)),
            'tronco': ([('Z', 8 * k * onda(t, 2))], (0, 0, .10 * k * abs(onda(t, 3)))),
            'cabeca': ([('X', -12 * k), ('Y', 9 * k * onda(t, 2))], None),
            'queixo': ([], (0, 0, -.07 * k)),
            'canela_D': ([('X', 30 * k * onda(t, 3))], None),
            'canela_E': ([('X', 30 * k * onda(t, 3, .5))], None)}


def clipe_perdeu(t):
    k = suave(t, .28, .78)
    return {'cabeca': ([('X', 24 * k), ('Y', 14 * k), ('Z', 10 * k * onda(t, 2.5))], (0, 0, -.03 * k)),
            'tronco': ([('X', 10 * k)], (0, 0, -.02 * k)),
            'braco_D': ([('X', 15 * k)], None),
            'braco_E': ([('X', 15 * k)], None),
            'antebraco_D': ([('X', 18 * k)], None),
            'antebraco_E': ([('X', 18 * k)], None),
            'queixo': ([], (0, 0, -.05 * k))}


def bracos_em_v(ossos, k, aceno):
    """Braços para o alto: mira cada osso numa direção em vez de somar ângulos."""
    saida = {}
    for s, lado in ((-1, 'D'), (1, 'E')):
        cima, ante = ossos['braco_' + lado], ossos['antebraco_' + lado]
        q1 = (cima.tail_local - cima.head_local).rotation_difference(V((s * .80, -.18, .42)))
        q2 = (ante.tail_local - ante.head_local).rotation_difference(q1.inverted() @ V((s * .10 + aceno, -.12, 1.0)))
        saida['braco_' + lado] = Quaternion().slerp(q1, k)
        saida['antebraco_' + lado] = Quaternion().slerp(q2, k)
    return saida


CLIPES = (('parado', clipe_parado, 90), ('falando', clipe_falando, 36), ('rindo', clipe_rindo, 54),
          ('venceu', clipe_venceu, 60), ('perdeu', clipe_perdeu, 66))


def animar(obj):
    bpy.context.scene.render.fps = 30
    ad = obj.animation_data_create()
    ossos = [b.name for b in obj.data.bones if b.name not in ('raiz', 'cartas')]
    for nome, fn, quadros in CLIPES:
        act = bpy.data.actions.new(nome)
        ad.action = act
        for f in range(0, quadros + 1, 2):
            pose = fn(f / quadros)
            miras = bracos_em_v(obj.data.bones, *pose['_v']) if '_v' in pose else {}
            for osso in ossos:
                rots, desl = pose.get(osso, ([], None))
                pb = obj.pose.bones[osso]
                pb.rotation_mode = 'QUATERNION'
                base = obj.data.bones[osso].matrix_local.to_quaternion()
                q = Quaternion()
                for eixo, graus in rots:
                    v = V((1, 0, 0)) if eixo == 'X' else V((0, 1, 0)) if eixo == 'Y' else V((0, 0, 1))
                    q = Quaternion(v, math.radians(graus)) @ q
                q = miras.get(osso, q)
                pb.rotation_quaternion = base.inverted() @ q @ base
                pb.keyframe_insert('rotation_quaternion', frame=f)
                pb.location = base.inverted() @ (V(desl or (0, 0, 0)) * ESCALA)
                pb.keyframe_insert('location', frame=f)
        slot = getattr(ad, 'action_slot', None)
        faixa = ad.nla_tracks.new()
        faixa.name = nome
        strip = faixa.strips.new(nome, 0, act)
        if slot is not None:
            strip.action_slot = slot
        ad.action = None
        faixa.mute = True
    for faixa in ad.nla_tracks:
        faixa.mute = False
    for pb in obj.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)


# ---------------------------------------------------------------- foto e exportação
def banquinho():
    """Banco de mamulengo: assento em z = 0, chão em z = -0.85."""
    cyl('assento', (0, 0, -.15), (0, 0, -.03), .60, mat=MAT['azul'], seg=48, bevel=.03)
    torus('friso', (0, 0, -.09), .605, .022, MAT['amarelo'], seg=48, rseg=8)
    for a in (45, 135, 225, 315):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        cyl('perna', (x * .40, y * .40, -.12), (x * .52, y * .52, -.85), .075, .06, MAT['vermelho'], seg=20)
        ellipsoid('no', (x * .46, y * .46, -.49), (.095, .095, .06), MAT['amarelo'])
    torus('trava', (0, 0, -.62), .47, .032, MAT['cru'], seg=48, rseg=8)


def leque():
    """Cartas de mentira, só para a foto."""
    verso = plain('verso', '#17141c', .45)
    borda = plain('borda', '#e9e2cf', .5)
    for k, ang in enumerate((-24, -8, 8, 24)):
        M = Matrix.Translation((0, -.845 - .012 * k, .58)) @ Matrix.Rotation(math.radians(ang), 4, 'Y')
        for o in (box('carta', (0, 0, .24), (.23, .008, .34), borda, bevel=.003),
                  box('miolo', (0, -.006, .24), (.20, .004, .31), verso, bevel=.002),
                  torus('selo', (0, -.009, .26), .045, .008, MAT['ouro'], rot=(PI / 2, 0, 0), seg=24, rseg=6)):
            o.data.transform(M)


def fotografar(caminho, final=True):
    sc = bpy.context.scene
    antes = snapshot()
    banquinho()
    leque()
    sweep(fabric('veludo', '#3d2138', weave=30, sheen=.6, mottled=.35), floor_z=-.86, back=1.9, radius=1.1)
    light((-3.4, -4.2, 4.2), (0, -.3, 1.1), 470, 1.6, '#fff0dc')
    light((4.0, -3.2, 1.2), (0, -.3, .9), 140, 3.0, '#dfe9ff')
    light((2.8, 1.5, 3.6), (0, 0, 1.6), 250, .9, '#ffb36b')
    light((-3.0, 1.2, 2.0), (0, 0, 1.4), 120, .8, '#9db4ff')
    cam = camera((0, -.35, 1.14), 17, 8, 4.35, 85, None)
    sc.render.resolution_x, sc.render.resolution_y = 720, 900
    sc.cycles.samples = 96 if final else 32
    sc.render.filepath = caminho
    bpy.ops.render.render(write_still=True)
    for o in added_since(antes):
        bpy.data.objects.remove(o, do_unlink=True)


def exportar_glb(caminho, objs, animado):
    ativar(objs[0], objs[1:])
    opts = dict(filepath=caminho, export_format='GLB', use_selection=True, export_tangents=True,
                export_image_format='JPEG', export_image_quality=90, export_animations=animado)
    if animado:
        opts['export_animation_mode'] = 'NLA_TRACKS'
    bpy.ops.export_scene.gltf(**opts)


def produzir(nome, montar, res=2048, foto=True):
    PECAS.clear()
    clear()
    studio(False, world='#2a1c2c', world_strength=.6)
    materiais_base()
    dados = montar()
    leve = gerar_leve(nome, res)
    pastas = {k: os.path.join(AQUI, k) for k in ('glb', 'retratos', 'blend')}
    for p in pastas.values():
        os.makedirs(p, exist_ok=True)
    if foto:
        fotografar(os.path.join(pastas['retratos'], nome + '.png'))
    leve.data.transform(Matrix.Scale(ESCALA, 4))
    animado = dados is not None
    if animado:
        obj = esqueleto(nome, ossos_de(*dados), leve)
        animar(obj)
        objs = [leve, obj]
    else:
        leve.vertex_groups.clear()
        objs = [leve]
    destino = os.path.join(pastas['glb'], nome + '.glb')
    exportar_glb(destino, objs, animado)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(pastas['blend'], nome + '.blend'), compress=True)
    print('RELATORIO ' + json.dumps({'nome': nome, 'triangulos': contar_tris(leve.data), 'textura': res,
                                     'kb': os.path.getsize(destino) // 1024,
                                     'ossos': len(objs[1].data.bones) if animado else 0}))
