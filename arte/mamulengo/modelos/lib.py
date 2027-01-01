"""Ferramentas de modelagem compartilhadas pelos três estilos do Seu Adalberto.

Toda a geometria é criada já em coordenadas de mundo (frente do boneco = -Y, cima = +Z).
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

V = Vector
PI = math.pi

# Silhueta da cabeça, igual nos três estilos: (z, raio x, raio y, deslocamento y, quadratura)
HEAD = [(-.57, .10, .10, -.10, 2.0), (-.53, .31, .28, -.08, 2.4), (-.42, .53, .43, -.04, 2.6),
        (-.27, .63, .50, -.01, 2.4), (-.08, .58, .50, 0, 2.3), (.14, .47, .48, 0, 2.3),
        (.34, .43, .45, 0, 2.3), (.50, .36, .38, 0, 2.2), (.60, .22, .23, 0, 2.0), (.635, .03, .04, 0, 2.0)]


# ---------------------------------------------------------------- básicos
def hexc(h, a=1.0):
    h = h.lstrip('#')

    def lin(c):
        c /= 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    return (lin(int(h[0:2], 16)), lin(int(h[2:4], 16)), lin(int(h[4:6], 16)), a)


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def snapshot():
    return set(bpy.context.scene.collection.objects)


def added_since(before):
    return [o for o in bpy.context.scene.collection.objects if o not in before]


def transform(objs, matrix):
    for o in objs:
        o.data.transform(matrix)


def rot_about(point, angle, axis):
    p = V(point)
    return Matrix.Translation(p) @ Matrix.Rotation(angle, 4, axis) @ Matrix.Translation(-p)


def shade(me, smooth=True, sharp=None):
    me.polygons.foreach_set('use_smooth', [smooth] * len(me.polygons))
    if sharp is not None:
        me.set_sharp_from_angle(angle=math.radians(sharp))
    me.update()


def mesh_obj(name, verts, faces, mat=None, smooth=True, sharp=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    shade(me, smooth, sharp)
    if mat:
        me.materials.append(mat)
    return link(bpy.data.objects.new(name, me))


def catmull(values, t):
    n = len(values)
    i = max(0, min(int(t), n - 2))
    f = t - i
    p0, p1 = values[max(i - 1, 0)], values[i]
    p2, p3 = values[i + 1], values[min(i + 2, n - 1)]
    return (p1 * 2 + (p2 - p0) * f + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (f * f)
            + (p1 * 3 - p0 - p2 * 3 + p3) * (f * f * f)) * .5


# ---------------------------------------------------------------- formas
class Loft:
    """Superfície contínua definida por seções horizontais."""

    def __init__(self, sections, zc=0.0, n_add=0.0, pleats=0.0, npleat=0, scale=(1, 1)):
        self.s = [(z + zc, rx * scale[0], ry * scale[1], cy, n + n_add) for z, rx, ry, cy, n in sections]
        self.pleats, self.npleat = pleats, npleat

    def at(self, u, th):
        z, rx, ry, cy, n = [catmull([s[k] for s in self.s], u) for k in range(5)]
        s, c = math.sin(th), math.cos(th)
        k = 1.0
        if self.pleats:
            w = 1 - u / (len(self.s) - 1)
            k = 1 + self.pleats * w * (math.sin(self.npleat * th) + .45 * math.sin(self.npleat * 2.3 * th + 1.7))
        return V((max(rx, .001) * k * math.copysign(abs(s) ** (2 / n), s),
                  cy - max(ry, .001) * k * math.copysign(abs(c) ** (2 / n), c), z))

    def mesh(self, name, mat, rings=90, seg=144, sharp=None):
        m = len(self.s) - 1
        verts = [self.at(m * i / rings, 2 * PI * j / seg) for i in range(rings + 1) for j in range(seg)]
        faces = []
        for i in range(rings):
            for j in range(seg):
                a, b = i * seg + j, i * seg + (j + 1) % seg
                faces.append((a, b, b + seg, a + seg))
        faces.append(tuple(reversed(range(seg))))
        faces.append(tuple(range(rings * seg, (rings + 1) * seg)))
        return mesh_obj(name, verts, faces, mat, True, sharp)


def tube(name, pts, radii, mat=None, seg=28, steps=14, wrinkle=None, squash=None):
    """Tubo de raio variável com pontas arredondadas. squash=(eixo, fator) achata o volume."""
    P = [V(p) for p in pts]
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * len(P)
    radii = [float(r) for r in radii]
    m = len(P) - 1
    N = m * steps
    centers = [catmull(P, m * i / N) for i in range(N + 1)]
    rads = [max(.002, catmull(radii, m * i / N)) for i in range(N + 1)]
    tans = [(centers[min(i + 1, N)] - centers[max(i - 1, 0)]).normalized() for i in range(N + 1)]
    nrm, prev, norms = tans[0].orthogonal().normalized(), tans[0], []
    for t in tans:
        nrm = prev.rotation_difference(t) @ nrm
        nrm = (nrm - t * nrm.dot(t)).normalized()
        norms.append(nrm)
        prev = t

    def ring(c, t, n, r):
        b = t.cross(n)
        return [c + (n * math.cos(2 * PI * j / seg) + b * math.sin(2 * PI * j / seg)) * r for j in range(seg)]

    rings, cap = [], 6
    for k in range(cap - 1, 0, -1):
        a = k / cap * PI / 2
        rings.append(ring(centers[0] - tans[0] * math.sin(a) * rads[0], tans[0], norms[0], rads[0] * math.cos(a)))
    for i in range(N + 1):
        rings.append(ring(centers[i], tans[i], norms[i], rads[i] * (wrinkle(i / N) if wrinkle else 1)))
    for k in range(1, cap):
        a = k / cap * PI / 2
        rings.append(ring(centers[-1] + tans[-1] * math.sin(a) * rads[-1], tans[-1], norms[-1], rads[-1] * math.cos(a)))
    verts = [v for r in rings for v in r]
    if squash:
        axis, f = squash
        mid = sum(centers, V()) / len(centers)
        for v in verts:
            v[axis] = mid[axis] + (v[axis] - mid[axis]) * f
    faces = []
    for i in range(len(rings) - 1):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    faces.append(tuple(reversed(range(seg))))
    faces.append(tuple(range((len(rings) - 1) * seg, len(rings) * seg)))
    return mesh_obj(name, verts, faces, mat)


def ellipsoid(name, c, r, mat=None, seg=48, rings=32, rot=None):
    verts, faces = [], []
    for i in range(1, rings):
        phi = PI * i / rings - PI / 2
        for j in range(seg):
            th = 2 * PI * j / seg
            verts.append(V((math.cos(phi) * math.cos(th) * r[0], math.cos(phi) * math.sin(th) * r[1],
                            math.sin(phi) * r[2])))
    bottom = len(verts)
    verts.append(V((0, 0, -r[2])))
    top = len(verts)
    verts.append(V((0, 0, r[2])))
    for i in range(rings - 2):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    last = (rings - 2) * seg
    for j in range(seg):
        faces.append((bottom, (j + 1) % seg, j))
        faces.append((top, last + j, last + (j + 1) % seg))
    if rot:
        m = Euler(rot).to_matrix()
        verts = [m @ v for v in verts]
    return mesh_obj(name, [v + V(c) for v in verts], faces, mat)


def _from_bm(name, bm, mat, sharp=35):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    shade(me, True, sharp)
    if mat:
        me.materials.append(mat)
    return link(bpy.data.objects.new(name, me))


def box(name, c, size, mat=None, bevel=.02, seg=3, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=seg, affect='EDGES',
                        profile=.5, clamp_overlap=True)
    M = Euler(rot).to_matrix().to_4x4() if rot else Matrix.Identity(4)
    M.translation = V(c)
    bm.transform(M)
    return _from_bm(name, bm, mat)


def cyl(name, p0, p1, r0, r1=None, mat=None, seg=64, bevel=.012):
    p0, p1 = V(p0), V(p1)
    d = p1 - p0
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r0 if r1 is None else r1,
                          depth=d.length)
    if bevel:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 1.0]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=3, affect='EDGES', profile=.5, clamp_overlap=True)
    M = V((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    M.translation = (p0 + p1) / 2
    bm.transform(M)
    return _from_bm(name, bm, mat, 40)


def torus(name, c, R, r, mat=None, rot=None, seg=64, rseg=16):
    m = Euler(rot).to_matrix() if rot else Matrix.Identity(3)
    verts, faces = [], []
    for i in range(seg):
        a = 2 * PI * i / seg
        for j in range(rseg):
            b = 2 * PI * j / rseg
            verts.append(m @ V(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a),
                                r * math.sin(b))) + V(c))
    for i in range(seg):
        for j in range(rseg):
            a, b = i * rseg + j, ((i + 1) % seg) * rseg + j
            a2, b2 = i * rseg + (j + 1) % rseg, ((i + 1) % seg) * rseg + (j + 1) % rseg
            faces.append((a, b, b2, a2))
    return mesh_obj(name, verts, faces, mat)


def slab(name, outline, y, depth, mat=None, bevel=.012, rot=None, pivot=None):
    """Placa com contorno livre no plano XZ."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y - depth / 2, z)) for x, z in outline]
    face = bm.faces.new(front)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [g for g in ext['geom'] if isinstance(g, bmesh.types.BMVert)]:
        v.co.y += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bevel:
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > .6], offset=bevel, segments=3,
                        affect='EDGES', profile=.5, clamp_overlap=True)
    o = _from_bm(name, bm, mat)
    if rot:
        p = V(pivot) if pivot else V((sum(x for x, _ in outline) / len(outline), y,
                                      sum(z for _, z in outline) / len(outline)))
        o.data.transform(Matrix.Translation(p) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Translation(-p))
    return o


# ---------------------------------------------------------------- escultura
def evaluate(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    old = o.data
    o.modifiers.clear()
    o.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return o


def join(name, objs, mat=None):
    bm = bmesh.new()
    for o in objs:
        bm.from_mesh(o.data)
    mat = mat or (objs[0].data.materials[0] if objs[0].data.materials else None)
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for f in bm.faces:
        f.material_index = 0
    return _from_bm(name, bm, mat, None)


def remesh(o, voxel, smooth=4, factor=.6):
    m = o.modifiers.new('remesh', 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = voxel
    if smooth:
        s = o.modifiers.new('smooth', 'SMOOTH')
        s.factor = factor
        s.iterations = smooth
    evaluate(o)
    shade(o.data, True)
    return o


def sculpt(name, parts, mat=None, voxel=.016, smooth=5):
    """Funde várias formas numa pele única, sem emendas visíveis."""
    return remesh(join(name, parts, mat), voxel, smooth)


def boolean(o, cutter, op='DIFFERENCE', keep=False):
    m = o.modifiers.new('bool', 'BOOLEAN')
    m.object = cutter
    m.operation = op
    m.solver = 'EXACT'
    if cutter.data.materials and hasattr(m, 'material_mode'):
        m.material_mode = 'TRANSFER'  # as faces do corte herdam o material do cortador
    evaluate(o)
    if not keep:
        bpy.data.objects.remove(cutter, do_unlink=True)
    return o


def duplicate(o):
    d = o.copy()
    d.data = o.data.copy()
    return link(d)


def poly(points):
    """Contorno poligonal para usar em decal()."""
    P = [V((x, z)) for x, z in points]
    P.append(P[0])
    lengths = [(P[i + 1] - P[i]).length for i in range(len(P) - 1)]
    total = sum(lengths)

    def f(t):
        d = t * total
        for i, ln in enumerate(lengths):
            if d <= ln or i == len(lengths) - 1:
                p = P[i].lerp(P[i + 1], d / ln if ln else 0)
                return p.x, p.y
            d -= ln

    return f


def carve(o, n, depth, seed, keep=None, sharp=16):
    """Cortes planos, como lascas de faca em madeira."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    done = tries = 0
    while done < n and tries < n * 8:
        tries += 1
        d = V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        if keep and not keep(d):
            continue
        support = max(v.co.dot(d) for v in bm.verts)
        co = d * (support - depth * (.35 + .65 * rnd.random()))
        res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=d,
                                     clear_outer=True)
        edges = [e for e in res['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.holes_fill(bm, edges=edges)
        done += 1
    bm.to_mesh(o.data)
    bm.free()
    shade(o.data, True, sharp)
    return o


def lumps(o, amp, freq, seed=0):
    me = o.data
    me.update()
    normals = [v.normal.copy() for v in me.vertices]
    off = V((seed * 3.1, seed * 1.7, seed * 5.3))
    for v, n in zip(me.vertices, normals):
        v.co += n * noise.noise(v.co * freq + off) * amp
    me.update()
    return o


# ---------------------------------------------------------------- detalhes sobre superfícies
class Surf:
    def __init__(self, *objs):
        verts, polys = [], []
        for o in objs:
            base = len(verts)
            verts += [v.co.copy() for v in o.data.vertices]
            polys += [[base + i for i in p.vertices] for p in o.data.polygons]
        self.tree = BVHTree.FromPolygons(verts, polys)

    def near(self, p, off=0.0):
        hit, n, _, _ = self.tree.find_nearest(V(p))
        return hit + n * off

    def normal(self, p):
        return self.tree.find_nearest(V(p))[1]

    def front(self, x, z, off=0.0):
        hit, n, _, _ = self.tree.ray_cast(V((x, -8, z)), V((0, 1, 0)))
        if hit is None:
            return self.near((x, -1.5, z), off)
        if n.y > 0:
            n = -n
        return hit + n * off

    def top(self, x, y, off=0.0):
        hit, n, _, _ = self.tree.ray_cast(V((x, y, 12)), V((0, 0, -1)))
        if hit is None:
            return self.near((x, y, 12), off)
        if n.z < 0:
            n = -n
        return hit + n * off


def disc(cx, cz, rx, rz, tilt=0.0):
    c, s = math.cos(tilt), math.sin(tilt)

    def f(t):
        u, v = rx * math.cos(2 * PI * t), rz * math.sin(2 * PI * t)
        return cx + u * c - v * s, cz + u * s + v * c

    return f


def decal(surf, outline, mat, off=.006, name='decal', rings=10, seg=72):
    pts = [outline(j / seg) for j in range(seg)]
    cx, cz = sum(p[0] for p in pts) / seg, sum(p[1] for p in pts) / seg
    grid = [(cx, cz)] + [(cx + (x - cx) * i / rings, cz + (z - cz) * i / rings)
                         for i in range(1, rings + 1) for x, z in pts]
    verts = [surf.front(x, z, off) for x, z in grid]
    faces = [(0, 1 + j, 1 + (j + 1) % seg) for j in range(seg)]
    for i in range(rings - 1):
        a, b = 1 + i * seg, 1 + (i + 1) * seg
        faces += [(a + j, b + j, b + (j + 1) % seg, a + (j + 1) % seg) for j in range(seg)]
    return mesh_obj(name, verts, faces, mat)


def ribbon(surf, path, widths, mat, off=.008, name='ribbon', steps=12, top=False):
    """Pincelada sobre a superfície. path em (x, z), ou (x, y) quando top=True."""
    P = [V((a, 0, b)) for a, b in path]
    widths = [float(w) for w in widths]
    m = len(P) - 1
    N = m * steps
    rows = []
    for i in range(N + 1):
        u = m * i / N
        c = catmull(P, u)
        w = max(.002, catmull(widths, u))
        t = catmull(P, min(m, u + .02)) - catmull(P, max(0, u - .02))
        n = V((-t.z, 0, t.x)).normalized()
        row = []
        for k in range(5):
            q = c + n * (w * (k / 4 - .5))
            row.append(surf.top(q.x, q.z, off) if top else surf.front(q.x, q.z, off))
        rows.append(row)
    verts = [v for r in rows for v in r]
    faces = [(i * 5 + k, i * 5 + k + 1, (i + 1) * 5 + k + 1, (i + 1) * 5 + k)
             for i in range(N) for k in range(4)]
    return mesh_obj(name, verts, faces, mat)


def strands(name, paths, radius, mat, tapers=None, res=3):
    """Vários fios (cabelo, lã, linha, cordão) num só objeto de curva."""
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = radius
    cu.bevel_resolution = res
    cu.use_fill_caps = True
    cu.resolution_u = 10
    for k, pts in enumerate(paths):
        sp = cu.splines.new('BEZIER')
        sp.bezier_points.add(len(pts) - 1)
        taper = tapers[k] if tapers else None
        for i, (p, bp) in enumerate(zip(pts, sp.bezier_points)):
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = 'AUTO'
            if taper:
                bp.radius = taper[i]
    cu.materials.append(mat)
    return link(bpy.data.objects.new(name, cu))


def stitches(surf, guide, mat, spacing=.075, width=.055, r=.0075, off=.01, cross=True):
    """Costura: pontos atravessando (cross) ou acompanhando a linha guia."""
    G = [V(p) for p in guide]
    m = len(G) - 1
    dense = [surf.near(catmull(G, m * i / (m * 40)), 0) for i in range(m * 40 + 1)]
    paths, acc = [], spacing
    for i in range(1, len(dense)):
        acc += (dense[i] - dense[i - 1]).length
        if acc < spacing:
            continue
        acc = 0
        p = dense[i]
        n = surf.normal(p)
        t = (dense[i] - dense[i - 1]).normalized()
        side = t.cross(n).normalized() if cross else t
        w = width if cross else spacing * .6
        a, b = surf.near(p - side * w / 2, off * .4), surf.near(p + side * w / 2, off * .4)
        paths.append([a, surf.near(p, off * 1.6), b])
    return strands('costura', paths, r, mat) if paths else None


def text(body, size, mat, loc, rot=(PI / 2, 0, 0), extrude=.004, jitter=0.0, seed=0, bold=.014):
    """Letreiro feito letra por letra, com o desalinho de pintura à mão."""
    rnd = random.Random(seed)
    letters, x = [], 0.0
    for ch in body:
        if ch == ' ':
            x += size * .34
            continue
        cu = bpy.data.curves.new('letra', 'FONT')
        cu.body = ch
        cu.size = size
        cu.extrude = extrude
        cu.offset = size * bold
        tmp = link(bpy.data.objects.new('letra', cu))
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg), depsgraph=dg)
        bpy.data.objects.remove(tmp, do_unlink=True)
        xs = [v.co.x for v in me.vertices]
        w = max(xs) - min(xs)
        me.transform(Matrix.Translation((-min(xs) - w / 2, -size * .35, 0)))
        me.transform(Matrix.Translation((x + w / 2, rnd.uniform(-1, 1) * jitter * size, 0))
                     @ Matrix.Rotation(rnd.uniform(-1, 1) * jitter * 1.6, 4, 'Z'))
        x += w + size * .09
        letters.append(me)
    M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Translation((-x / 2, 0, 0))
    bm = bmesh.new()
    for me in letters:
        me.transform(M)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    return _from_bm('texto', bm, mat, 30)


# ---------------------------------------------------------------- materiais
def _new(name):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    return m, nt, b


def _set(b, **kw):
    names = {'color': 'Base Color', 'rough': 'Roughness', 'metal': 'Metallic', 'coat': 'Coat Weight',
             'coat_rough': 'Coat Roughness', 'sheen': 'Sheen Weight', 'sheen_rough': 'Sheen Roughness',
             'sss': 'Subsurface Weight', 'sss_scale': 'Subsurface Scale'}
    for k, val in kw.items():
        b.inputs[names[k]].default_value = val


def node(nt, kind, **kw):
    n = nt.nodes.new(kind)
    for k, v in kw.items():
        setattr(n, k, v)
    return n


def _in(nt, socket, value):
    if isinstance(value, bpy.types.NodeSocket):
        nt.links.new(value, socket)
    else:
        socket.default_value = value


def coords(nt, scale=(1, 1, 1)):
    tc = node(nt, 'ShaderNodeTexCoord')
    mp = node(nt, 'ShaderNodeMapping')
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    mp.inputs['Scale'].default_value = scale
    return mp.outputs['Vector']


def noise_fac(nt, scale, stretch=(1, 1, 1), detail=4.0, rough=.6):
    n = node(nt, 'ShaderNodeTexNoise')
    n.inputs['Scale'].default_value = scale
    n.inputs['Detail'].default_value = detail
    n.inputs['Roughness'].default_value = rough
    nt.links.new(coords(nt, stretch), n.inputs['Vector'])
    return n.outputs[0]


def ramp(nt, fac, stops):
    n = node(nt, 'ShaderNodeValToRGB')
    els = n.color_ramp.elements
    while len(els) < len(stops):
        els.new(.5)
    for el, (pos, col) in zip(els, stops):
        el.position = pos
        el.color = col if isinstance(col, tuple) else (col, col, col, 1)
    nt.links.new(fac, n.inputs[0])
    return n.outputs[0]


def mix(nt, fac, a, b):
    n = node(nt, 'ShaderNodeMix', data_type='RGBA')
    _in(nt, n.inputs[0], fac)
    _in(nt, n.inputs[6], a)
    _in(nt, n.inputs[7], b)
    return n.outputs[2]


def calc(nt, op, a, b):
    n = node(nt, 'ShaderNodeMath', operation=op)
    _in(nt, n.inputs[0], a)
    _in(nt, n.inputs[1], b)
    return n.outputs[0]


def bump(nt, bsdf, height, strength=.5, distance=.02, base=None):
    n = node(nt, 'ShaderNodeBump')
    n.inputs['Strength'].default_value = strength
    n.inputs['Distance'].default_value = distance
    nt.links.new(height, n.inputs['Height'])
    if base:
        nt.links.new(base, n.inputs['Normal'])
    nt.links.new(n.outputs['Normal'], bsdf.inputs['Normal'])
    return n.outputs['Normal']


def plain(name, color, rough=.5, **kw):
    m, nt, b = _new(name)
    _set(b, color=hexc(color), rough=rough, **kw)
    return m


def metal(name, color, rough=.28):
    m, nt, b = _new(name)
    _set(b, color=hexc(color), metal=1.0)
    nt.links.new(ramp(nt, noise_fac(nt, 9), [(.35, rough * .7), (.7, rough * 1.6)]), b.inputs['Roughness'])
    return m


def painted_wood(name, paint, chips=1.0, wood='#b9824c', wood_dark='#7d4f2a', rough=.38):
    """Tinta sobre madeira, gasta nas quinas e com marcas de pincel."""
    m, nt, b = _new(name)
    grain = noise_fac(nt, 3.2, (7, 7, .8), detail=6)
    wood_col = ramp(nt, grain, [(.38, hexc(wood_dark)), (.5, hexc(wood)), (.66, hexc('#d6a468'))])
    r, g, bl, _ = hexc(paint)
    tone = ramp(nt, noise_fac(nt, 2.4, detail=5), [(.3, (r * .72, g * .72, bl * .72, 1)),
                                                     (.62, (r, g, bl, 1)),
                                                     (.85, (min(1, r * 1.12), min(1, g * 1.12), min(1, bl * 1.1), 1))])
    geo = node(nt, 'ShaderNodeNewGeometry')
    jitter = calc(nt, 'MULTIPLY', calc(nt, 'SUBTRACT', noise_fac(nt, 11, detail=6), .5), .22)
    edge = ramp(nt, calc(nt, 'ADD', geo.outputs['Pointiness'], jitter), [(.537, 0.0), (.562, 1.0)])
    fleck = ramp(nt, noise_fac(nt, 7.5, detail=9, rough=.72), [(.648, 0.0), (.668, 1.0)])
    worn = calc(nt, 'MULTIPLY', calc(nt, 'MAXIMUM', edge, fleck), chips)
    nt.links.new(mix(nt, worn, tone, wood_col), b.inputs['Base Color'])
    nt.links.new(ramp(nt, noise_fac(nt, 5), [(.3, rough * .8), (.7, rough * 1.35)]), b.inputs['Roughness'])
    strokes = noise_fac(nt, 6, (1.2, 1.2, 7), detail=3)
    height = calc(nt, 'SUBTRACT', calc(nt, 'ADD', strokes, calc(nt, 'MULTIPLY', grain, .35)),
                  calc(nt, 'MULTIPLY', worn, .35))
    bump(nt, b, height, .32, .035)
    _set(b, coat=.18, coat_rough=.25)
    return m


def fabric(name, color, weave=70.0, sheen=.45, mottled=.2, bump_strength=.55, stripes=None):
    m, nt, b = _new(name)
    r, g, bl, _ = hexc(color)
    k = 1 - mottled
    col = ramp(nt, noise_fac(nt, 5.5, detail=7, rough=.7), [(.36, (r * k, g * k, bl * k, 1)), (.64, (r, g, bl, 1))])
    if stripes:
        stripe_color, freq, axis = stripes
        sc = [0, 0, 0]
        sc[axis] = freq
        sep = node(nt, 'ShaderNodeSeparateXYZ')
        nt.links.new(coords(nt, (1, 1, 1)), sep.inputs[0])
        s = calc(nt, 'SINE', calc(nt, 'MULTIPLY', sep.outputs[axis], freq), 0)
        col = mix(nt, calc(nt, 'GREATER_THAN', s, .55), col, hexc(stripe_color))
    nt.links.new(col, b.inputs['Base Color'])
    threads = calc(nt, 'ADD', noise_fac(nt, weave, (1, 1, .16), detail=2),
                   noise_fac(nt, weave, (.16, .16, 1), detail=2))
    n1 = node(nt, 'ShaderNodeBump')
    n1.inputs['Strength'].default_value = .35
    n1.inputs['Distance'].default_value = .045
    nt.links.new(noise_fac(nt, 4.5, detail=3), n1.inputs['Height'])
    bump(nt, b, threads, bump_strength, .018, base=n1.outputs['Normal'])
    _set(b, rough=.92, sheen=sheen, sheen_rough=.5)
    return m


def image_cloth(name, image, scale=1.0, rough=.85, weave=80.0):
    m, nt, b = _new(name)
    tex = node(nt, 'ShaderNodeTexImage', projection='BOX', projection_blend=.25)
    tex.image = image
    nt.links.new(coords(nt, (scale, scale, scale)), tex.inputs['Vector'])
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color'])
    bump(nt, b, noise_fac(nt, weave, detail=2), .45, .015)
    _set(b, rough=rough, sheen=.25)
    return m


def vinyl(name, color, rough=.4, coat=.25, sss=0.0, mottled=.06):
    m, nt, b = _new(name)
    r, g, bl, _ = hexc(color)
    k = 1 - mottled
    nt.links.new(ramp(nt, noise_fac(nt, 2.2), [(.35, (r * k, g * k, bl * k, 1)), (.65, (r, g, bl, 1))]),
                 b.inputs['Base Color'])
    nt.links.new(ramp(nt, noise_fac(nt, 16), [(.35, rough * .85), (.65, rough * 1.15)]), b.inputs['Roughness'])
    bump(nt, b, noise_fac(nt, 120, detail=2), .08, .01)
    _set(b, coat=coat, coat_rough=.16)
    if sss:
        _set(b, sss=sss, sss_scale=.07)
    return m


def chita(name, background, petals, size=1024, n=4, seed=3):
    """Estampa de chita desenhada por código, sem emendas."""
    rnd = random.Random(seed)

    def rgb(h):
        h = h.lstrip('#')
        return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)

    img = np.empty((size, size, 3), np.float32)
    img[:] = rgb(background)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size

    def local(cx, cy, ang):
        dx = (xx - cx + .5) % 1 - .5
        dy = (yy - cy + .5) % 1 - .5
        c, s = math.cos(ang), math.sin(ang)
        return dx * c + dy * s, -dx * s + dy * c

    def paint(mask, col):
        img[mask] = rgb(col)

    cell = 1 / n
    centers = [((i + .5 * (j % 2) + rnd.uniform(-.1, .1)) * cell, (j + rnd.uniform(-.1, .1)) * cell)
               for i in range(n) for j in range(n)]
    for cx, cy in centers:
        for k in range(3):
            a = rnd.uniform(0, 2 * PI)
            u, v = local(cx + math.cos(a) * cell * .42, cy + math.sin(a) * cell * .42, a)
            paint(np.abs(v) < cell * .12 * (1 - (u / (cell * .28)) ** 2), '#1e6b45')
            paint((np.abs(v) < cell * .009) & (np.abs(u) < cell * .2), '#93c46a')
        for _ in range(7):
            u, v = local(cx + rnd.uniform(-.6, .6) * cell, cy + rnd.uniform(-.6, .6) * cell, 0)
            paint(u * u + v * v < (cell * .022) ** 2, '#f6ecd2')
    for i, (cx, cy) in enumerate(centers):
        col = petals[i % len(petals)]
        R = cell * rnd.uniform(.31, .37)
        a0 = rnd.uniform(0, 2 * PI)
        for k in range(6):
            a = a0 + k * PI / 3
            u, v = local(cx + math.cos(a) * R * .56, cy + math.sin(a) * R * .56, a)
            paint((u / (R * .58)) ** 2 + (v / (R * .4)) ** 2 < 1, '#4a1420')
            paint((u / (R * .52)) ** 2 + (v / (R * .33)) ** 2 < 1, col)
            paint((np.abs(v) < R * .025) & (u > -R * .4) & (u < R * .2), '#f6ecd2')
        u, v = local(cx, cy, 0)
        paint(u * u + v * v < (R * .36) ** 2, '#4a1420')
        paint(u * u + v * v < (R * .3) ** 2, '#f2bb2e')
        for k in range(8):
            u, v = local(cx + math.cos(k * PI / 4) * R * .17, cy + math.sin(k * PI / 4) * R * .17, 0)
            paint(u * u + v * v < (R * .045) ** 2, '#8a3b14')
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = img
    image = bpy.data.images.new(name, size, size, alpha=True)
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    return image


# ---------------------------------------------------------------- estúdio
def args():
    extra = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    final = 'final' in extra
    shots = [a for a in extra if a != 'final']
    return final, shots


def studio(final, world='#30343c', world_strength=.35, exposure=0.0):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons['cycles'].preferences
    device = 'CPU'
    for kind in ('OPTIX', 'CUDA'):
        try:
            prefs.compute_device_type = kind
            prefs.get_devices()
            if any(d.type == kind for d in prefs.devices):
                for d in prefs.devices:
                    d.use = d.type == kind
                sc.cycles.device = 'GPU'
                device = kind
                break
        except Exception as error:
            print('GPU', kind, error)
    print('DISPOSITIVO', device)
    sc.cycles.samples = 220 if final else 40
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = (1200, 1500) if final else (640, 800)
    sc.render.image_settings.file_format = 'PNG'
    try:
        sc.view_settings.view_transform = 'Khronos PBR Neutral'
    except TypeError:
        sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = exposure
    w = bpy.data.worlds.new('mundo')
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = hexc(world)
    bg.inputs['Strength'].default_value = world_strength


def aim(o, target):
    o.rotation_euler = (V(target) - o.location).to_track_quat('-Z', 'Y').to_euler()


def light(loc, target, energy, size, color='#ffffff'):
    data = bpy.data.lights.new('luz', 'AREA')
    data.energy = energy
    data.size = size
    data.color = hexc(color)[:3]
    o = link(bpy.data.objects.new('luz', data))
    o.location = loc
    aim(o, target)
    return o


def camera(target, azimuth, elevation, height, lens=85, fstop=1.6):
    """height = altura do enquadramento em unidades da cena."""
    data = bpy.data.cameras.new('camera')
    data.lens = lens
    data.sensor_fit = 'VERTICAL'
    data.sensor_height = 36
    o = link(bpy.data.objects.new('camera', data))
    dist = height / 2 / math.tan(math.atan(18 / lens))
    a, e = math.radians(azimuth), math.radians(elevation)
    t = V(target)
    o.location = t + V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
    aim(o, t)
    if fstop:
        data.dof.use_dof = True
        data.dof.focus_distance = dist - .45
        data.dof.aperture_fstop = fstop
    bpy.context.scene.camera = o
    return o


def sweep(mat, floor_z=0.0, back=3.0, radius=1.6, width=30, height=14):
    profile = [(-14.0, floor_z), (back - radius, floor_z)]
    for i in range(1, 17):
        a = i / 16 * PI / 2
        profile.append((back - radius + math.sin(a) * radius, floor_z + radius - math.cos(a) * radius))
    profile.append((back, floor_z + height))
    n = len(profile)
    verts = [V((x, y, z)) for x in (-width / 2, width / 2) for y, z in profile]
    faces = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
    return mesh_obj('fundo', verts, faces, mat)


def run(name, shots_table):
    """Renderiza os enquadramentos pedidos e salva o arquivo .blend."""
    final, shots = args()
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'renders')
    os.makedirs(out, exist_ok=True)
    for shot, spec in shots_table.items():
        if shots and shot not in shots:
            continue
        cam = camera(*spec)
        suffix = '' if final else '-rascunho'
        bpy.context.scene.render.filepath = os.path.join(out, f'{name}-{shot}{suffix}.png')
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True)
    if final:
        camera(*next(iter(shots_table.values())))
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(out), f'{name}.blend'),
                                    compress=True)
