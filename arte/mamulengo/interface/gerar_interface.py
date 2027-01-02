"""Peças dos menus, feitas com o mesmo kit dos bonecos e das cartas.

    python gerar_interface.py -- painel creme vermelho azul gasto preto campo papel
    (sem nomes: gera todas)

Cada peça é um objeto: o painel é uma tampa de caixão, os botões são placas de madeira pintada com o
contorno escuro do guia, o campo de digitar é um rebaixo forrado de papel e as listas são folhetos de cordel.
Saem em jogo/interface/<nome>.png no dobro do tamanho. O jogo estica o miolo e mantém as quinas
(jogo/placa.gd diz quanto de cada lado é quina).
"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(AQUI), 'cartas'))
import bpy  # noqa: F401,E402
import gerar_cartas as gc  # noqa: E402
from gerar_cartas import *  # noqa: E402,F403

SAIDA = os.environ.get('SAIDA') or os.path.join(AQUI, '..', '..', '..', 'jogo', 'interface')
FOLGA = .02


def torto(w, h, r, semente, amp=.012):
    """Retângulo de quinas redondas cortado à faca: cada quina e cada lado sai um pouco diferente."""
    rnd = random.Random(semente)
    pts = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        q = r * rnd.uniform(.75, 1.25)
        cx, cz = sx * (w / 2 - q - rnd.uniform(0, amp)), sz * (h / 2 - q - rnd.uniform(0, amp))
        for i in range(7):
            a = math.radians(a0 + 15 * i)
            k = q * (1 + rnd.uniform(-.05, .05))
            pts.append((cx + k * math.cos(a), cz + k * math.sin(a)))
    return pts


def encolher(pts, d, w, h):
    return [(x * (1 - 2 * d / w), z * (1 - 2 * d / h)) for x, z in pts]


def entalhar(o, voxel, n, fundo, semente):
    remesh(o, voxel, 0)
    carve(o, n, fundo, seed=semente)
    return o


def botao(mat, semente, w=1.9, h=.40):
    fora = torto(w, h, .085, semente)
    slab('contorno', fora, 0, .07, MAT['tinta'], bevel=.016)
    face = slab('face', encolher(fora, .024, w, h), -.05, .07, MAT[mat], bevel=.022)
    entalhar(face, .012, 14, .012, semente)
    return w, h


def painel():
    w, h = 3.4, 3.8
    madeira = painted_wood('caixao', '#5b3420', chips=.35, rough=.5)
    escura = painted_wood('caixao_escuro', '#3b2016', chips=.5, rough=.5)
    fora = torto(w, h, .13, 4, .02)
    slab('borda', fora, .02, .12, MAT['tinta'], bevel=.03)
    b = slab('moldura', encolher(fora, .022, w, h), -.05, .12, escura, bevel=.035)
    entalhar(b, .024, 30, .022, 9)
    dentro = torto(w - .30, h - .30, .08, 12, .01)
    slab('friso', dentro, -.118, .03, MAT['ouro'], bevel=.012)
    t = slab('tampo', encolher(dentro, .020, w - .3, h - .3), -.128, .035, madeira, bevel=.010)
    entalhar(t, .024, 12, .005, 3)
    for sx in (-1, 1):
        for sz in (-1, 1):
            # uma flor da chita em cada quina, no lugar dos parafusos
            x, z = sx * (w / 2 - .098), sz * (h / 2 - .098)
            petala = MAT['vermelho'] if sx == sz else MAT['creme']
            for k in range(5):
                a = PI / 2 + k * PI * .4 + .2 * sx
                disco3d(x + math.cos(a) * .038, z + math.sin(a) * .038, -.125, .030, petala, esp=.03, bisel=.010, seg=18)
            disco3d(x, z, -.140, .022, MAT['amarelo'], esp=.03, bisel=.010, seg=16)
    return w, h


def preto():
    """A matriz de xilogravura da carta de pergunta, como faixa."""
    w, h = 2.4, .9
    fora = torto(w, h, .08, 21, .015)
    b = slab('borda', fora, 0, .08, MAT['cru'], bevel=.02)
    entalhar(b, .016, 24, .02, 6)
    f = slab('face', encolher(fora, .035, w, h), -.05, .06, MAT['preto'], bevel=.012)
    entalhar(f, .016, 8, .004, 8)
    return w, h


def campo():
    w, h = 1.9, .40
    fora = torto(w, h, .07, 31, .008)
    slab('fundo', encolher(fora, .02, w, h), .02, .03, plain('papel', '#f7ecd0', .92), bevel=.004)
    anel_moldura(fora, encolher(fora, .030, w, h), MAT['tinta'], -.02, .05, .008)
    return w, h


def papel():
    """Folheto de cordel: o papel da carta comum, com o fio impresso e a borda rasgada."""
    w, h = 2.4, .9
    t = Tela('#f2e7cc', seed=21, tremor=2.2)
    t.manchar(12, .12, 5)
    t.c = np.clip(t.c + ((ruido(430, 9) - .5) * .05)[..., None], 0, 1)
    face = material_pintado('folheto', t, rough=.88, relevo=.4)
    chapa(rasgado(arredondado(w - .02, h - .02, .035), .007), face, plain('miolo', '#d9c9a4', .9))
    fio = plain('fio', '#3a2b28', .9)
    d = .042
    anel_moldura(arredondado(w - 2 * d, h - 2 * d, .02), arredondado(w - 2 * d - .014, h - 2 * d - .014, .016), fio, -.003, .004, 0)
    return w, h


def aparar(caminho):
    """Tira a folga transparente em volta: a peça encosta no retângulo que o jogo der a ela."""
    img = bpy.data.images.load(caminho, check_existing=False)
    larg, alt = img.size
    a = np.empty(larg * alt * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(alt, larg, 4)
    cheio = a[..., 3] > .5
    ys, xs = np.where(cheio.mean(1) > .5)[0], np.where(cheio.mean(0) > .5)[0]
    a = a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
    nova = bpy.data.images.new('aparada', a.shape[1], a.shape[0], alpha=True)
    nova.pixels.foreach_set(np.ascontiguousarray(a).ravel())
    nova.filepath_raw, nova.file_format = caminho, 'PNG'
    nova.save()


def acertar(caminho, cor):
    """A luz das cartas puxa a tinta para o amarelo: aqui a média do miolo volta para a cor do guia."""
    img = bpy.data.images.load(caminho)
    larg, alt = img.size
    a = np.empty(larg * alt * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(alt, larg, 4)
    miolo = a[int(alt * .3):int(alt * .7), int(larg * .2):int(larg * .8), :3].reshape(-1, 3).mean(0)
    alvo = rgb(cor)
    # Os tons escuros andam junto por soma; os claros, por proporção.
    a[..., :3] = np.clip(a[..., :3] + (alvo - miolo) * np.clip(1 - np.abs(a[..., :3] - miolo).max(-1, keepdims=True) * 1.5, 0, 1), 0, 1)
    img.pixels.foreach_set(a.ravel())
    img.save()


CORES = {'creme': '#f1dfb4', 'vermelho': '#c1362c', 'azul': '#1f6f86', 'preto': '#221a1c', 'painel': '#57311f'}
PECAS_UI = {'painel': painel, 'creme': lambda: botao('creme', 1), 'vermelho': lambda: botao('vermelho', 2),
            'azul': lambda: botao('azul', 3), 'gasto': lambda: botao('gasto', 5), 'preto': preto, 'campo': campo, 'papel': papel}

if __name__ == '__main__':
    os.makedirs(SAIDA, exist_ok=True)
    for nome in (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []) or list(PECAS_UI):
        palco()
        MAT['gasto'] = painted_wood('gasto', '#a08a6c', chips=.9, rough=.7)
        w, h = PECAS_UI[nome]()
        sc = bpy.context.scene
        larg, alt = round((w + FOLGA) * PX), round((h + FOLGA) * PX)
        sc.render.resolution_x, sc.render.resolution_y = larg, alt
        sc.camera.data.sensor_fit, sc.camera.data.ortho_scale = 'VERTICAL', alt / PX
        sc.render.filepath = os.path.abspath(os.path.join(SAIDA, nome + '.png'))
        bpy.ops.render.render(write_still=True)
        if nome in CORES:
            acertar(sc.render.filepath, CORES[nome])
        aparar(sc.render.filepath)
        print('PECA', nome, larg, alt)
