"""Seu Adalberto como mamulengo: madeira entalhada, tinta gasta, queixo articulado, chita."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *  # noqa: E402,F403

ZC = 2.72
clear()
final, _ = args()
studio(final, world='#2a1c2c', world_strength=.55)

# materiais
skin = painted_wood('pele', '#cd8f6a', chips=1.0)
nose_m = painted_wood('nariz', '#c2604a', chips=1.0)
black = painted_wood('preto', '#221a1c', chips=.9, rough=.3)
red = painted_wood('vermelho', '#c1362c', chips=.9)
cheek = painted_wood('bochecha', '#cf4a44', chips=.25)
white = painted_wood('branco', '#f3ead6', chips=.8, rough=.32)
pants = painted_wood('calca', '#6a4a33', chips=1.0)
blue = painted_wood('azul', '#1f6f86', chips=1.0)
yellow = painted_wood('amarelo', '#efb62c', chips=.7)
cream = painted_wood('creme', '#f1dfb4', chips=.8)
letter = painted_wood('letra', '#9e1f1a', chips=.12)
ink = painted_wood('tinta', '#231a1c', chips=.1)
raw = painted_wood('madeira', '#a96f3e', chips=.2, rough=.6)
dark = plain('oco', '#1a0b08', .9)
gold = metal('ouro', '#e0ac3c', .22)
brass = metal('latao', '#b9913f', .38)
leather = fabric('couro', '#43261a', weave=45, sheen=.1)
chita_red = image_cloth('chita-vermelha', chita('chita_v', '#b4232a', ['#f3c13a', '#f4eee0', '#e9698f', '#2d74b8'], seed=7),
                        scale=1.05)
chita_blue = image_cloth('chita-azul', chita('chita_a', '#14487a', ['#e5483a', '#f3c13a', '#f4eee0', '#e9698f'], seed=11),
                         scale=.8)
collar_m = fabric('gola', '#efe6d2', weave=90)
tie_m = fabric('gravata', '#1f1a22', weave=90, sheen=.3)
backdrop = fabric('veludo', '#3d2138', weave=30, sheen=.6, mottled=.35)

# ------------------------------------------------------------------ cabeça
before_head = snapshot()
head = Loft(HEAD, zc=ZC, n_add=.55).mesh('cabeca', skin)
remesh(head, .018, 0)
carve(head, 85, .032, seed=5, keep=lambda d: d.z > -.72)
remesh(head, .0105, 1, .5)

# queixo articulado: um rasgo na cabeça e a peça do queixo caída
jaw = duplicate(head)
jaw.name = 'queixo'
boolean(jaw, box('c1', (0, -.52, ZC - .52), (.40, .66, .30), raw, bevel=.0), 'INTERSECT')
boolean(head, box('c2', (0, -.52, ZC - .51), (.475, .68, .31), dark, bevel=.0))
jaw.data.transform(Matrix.Translation((0, -.015, -.11)))

# nariz colado, em cunha
nose = tube('nariz', [(0, -.45, ZC + .17), (0, -.61, ZC + .02), (0, -.70, ZC - .13)], [.05, .085, .125], nose_m)
remesh(nose, .01, 1)
carve(nose, 34, .03, seed=9)
remesh(nose, .008, 1, .4)

surf = Surf(head)

# orelhas
for s in (-1, 1):
    ear = ellipsoid('orelha', (s * .575, .02, ZC + .01), (.07, .12, .17), skin, rot=(0, s * .12, s * -.25))
    remesh(ear, .01, 0)
    carve(ear, 22, .022, seed=20 + s)
    strands('orelha-vinco', [[(s * .642, -.03, ZC + .09), (s * .655, .05, ZC + .03), (s * .645, .01, ZC - .07)]],
            .016, cheek)

# olhos pintados, de tamanhos diferentes, com pálpebra pesada
for s, rx, rz, z in ((-1, .125, .100, ZC + .095), (1, .108, .084, ZC + .115)):
    x = s * .18
    decal(surf, disc(x, z, rx + .018, rz + .018), black, .004, 'olho-aro')
    decal(surf, disc(x, z, rx, rz), white, .009, 'olho')
    px = x + .028
    decal(surf, disc(px, z - .028, .045, .048), black, .014, 'pupila')
    decal(surf, disc(px + .016, z - .012, .012, .012), white, .018, 'brilho')
    lid = [(x + (rx + .012) * math.cos(a), z + .014 + (rz + .004) * math.sin(a))
           for a in [math.pi * i / 16 for i in range(17)]]
    decal(surf, poly(lid), skin, .022, 'palpebra')
    edge = [surf.front(x + k * (rx + .02), z + .012 - .006 * (1 - k * k), .03) for k in (-1, -.5, 0, .5, 1)]
    tube('palpebra-borda', edge, [.012, .021, .023, .021, .012], black, seg=12)
    strands('olheira', [[surf.front(x + k * rx, z - rz - .028 - .016 * (1 - k * k), .006)
                         for k in (-.8, -.3, .3, .8)]], .007, cheek)

# sobrancelhas: uma erguida, outra desconfiada
for name, pts, radii in (
        ('sob-e', [(-.035, ZC + .185), (-.18, ZC + .228), (-.37, ZC + .285)], [.056, .072, .028]),
        ('sob-d', [(.04, ZC + .235), (.18, ZC + .365), (.34, ZC + .295)], [.045, .062, .022])):
    brow = tube(name, [surf.front(x, z, .022) for x, z in pts], radii, black, seg=16)
    remesh(brow, .008, 0)
    carve(brow, 14, .012, seed=len(name))

# bochechas com pintinhas
for s in (-1, 1):
    decal(surf, disc(s * .37, ZC - .085, .095, .082), cheek, .006, 'bochecha')
    for dx, dz in ((-.028, .018), (.025, .022), (.002, -.028)):
        decal(surf, disc(s * .37 + dx, ZC - .085 + dz, .010, .010), white, .010, 'pinta', rings=3, seg=16)

# bigodão esculpido
lobes = []
for s in (-1, 1):
    path = [(s * .0, -.625, ZC - .215), (s * .21, -.625, ZC - .27), (s * .45, -.545, ZC - .255),
            (s * .64, -.45, ZC - .15), (s * .66, -.43, ZC - .02), (s * .57, -.45, ZC - .025),
            (s * .575, -.46, ZC - .085)]
    lobes.append(tube('bigode', path, [.085, .112, .09, .058, .038, .026, .012], black, squash=(1, .78)))
mustache = sculpt('bigode', lobes, black, voxel=.0095, smooth=2)
carve(mustache, 30, .012, seed=3)
remesh(mustache, .0085, 1, .35)
msurf = Surf(mustache)
grooves = []
for s in (-1, 1):
    for dz in (-.045, 0, .045):
        grooves.append([msurf.front(s * x, ZC - z + dz * w, .001)
                        for x, z, w in ((.05, .222, 1), (.17, .262, 1), (.31, .272, .9), (.45, .25, .7), (.56, .19, .4))])
strands('bigode-sulcos', grooves, .0045, plain('sulco', '#3d2d2a', .6))

# dentes (um de ouro, um faltando)
upper = ZC - .388
for i, x in enumerate((-.135, -.047, .043, .132)):
    y = surf.front(x, ZC - .33, 0).y + .052
    y = min(y, -.40)
    box('dente', (x, y, upper), (.076, .05, .082 if i != 1 else .092), gold if i == 2 else white, bevel=.016,
        rot=(0, (i - 1.5) * .05, 0))
for x in (-.115, -.025, .125):
    box('dente-baixo', (x, -.455, ZC - .485), (.066, .045, .062), white, bevel=.014)
jsurf = Surf(jaw)
ribbon(jsurf, [(-.17, ZC - .508), (-.07, ZC - .525), (.06, ZC - .525), (.17, ZC - .506)], [.028, .052, .052, .028], red,
       off=.007)
ribbon(jsurf, [(-.09, ZC - .60), (0, ZC - .615), (.09, ZC - .60)], [.006, .012, .006], cheek, off=.006)

# cabelo: três tiras penteadas por cima da careca, tufos entalhados dos lados
for k, y0 in enumerate((-.37, -.28, -.18, -.07, .06)):
    ribbon(surf, [(-.43, y0 + .04), (-.20, y0 - .015), (.08, y0 + .015), (.30, y0 + .07), (.41, y0 + .15)],
           [.008, .022, .018, .015, .004], black, off=.007, name='fio', top=True)
rnd = random.Random(2)
for s in (-1, 1):
    locks = []
    for k in range(6):
        y = -.02 + k * .085
        locks.append(tube('mecha', [(s * .41, y, ZC + .33 - k * .015), (s * .56, y + .05, ZC + .17),
                                    (s * (.59 + rnd.uniform(0, .05)), y + .11, ZC - .02 - rnd.uniform(0, .07))],
                          [.06, .078, .016], black, seg=14))
    tuft = sculpt('tufo', locks, black, voxel=.0095, smooth=1)
    carve(tuft, 26, .016, seed=30 + s)
back = ellipsoid('nuca', (0, .33, ZC + .04), (.46, .20, .30), black)
remesh(back, .013, 0)
carve(back, 40, .03, seed=41)

# apito de madeira pendurado
head_parts = added_since(before_head)
transform(head_parts, rot_about((0, 0, ZC - .45), math.radians(-5), 'Y'))

# ------------------------------------------------------------------ corpo de pano
cyl('pescoco', (0, -.01, 2.02), (0, -.03, 2.34), .155, .14, raw)
body_loft = Loft([(1.00, .84, .56, 0, 2.2), (1.20, .77, .53, 0, 2.2), (1.45, .64, .46, -.01, 2.3),
                  (1.70, .61, .46, -.02, 2.4), (1.92, .64, .46, -.02, 2.5), (2.06, .54, .38, 0, 2.5),
                  (2.15, .30, .24, 0, 2.2), (2.19, .15, .14, 0, 2.0)], pleats=.085, npleat=11)
body = body_loft.mesh('camisa', chita_red, rings=120, seg=220)
bsurf = Surf(body)
for s in (-1, 1):
    decal(bsurf, poly([(s * .015, 2.165), (s * .33, 2.135), (s * .25, 1.93), (s * .055, 2.055)]), collar_m, .032,
          'gola')
decal(bsurf, poly([(-.075, 2.09), (.075, 2.09), (.048, 1.985), (.14, 1.66), (0, 1.54), (-.14, 1.66),
                   (-.048, 1.985)]), tie_m, .048, 'gravata', rings=24, seg=140)
ellipsoid('no', (0, bsurf.front(0, 2.05, .055).y, 2.055), (.082, .045, .06), tie_m)
for z in (1.86, 1.72):
    decal(bsurf, disc(.24, z, .035, .035), yellow, .022, 'botao', rings=4, seg=24)

ring = []
for i in range(73):
    th = 2 * math.pi * i / 72
    p = body_loft.at(2.0, th)
    ring.append(p + V((p.x, p.y, 0)).normalized() * .035)
strands('cinto', [ring], .045, leather)
anchor = bsurf.front(-.25, 1.45, .12)
torus('argola', anchor + V((0, -.01, -.09)), .10, .016, brass, rot=(math.pi / 2, 0, .15))
for k in range(7):
    a = math.radians(-54 + k * 18)
    top = anchor + V((math.sin(a) * .10, -.015 - .012 * (k % 3), -.09 - math.cos(a) * .10))
    d = V((math.sin(a) * .8, 0, -math.cos(a))).normalized()
    torus('chave', top + d * .04, .040, .012, brass if k % 3 else gold, rot=(math.pi / 2, 0, 0))
    end = top + d * (.20 + .025 * (k % 2))
    cyl('haste', top + d * .075, end, .012, mat=brass if k % 3 else gold, seg=16, bevel=.003)
    side = V((d.z, 0, -d.x))
    for j in (0, 1):
        box('dente-chave', end - d * (.012 + j * .035) + side * .022, (.035, .018, .018), brass, bevel=.003,
            rot=(0, -a * .8, 0))


# braços
def sleeve(pts):
    tube('manga', pts, [.20, .165, .15], chita_red, seg=48, steps=40,
         wrinkle=lambda t: 1 + .075 * math.sin(t * 46) * math.exp(-((t - .5) / .17) ** 2))
    a, b = V(pts[-2]), V(pts[-1])
    d = (b - a).normalized()
    cyl('punho', b - d * .04, b + d * .11, .145, .155, collar_m, bevel=.02)
    return b + d * .11


w1 = sleeve([(-.50, 0, 1.97), (-1.02, -.16, 1.68), (-1.10, -.36, 1.98)])
w2 = sleeve([(.50, 0, 1.97), (1.04, -.22, 1.50), (.84, -.62, 1.46)])


def carved_hand(parts, seed):
    hand = sculpt('mao', parts, skin, voxel=.0095, smooth=2)
    carve(hand, 46, .016, seed=seed)
    remesh(hand, .008, 1, .35)
    return hand


# mão do dedo em riste ("questão de ordem!")
P = V((-1.115, -.40, 2.24))
cyl('espiga', w1 - (P - w1).normalized() * .05, P, .07, mat=raw)
parts = [ellipsoid('palma', P, (.135, .085, .135), skin),
         tube('indicador', [P + V((.065, -.005, .06)), P + V((.072, -.012, .22)), P + V((.078, -.018, .37))],
              [.056, .050, .046], skin, seg=16)]
for i, x in enumerate((.0, -.062, -.118)):
    parts.append(tube('dedo', [P + V((x, -.01, .09 - i * .012)), P + V((x, -.105, .08 - i * .012)),
                               P + V((x, -.095, -.005 - i * .012))], [.046, .044, .038], skin, seg=16))
parts.append(tube('polegar', [P + V((.12, -.01, -.04)), P + V((.085, -.095, .01)), P + V((-.005, -.135, .025))],
                  [.056, .048, .040], skin, seg=16))
carved_hand(parts, 51)

# placa de multa
C = V((.585, -.90, 1.84))
tilt = (math.radians(-3), math.radians(7), math.radians(8))
M = Matrix.Translation(C) @ Euler(tilt).to_matrix().to_4x4()
before_sign = snapshot()
box('placa', (0, 0, 0), (.76, .055, .52), cream, bevel=.022)
for z in (-.223, .223):
    box('moldura', (0, -.033, z), (.715, .02, .03), red, bevel=.008)
for x in (-.342, .342):
    box('moldura', (x, -.033, 0), (.03, .02, .46), red, bevel=.008)
text('MULTA', .178, letter, (0, -.036, .05), jitter=.045, seed=4, bold=.03)
text('POR RESPIRAR', .075, ink, (0, -.036, -.118), jitter=.035, seed=8, bold=.024)
for x in (-.28, .28):
    cyl('prego', (x, -.05, .17), (x, -.02, .17), .018, mat=brass, seg=16, bevel=.004)
transform(added_since(before_sign), M)
cyl('cabo', M @ V((.02, .01, -.23)), (.66, -.86, 1.22), .037, .042, raw)
Q = V((.70, -.83, 1.40))
cyl('espiga2', w2, Q, .07, mat=raw)
parts = [ellipsoid('palma', Q + V((.035, .015, 0)), (.095, .09, .125), skin)]
for i in range(4):
    z = -.085 + i * .058
    parts.append(tube('dedo', [Q + V((.05, -.035, z)), Q + V((-.03, -.105, z)), Q + V((-.095, -.055, z + .004))],
                      [.033, .031, .027], skin, seg=14))
parts.append(tube('polegar', [Q + V((.05, .0, .09)), Q + V((-.01, -.075, .145)), Q + V((-.07, -.085, .13))],
                  [.044, .037, .030], skin, seg=14))
carved_hand(parts, 52)


# pernas de madeira penduradas sobre a barraca
def leg(s, sway):
    hip, knee = V((s * .62, -.36, 1.22)), V((s * .69, -.93, 1.17))
    ankle = knee + V((s * sway, -.035, -.56))
    thigh = tube('coxa', [hip, knee], [.115, .095], pants, seg=20)
    shin = tube('canela', [knee + V((0, 0, -.045)), ankle], [.092, .072], pants, seg=20)
    for o, seed in ((thigh, 61), (shin, 62)):
        remesh(o, .011, 0)
        carve(o, 26, .014, seed=seed + s)
    cyl('pino', knee + V((-.115, 0, -.01)), knee + V((.115, 0, -.01)), .035, mat=raw)
    mid = knee.lerp(ankle, .58)
    tube('meia', [mid, ankle], [.088, .082], black, seg=24)
    torus('elastico', mid, .088, .014, white)
    foot = ankle + V((0, -.09, -.055))
    ellipsoid('pe', foot, (.095, .17, .075), black)
    box('chinelo', foot + V((0, -.005, -.085)), (.22, .40, .055), white, bevel=.026)
    box('sola', foot + V((0, -.005, -.118)), (.23, .41, .03), blue, bevel=.012)
    toe = foot + V((0, -.155, .055))
    strands('tira', [[foot + V((-.10, .01, -.04)), foot + V((-.06, -.08, .065)), toe],
                     [foot + V((.10, .01, -.04)), foot + V((.06, -.08, .065)), toe]], .017, blue)


leg(-1, -.035)
leg(1, .05)

# ------------------------------------------------------------------ barraca (empanada)
box('parapeito', (0, -.70, 1.015), (2.75, .20, .17), blue, bevel=.022)
box('filete', (0, -.805, 1.072), (2.75, .02, .022), yellow, bevel=.006)
box('filete', (0, -.805, .955), (2.75, .02, .022), yellow, bevel=.006)
text('SEU ADALBERTO', .112, painted_wood('letra-nome', '#ffd04a', chips=.1), (0, -.806, 1.013), jitter=.06, seed=12, bold=.026)
for x in (-1.14, -.98, .98, 1.14):
    decal_pts = [(x + math.cos(a) * r, 1.013 + math.sin(a) * r)
                 for i in range(12) for a, r in [(2 * math.pi * i / 12, .052 if i % 2 == 0 else .022)]]
    slab('estrela', decal_pts, -.805, .02, red, bevel=.003)
for x in (-1.44, 1.44):
    box('esteio', (x, -.70, .48), (.15, .19, 1.52), red, bevel=.022)
    ellipsoid('pinha', (x, -.70, 1.31), (.11, .11, .12), yellow)
for i in range(15):
    x = -1.26 + i * .18
    outline = [(x - .09, .93)] + [(x + math.cos(a) * .09, .93 + math.sin(a) * .12)
                                 for a in [math.pi + math.pi * j / 10 for j in range(11)]] + [(x + .09, .93)]
    slab('babado', outline[1:-1], -.74 - .008 * (i % 2), .02, yellow if i % 2 else red, bevel=.004)
nx, nz = 240, 40
verts = []
for j in range(nz + 1):
    z = -.28 + 1.22 * j / nz
    for i in range(nx + 1):
        x = -1.38 + 2.76 * i / nx
        fold = math.sin(x * 17 + .8 * math.sin(x * 3.1)) * (.075 - .035 * j / nz)
        verts.append((x, -.66 + fold, z))
faces = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i)
         for j in range(nz) for i in range(nx)]
mesh_obj('cortina', verts, faces, chita_blue)
sweep(backdrop, floor_z=-.30, back=2.2, radius=1.2)

# ------------------------------------------------------------------ luz e câmeras
light((-3.4, -4.2, 5.2), (0, -.3, 2.1), 390, 1.6, '#fff0dc')
light((4.0, -3.2, 2.0), (0, -.3, 1.8), 85, 3.0, '#cfe0ff')
light((2.8, 1.5, 4.6), (0, 0, 2.6), 260, .9, '#ffb36b')
light((-3.0, 1.2, 3.0), (0, 0, 2.4), 120, .8, '#9db4ff')

run('mamulengo', {
    'inteiro': ((.0, -.35, 1.68), 15, 6, 4.0, 85, 2.8),
    'rosto': ((0, -.35, 2.64), 13, 2, 1.80, 95, 2.8),
})
