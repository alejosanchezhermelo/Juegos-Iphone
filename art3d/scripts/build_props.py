"""Custom low-poly props (built from scratch, released CC0 with the project):
wheelbarrow, fence (alambrado), water_tank, bricks, relic_glyptodon, relic_coin, gold_nugget.
Blender space while modelling: Z up, front = +X, metres.
usage: blender -b --python build_props.py [-- name ...]"""
import bpy, bmesh, sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import common as C
import build_vehicles as V
from mathutils import Vector, Matrix, noise

M = C.mat


# ======================================================================== wheelbarrow
def wheelbarrow():
    C.reset()
    V._KMAT.clear()
    green, dark, wood, steel = M('tray_green', '4CB86A'), M('darkgrey'), M('wood'), M('steel')
    # tray: open frustum with thickness, tilted slightly so the front is lower
    bm = bmesh.new()
    top = [(-0.45, -0.33), (0.5, -0.33), (0.5, 0.33), (-0.45, 0.33)]
    bot = [(-0.22, -0.2), (0.22, -0.2), (0.22, 0.2), (-0.22, 0.2)]
    vt = [bm.verts.new((x, y, 0.36)) for x, y in top]
    vb = [bm.verts.new((x, y, 0.0)) for x, y in bot]
    bm.faces.new(list(reversed(vb)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((vb[i], vb[j], vt[j], vt[i]))
    bm.normal_update()
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    C.xform_bm(bm, (0.1, 0, 0.42), (0, math.radians(-6), 0))
    tray = C._new_obj('tray', bm, green)
    rim = []
    for (a, b) in zip(top, top[1:] + top[:1]):
        pa = Matrix.Translation((0.1, 0, 0.42)) @ Matrix.Rotation(math.radians(-6), 4, 'Y') @ Vector((a[0], a[1], 0.37))
        pb = Matrix.Translation((0.1, 0, 0.42)) @ Matrix.Rotation(math.radians(-6), 4, 'Y') @ Vector((b[0], b[1], 0.37))
        rim.append(V.beam('rim', pa, pb, 0.05, 0.04, green, bevel=0.01, ext=0.02))
    parts = [tray] + rim
    for sgn in (1, -1):
        parts.append(V.beam('handle%d' % sgn, (0.62, sgn * 0.12, 0.22), (-0.85, sgn * 0.3, 0.55), 0.05, 0.05, dark, bevel=0.01))
        parts.append(V.beam('grip%d' % sgn, (-0.72, sgn * 0.285, 0.52), (-0.9, sgn * 0.305, 0.565), 0.065, 0.065, M('black'), bevel=0.015))
        parts.append(V.beam('leg%d' % sgn, (-0.25, sgn * 0.2, 0.42), (-0.3, sgn * 0.22, 0.0), 0.04, 0.04, dark, bevel=0.01))
        parts.append(C.box('foot%d' % sgn, (0.14, 0.05, 0.03), (-0.3, sgn * 0.22, 0.015), dark))
        parts.append(V.beam('fork%d' % sgn, (0.62, sgn * 0.07, 0.2), (0.5, sgn * 0.11, 0.36), 0.03, 0.03, dark, bevel=0.0))
    body = C.join(parts, 'body')
    V.kwheel('wheel', 'wheel-default.glb', 0.2, (0.62, 0, 0.2), True)
    load = V.mound('load', (0.78, 0.5, 0.28), (0.12, 0, 0.47))
    load.rotation_euler = (0, math.radians(-6), 0)
    C.parent_keep(load, body)
    V.finish()
    C.export_usdz('wheelbarrow')


# ============================================================================== fence
def fence():
    """'Alambrado olimpico' section: 3 m long (along X), concrete posts at both ends,
    diamond wire mesh. Tile with 3 m spacing."""
    C.reset()
    concrete, wire = M('concrete'), M('wire', '9DA3AE', rough=0.5, cull=False)
    L, H = 3.0, 1.65
    parts = []
    for x in (-L / 2, L / 2):
        parts.append(C.box('post', (0.12, 0.12, H + 0.15), (x, 0, (H + 0.15) / 2), concrete, bevel=0.015))
        parts.append(V.beam('post_top', (x, 0, H + 0.12), (x, -0.32, H + 0.42), 0.09, 0.09, concrete, bevel=0.01))
    for z in (0.08, H - 0.03, H + 0.16, H + 0.27, H + 0.38):
        y = 0 if z < H else -0.32 * (z - H) / 0.3
        parts.append(C.box('wire_h', (L, 0.014, 0.014), (0, y, z), wire))
    # diamond mesh between z0 and z1
    z0, z1, step = 0.08, H - 0.03, 0.22
    hgt = z1 - z0
    n = int((L + hgt) / step) + 1
    for i in range(n):
        x0 = -L / 2 - hgt + i * step
        for sgn in (1, -1):
            # segment from (x0, z0) going up-right (sgn=1) or from (x0 + hgt, z0) up-left, clipped to [-L/2, L/2]
            ax, az = (x0, z0) if sgn == 1 else (x0 + hgt, z0)
            bx, bz = ax + sgn * hgt, z1
            # clip
            def clip(px, pz, qx, qz):
                pts = []
                for t in (0.0, 1.0):
                    pts.append((px + (qx - px) * t, pz + (qz - pz) * t))
                (px, pz), (qx, qz) = pts
                lo, hi = -L / 2, L / 2
                def at(xv):
                    t = (xv - px) / (qx - px)
                    return (xv, pz + (qz - pz) * t)
                if px < lo: px, pz = at(lo)
                if px > hi: px, pz = at(hi)
                if qx < lo: qx, qz = at(lo)
                if qx > hi: qx, qz = at(hi)
                return (px, pz), (qx, qz)
            (px, pz), (qx, qz) = clip(ax, az, bx, bz)
            if abs(qz - pz) < 0.05:
                continue
            parts.append(V.beam('w', (px, 0, pz), (qx, 0, qz), 0.012, 0.012, wire, bevel=0.0))
    C.join(parts, 'fence')
    C.export_usdz('fence')


# ========================================================================== water tank
def water_tank():
    C.reset()
    steel, dark, tank, lid = M('steel'), M('darkgrey'), M('tank_black'), M('tank_lid', '4B4D57')
    parts = []
    H = 3.0
    b, t = 0.75, 0.55       # half spans at base / top
    corners = [(1, 1), (1, -1), (-1, -1), (-1, 1)]
    for sx, sy in corners:
        parts.append(V.beam('leg', (sx * b, sy * b, 0), (sx * t, sy * t, H), 0.09, 0.09, steel, bevel=0.01))
        parts.append(C.box('foot', (0.25, 0.25, 0.08), (sx * b, sy * b, 0.04), M('concrete'), bevel=0.01))
    for i in range(4):
        (ax, ay), (bx, by) = corners[i], corners[(i + 1) % 4]
        for z0, z1 in ((0.3, 1.6), (1.6, 2.9)):
            h0 = b + (t - b) * z0 / H
            h1 = b + (t - b) * z1 / H
            parts.append(V.beam('brace', (ax * h0, ay * h0, z0), (bx * h1, by * h1, z1), 0.04, 0.04, steel, bevel=0.0))
            parts.append(V.beam('brace', (bx * h0, by * h0, z0), (ax * h1, ay * h1, z1), 0.04, 0.04, steel, bevel=0.0))
        for z in (0.3, 1.6):
            hz = b + (t - b) * z / H
            parts.append(V.beam('ring', (ax * hz, ay * hz, z), (bx * hz, by * hz, z), 0.05, 0.05, steel, bevel=0.0))
    parts.append(C.box('platform', (1.5, 1.5, 0.1), (0, 0, H + 0.05), dark, bevel=0.02))
    # ladder on the +X side
    for sy in (0.2, -0.2):
        parts.append(V.beam('ladder_rail', (b + 0.12, sy, 0), (t + 0.12, sy, H + 0.05), 0.04, 0.04, dark, bevel=0.0))
    for k in range(1, 10):
        z = k * 0.3
        xx = b + 0.12 + (t - b) * z / H
        parts.append(C.box('rung', (0.03, 0.4, 0.03), (xx, 0, z), dark))
    # tank (tanque tricapa) with ribs and lid
    TR, TH = 0.62, 1.3
    parts.append(C.cyl('tank', TR, TH, (0, 0, H + 0.1 + TH / 2), material=tank, verts=20, bevel=0.06, seg=2))
    for z in (0.35, 0.75, 1.1):
        parts.append(C.cyl('rib', TR + 0.025, 0.06, (0, 0, H + 0.1 + z), material=tank, verts=20))
    parts.append(C.cyl('shoulder', TR * 0.9, 0.18, (0, 0, H + 0.1 + TH + 0.09), material=tank, verts=20, r2=TR * 0.45))
    parts.append(C.cyl('lid', 0.3, 0.1, (0, 0, H + 0.1 + TH + 0.22), material=lid, verts=16, bevel=0.03))
    parts.append(V.beam('pipe', (0.25, 0.3, H + 0.15), (0.25, 0.3, 0.0), 0.06, 0.06, M('pipe', 'D9D9D9'), bevel=0.0))
    C.join(parts, 'water_tank')
    V.finish()
    C.export_usdz('water_tank')


# ============================================================================== bricks
def bricks():
    """Wooden pallet with a stack of Argentine 'ladrillos huecos' (12x18x33 cm hollow bricks)."""
    C.reset()
    wood, clay, hole = M('pallet_wood', 'C98A55'), M('brick_clay', 'D9673F'), M('brick_hole', '7A3420')
    parts = []
    # pallet 1.0 x 1.0 x 0.14
    for y in (-0.42, 0.0, 0.42):
        parts.append(C.box('block', (1.0, 0.12, 0.08), (0, y, 0.04), wood, bevel=0.01))
    for x in (-0.44, -0.22, 0.0, 0.22, 0.44):
        parts.append(C.box('plank', (0.15, 1.0, 0.025), (x, 0, 0.095), wood, bevel=0.005))
    bl, bw, bh = 0.33, 0.18, 0.12
    nx, ny, nz = 3, 5, 6
    x0, y0 = -bl * nx / 2 + bl / 2, -bw * ny / 2 + bw / 2
    gap = 0.008
    for k in range(nz):
        z = 0.11 + bh / 2 + k * bh
        for i in range(nx):
            for j in range(ny):
                if k == nz - 1 and (i, j) in ((2, 3), (2, 4), (1, 4)):
                    continue       # a few missing on top: reads as a real stack
                x, y = x0 + i * bl, y0 + j * bw
                parts.append(C.box('brick', (bl - gap, bw - gap, bh - gap), (x, y, z), clay))
                # hollow ends (3 tubes) visible on the +X / -X faces of the stack
                for sx, edge in ((1, nx - 1), (-1, 0)):
                    if i == edge:
                        for a in (-0.05, 0.0, 0.05):
                            parts.append(C.box('hole', (0.008, 0.036, 0.07),
                                               (x + sx * (bl - gap) / 2, y + a, z), hole))
    C.join(parts, 'bricks')
    V.finish()
    C.export_usdz('bricks')


# =================================================================== relic: glyptodon
def relic_glyptodon():
    """Fossil glyptodont carapace half-buried: domed shell made of polygonal plates (inset
    faces), front head shield and ringed tail. ~2.3 m long."""
    C.reset()
    bone, bone_dark, spot = M('bone', 'DCC495'), M('bone_dark', '8C6B48'), M('bone_spot', 'C4A673')
    # Goldberg-like dome: dual of an icosphere = hexagon/pentagon plates
    ico = C.sphere('ico_tmp', 1.0, subdiv=3)
    ng = bpy.data.node_groups.new('dual', 'GeometryNodeTree')
    ng.interface.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
    ng.interface.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
    gi, go = ng.nodes.new('NodeGroupInput'), ng.nodes.new('NodeGroupOutput')
    du = ng.nodes.new('GeometryNodeDualMesh')
    ng.links.new(gi.outputs[0], du.inputs[0])
    ng.links.new(du.outputs[0], go.inputs[0])
    mod = ico.modifiers.new('dual', 'NODES')
    mod.node_group = ng
    bpy.context.view_layer.objects.active = ico
    bpy.ops.object.modifier_apply(modifier='dual')
    bm = bmesh.new()
    bm.from_mesh(ico.data)
    bpy.data.objects.remove(ico)
    # keep the upper part (whole plates only)
    kill = [f for f in bm.faces if f.calc_center_median().z < -0.05]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    minz = min(v.co.z for v in bm.verts)
    bnd = [e for e in bm.edges if e.is_boundary]
    for v in {v for e in bnd for v in e.verts}:
        v.co.z = minz
    plates = list(bm.faces)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    for f in bm.faces:
        f.material_index = 2
    res = bmesh.ops.inset_individual(bm, faces=plates, thickness=0.03, depth=0.035, use_even_offset=True)
    random.seed(3)
    for f in plates:
        f.material_index = 1 if random.random() < 0.12 else 0
    for v in bm.verts:
        v.co.z -= minz
    C.xform_bm(bm, (0, 0, 0), (0, 0, 0), (1.15, 0.85, 0.8))
    shell = C._new_obj('shell', bm, [bone, spot, bone_dark])
    parts = [shell]
    # head shield (front, +X)
    parts.append(C.sphere('head', 0.26, (1.22, 0, 0.22), spot, subdiv=1, scale=(1.0, 0.9, 0.7)))
    # tail rings (rear, -X)
    for i in range(4):
        r = 0.2 - i * 0.035
        parts.append(C.cyl('tail%d' % i, r, 0.17, (-1.18 - i * 0.17, 0, 0.18 - i * 0.02), (0, math.pi / 2, 0), bone if i % 2 == 0 else spot, verts=10, bevel=0.02))
    parts.append(C.sphere('tail_club', 0.12, (-1.9, 0, 0.13), spot, subdiv=1))
    # dirt ring around the half-buried fossil
    C.join(parts, 'relic_glyptodon')
    V.finish()
    C.export_usdz('relic_glyptodon')


# ======================================================================== relic: coin
def relic_coin():
    """Old gold coin ('8 escudos' style), 5 cm, lying flat; obverse = cross of shields."""
    C.reset()
    gold, gold_dark = M('coin_gold', 'E8B33A', rough=0.35, metal=0.35), M('coin_gold_dark', 'C08A2A', rough=0.45, metal=0.35)
    D, T = 0.05, 0.004
    parts = [C.cyl('disc', D / 2, T, (0, 0, T / 2), material=gold, verts=24, bevel=0.0008)]
    # cross (Jerusalem-cross like) raised on the top face
    for (sx, sy) in ((0.032, 0.008), (0.008, 0.032)):
        parts.append(C.box('cross', (sx, sy, 0.002), (0, 0, T + 0.001), gold_dark, bevel=0.0005))
    for qx, qy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        parts.append(C.box('dot', (0.006, 0.006, 0.0018), (qx * 0.0105, qy * 0.0105, T + 0.0009), gold_dark, bevel=0.0005))
    # bead ring near the edge
    for k in range(20):
        a = 2 * math.pi * k / 20
        parts.append(C.box('bead', (0.0022, 0.0022, 0.0014), (math.cos(a) * D * 0.41, math.sin(a) * D * 0.41, T + 0.0007), gold_dark))
    C.join(parts, 'relic_coin')
    V.finish()
    C.export_usdz('relic_coin')


# ======================================================================== gold nugget
def gold_nugget():
    C.reset()
    random.seed(7)
    gold = M('nugget_gold', 'F2C230', rough=0.3, metal=0.4)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        n = noise.noise(v.co * 1.7 + Vector((3.1, 1.7, 0.4)))
        v.co *= 1.0 + 0.35 * n + random.uniform(-0.06, 0.06)
    C.xform_bm(bm, (0, 0, 0), (0.3, 0.2, 0.5), (0.035, 0.025, 0.02))
    C._new_obj('gold_nugget', bm, gold)
    V.finish()
    C.export_usdz('gold_nugget')


def dirt_pile():
    """Organic spoil heap (extra, for the pit edge). Origin = centre of its flat base."""
    C.reset()
    V.mound('dirt_pile', (3.6, 2.8, 1.3), (0, 0, 0), seed=7)
    C.export_usdz('dirt_pile')


JOBS = {'wheelbarrow': wheelbarrow, 'dirt_pile': dirt_pile, 'fence': fence, 'water_tank': water_tank, 'bricks': bricks,
        'relic_glyptodon': relic_glyptodon, 'relic_coin': relic_coin, 'gold_nugget': gold_nugget}

if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(JOBS)
    for n in want:
        JOBS[n]()
