"""Cartas no estilo mamulengo: cada raridade é um objeto da cultura popular.

Uso (nesta pasta):
    blender --background --factory-startup --python-exit-code 1 --python gerar_cartas.py -- pergunta comum
    (sem nomes: gera todas)

Saídas: png/<nome>.png (frente ou verso, sem o texto da carta), png/brilho-<nome>.png (onde a luz passa)
e cartas.json (onde o jogo escreve o texto).
"""
import json
import math
import os
import random
import sys

PASTA = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(PASTA)
sys.path.insert(0, os.path.join(RAIZ, 'modelos'))
sys.path.insert(0, os.path.join(RAIZ, 'modelos', 'jogo'))
import lib  # noqa: E402
from kit import *  # noqa: E402,F403
from elenco import tira  # noqa: E402

PNG = os.path.join(PASTA, 'png')
PX = 360                      # pixels por unidade de cena
TELA_W, TELA_H = 1080, 1512   # imagem final, com folga para o que sai da carta
LARG, ALT = 2.5, 3.5          # carta de baralho
W, H = 900, 1260              # pintura da face
MARGEM = (90, 126)            # canto da carta dentro da imagem


def P(u, v):
    """Pixel da face (0,0 no alto à esquerda) para (x, z) da cena."""
    return (u / PX - LARG / 2, ALT / 2 - v / PX)


# ================================================================ pintura 2D
def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def ruido(cx, seed, cy=None):
    cy = cy or max(1, int(round(cx * H / W)))
    g = np.random.default_rng(seed).random((cy + 2, cx + 2)).astype(np.float32)
    x = np.linspace(0, cx, W, endpoint=False, dtype=np.float32)
    y = np.linspace(0, cy, H, endpoint=False, dtype=np.float32)
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
    a, b = g[np.ix_(j, i)], g[np.ix_(j, i + 1)]
    c, d = g[np.ix_(j + 1, i)], g[np.ix_(j + 1, i + 1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(cx, seed, oitavas=4):
    soma, amp, total = 0, .5, 0
    for k in range(oitavas):
        soma, total, amp = soma + amp * ruido(cx * 2 ** k, seed + k), total + amp, amp * .5
    return soma / total


def curva(pts, n=10):
    P_ = [V((x, y, 0)) for x, y in pts]
    m = len(P_) - 1
    return [tuple(catmull(P_, m * i / (m * n)).xy) for i in range(m * n + 1)]


def fechada(pts, n=8):
    P_ = [V((x, y, 0)) for x, y in pts]
    m, out = len(P_), []
    for i in range(m):
        p0, p1, p2, p3 = P_[(i - 1) % m], P_[i], P_[(i + 1) % m], P_[(i + 2) % m]
        for k in range(n):
            f = k / n
            q = (p1 * 2 + (p2 - p0) * f + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (f * f)
                 + (p1 * 3 - p0 - p2 * 3 + p3) * (f ** 3)) * .5
            out.append((q.x, q.y))
    return out


class Tela:
    """Pintura da face: cor, relevo (h) e brilho (b). O tremor imita o corte à mão."""

    def __init__(self, cor, seed=1, tremor=1.6):
        self.c = np.empty((H, W, 3), np.float32)
        self.c[:] = rgb(cor)
        self.h = np.full((H, W), .5, np.float32)
        self.b = np.zeros((H, W), np.float32)
        vv, uu = np.mgrid[0:H, 0:W].astype(np.float32)
        self.U = uu + .5 + (ruido(70, seed) - .5) * 2 * tremor
        self.V = vv + .5 + (ruido(70, seed + 7) - .5) * 2 * tremor

    def _janela(self, x0, y0, x1, y1, m=6):
        return (slice(max(0, int(y0 - m)), max(0, min(H, int(y1 + m) + 1))),
                slice(max(0, int(x0 - m)), max(0, min(W, int(x1 + m) + 1))))

    def _pintar(self, sl, sd, cor, alfa=1.0, h=None, b=None, recorte=None):
        cob = np.clip(.5 - sd, 0, 1)
        if recorte:
            x0, y0, x1, y1 = recorte
            u, v = self.U[sl], self.V[sl]
            cob = cob * ((u >= x0) & (u < x1) & (v >= y0) & (v < y1))
        if cor is not None:
            k = (cob * alfa)[..., None]
            self.c[sl] = self.c[sl] * (1 - k) + rgb(cor) * k
        if h is not None:
            self.h[sl] = self.h[sl] * (1 - cob) + h * cob
        if b is not None:
            self.b[sl] = self.b[sl] * (1 - cob) + b * cob

    def oval(self, cx, cy, rx, ry, cor, ang=0.0, **kw):
        r = max(rx, ry)
        sl = self._janela(cx - r, cy - r, cx + r, cy + r)
        du, dv = self.U[sl] - cx, self.V[sl] - cy
        c, s = math.cos(ang), math.sin(ang)
        a, b = du * c + dv * s, -du * s + dv * c
        self._pintar(sl, (np.sqrt((a / rx) ** 2 + (b / ry) ** 2) - 1) * min(rx, ry), cor, **kw)

    def disco(self, cx, cy, r, cor, **kw):
        self.oval(cx, cy, r, r, cor, **kw)

    def aro(self, cx, cy, r, esp, cor, **kw):
        sl = self._janela(cx - r - esp, cy - r - esp, cx + r + esp, cy + r + esp)
        d = np.sqrt((self.U[sl] - cx) ** 2 + (self.V[sl] - cy) ** 2)
        self._pintar(sl, np.abs(d - r) - esp / 2, cor, **kw)

    def traco(self, pts, larguras, cor, suave=True, **kw):
        if not isinstance(larguras, (list, tuple)):
            larguras = [larguras] * len(pts)
        ws = [float(w) for w in larguras]
        if suave and len(pts) > 2:
            m, n = len(pts) - 1, 8
            caminho = curva(pts, n)
            ws = [float(catmull(ws, m * i / (m * n))) for i in range(m * n + 1)]
        else:
            caminho = pts
        raio = max(ws) / 2
        xs, ys = [p[0] for p in caminho], [p[1] for p in caminho]
        sl = self._janela(min(xs) - raio, min(ys) - raio, max(xs) + raio, max(ys) + raio)
        u, v = self.U[sl], self.V[sl]
        sd = np.full(u.shape, 1e9, np.float32)
        for (ax, ay), (bx, by), wa, wb in zip(caminho, caminho[1:], ws, ws[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((u - ax) * dx + (v - ay) * dy) / (dx * dx + dy * dy or 1e-6), 0, 1)
            np.minimum(sd, np.sqrt((u - ax - t * dx) ** 2 + (v - ay - t * dy) ** 2) - (wa + (wb - wa) * t) / 2, out=sd)
        self._pintar(sl, sd, cor, **kw)

    def poli(self, pts, cor, suave=False, **kw):
        if suave:
            pts = fechada(pts)
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        sl = self._janela(min(xs), min(ys), max(xs), max(ys))
        u, v = self.U[sl], self.V[sl]
        dentro = np.zeros(u.shape, bool)
        dist = np.full(u.shape, 1e9, np.float32)
        for (x1, y1), (x2, y2) in zip(pts, pts[1:] + pts[:1]):
            dx, dy = x2 - x1, y2 - y1
            t = np.clip(((u - x1) * dx + (v - y1) * dy) / (dx * dx + dy * dy or 1e-6), 0, 1)
            np.minimum(dist, np.sqrt((u - x1 - t * dx) ** 2 + (v - y1 - t * dy) ** 2), out=dist)
            if dy:
                dentro ^= ((y1 > v) != (y2 > v)) & (u < x1 + (v - y1) * dx / dy)
        self._pintar(sl, np.where(dentro, -dist, dist), cor, **kw)

    def contorno(self, recuo, raio, esp, cor, **kw):
        """Fio retangular de cantos redondos, recuado da borda."""
        qx = np.abs(self.U - W / 2) - (W / 2 - recuo - raio)
        qy = np.abs(self.V - H / 2) - (H / 2 - recuo - raio)
        d = (np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - raio)
        self._pintar((slice(None), slice(None)), np.abs(d) - esp / 2, cor, **kw)

    def manchar(self, escala, forca, seed):
        self.c = np.clip(self.c * (1 + (fbm(escala, seed) - .5) * forca)[..., None], 0, 1)

    def estampar(self, outra, cor, gasto, h=None, b=None):
        """Imprime o desenho feito em outra tela (branco sobre preto), com falhas de tinta."""
        k = outra.c[..., 0] * gasto
        self.c = self.c * (1 - k[..., None]) + rgb(cor) * k[..., None]
        if h is not None:
            self.h = self.h * (1 - k) + h * k
        if b is not None:
            self.b = self.b * (1 - k) + b * k


# ================================================================ peças 3D
def imagem_de(nome, a, dados=False):
    img = bpy.data.images.new(nome, a.shape[1], a.shape[0], alpha=True)
    if dados:
        img.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((a.shape[0], a.shape[1], 4), np.float32)
    rgba[..., :3] = a if a.ndim == 3 else a[..., None]
    img.pixels.foreach_set(np.ascontiguousarray(rgba[::-1]).ravel())
    img.pack()
    return img


def novo_mat(nome):
    m = bpy.data.materials.new(nome)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    return m, nt, next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')


def material_pintado(nome, tela, rough=.55, coat=0.0, sheen=0.0, relevo=1.0, spec=.5):
    m, nt, b = novo_mat(nome)
    cor = node(nt, 'ShaderNodeTexImage', extension='EXTEND')
    cor.image = imagem_de(nome + '_cor', np.clip(tela.c, 0, 1))
    nt.links.new(cor.outputs['Color'], b.inputs['Base Color'])
    alt = node(nt, 'ShaderNodeTexImage', extension='EXTEND')
    alt.image = imagem_de(nome + '_alt', np.clip(tela.h, 0, 1), True)
    bump(nt, b, alt.outputs['Color'], relevo, .025)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Specular IOR Level'].default_value = spec
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = .12
    b.inputs['Sheen Weight'].default_value = sheen
    m['mascara'] = imagem_de(nome + '_brilho', np.clip(tela.b, 0, 1), True).name
    return m


def arredondado(w, h, r, n=10):
    pts = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((sx * (w / 2 - r) + r * math.cos(a), sz * (h / 2 - r) + r * math.sin(a)))
    return pts


def recuado(recuo, r, n=10):
    return arredondado(LARG - 2 * recuo, ALT - 2 * recuo, r, n)


def passos(pts, passo, fechado=True):
    """Pontos igualmente espaçados ao longo de um contorno."""
    P_ = [V((x, z, 0)) for x, z in pts]
    if fechado:
        P_.append(P_[0])
    total = sum((b - a).length for a, b in zip(P_, P_[1:]))
    n = max(1, round(total / passo))
    out, acc, alvo, k = [], 0.0, 0.0, 0
    for a, b in zip(P_, P_[1:]):
        d = (b - a).length
        while k < n and d and alvo <= acc + d:
            p = a.lerp(b, (alvo - acc) / d)
            out.append((p.x, p.y))
            k += 1
            alvo = k * total / n
        acc += d
    return out


def rasgado(pts, amp=.007, passo=.022, seed=3):
    rnd = random.Random(seed)
    return [(x + rnd.uniform(-amp, amp), z + rnd.uniform(-amp, amp)) for x, z in passos(pts, passo)]


def chapa(contorno, face, lado, esp=.05, y=0.0, bisel=0.0):
    """O corpo da carta (ou uma lajota sobre ele): a face recebe a pintura, na posição em que está."""
    n = len(contorno)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new('UVMap')
    fr = [bm.verts.new((x, y, z)) for x, z in contorno]
    tr = [bm.verts.new((x, y + esp, z)) for x, z in contorno]
    frente = bm.faces.new(fr)
    for i in range(n):
        bm.faces.new((fr[i], fr[(i + 1) % n], tr[(i + 1) % n], tr[i]))
    bm.faces.new(tr[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bisel:
        bmesh.ops.bevel(bm, geom=list(frente.edges), offset=bisel, segments=3, affect='EDGES', profile=.5,
                        clamp_overlap=True)
        bm.normal_update()
    for f in bm.faces:
        f.material_index = 0 if f.normal.y < -.3 else 1
        for lp in f.loops:
            lp[uv].uv = ((lp.vert.co.x + LARG / 2) / LARG, (lp.vert.co.z + ALT / 2) / ALT)
    me = bpy.data.meshes.new('carta')
    bm.to_mesh(me)
    bm.free()
    me.materials.append(face)
    me.materials.append(lado)
    return link(bpy.data.objects.new('carta', me))


def anel_moldura(externo, interno, mat, y, esp, bisel=.018):
    n = len(externo)
    bm = bmesh.new()
    fe = [bm.verts.new((x, y, z)) for x, z in externo]
    fi = [bm.verts.new((x, y, z)) for x, z in interno]
    te = [bm.verts.new((x, y + esp, z)) for x, z in externo]
    ti = [bm.verts.new((x, y + esp, z)) for x, z in interno]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((fe[i], fe[j], fi[j], fi[i]))
        bm.faces.new((ti[i], ti[j], te[j], te[i]))
        bm.faces.new((te[i], te[j], fe[j], fe[i]))
        bm.faces.new((fi[i], fi[j], ti[j], ti[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bisel:
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .9],
                        offset=bisel, segments=3, affect='EDGES', profile=.5, clamp_overlap=True)
    return lib._from_bm('moldura', bm, mat, 40)


def brilha(m, valor=1.0):
    m['brilho'] = valor
    return m


def esmalte(nome, cor, rough=.3):
    return painted_wood(nome, cor, chips=.06, rough=rough)


def cetim(nome, cor):
    return fabric(nome, cor, weave=110, sheen=.6, mottled=.1, bump_strength=.35)


def disco3d(x, z, y, r, mat, esp=.03, bisel=.008, dz=0.0, dx=0.0, seg=40):
    d = V((dx, -1, dz)).normalized()
    c = V((x, y, z))
    return cyl('disco', c - d * esp / 2, c + d * esp / 2, r, mat=mat, seg=seg, bevel=bisel)


def faixa_nome(texto, z, y, pano, letra, larg=1.04, alt=.22, tam=.125):
    """Fita com as pontas abertas e o nome da raridade pintado."""
    a, b = larg / 2, alt / 2
    slab('fita', [(-a, z + b), (a, z + b), (a - .09, z), (a, z - b), (-a, z - b), (-a + .09, z)], y, .035, pano,
         bevel=.01)
    text(texto, tam, letra, (0, y - .022, z - .004), jitter=.03, seed=5, bold=.03)


def cara(loc, esc, montar):
    """Um rosto de mamulengo em miniatura, feito com o mesmo kit dos bonecos."""
    antes = snapshot()
    montar()
    novos = added_since(antes)
    e = link(bpy.data.objects.new('cara', None))
    for o in novos:
        if o.parent is None:
            o.parent = e
    e.location = loc
    e.scale = (esc,) * 3


def adalberto():
    """O emblema do verso: a cara do síndico."""
    skin = painted_wood('pele', '#cd8f6a', chips=.8)
    preto = painted_wood('cabelo', '#221a1c', chips=.6, rough=.3)
    r = Rosto('pera', skin, zc=0, boca=-.355, larg=.40, abertura=.11, semente=5)
    r.orelhas()
    r.nariz('cunha', painted_wood('nariz', '#c2604a', chips=.8), 1.1)
    r.olhos(x=.18, z=.095, dz=.02, tam=((.125, .10), (.108, .084)), palpebra=.5, olhar=(.028, -.028))
    r.sobrancelhas([(-.035, .185), (-.18, .228), (-.37, .285)], [(.04, .235), (.18, .365), (.34, .295)], preto)
    r.bochechas(x=.37, z=-.085, r=.095)
    r.boca(ouro=(2,), n=4, baixo=3)
    r.bigode('retorcido', preto, 1.0, painted_wood('sulco', '#54403c', chips=.1))
    mechas(r, preto, n=6, z0=.33, comp=.35, semente=2)
    with pintura(r.p):
        for y0 in (-.37, -.28, -.18, -.07, .06):
            ribbon(r.surf, [(-.43, y0 + .04), (-.20, y0 - .015), (.08, y0 + .015), (.30, y0 + .07), (.41, y0 + .15)],
                   [.008, .024, .020, .016, .004], preto, off=.008, name='fio', top=True)


# ================================================================ palco
def sol(de, forca, cor, angulo):
    data = bpy.data.lights.new('sol', 'SUN')
    data.energy, data.color, data.angle = forca, hexc(cor)[:3], math.radians(angulo)
    o = link(bpy.data.objects.new('sol', data))
    o.rotation_euler = (-V(de)).normalized().to_track_quat('-Z', 'Y').to_euler()


def palco():
    PECAS.clear()
    clear()
    studio(False, world='#8a8078', world_strength=.3)
    materiais_base()
    for nome in ('ouro', 'latao'):
        brilha(MAT[nome])
    sc = bpy.context.scene
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = TELA_W, TELA_H
    sc.cycles.samples = 64
    # os metais precisam de um ambiente claro para refletir; o resto continua com luz suave
    nt = sc.world.node_tree
    saida = next(n for n in nt.nodes if n.type == 'OUTPUT_WORLD')
    fraco = next(n for n in nt.nodes if n.type == 'BACKGROUND')
    tc = node(nt, 'ShaderNodeTexCoord')
    n = node(nt, 'ShaderNodeTexNoise')
    n.inputs['Scale'].default_value = 1.7
    nt.links.new(tc.outputs['Generated'], n.inputs['Vector'])
    forte = node(nt, 'ShaderNodeBackground')
    forte.inputs['Strength'].default_value = 1.15
    nt.links.new(ramp(nt, n.outputs[0], [(.36, hexc('#3a2622')), (.52, hexc('#c49a62')), (.68, hexc('#fff4da'))]),
                 forte.inputs['Color'])
    lp = node(nt, 'ShaderNodeLightPath')
    mistura = node(nt, 'ShaderNodeMixShader')
    nt.links.new(lp.outputs['Is Glossy Ray'], mistura.inputs[0])
    nt.links.new(fraco.outputs[0], mistura.inputs[1])
    nt.links.new(forte.outputs[0], mistura.inputs[2])
    nt.links.new(mistura.outputs[0], saida.inputs['Surface'])
    data = bpy.data.cameras.new('camera')
    data.type, data.sensor_fit, data.ortho_scale = 'ORTHO', 'VERTICAL', TELA_H / PX
    cam = link(bpy.data.objects.new('camera', data))
    cam.location, cam.rotation_euler = (0, -10, 0), (PI / 2, 0, 0)
    sc.camera = cam
    sol((-.55, -.70, .62), 3.7, '#fff6ec', 14)
    sol((.75, -.62, .05), .8, '#dfe6ff', 40)


def renderizar(nome):
    bpy.context.scene.render.filepath = os.path.join(PNG, nome + '.png')
    bpy.ops.render.render(write_still=True)


def renderizar_brilho(nome):
    """Segunda passada: branco onde há ouro, esmalte, lantejoula ou espelho."""
    sc = bpy.context.scene
    feitos = {}

    def emissor(m):
        chave = m.name if m else ''
        if chave not in feitos:
            e, nt, b = novo_mat('mascara')
            nt.nodes.remove(b)
            em = node(nt, 'ShaderNodeEmission')
            nt.links.new(em.outputs[0], next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL').inputs[0])
            if m and 'mascara' in m:
                t = node(nt, 'ShaderNodeTexImage', extension='EXTEND')
                t.image = bpy.data.images[m['mascara']]
                nt.links.new(t.outputs['Color'], em.inputs['Color'])
            else:
                v = float(m.get('brilho', 0)) if m else 0.0
                em.inputs['Color'].default_value = (v, v, v, 1)
            feitos[chave] = e
        return feitos[chave]

    for o in sc.objects:
        mats = getattr(o.data, 'materials', None)
        if mats:
            for i, m in enumerate(mats):
                mats[i] = emissor(m)
    sc.view_settings.view_transform = 'Raw'
    sc.cycles.samples = 16
    tmp = os.path.join(PNG, f'_{nome}.png')
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    a = pixels(bpy.data.images.load(tmp))
    saida = np.ones_like(a)
    saida[3::4] = a[0::4] * a[3::4]
    img = bpy.data.images.new('brilho', TELA_W, TELA_H, alpha=True)
    img.pixels.foreach_set(saida)
    img.filepath_raw, img.file_format = os.path.join(PNG, f'brilho-{nome}.png'), 'PNG'
    img.save()
    os.remove(tmp)


# ================================================================ 1. pergunta: a matriz de xilogravura
def pergunta():
    tinta, corte, verm = '#19141b', '#efe4ca', '#c0392b'
    t = Tela(tinta, seed=11, tremor=2.0)
    t.c = np.clip(t.c + ((ruido(150, 3, 5) - .5) * .075 + (ruido(420, 4, 30) - .5) * .05)[..., None], 0, 1)
    k = dict(h=.2)
    t.contorno(38, 34, 9, corte, **k)
    t.contorno(86, 14, 4, corte, **k)
    for x in range(98, 790, 34):
        t.poli([(x, 49), (x + 29, 49), (x + 14.5, 74)], corte, **k)
        t.poli([(x, H - 49), (x + 29, H - 49), (x + 14.5, H - 74)], corte, **k)
    for y in range(100, 1150, 34):
        t.poli([(49, y), (49, y + 29), (74, y + 14.5)], corte, **k)
        t.poli([(W - 49, y), (W - 49, y + 29), (W - 74, y + 14.5)], corte, **k)
    for cx, cy in ((62, 62), (W - 62, 62), (62, H - 62), (W - 62, H - 62)):
        for a in range(4):
            ang = a * PI / 2 + PI / 4
            t.oval(cx + math.cos(ang) * 13, cy + math.sin(ang) * 13, 14, 7, corte, ang=ang, **k)
        t.disco(cx, cy, 5, verm)
    # sol com cara
    cx, cy = 450, 228
    for i in range(18):
        a = 2 * PI * i / 18
        r1 = 152 if i % 2 == 0 else 126
        dx, dy = math.cos(a), math.sin(a)
        meio = a + (.07 if i % 2 else 0)
        t.traco([(cx + dx * 98, cy + dy * 98), (cx + math.cos(meio) * (98 + r1) / 2, cy + math.sin(meio) * (98 + r1) / 2),
                 (cx + dx * r1, cy + dy * r1)], [19, 12, 1], corte, **k)
    t.disco(cx, cy, 86, corte, **k)
    t.aro(cx, cy, 74, 4, tinta)
    for s in (-1, 1):
        t.traco([(cx + s * 10, cy - 30), (cx + s * 30, cy - 44), (cx + s * 55, cy - 33)], [3, 11, 3], tinta)
        t.poli([(cx + s * 13, cy - 12), (cx + s * 30, cy - 19), (cx + s * 49, cy - 11), (cx + s * 31, cy - 1)], tinta,
               suave=True)
        t.poli([(cx + s * 16, cy - 10), (cx + s * 30, cy - 14), (cx + s * 45, cy - 9), (cx + s * 31, cy - 3)], corte,
               suave=True)
        t.disco(cx + s * 27, cy - 8, 6.5, tinta)
        t.traco([(cx + s * 11, cy - 15), (cx + s * 50, cy - 13)], 6, tinta, suave=False)
        t.disco(cx + s * 47, cy + 17, 14, verm)
        for dx, dy in ((-4, -3), (5, -2), (0, 5)):
            t.disco(cx + s * 47 + dx, cy + 17 + dy, 2.2, corte)
        t.traco([(cx, cy + 27), (cx + s * 24, cy + 38), (cx + s * 46, cy + 32), (cx + s * 55, cy + 17),
                 (cx + s * 47, cy + 12)], [15, 13, 8, 4, 2], tinta)
    t.traco([(cx - 4, cy - 22), (cx - 12, cy + 14), (cx + 8, cy + 18)], [4, 7, 3], tinta)
    t.traco([(cx - 20, cy + 50), (cx, cy + 59), (cx + 20, cy + 50)], [3, 9, 3], tinta)
    # divisas
    for y in (420, 1018):
        t.traco([(230, y), (412, y)], [1, 7], corte, suave=False, **k)
        t.traco([(488, y), (670, y)], [7, 1], corte, suave=False, **k)
        t.poli([(450, y - 15), (465, y), (450, y + 15), (435, y)], corte, **k)
    # sertão
    chao = [(150, 1140), (270, 1133), (390, 1142), (520, 1134), (650, 1141), (750, 1134)]
    t.traco(chao, [2, 7, 6, 7, 6, 2], corte, **k)
    rnd = random.Random(4)
    for _ in range(46):
        x, y = rnd.uniform(165, 720), rnd.uniform(1148, 1170)
        t.traco([(x, y), (x + rnd.uniform(14, 34), y - rnd.uniform(1, 5))], [rnd.uniform(2, 4), 1], corte, suave=False)
    for pts, w in (([(238, 1140), (236, 1090), (238, 1048)], 30), ([(236, 1108), (206, 1104), (202, 1068)], 20),
                   ([(238, 1090), (272, 1082), (274, 1046)], 20)):
        t.traco(pts, w, corte, **k)
        t.traco(pts, 3.5, tinta)
    for x, y in ((230, 1062), (246, 1076), (230, 1092), (246, 1112), (230, 1126), (200, 1082), (276, 1058)):
        t.traco([(x - 5, y - 3), (x + 5, y + 3)], 2.5, tinta, suave=False)
    t.poli([(590, 1139), (592, 1094), (690, 1090), (692, 1138)], corte, **k)
    t.poli([(576, 1096), (640, 1052), (708, 1092)], corte, **k)
    for x in range(594, 700, 16):
        t.traco([(x, 1094), (640 + (x - 640) * .45, 1064)], 3, tinta, suave=False)
    t.poli([(608, 1139), (608, 1105), (632, 1104), (633, 1138)], tinta)
    t.poli([(652, 1108), (676, 1107), (676, 1126), (653, 1127)], tinta)
    for x, y in ((430, 1060), (480, 1080), (392, 1082)):
        t.traco([(x - 16, y - 8), (x - 7, y - 4), (x, y + 3), (x + 7, y - 5), (x + 17, y - 9)], [2, 5, 3, 5, 2], corte)

    face = material_pintado('pergunta', t, rough=.55, relevo=.8, spec=.08)
    madeira = painted_wood('borda-preta', '#211b22', chips=.07, rough=.42)
    chapa(recuado(0, .13), face, madeira)
    anel_moldura(recuado(0, .13), recuado(.072, .075), madeira, -.04, .05, .022)


# ================================================================ 2. comum: o folheto de cordel
def comum():
    papel, preto, verm = '#f2e7cc', '#261d1d', '#b93a2c'
    t = Tela(papel, seed=21, tremor=2.2)
    t.manchar(12, .14, 5)
    t.c = np.clip(t.c + ((ruido(430, 9) - .5) * .055)[..., None], 0, 1)
    rnd = random.Random(8)
    for _ in range(520):
        x, y, a = rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(0, PI)
        t.traco([(x, y), (x + math.cos(a) * rnd.uniform(5, 14), y + math.sin(a) * rnd.uniform(5, 14))], 1.1,
                rnd.choice(('#d8c8a4', '#fff8e4', '#cbb791')), suave=False)
    for _ in range(34):
        t.disco(rnd.uniform(20, W - 20), rnd.uniform(20, H - 20), rnd.uniform(1.5, 5), '#a9773f', alfa=.3)
    dx, dy = np.minimum(t.U, W - t.U), np.minimum(t.V, H - t.V)
    idade = (np.exp(-np.maximum(dx, 0) / 46) + np.exp(-np.maximum(dy, 0) / 46)) * (.6 + .8 * fbm(8, 12))
    t.c = t.c * (1 - np.clip(idade * .13, 0, .24)[..., None] * (1 - rgb('#b98d55')))

    m, r = Tela('#000000', seed=21, tremor=2.2), Tela('#000000', seed=23, tremor=2.4)
    b = '#ffffff'
    m.contorno(42, 16, 12, b)
    m.contorno(64, 8, 3.5, b)
    for cx, cy in ((106, 106), (W - 106, 106), (106, H - 106), (W - 106, H - 106)):
        for a in range(4):
            ang = a * PI / 2 + PI / 4
            m.oval(cx + math.cos(ang) * 21, cy + math.sin(ang) * 21, 21, 10, b, ang=ang)
            m.traco([(cx, cy), (cx + math.cos(ang) * 30, cy + math.sin(ang) * 30)], 3, '#000000', suave=False)
            ang += PI / 4
            m.traco([(cx + math.cos(ang) * 14, cy + math.sin(ang) * 14), (cx + math.cos(ang) * 32, cy + math.sin(ang) * 32)],
                    [5, 1], b, suave=False)
        m.disco(cx, cy, 8, b)
        r.disco(cx, cy, 4.5, b)
    m.traco([(262, 912), (418, 912)], [1, 5], b, suave=False)
    m.traco([(482, 912), (638, 912)], [5, 1], b, suave=False)
    r.poli([(450, 898), (464, 912), (450, 926), (436, 912)], b)
    # o galo
    for pts, w in (([(398, 1056), (356, 1014), (342, 962), (372, 938)], [22, 19, 12, 2]),
                   ([(400, 1064), (336, 1030), (300, 992), (310, 956)], [22, 19, 12, 2]),
                   ([(402, 1072), (330, 1058), (288, 1038), (276, 1004)], [20, 18, 11, 2]),
                   ([(404, 1082), (346, 1090), (300, 1084), (280, 1062)], [18, 15, 9, 2]),
                   ([(404, 1048), (388, 988), (398, 944), (432, 932)], [20, 17, 10, 2])):
        m.traco(pts, w, b)
    m.poli([(392, 1052), (436, 1056), (478, 1038), (494, 998), (502, 974), (522, 962), (542, 972), (545, 992),
            (536, 1004), (541, 1040), (532, 1082), (502, 1110), (450, 1118), (412, 1098)], b, suave=True)
    for y0, x0 in ((1060, 424), (1078, 430), (1094, 444)):
        m.traco([(x0, y0), (x0 + 38, y0 + 14), (x0 + 78, y0 - 6)], [2, 7, 1], '#000000')
    m.traco([(418, 1052), (452, 1068), (492, 1056), (512, 1036)], [2, 6, 5, 2], '#000000')
    for k in range(4):
        m.traco([(506 + k * 8, 1004 + k * 4), (514 + k * 7, 1030 + k * 5)], [5, 1], '#000000', suave=False)
    m.disco(522, 984, 8, '#000000')
    m.disco(523, 984, 3.6, b)
    m.poli([(541, 976), (574, 987), (541, 996)], b)
    m.traco([(543, 987), (566, 988)], 2.5, '#000000', suave=False)
    for x, y, rr in ((506, 957, 11), (522, 948, 13), (539, 955, 11)):
        r.disco(x, y, rr, b)
    r.poli([(496, 972), (502, 956), (546, 958), (545, 974), (522, 968)], b)
    r.oval(540, 1011, 8, 17, b, ang=-.2)
    for x0, x1 in ((458, 452), (488, 500)):
        m.traco([(x0, 1112), (x1, 1154)], 9, b, suave=False)
        for ax, ay in ((-24, 12), (2, 17), (24, 9)):
            m.traco([(x1, 1152), (x1 + ax, 1154 + ay)], [6, 1.5], b, suave=False)
    m.traco([(248, 1172), (360, 1167), (470, 1175), (570, 1168), (652, 1172)], [1, 6, 5, 6, 1], b)
    for _ in range(26):
        x = rnd.uniform(262, 636)
        m.traco([(x, 1180 + rnd.uniform(0, 8)), (x + rnd.uniform(10, 24), 1178 + rnd.uniform(0, 5))], [3, 1], b,
                suave=False)
    gasto = np.clip(1 - .45 * np.clip((ruido(210, 14) - .73) * 7, 0, 1) - .3 * np.clip((ruido(34, 15) - .58) * 3, 0, 1),
                    0, 1)
    t.estampar(m, preto, gasto, h=.28)
    t.estampar(r, verm, gasto * .96, h=.3)

    face = material_pintado('comum', t, rough=.88, relevo=.55)
    chapa(rasgado(recuado(0, .07)), face, plain('miolo-papel', '#d9c9a4', .9))


# ================================================================ 3. rara: o azulejo
def craquelado(n=340, seed=5):
    rng = np.random.default_rng(seed)
    vv, uu = np.mgrid[0:H, 0:W].astype(np.float32)
    uu, vv = uu + (ruido(90, 61) - .5) * 9, vv + (ruido(90, 62) - .5) * 9
    d1, d2 = np.full((H, W), 1e9, np.float32), np.full((H, W), 1e9, np.float32)
    for px, py in rng.random((n, 2)) * (W, H):
        sl = (slice(max(0, int(py) - 130), int(py) + 130), slice(max(0, int(px) - 130), int(px) + 130))
        d = np.sqrt((uu[sl] - px) ** 2 + (vv[sl] - py) ** 2)
        menor = d < d1[sl]
        d2[sl] = np.where(menor, d1[sl], np.minimum(d2[sl], d))
        d1[sl] = np.where(menor, d, d1[sl])
    return np.clip(1.5 - (d2 - d1), 0, 1)


def azulejo_lado(t, x0, y0, w, h, azul, escuro):
    k = dict(recorte=(x0, y0, x0 + w, y0 + h), b=.8)
    m, cx, cy = min(w, h), x0 + w / 2, y0 + h / 2
    for ex, ey in ((x0, y0), (x0 + w, y0), (x0, y0 + h), (x0 + w, y0 + h)):
        t.aro(ex, ey, m * .36, 8, azul, **k)
        t.disco(ex, ey, m * .17, azul, **k)
        t.disco(ex, ey, m * .06, '#efb62c', **k)
    for a in range(4):
        ang = a * PI / 2 + PI / 4
        t.oval(cx + math.cos(ang) * m * .19, cy + math.sin(ang) * m * .19, m * .17, m * .072, azul, ang=ang, **k)
        ang += PI / 4
        t.oval(cx + math.cos(ang) * m * .17, cy + math.sin(ang) * m * .17, m * .085, m * .03, escuro, ang=ang, **k)
    t.disco(cx, cy, m * .095, escuro, **k)
    t.disco(cx, cy, m * .045, '#efb62c', **k)


def azulejo_canto(t, x0, y0, s, azul, escuro):
    k = dict(recorte=(x0, y0, x0 + s, y0 + s), b=.8)
    cx, cy = x0 + s / 2, y0 + s / 2
    t.disco(cx, cy, s * .46, azul, **k)
    t.disco(cx, cy, s * .40, '#f3f1e8', recorte=k['recorte'], b=.45)
    for i in range(8):
        a = i * PI / 4
        t.oval(cx + math.cos(a) * s * .23, cy + math.sin(a) * s * .23, s * .16, s * .07, escuro if i % 2 else azul,
               ang=a, **k)
    t.disco(cx, cy, s * .13, '#efb62c', **k)
    t.aro(cx, cy, s * .13, 4, escuro, **k)
    t.disco(cx, cy, s * .045, escuro, **k)
    for ex, ey in ((x0, y0), (x0 + s, y0), (x0, y0 + s), (x0 + s, y0 + s)):
        t.disco(ex, ey, s * .17, azul, **k)


def rara():
    louca, azul, escuro = '#f3f1e8', '#2560ad', '#163a78'
    t = Tela(louca, seed=31, tremor=1.3)
    t.b[:] = .42
    t.manchar(5, .07, 3)
    alt = 1020 / 9
    for i in range(6):
        azulejo_lado(t, 120 + i * 110, 0, 110, 120, azul, escuro)
        azulejo_lado(t, 120 + i * 110, H - 120, 110, 120, azul, escuro)
    for i in range(9):
        azulejo_lado(t, 0, 120 + i * alt, 120, alt, azul, escuro)
        azulejo_lado(t, W - 120, 120 + i * alt, 120, alt, azul, escuro)
    for x0 in (0, W - 120):
        for y0 in (0, H - 120):
            azulejo_canto(t, x0, y0, 120, azul, escuro)
    # pincelada: o azul nunca é uniforme
    pintado = (t.c[..., 2] > t.c[..., 0] + .12)
    t.c[pintado] *= (1 + (fbm(26, 44)[pintado] - .5) * .55)[:, None]
    rejunte = dict(h=.18, b=.12)
    for x in [120 + i * 110 for i in range(7)]:
        for y0, y1 in ((0, 120), (H - 120, H)):
            t.traco([(x, y0), (x, y1)], 4.5, '#c9c1aa', suave=False, **rejunte)
    for y in [120 + i * alt for i in range(10)]:
        for x0, x1 in ((0, 120), (W - 120, W)):
            t.traco([(x0, y), (x1, y)], 4.5, '#c9c1aa', suave=False, **rejunte)
    t.contorno(132, 10, 9, azul, b=.8)
    t.contorno(149, 5, 3, azul, b=.8)
    # peixe no medalhão
    cx, cy = 450, 262
    t.oval(cx, cy, 158, 92, azul, b=.8)
    t.oval(cx, cy, 146, 81, louca, b=.45)
    t.oval(cx, cy, 138, 73, '#d5e2f3', b=.45)
    t.poli([(360, 262), (318, 214), (338, 262), (316, 312)], azul, suave=True, b=.8)
    t.poli([(545, 262), (514, 232), (470, 214), (420, 222), (378, 252), (352, 262), (380, 274), (422, 300), (474, 306),
            (520, 288)], azul, suave=True, b=.8)
    t.poli([(452, 218), (430, 190), (480, 198), (490, 220)], escuro, suave=True, b=.8)
    t.poli([(458, 304), (440, 328), (482, 318), (488, 300)], escuro, suave=True, b=.8)
    for i, x in enumerate((404, 432, 460)):
        for y in (244, 268, 290):
            t.traco([(x + (y % 7), y - 13), (x + 13, y), (x + (y % 7), y + 13)], [1.5, 4.5, 1.5], louca)
    t.traco([(496, 232), (480, 262), (496, 294)], [2, 7, 2], louca)
    t.disco(516, 250, 13, louca)
    t.disco(518, 251, 7, escuro)
    t.traco([(546, 268), (530, 272)], [2, 4], louca, suave=False)
    for dy, amp in ((322, 6), (336, 5)):
        t.traco([(360 + i * 18, dy + (amp if i % 2 else -amp) * .6) for i in range(11)], [1] + [5] * 9 + [1], azul, b=.8)
    # lascas mostrando o barro
    rnd = random.Random(6)
    for cx, cy, rr in ((W - 12, 985, 27),):
        pts = [(cx + math.cos(a) * rr * rnd.uniform(.5, 1.2), cy + math.sin(a) * rr * rnd.uniform(.5, 1.2))
               for a in [2 * PI * i / 9 for i in range(9)]]
        t.poli(pts, '#f8f4e6', h=.4)
        t.poli([((x - cx) * .74 + cx, (y - cy) * .74 + cy) for x, y in pts], '#b9774c', h=.15, b=0)
    trinca = craquelado() * .12
    t.c = t.c * (1 - trinca[..., None]) + rgb('#8d8676') * trinca[..., None]

    face = material_pintado('rara', t, rough=.16, coat=.6, relevo=.5)
    chapa(recuado(0, .03), face, painted_wood('barro', '#b9774c', chips=.2, rough=.7))
    z = P(450, 1140)[1]
    louca3d = brilha(esmalte('louca', '#f3f1e8', .14), .45)
    azul3d = brilha(esmalte('azul-esmalte', '#1f55a4', .14), .85)
    lajotas = [(x0, y0, 120, 120) for x0 in (0, W - 120) for y0 in (0, H - 120)]
    lajotas += [(120 + i * 110, y0, 110, 120) for i in range(6) for y0 in (0, H - 120)]
    lajotas += [(x0, 120 + i * alt, 120, alt) for i in range(9) for x0 in (0, W - 120)]
    for u0, v0, w, h in lajotas:
        (x, zz), lx, lz = P(u0 + w / 2, v0 + h / 2), (w - 4) / PX, (h - 4) / PX
        chapa([(x + a, zz + b) for a, b in arredondado(lx, lz, .028, 5)], face, louca3d, esp=.032, y=-.032, bisel=.011)
    anel_moldura(recuado(.336, .03), recuado(.366, .02), azul3d, -.034, .036, .011)
    slab('placa', [(x, z + dz) for x, dz in arredondado(1.06, .30, .13)], -.045, .06, louca3d, bevel=.022)
    anel_moldura([(x, z + dz) for x, dz in arredondado(.98, .235, .10)],
                 [(x, z + dz) for x, dz in arredondado(.93, .185, .08)], azul3d, -.092, .02, .005)
    text('RARA', .128, azul3d, (0, -.086, z - .004), jitter=.02, seed=2, bold=.034)
    for s in (-1, 1):
        x = s * .34
        slab('losango', [(x, z + .062), (x + .045, z), (x, z - .062), (x - .045, z)], -.085, .02, azul3d, bevel=.006)


# ================================================================ 4. única: a fantasia do boi
def espelho_mat():
    m, nt, b = novo_mat('espelho')
    geo = node(nt, 'ShaderNodeNewGeometry')
    sep = node(nt, 'ShaderNodeSeparateXYZ')
    nt.links.new(geo.outputs['Position'], sep.inputs[0])
    onda_ = calc(nt, 'SINE', calc(nt, 'MULTIPLY', calc(nt, 'SUBTRACT', sep.outputs[2], sep.outputs[0]), 24.0), 0)
    cor = ramp(nt, calc(nt, 'ADD', calc(nt, 'MULTIPLY', onda_, .5), .5),
               [(0, hexc('#46587e')), (.55, hexc('#93abd2')), (.93, hexc('#ffffff'))])
    nt.links.new(cor, b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value = .7
    b.inputs['Base Color'].default_value = hexc('#1a2030')
    b.inputs['Metallic'].default_value = .7
    b.inputs['Roughness'].default_value = .04
    return brilha(m)


ESPELHOS = [P(x, y) for x, y in ((58, 58), (842, 58), (58, 1202), (842, 1202), (58, 630), (842, 630))]


def unica():
    ouro_linha, creme = '#e6b84a', '#f6ecd2'
    t = Tela('#441f6b', seed=41, tremor=1.5)
    t.manchar(7, .62, 8)
    t.c = np.clip(t.c * (1 + (ruido(450, 17) - .5) * .28)[..., None], 0, 1)
    caminho = passos([(u, v) for u, v in ((170, 138), (730, 138), (762, 170), (762, 1090), (730, 1122), (170, 1122),
                                          (138, 1090), (138, 170))], 9)
    for i in range(0, len(caminho) - 2, 4):
        t.traco(caminho[i:i + 3], [5, 8, 5], ouro_linha, suave=False, h=.85, b=.7)
    # flores bordadas nos cantos do texto
    for cx, cy in ((196, 196), (704, 196), (196, 1064), (704, 1064)):
        for i in range(6):
            a = i * PI / 3
            cor = '#e0458a' if i % 2 else '#f08ab8'
            for d in (-.22, 0, .22):
                t.traco([(cx + math.cos(a) * 9, cy + math.sin(a) * 9), (cx + math.cos(a + d) * 32, cy + math.sin(a + d) * 32)],
                        [4, 6], cor, suave=False, h=.9)
        t.disco(cx, cy, 10, ouro_linha, h=.95, b=.8)
        for a in (PI * .15, PI * 1.15):
            t.oval(cx + math.cos(a) * 50, cy + math.sin(a) * 50, 18, 7, '#1fa0a8', ang=a, h=.85)
    # estrelinhas soltas no veludo
    rnd = random.Random(9)
    for x, y in ((250, 262), (650, 262), (450, 240), (212, 640), (690, 606), (244, 986), (660, 996), (356, 1040),
                 (548, 1044)):
        rr = rnd.uniform(9, 15)
        for a in range(4):
            ang = a * PI / 4
            t.traco([(x - math.cos(ang) * rr, y - math.sin(ang) * rr), (x, y), (x + math.cos(ang) * rr, y + math.sin(ang) * rr)],
                    [1, 4, 1], rnd.choice((ouro_linha, creme)), suave=False, h=.85, b=.6)

    face = material_pintado('unica', t, rough=.95, sheen=.55, relevo=1.0)
    veludo = fabric('veludo', '#2a1146', weave=55, sheen=.85, mottled=.4, bump_strength=.8)
    chapa(recuado(0, .14), face, veludo)
    anel_moldura(recuado(0, .14), recuado(.31, .07), veludo, -.05, .055, .028)
    rnd = random.Random(3)
    cores = [brilha(metal('lj-rosa', '#e0458a', .2)), brilha(metal('lj-ouro', '#e6b23c', .22)),
             brilha(metal('lj-agua', '#25b0b4', .2)), brilha(metal('lj-prata', '#dfe4ee', .18))]
    perto = lambda x, z, d: any(math.hypot(x - ex, z - ez) < d for ex, ez in ESPELHOS)
    for i, (x, z) in enumerate(passos(recuado(.158, .09), .112)):
        if perto(x, z, .17):
            continue
        disco3d(x, z, -.064, .046, cores[i % 4], .012, .004, rnd.uniform(-.28, .28), rnd.uniform(-.28, .28), 24)
        ellipsoid('furo', (x, -.074, z), (.009, .006, .009), MAT['preto'], seg=8, rings=6)
    conta = brilha(esmalte('conta', '#f6ecd2', .15), .5)
    for recuo, r_, passo, mat in ((.052, .016, .056, conta), (.262, .014, .05, cores[1])):
        for x, z in passos(recuado(recuo, max(.06, .14 - recuo)), passo):
            if not perto(x, z, .15):
                ellipsoid('conta', (x, -.06, z), (r_,) * 3, mat, seg=10, rings=8)
    vidro = espelho_mat()
    for x, z in ESPELHOS:
        disco3d(x, z, -.07, .098, vidro, .03, .006)
        torus('aro', (x, -.084, z), .106, .019, MAT['ouro'], rot=(PI / 2, 0, 0), seg=40, rseg=8)
        for i in range(12):
            a = 2 * PI * i / 12
            ellipsoid('ponto', (x + math.cos(a) * .135, -.064, z + math.sin(a) * .135), (.014,) * 3,
                      cores[0] if i % 2 else cores[2], seg=8, rings=6)
    # fitas penduradas
    fitas = [cetim(f'fita{i}', c) for i, c in enumerate(('#c8241f', '#efb62c', '#1fa0a8', '#e0458a', '#2e8b4f',
                                                           '#2d5fc4', '#e4731c'))]
    for i in range(13):
        x = -.96 + i * .16
        fim = -2.01 - .065 * abs(math.sin(i * 2.3))
        a = .024 * math.sin(i * 1.9 + .6)
        tira([(x, .02, -1.66), (x + a, -.035 - .007 * (i % 3), -1.78), (x + a * .3, -.045, -1.88),
              (x - a, -.025, -1.96), (x - a * .4, -.035, fim)], .083, fitas[(i * 3) % 7], .01)
    # cabeça do boi
    C = V((0, -.14, 1.60))
    preto = fabric('boi', '#1b1224', weave=55, sheen=.8, mottled=.25, bump_strength=.7)
    cabeca = sculpt('boi', [ellipsoid('a', C, (.245, .16, .235), preto),
                            ellipsoid('b', C + V((0, -.05, -.15)), (.165, .13, .125), preto)], preto, voxel=.012, smooth=4)
    ellipsoid('focinho', C + V((0, -.165, -.175)), (.125, .065, .075), painted_wood('focinho', '#d98a80', chips=.4))
    for s in (-1, 1):
        ellipsoid('venta', C + V((s * .055, -.23, -.17)), (.022, .012, .028), MAT['oco'], seg=12, rings=8)
        ellipsoid('olho', C + V((s * .095, -.165, .035)), (.058, .028, .062), MAT['branco'], seg=24, rings=16)
        ellipsoid('pupila', C + V((s * .087, -.195, .022)), (.027, .012, .031), MAT['preto'], seg=16, rings=10)
        ellipsoid('luz', C + V((s * .076, -.208, .036)), (.008, .004, .008), MAT['branco'], seg=8, rings=6)
        tube('palpebra', [C + V((s * .035, -.185, .072)), C + V((s * .095, -.20, .092)), C + V((s * .155, -.175, .07))],
             [.014, .022, .01], preto, seg=10)
        tube('chifre', [C + V((s * .17, .02, .12)), C + V((s * .35, -.02, .17)), C + V((s * .43, -.04, .30)),
                        C + V((s * .41, -.04, .43))], [.068, .05, .03, .006], MAT['ouro'], seg=20)
        torus('anel-chifre', C + V((s * .27, -.005, .148)), .06, .016, fitas[0], rot=(0, s * 1.32, 0), seg=24, rseg=8)
        ellipsoid('orelha', C + V((s * .285, -.02, .0)), (.105, .03, .052), preto, rot=(0, s * .35, 0))
        ellipsoid('orelha-dentro', C + V((s * .292, -.045, .0)), (.065, .014, .028), fitas[3], rot=(0, s * .35, 0))
        for i, cor in enumerate((fitas[3], fitas[1], fitas[2])):
            a = C + V((s * .425, -.05, .33 - i * .012))
            strands('fita-chifre', [[a, a + V((s * (.05 + i * .035), -.02, -.09)), a + V((s * (.035 + i * .05), -.02, -.23 - i * .03))]],
                    .014, cor)
    y = C.y - .175
    slab('estrela', [(C.x + math.cos(PI / 2 + i * PI / 5) * (.082 if i % 2 == 0 else .034),
                      C.z + .135 + math.sin(PI / 2 + i * PI / 5) * (.082 if i % 2 == 0 else .034)) for i in range(10)],
         y, .03, MAT['ouro'], bevel=.006)
    faixa_nome('ÚNICA', P(450, 1105)[1], -.10, cetim('creme', '#f1dfb4'), esmalte('roxo', '#4a1f78'))


# ================================================================ 5. lendária: a talha dourada
def ouro_velho():
    m, nt, b = novo_mat('ouro-velho')
    gasto = ramp(nt, noise_fac(nt, 6.5, detail=9, rough=.72), [(.615, 0.0), (.665, 1.0)])
    ouro = ramp(nt, noise_fac(nt, 2.5, detail=5), [(.32, hexc('#b07c22')), (.55, hexc('#e4b146')), (.80, hexc('#f8da80'))])
    nt.links.new(mix(nt, gasto, ouro, hexc('#8c2b1c')), b.inputs['Base Color'])
    nt.links.new(calc(nt, 'SUBTRACT', 1.0, gasto), b.inputs['Metallic'])
    nt.links.new(ramp(nt, noise_fac(nt, 9), [(.35, .22), (.65, .44)]), b.inputs['Roughness'])
    bump(nt, b, noise_fac(nt, 14, (1, 1, 3), detail=4), .35, .025)
    return brilha(m, .92)


def lendaria():
    t = Tela('#f7eed6', seed=51, tremor=1.2)
    t.manchar(9, .09, 6)
    cx, cy = 450, 590
    for i in range(36):
        a = 2 * PI * i / 36
        da = PI / 72 * (1.25 if i % 2 else .75)
        t.poli([(cx, cy), (cx + math.cos(a - da) * 1100, cy + math.sin(a - da) * 1100),
                (cx + math.cos(a + da) * 1100, cy + math.sin(a + da) * 1100)], '#ecd28a', alfa=.62, b=.55)
    claro = np.clip(1.15 - np.sqrt(((t.U - cx) / 340) ** 2 + ((t.V - cy) / 400) ** 2), 0, 1)[..., None]
    t.c = t.c * (1 - claro * .8) + rgb('#f9f1dc') * claro * .8
    t.contorno(126, 16, 5, '#9e2a1c', h=.7)
    t.contorno(140, 11, 2, '#9e2a1c', h=.7)

    face = material_pintado('lendaria', t, rough=.5, coat=.2, relevo=.7)
    ouro, liso = ouro_velho(), brilha(metal('ouro-liso', '#eebb50', .2))
    rubi = brilha(plain('rubi', '#a5101c', .06, coat=1.0), .8)
    chapa(recuado(0, .16), face, ouro)
    anel_moldura(recuado(0, .16), recuado(.31, .08), ouro, -.055, .06, .03)
    anel_moldura(recuado(0, .16), recuado(.065, .11), liso, -.085, .035, .016)
    anel_moldura(recuado(.255, .09), recuado(.315, .075), liso, -.085, .035, .016)
    for x, z in passos(recuado(.232, .09), .064):
        ellipsoid('perola', (x, -.065, z), (.022,) * 3, liso, seg=10, rings=8)
    # volutas nos cantos e folhas pelos lados
    for sx in (-1, 1):
        for sz in (-1, 1):
            centro = V((sx * 1.055, -.11, sz * 1.555))
            for giro, alcance in ((1, .175), (-1, .12)):
                a0 = math.atan2(-sz, -sx) + giro * .9
                pts = []
                for i in range(30):
                    k = i / 29
                    a = a0 + giro * sx * sz * k * 2.5 * PI
                    rr = alcance * (1 - .78 * k)
                    pts.append(centro + V((math.cos(a) * rr, -.014 * k, math.sin(a) * rr)))
                tube('voluta', pts[::3] + [pts[-1]], [.04, .038, .036, .033, .03, .027, .024, .02, .017, .014, .012][:len(pts[::3]) + 1],
                     liso, seg=14, steps=6)
            ellipsoid('pedra', centro + V((0, -.02, 0)), (.05, .04, .05), rubi, seg=20, rings=14)
            for eixo_x in (True, False):
                base = centro + (V((-sx * .19, 0, sz * .035)) if eixo_x else V((sx * .035, 0, -sz * .19)))
                for k, abre in enumerate((-.07, 0, .07)):
                    if eixo_x:
                        fim = base + V((-sx * (.22 - abs(abre) * .6), 0, abre * .9))
                        meio = base.lerp(fim, .55) + V((0, -.02, abre * .25 + .02 * sz))
                    else:
                        fim = base + V((abre * .9, 0, -sz * (.22 - abs(abre) * .6)))
                        meio = base.lerp(fim, .55) + V((abre * .25 + .02 * sx, -.02, 0))
                    tube('folha', [base, meio, fim], [.022, .036, .004], liso, seg=10, steps=8, squash=(1, .6))
        for z in (.55, -.55):
            x = sx * 1.09
            ellipsoid('pedra', (x, -.105, z), (.042, .035, .062), rubi, seg=20, rings=14)
            torus('engaste', (x, -.1, z), .06, .014, liso, rot=(PI / 2, 0, 0), seg=24, rseg=8)
            for sz in (-1, 1):
                for abre in (-1, 0, 1):
                    base = V((x, -.095, z + sz * .07))
                    fim = base + V((abre * .085, 0, sz * (.23 - .05 * abs(abre))))
                    meio = base.lerp(fim, .5) + V((abre * .05, -.02, 0))
                    tube('folha', [base, meio, fim], [.02, .034, .004], liso, seg=10, steps=8, squash=(1, .6))
    # resplendor com a cara do sol
    C = V((0, -.10, 1.665))
    for i in range(23):
        a = math.radians(-32 + i * 244 / 22)
        d = V((math.cos(a), 0, math.sin(a)))
        lado = V((-d.z, 0, d.x))
        longo = i % 2 == 0
        fim = .415 if longo else .335
        meio = C + d * (.20 + fim) / 2 + lado * (0 if longo else .035)
        tube('raio', [C + d * .19, meio, C + d * fim], [.036, .025, .003], liso, seg=10, steps=10, squash=(1, .55))
    disco3d(C.x, C.z, -.135, .275, ouro, .06, .02)
    torus('coroa', (C.x, -.168, C.z), .272, .022, liso, rot=(PI / 2, 0, 0), seg=64, rseg=10)

    def sol_cara():
        pele = brilha(metal('ouro-cara', '#edb743', .36))
        bigode = brilha(metal('ouro-escuro', '#8c5a16', .34), .6)
        r = Rosto('redonda', pele, zc=0, boca=-.31, larg=.34, queixo=False, semente=7, facetas=55)
        r.nariz('batata', pele, .9)
        r.olhos(x=.18, z=.09, dz=0, tam=((.11, .088), (.11, .088)), palpebra=.54, olhar=(.02, -.024), olheira=False,
                sombra=pele)
        r.sobrancelhas([(-.05, .25), (-.18, .31), (-.33, .24)], [(.05, .25), (.18, .31), (.33, .24)], bigode)
        r.bochechas(x=.35, z=-.07, r=.085)
        r.bigode('retorcido', bigode, .82, pele)
        with pintura(r.p):
            ribbon(r.surf, [(-.13, -.30), (0, -.365), (.13, -.30)], [.022, .05, .022], MAT['vermelho'], off=.012)

    cara(V((C.x, -.22, C.z)), .45, sol_cara)
    # franja, borlas e faixa
    strands('galao', [[(x / 20 * 1.12, -.055, -1.735 - .006 * (x % 2)) for x in range(-20, 21)]], .028, liso)
    rnd = random.Random(2)
    for i in range(47):
        x = -1.035 + i * .045
        fim = V((x + rnd.uniform(-.012, .012), -.04, -1.955 - .03 * abs(math.sin(i * .55))))
        strands('franja', [[(x, -.045, -1.74), (x + rnd.uniform(-.01, .01), -.05, -1.85), fim]], .011, liso)
        ellipsoid('conta', fim, (.019, .019, .024), ouro, seg=8, rings=6)
    for s in (-1, 1):
        topo = V((s * 1.17, -.09, -1.50))
        no = V((s * 1.235, -.08, -1.76))
        strands('cordao', [[topo, topo.lerp(no, .5) + V((s * .05, 0, 0)), no]], .018, liso)
        ellipsoid('castanha', no, (.06, .055, .065), ouro, seg=20, rings=14)
        torus('gola', no - V((0, 0, .05)), .045, .013, rubi, seg=20, rseg=8)
        for i in range(18):
            a = 2 * PI * i / 18
            d = V((math.cos(a), math.sin(a) * .6, 0))
            strands('fio', [[no - V((0, 0, .045)) + d * .025, no - V((0, 0, .16)) + d * .05,
                             no - V((0, 0, .30 + rnd.uniform(-.015, .015))) + d * .075]], .009, liso)
    faixa_nome('LENDÁRIA', P(450, 1105)[1], -.13, fabric('veludo-verm', '#8f1420', weave=60, sheen=.7, mottled=.3),
               liso, larg=1.30, alt=.25, tam=.135)


# ================================================================ versos
def emblema(disco_mat, aro_mat, petala):
    for i in range(20):
        a = 2 * PI * i / 20
        ellipsoid('petala', (math.cos(a) * .80, -.045, math.sin(a) * .80), (.15, .045, .075), petala,
                  rot=(0, -a, 0), seg=20, rings=12)
    disco3d(0, 0, -.075, .79, disco_mat, .07, .025, seg=72)
    torus('aro', (0, -.115, 0), .755, .032, aro_mat, rot=(PI / 2, 0, 0), seg=96, rseg=10)
    for x, z in passos([(math.cos(2 * PI * i / 72) * .68, math.sin(2 * PI * i / 72) * .68) for i in range(72)], .10):
        ellipsoid('conta', (x, -.113, z), (.022,) * 3, aro_mat, seg=10, rings=8)
    cara(V((0, -.17, -.035)), .84, adalberto)


def moldura_verso(cor, conta):
    anel_moldura(recuado(0, .14), recuado(.27, .07), cor, -.045, .05, .025)
    for x, z in passos(recuado(.135, .09), .115):
        ellipsoid('conta', (x, -.05, z), (.034, .028, .034), conta, seg=14, rings=10)


def verso_resposta():
    estampa = chita('chita-verso', '#a81f2a', ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8'], size=560, n=4, seed=7)
    a = pixels(estampa).reshape(560, 560, 4)[::-1, :, :3]
    t = Tela('#a81f2a', seed=71)
    t.c = np.tile(a, (3, 2, 1))[60:60 + H, 110:110 + W].copy()
    t.h = .5 + (ruido(300, 5) - .5) * .25
    face = material_pintado('verso-r', t, rough=.9, sheen=.25, relevo=.6)
    madeira = painted_wood('m-azul', '#1f6f86', chips=1.0)
    chapa(recuado(0, .14), face, madeira)
    moldura_verso(madeira, MAT['amarelo'])
    anel_moldura(recuado(.27, .07), recuado(.315, .06), MAT['creme'], -.03, .035, .01)
    emblema(painted_wood('disco-creme', '#f1dfb4', chips=.8), MAT['vermelho'], MAT['amarelo'])


def verso_pergunta():
    tinta, corte = '#19141b', '#efe4ca'
    t = Tela(tinta, seed=81, tremor=2.2)
    t.c = np.clip(t.c + ((ruido(150, 3, 5) - .5) * .075)[..., None], 0, 1)
    cx, cy = W / 2, H / 2
    for i in range(48):
        a = 2 * PI * i / 48
        r1 = 900 if i % 2 == 0 else 520
        t.traco([(cx + math.cos(a) * 300, cy + math.sin(a) * 300), (cx + math.cos(a) * r1, cy + math.sin(a) * r1)],
                [2, 17], corte if i % 2 == 0 else '#b9ac90', suave=False, h=.2)
    t.aro(cx, cy, 338, 12, corte, h=.2)
    face = material_pintado('verso-p', t, rough=.55, relevo=.8, spec=.08)
    madeira = painted_wood('m-preta', '#211b22', chips=.1, rough=.4)
    chapa(recuado(0, .14), face, madeira)
    moldura_verso(madeira, MAT['creme'])
    anel_moldura(recuado(.27, .07), recuado(.315, .06), MAT['vermelho'], -.03, .035, .01)
    emblema(painted_wood('disco-verm', '#b9322a', chips=.8), MAT['creme'], MAT['creme'])


# ================================================================ produção
CARTAS = {'pergunta': pergunta, 'comum': comum, 'rara': rara, 'unica': unica, 'lendaria': lendaria,
          'verso-pergunta': verso_pergunta, 'verso-resposta': verso_resposta}
COM_BRILHO = ('rara', 'unica', 'lendaria')


def caixa(u0, v0, u1, v1):
    return [MARGEM[0] + u0, MARGEM[1] + v0, u1 - u0, v1 - v0]


def px_de(x, z):
    return [round(TELA_W / 2 + x * PX), round(TELA_H / 2 - z * PX)]


def escrever_layout():
    layout = {
        'imagem': [TELA_W, TELA_H],
        'carta': [*MARGEM, W, H],
        'fonte': 'Zilla Slab, peso 700 (Google Fonts, licença OFL)',
        'cartas': {
            'pergunta': {'nome': 'Pergunta', 'texto': caixa(130, 450, 770, 990), 'cor': '#f3e9d0', 'tamanho': 92},
            'comum': {'nome': 'Comum', 'texto': caixa(126, 160, 774, 872), 'cor': '#261d1d', 'tamanho': 96},
            'rara': {'nome': 'Rara', 'texto': caixa(176, 390, 724, 1046), 'cor': '#163a78', 'tamanho': 90,
                     'brilho': 'png/brilho-rara.png', 'efeito': 'reflexo'},
            'unica': {'nome': 'Única', 'texto': caixa(176, 296, 724, 1000), 'cor': '#f8eed6', 'tamanho': 90,
                      'brilho': 'png/brilho-unica.png', 'efeito': 'cintilar',
                      'pontos': [px_de(x, z) for x, z in ESPELHOS]},
            'lendaria': {'nome': 'Lendária', 'texto': caixa(176, 300, 724, 990), 'cor': '#3a1a12', 'tamanho': 90,
                         'brilho': 'png/brilho-lendaria.png', 'efeito': 'resplendor', 'centro': px_de(0, 1.665)},
        },
        'versos': {'pergunta': 'png/verso-pergunta.png', 'resposta': 'png/verso-resposta.png'},
    }
    with open(os.path.join(PASTA, 'cartas.json'), 'w', encoding='utf-8') as f:
        json.dump(layout, f, ensure_ascii=False, indent=2)


if __name__ == '__main__':
    os.makedirs(PNG, exist_ok=True)
    nomes = (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []) or list(CARTAS)
    for nome in nomes:
        palco()
        CARTAS[nome]()
        renderizar(nome)
        if nome in COM_BRILHO:
            renderizar_brilho(nome)
        print('CARTA', nome)
    escrever_layout()
