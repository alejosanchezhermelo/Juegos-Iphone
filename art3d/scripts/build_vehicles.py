"""Custom low-poly construction vehicles in Kenney style (flat colours, bevelled blocks)
re-using the Kenney Car Kit (CC0) wheels / tractor.
Blender space while modelling: Z up, front = +X, left = +Y, metres.
usage: blender -b --python build_vehicles.py [-- truck machine_excavator ...]"""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C
from mathutils import Vector, Matrix

CAR = C.SRC + '/kenney_car-kit'
M = C.mat


def kwheel(name, glb, radius, loc, left, parent=None):
    """Kenney wheel: hub faces outwards. Node origin = wheel centre (spins around local Y in
    Blender = local Z in the exported Y-up file)."""
    objs = C.import_glb(os.path.join(CAR, glb))
    C.kenney_materials_tidy(objs)
    ob = [o for o in objs if o.type == 'MESH'][0]
    # share one colormap material between all wheels
    m0 = ob.data.materials[0]
    try:
        cached = _KMAT.get('carkit') is not None and _KMAT['carkit'].name in bpy.data.materials
    except ReferenceError:
        cached = False
    if cached:
        ob.data.materials[0] = _KMAT['carkit']
        img = m0.node_tree.nodes['Image Texture'].image if 'Image Texture' in m0.node_tree.nodes else None
        bpy.data.materials.remove(m0)
        if img and img.users == 0:
            bpy.data.images.remove(img)
    else:
        m0.name = 'carkit_colormap'
        _KMAT['carkit'] = m0
    ob.name = name
    ob.data.name = name + '_geo'
    mn, mx = C.bbox([ob])
    s = radius / ((mx.z - mn.z) / 2)
    rz = math.radians(90 if left else -90)
    ob.matrix_world = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Diagonal((s, s, s, 1))
    bpy.context.view_layer.update()
    C.bake_rot_scale([ob])
    if parent:
        C.parent_keep(ob, parent)
    return ob


def mound(name, size, base_center, material=None, seed=1):
    """Organic dirt heap (noisy, smooth-shaded, a few darker clods): origin at the centre of its
    flat base, so scaling the local up axis 0..1 shows the fill level."""
    import bmesh, random
    from mathutils import noise
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    off = Vector((rnd.uniform(0, 50), rnd.uniform(0, 50), rnd.uniform(0, 50)))
    for v in bm.verts:
        n = noise.noise(v.co * 2.2 + off) * 0.16 + noise.noise(v.co * 5.0 + off) * 0.05
        v.co *= 1.0 + n
        z = v.co.z
        v.co.z = max(0.0, z) ** 0.85 if z > 0 else 0.0
        if z <= 0.02:
            v.co.x *= 1.04
            v.co.y *= 1.04
    # scattered darker clods: small rounded lumps half-buried in the surface
    tops = [v.co.copy() for v in bm.verts if v.co.z > 0.12]
    rnd.shuffle(tops)
    for c in tops[:14]:
        r = rnd.uniform(0.05, 0.09)
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        bmesh.ops.translate(bm, vec=c * 0.985, verts=res['verts'])
        for f in {f for v in res['verts'] for f in v.link_faces}:
            f.material_index = 1
    C.xform_bm(bm, (0, 0, 0), (0, 0, 0), (size[0] / 2, size[1] / 2, size[2]))
    ob = C._new_obj(name, bm, [material or M('dirt', '9B6A45'), M('dirt_dark', '7A4F33')])
    C.smooth(ob, math.radians(70))
    ob.location = base_center
    return ob


def tire_wheel(name, radius, width, loc, left, rim_mat=None, lugs=18, parent=None, dual=False):
    """Detailed wheel: rounded tyre with tread lugs, painted rim, hub and bolts. Origin = centre,
    axle along Blender Y; the rim face looks outwards (+Y for left wheels)."""
    import bmesh
    rub, rim, steel = M('rubber', '2E2E34'), rim_mat or M('rim', 'C9CEDB'), M('steel')
    r_in = radius * 0.62
    hw = width / 2
    # tyre profile (radial r, axial y) spun around Y
    prof = [(r_in, -hw), (radius - 0.06 * radius, -hw), (radius, -hw * 0.6), (radius, hw * 0.6),
            (radius - 0.06 * radius, hw), (r_in, hw)]
    bm = bmesh.new()
    vs = [bm.verts.new((r, y, 0)) for r, y in prof]
    es = [bm.edges.new((vs[i], vs[i + 1])) for i in range(len(vs) - 1)]
    bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 1, 0), angle=math.radians(360), steps=28,
                   use_merge=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tyre = C._new_obj(name + '_tyre', bm, rub)
    C.smooth(tyre, math.radians(50))
    parts = [tyre]
    for k in range(lugs):                    # chevron tread lugs
        a = 2 * math.pi * k / lugs
        for side in (-1, 1):
            lug = C.box(name + '_lug', (0.06 * radius * 2.2, width * 0.42, 0.05 * radius + 0.012),
                        (0, side * width * 0.22, 0), rub, bevel=0.008)
            lug.data.transform(Matrix.Rotation(side * math.radians(18), 4, 'Z'))
            lug.data.transform(Matrix.Translation((0, 0, radius + 0.006)))
            lug.data.transform(Matrix.Rotation(a + (math.pi / lugs if side > 0 else 0), 4, 'Y'))
            parts.append(lug)
    sgn = 1 if left else -1
    parts.append(C.cyl(name + '_rim', r_in * 1.02, width * 0.9, (0, -sgn * 0.02 * width, 0), (math.pi / 2, 0, 0), rim,
                       verts=24, bevel=0.02 * radius, seg=2))
    parts.append(C.cyl(name + '_dish', r_in * 0.7, 0.04, (0, sgn * width * 0.44, 0), (math.pi / 2, 0, 0), rim,
                       verts=20, r2=r_in * 0.55))
    parts.append(C.cyl(name + '_hub', r_in * 0.3, 0.12, (0, sgn * width * 0.47, 0), (math.pi / 2, 0, 0), steel,
                       verts=12, bevel=0.01))
    for k in range(6):
        a = 2 * math.pi * k / 6
        parts.append(C.cyl(name + '_bolt', 0.022 * radius / 0.5, 0.05,
                           (math.cos(a) * r_in * 0.42, sgn * width * 0.48, math.sin(a) * r_in * 0.42),
                           (math.pi / 2, 0, 0), steel, verts=6))
    w = C.join(parts, name)
    w.location = loc
    bpy.context.view_layer.update()
    if parent:
        C.parent_keep(w, parent)
    return w


def arch(name, r_in, r_out, width, center, a0, a1, material, steps=10):
    """Curved fender: ring segment around the Y axis from angle a0 to a1 (deg, 0 = +X, 90 = up)."""
    import bmesh
    cx, cy, cz = center
    bm = bmesh.new()
    verts = []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        row = []
        for r in (r_in, r_out):
            for y in (-width / 2, width / 2):
                row.append(bm.verts.new((cx + r * math.cos(a), cy + y, cz + r * math.sin(a))))
        verts.append(row)
    for i in range(steps):
        a, b = verts[i], verts[i + 1]
        # quad ring: (in,-y)(in,+y)(out,-y)(out,+y) = 0,1,2,3
        for q in ((0, 1, 3, 2),):
            pass
        bm.faces.new((a[2], a[3], b[3], b[2]))   # outer
        bm.faces.new((a[0], b[0], b[1], a[1]))   # inner
        bm.faces.new((a[0], a[2], b[2], b[0]))   # side -y
        bm.faces.new((a[1], b[1], b[3], a[3]))   # side +y
    for row in (verts[0], verts[-1]):
        bm.faces.new((row[0], row[1], row[3], row[2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return C._new_obj(name, bm, material)


_KMAT = {}


def piston(name, p0, p1, r, material, parent=None):
    """Cylinder between two points (hydraulic ram)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    rot = d.to_track_quat('Z', 'Y').to_euler()
    return C.cyl(name, r, d.length, loc=(p0 + p1) / 2, rot=rot, material=material, verts=12, parent=parent)


def ram(name, p0, p1, r, body_mat=None, rod_mat=None):
    """Hydraulic cylinder: barrel (60 %) + chrome rod + end eyes."""
    p0, p1 = Vector(p0), Vector(p1)
    m = p0.lerp(p1, 0.6)
    return [piston(name + '_barrel', p0, m, r, body_mat or M('darkgrey')),
            piston(name + '_rod', m, p1, r * 0.55, rod_mat or M('chrome', 'E6E9EF')),
            C.sphere(name + '_eye0', r * 1.1, tuple(p0), M('darkgrey'), subdiv=1),
            C.sphere(name + '_eye1', r * 0.9, tuple(p1), M('darkgrey'), subdiv=1)]


def beam(name, p0, p1, w, h, material, bevel=0.05, ext=0.0, parent=None, seg=1):
    """Bevelled box from p0 to p1 (w = size across Y, h = thickness), extended by `ext` at both ends."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    q = d.to_track_quat('X', 'Z')
    bm = C.bm_box((d.length + 2 * ext, w, h), (0, 0, 0), bevel, seg)
    C.xform_bm(bm, (0, 0, 0))
    import bmesh
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4(), verts=bm.verts)
    return C._new_obj(name, bm, material, parent)


def finish(center_objs=None):
    """Put base at z=0 and centre (optionally on a subset), keep pivots."""
    allobjs = [o for o in bpy.context.scene.objects]
    ref = center_objs or allobjs
    mn, mx = C.bbox(ref)
    off = Vector((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, 0))
    mn2, _ = C.bbox(allobjs)
    off.z = -mn2.z
    for o in C.top_level(allobjs):
        o.matrix_world = Matrix.Translation(off) @ o.matrix_world
    bpy.context.view_layer.update()


# =============================================================================== truck
def truck():
    C.reset()
    _KMAT.clear()
    yellow, orange, dark, grey = M('yellow'), M('orange'), M('darkgrey'), M('grey')
    black, glass, red, chrome = M('black'), M('glass', 'A9C9F0'), M('red'), M('chrome', 'E6E9EF')
    light, amber = M('headlight', 'FFF6D0'), M('amber', 'FFA62B', rough=0.25)
    R, WW = 0.55, 0.5
    FX = 3.2                       # cab front face x
    parts = [
        # frame rails + cross members
        C.box('rail_l', (6.2, 0.18, 0.32), (-0.1, 0.45, 0.8), dark, bevel=0.03),
        C.box('rail_r', (6.2, 0.18, 0.32), (-0.1, -0.45, 0.8), dark, bevel=0.03),
        C.box('cross', (5.8, 0.9, 0.12), (-0.1, 0, 0.72), dark),
        # front bumper with rounded ends, fog lights, tow hook
        C.box('bumper', (0.32, 2.4, 0.36), (FX + 0.02, 0, 0.62), M('bumper', '5A5E6E'), bevel=0.1, seg=3),
        C.cyl('fog_l', 0.07, 0.06, (FX + 0.19, 0.8, 0.64), (0, math.pi / 2, 0), light, verts=12),
        C.cyl('fog_r', 0.07, 0.06, (FX + 0.19, -0.8, 0.64), (0, math.pi / 2, 0), light, verts=12),
        C.box('hook', (0.12, 0.2, 0.1), (FX + 0.2, 0, 0.55), black, bevel=0.02),
        # cab-over cab, rounded
        C.box('cab', (1.8, 2.4, 1.9), (FX - 0.9, 0, 2.15), yellow, bevel=0.2, seg=3),
        C.box('cab_roof', (1.5, 2.1, 0.18), (FX - 1.0, 0, 3.15), yellow, bevel=0.08, seg=3),
        C.box('visor', (0.3, 2.2, 0.06), (FX + 0.05, 0, 3.0), dark, bevel=0.02, seg=2),
        C.box('windshield', (0.05, 2.05, 0.8), (FX + 0.005, 0, 2.55), glass, bevel=0.04, seg=2),
        C.box('ws_frame', (0.04, 2.15, 0.06), (FX + 0.01, 0, 2.15), dark),
        C.box('wiper_l', (0.03, 0.7, 0.03), (FX + 0.035, 0.45, 2.2), black),
        C.box('wiper_r', (0.03, 0.7, 0.03), (FX + 0.035, -0.35, 2.2), black),
        C.box('win_l', (0.95, 0.05, 0.65), (FX - 0.75, 1.2, 2.55), glass, bevel=0.04, seg=2),
        C.box('win_r', (0.95, 0.05, 0.65), (FX - 0.75, -1.2, 2.55), glass, bevel=0.04, seg=2),
        # door seams + handles
        C.box('door_l', (0.03, 0.02, 1.35), (FX - 1.32, 1.205, 1.85), dark),
        C.box('door_r', (0.03, 0.02, 1.35), (FX - 1.32, -1.205, 1.85), dark),
        C.box('handle_l', (0.2, 0.04, 0.05), (FX - 1.15, 1.215, 2.05), chrome, bevel=0.015),
        C.box('handle_r', (0.2, 0.04, 0.05), (FX - 1.15, -1.215, 2.05), chrome, bevel=0.015),
        # grille with slats + badge + headlights / indicators
        C.box('grille', (0.06, 1.45, 0.6), (FX + 0.0, 0, 1.6), dark, bevel=0.03, seg=2),
        C.box('badge', (0.04, 0.3, 0.1), (FX + 0.04, 0, 1.98), chrome, bevel=0.02),
        C.box('stripe', (0.04, 2.3, 0.07), (FX + 0.0, 0, 2.08), M('orange'), bevel=0.015),
    ]
    for i in range(5):
        parts.append(C.box('slat', (0.05, 1.35, 0.04), (FX + 0.035, 0, 1.38 + i * 0.11), chrome))
    for sgn in (1, -1):
        parts += [
            C.box('lamp_frame', (0.05, 0.42, 0.26), (FX + 0.0, sgn * 0.92, 1.55), dark, bevel=0.04, seg=2),
            C.cyl('lamp', 0.1, 0.06, (FX + 0.03, sgn * 0.98, 1.55), (0, math.pi / 2, 0), light, verts=14),
            C.cyl('lamp2', 0.07, 0.06, (FX + 0.03, sgn * 0.8, 1.55), (0, math.pi / 2, 0), light, verts=12),
            C.box('indicator', (0.05, 0.08, 0.14), (FX + 0.02, sgn * 1.18, 1.55), amber, bevel=0.02),
            # curved front fender + mud flap
            arch('fender', R + 0.06, R + 0.16, 0.55, (2.15, sgn * 1.0, R), 0, 180, dark),
            C.box('flap', (0.04, 0.5, 0.35), (1.45, sgn * 1.0, 0.36), black),
            # cab steps (2) + grab handle
            C.box('step1', (0.45, 0.22, 0.06), (FX - 0.6, sgn * 1.12, 0.6), grey, bevel=0.02, seg=2),
            C.box('step2', (0.45, 0.22, 0.06), (FX - 0.6, sgn * 1.12, 0.95), grey, bevel=0.02, seg=2),
            C.box('step_side', (0.04, 0.2, 0.5), (FX - 0.84, sgn * 1.12, 0.8), dark),
            C.cyl('grab', 0.025, 0.8, (FX - 1.42, sgn * 1.24, 2.1), material=chrome, verts=8),
            # mirrors on arms
            C.box('mirror', (0.08, 0.16, 0.45), (FX + 0.05, sgn * 1.5, 2.5), dark, bevel=0.03, seg=2),
            C.box('mirror_glass', (0.02, 0.12, 0.38), (FX + 0.0, sgn * 1.5, 2.5), chrome),
            beam('mirror_arm', (FX - 0.2, sgn * 1.2, 2.75), (FX + 0.05, sgn * 1.5, 2.7), 0.04, 0.04, dark, bevel=0.0),
            beam('mirror_arm2', (FX - 0.2, sgn * 1.2, 2.25), (FX + 0.05, sgn * 1.5, 2.3), 0.04, 0.04, dark, bevel=0.0),
            # rear mudguard over the tandem, rear mud flaps, tail lights
            arch('guard_a', R + 0.06, R + 0.14, 0.55, (-1.2, sgn * 1.0, R), 20, 160, dark),
            arch('guard_b', R + 0.06, R + 0.14, 0.55, (-2.38, sgn * 1.0, R), 20, 160, dark),
            C.box('guard_mid', (0.7, 0.55, 0.08), (-1.79, sgn * 1.0, R + 0.62), dark, bevel=0.02),
            C.box('flap_r', (0.04, 0.5, 0.4), (-3.0, sgn * 1.0, 0.4), black),
            C.box('tail', (0.06, 0.3, 0.16), (-3.27, sgn * 0.85, 0.68), red, bevel=0.02),
            C.box('tail_amber', (0.06, 0.12, 0.16), (-3.27, sgn * 0.6, 0.68), amber, bevel=0.02),
        ]
    parts += [
        C.cyl('beacon_base', 0.13, 0.05, (FX - 1.0, 0, 3.27), material=dark, verts=12),
        C.cyl('beacon', 0.1, 0.16, (FX - 1.0, 0, 3.37), material=M('beacon', 'FF9A2E', rough=0.2), verts=12, r2=0.08),
        C.cyl('horn', 0.04, 0.4, (FX - 0.7, 0.6, 3.27), (0, math.pi / 2, 0), chrome, verts=8),
        # exhaust stack behind the cab, fuel tank + air tank on the frame, battery box
        C.cyl('exhaust', 0.08, 1.9, (FX - 1.92, -0.95, 2.2), material=chrome, verts=12),
        C.cyl('exhaust_cap', 0.1, 0.12, (FX - 1.92, -0.95, 3.18), material=dark, verts=12),
        C.cyl('fuel', 0.27, 0.9, (0.75, 0.82, 0.78), (0, math.pi / 2, 0), M('steel'), verts=16, bevel=0.04, seg=2),
        C.cyl('air', 0.13, 0.7, (0.75, -0.75, 0.72), (0, math.pi / 2, 0), grey, verts=12, bevel=0.02),
        C.box('battery', (0.55, 0.32, 0.35), (-0.05, -0.8, 0.8), black, bevel=0.03, seg=2),
        C.box('rear_bar', (0.12, 2.2, 0.16), (-3.2, 0, 0.6), dark, bevel=0.03),
        # tipping ram (telescopic) between cab and bed
    ] + ram('tip_ram', (1.15, 0, 0.9), (1.15, 0, 1.6), 0.13)
    C.join(parts, 'chassis')

    # ---- dump bed (pivot = rear hinge) -----------------------------------
    hinge = Vector((-3.05, 0, 1.12))
    L0, L1 = -3.2, 1.25
    W, H, FZ = 2.5, 1.25, 1.12
    t = 0.1
    od = M('orange_dark', 'E8662F')
    bparts = [
        C.box('bed_floor', (L1 - L0, W, 0.16), ((L0 + L1) / 2, 0, FZ + 0.08), orange, bevel=0.05, seg=2),
        C.box('bed_side_l', (L1 - L0, t, H), ((L0 + L1) / 2, W / 2 - t / 2, FZ + H / 2 + 0.08), orange, bevel=0.04, seg=2),
        C.box('bed_side_r', (L1 - L0, t, H), ((L0 + L1) / 2, -W / 2 + t / 2, FZ + H / 2 + 0.08), orange, bevel=0.04, seg=2),
        C.box('bed_front', (t * 1.5, W, H + 0.35), (L1 - 0.07, 0, FZ + (H + 0.35) / 2 + 0.08), orange, bevel=0.05, seg=2),
        C.box('bed_canopy', (0.6, W, 0.1), (L1 + 0.22, 0, FZ + H + 0.38), orange, bevel=0.04, seg=2),
        C.box('tailgate', (t * 1.4, W - 0.05, H - 0.05), (L0 + 0.06, 0, FZ + H / 2 + 0.1), od, bevel=0.04, seg=2),
        C.box('long_l', (L1 - L0, 0.14, 0.16), ((L0 + L1) / 2, 0.55, FZ - 0.04), dark, bevel=0.02),
        C.box('long_r', (L1 - L0, 0.14, 0.16), ((L0 + L1) / 2, -0.55, FZ - 0.04), dark, bevel=0.02),
    ]
    for sgn in (1, -1):
        bparts.append(C.box('rim', (L1 - L0 + 0.05, 0.18, 0.12), ((L0 + L1) / 2, sgn * (W / 2 - 0.02), FZ + H + 0.08),
                            yellow, bevel=0.04, seg=2))
        bparts.append(C.box('mid_rail', (L1 - L0 - 0.1, 0.06, 0.1), ((L0 + L1) / 2, sgn * (W / 2 + 0.02), FZ + 0.55),
                            yellow, bevel=0.02))
        for i, x in enumerate((-2.55, -1.6, -0.65, 0.3)):
            bparts.append(C.box('rib', (0.1, 0.06, H - 0.1), (x, sgn * (W / 2 + 0.02), FZ + H / 2 + 0.06), yellow, bevel=0.015))
        bparts.append(C.cyl('hinge_pin', 0.07, 0.2, (L0 + 0.08, sgn * (W / 2 - 0.15), FZ + H + 0.02),
                            (math.pi / 2, 0, 0), M('steel'), verts=10))
        bparts.append(C.box('latch', (0.08, 0.08, 0.25), (L0 + 0.0, sgn * (W / 2 - 0.25), FZ + 0.25), dark, bevel=0.02))
    bed = C.join(bparts, 'dump_bed')
    C.set_origin(bed, hinge)
    load = mound('dump_load', (L1 - L0 - 0.3, W - 0.3, H * 0.95), ((L0 + L1) / 2 - 0.05, 0, FZ + 0.16))
    C.parent_keep(load, bed)

    # ---- wheels -----------------------------------------------------------
    for nm, x in (('front', 2.15), ('rear1', -1.2), ('rear2', -2.38)):
        tire_wheel('wheel_%s_left' % nm, R, WW, (x, 1.0, R), True, rim_mat=M('rim', 'D8DCE6'))
        tire_wheel('wheel_%s_right' % nm, R, WW, (x, -1.0, R), False, rim_mat=M('rim', 'D8DCE6'))
    finish()
    C.export_usdz('truck')


# =========================================================================== excavator
def stadium(name, length, height, width, y, material, z0=0.0, seg=6):
    """Track block: side profile = rectangle with half-circle ends, extruded along Y."""
    r = height / 2
    pts = []
    cx = length / 2 - r
    for i in range(seg + 1):                       # front half circle (bottom -> top)
        a = -math.pi / 2 + math.pi * i / seg
        pts.append((cx + r * math.cos(a), z0 + r + r * math.sin(a)))
    for i in range(seg + 1):                       # rear half circle (top -> bottom)
        a = math.pi / 2 + math.pi * i / seg
        pts.append((-cx + r * math.cos(a), z0 + r + r * math.sin(a)))
    return C.poly_prism(name, pts, width, axis='Y', center=y, material=material, bevel=0.03)


def bucket_shape(name, origin, width, depth, material, flip=False, teeth=True):
    """Excavator-style bucket in the XZ plane. origin = hinge. Opening faces -X (towards the
    machine) unless flip. Returns one joined object with origin at the hinge."""
    ox, oy, oz = origin
    sx = -1 if flip else 1
    prof = [(0.0, 0.0), (0.3, 0.02), (0.62, -0.18), (0.78, -0.5), (0.68, -0.85), (0.38, -1.02), (-0.18, -1.08)]
    prof = [(x * depth, z * depth) for x, z in prof]
    parts = []
    for side in (-1, 1):
        parts.append(C.poly_prism(name + '_side%d' % side, [(ox + sx * x, oz + z) for x, z in prof] + [(ox + sx * -0.05 * depth, oz - 0.1 * depth)],
                                  0.06, axis='Y', center=oy + side * (width / 2 - 0.03), material=material))
    for i in range(len(prof) - 1):
        a, b = prof[i], prof[i + 1]
        parts.append(beam(name + '_plate%d' % i, (ox + sx * a[0], oy, oz + a[1]), (ox + sx * b[0], oy, oz + b[1]),
                          width, 0.07, material, bevel=0.0, ext=0.03))
    if teeth:
        tip = prof[-1]
        for k in range(4):
            yy = oy - width / 2 + width * (k + 0.5) / 4
            parts.append(C.box(name + '_tooth%d' % k, (0.18 * depth, 0.1, 0.07),
                               (ox + sx * (tip[0] - 0.08 * depth), yy, oz + tip[1] - 0.01), M('steel'), bevel=0.01))
    ob = C.join(parts, name)
    C.set_origin(ob, origin)
    return ob


def track_shoes(name, length, height, width, y, material, pitch=0.21, z0=0.0):
    """Grouser shoes laid around a stadium-shaped track (side profile in XZ)."""
    r = height / 2
    cx = length / 2 - r
    straight = 2 * cx
    per = 2 * straight + 2 * math.pi * r
    n = int(per / pitch)
    parts = []
    for k in range(n):
        s = per * k / n
        if s < straight:                                   # bottom run, rear -> front
            x, z, a = -cx + s, z0, 0.0
        elif s < straight + math.pi * r:                   # front curve
            t = (s - straight) / r
            a = t
            x, z = cx + r * math.sin(t), z0 + r - r * math.cos(t)
        elif s < 2 * straight + math.pi * r:               # top run, front -> rear
            x, z, a = cx - (s - straight - math.pi * r), z0 + height, math.pi
        else:                                              # rear curve
            t = (s - 2 * straight - math.pi * r) / r
            a = math.pi + t
            x, z = -cx - r * math.sin(t), z0 + r + r * math.cos(t)
        sh = C.box(name, (pitch * 0.82, width + 0.04, 0.06), (0, 0, -0.02), material, bevel=0.0)
        sh.data.transform(Matrix.Rotation(-a, 4, 'Y'))
        sh.location = (x, y, z)
        parts.append(sh)
    return parts


def machine_excavator():
    C.reset()
    _KMAT.clear()
    yellow, dark, grey, steel = M('yellow'), M('dark'), M('darkgrey'), M('steel')
    glass, black, chrome = M('glass', 'A9C9F0'), M('black'), M('chrome', 'E6E9EF')
    light = M('headlight', 'FFF6D0')
    # ---- undercarriage (static) --------------------------------------
    parts = []
    TL, TH, TW = 3.8, 0.8, 0.6
    for side, y in (('l', 1.0), ('r', -1.0)):
        sgn = 1 if y > 0 else -1
        parts.append(stadium('track_' + side, TL - 0.1, TH - 0.08, TW - 0.06, y, grey, z0=0.04, seg=8))
        parts += track_shoes('shoe_' + side, TL, TH, TW, y, black)
        parts.append(C.box('frame_' + side, (TL - 0.9, 0.2, 0.3), (0, y - sgn * 0.38, 0.45), dark, bevel=0.05, seg=2))
        for i in range(5):
            x = -1.15 + i * 0.575
            parts.append(C.cyl('roller', 0.13, TW + 0.02, (x, y, 0.2), (math.pi / 2, 0, 0), steel, verts=12, bevel=0.02))
        for i in (-0.6, 0.6):
            parts.append(C.cyl('carrier', 0.08, TW * 0.6, (i, y, TH - 0.06), (math.pi / 2, 0, 0), steel, verts=10))
        # idler (front) and drive sprocket with teeth (rear)
        parts.append(C.cyl('idler', 0.3, TW + 0.04, (1.5, y, 0.4), (math.pi / 2, 0, 0), steel, verts=16, bevel=0.03, seg=2))
        parts.append(C.cyl('idler_hub', 0.13, TW + 0.12, (1.5, y, 0.4), (math.pi / 2, 0, 0), dark, verts=10))
        parts.append(C.cyl('sprocket', 0.31, TW * 0.5, (-1.5, y, 0.4), (math.pi / 2, 0, 0), dark, verts=16, bevel=0.02))
        parts.append(C.cyl('motor', 0.2, TW * 0.4, (-1.5, y - sgn * 0.4, 0.4), (math.pi / 2, 0, 0), grey, verts=12, bevel=0.03))
        for k in range(10):
            ang = 2 * math.pi * k / 10
            parts.append(C.box('tooth', (0.08, TW * 0.5, 0.08), (-1.5 + 0.33 * math.cos(ang), y, 0.4 + 0.33 * math.sin(ang)), dark))
    parts.append(C.box('carbody', (2.4, 1.6, 0.4), (0, 0, 0.55), dark, bevel=0.1, seg=2))
    parts.append(C.cyl('turntable', 0.95, 0.2, (0, 0, 0.85), material=grey, verts=24, bevel=0.03))
    parts.append(C.cyl('slew_ring', 1.0, 0.06, (0, 0, 0.94), material=steel, verts=24))
    under = C.join(parts, 'undercarriage')

    # ---- upper structure (pivot on the slewing ring) -----------------
    P = Vector((0, 0, 0.97))
    up = [
        C.box('deck', (3.0, 2.5, 0.8), (-0.35, 0, 1.4), yellow, bevel=0.15, seg=3),
        C.box('skirt', (3.05, 2.55, 0.1), (-0.35, 0, 1.03), dark, bevel=0.04, seg=2),
        C.box('counterweight', (0.8, 2.5, 1.0), (-1.95, 0, 1.5), dark, bevel=0.32, seg=4),
        C.box('hood', (1.55, 1.4, 0.4), (-0.95, -0.55, 1.98), yellow, bevel=0.14, seg=3),
        C.box('tank', (0.8, 0.75, 0.35), (0.15, -0.8, 1.98), yellow, bevel=0.1, seg=3),
        C.cyl('tank_cap', 0.08, 0.06, (0.15, -0.95, 2.17), material=dark, verts=10),
        # cab: rounded shell + glazing + pillars + door + wiper + roof lamps
        C.box('cab', (1.4, 1.05, 1.4), (0.5, 0.7, 2.5), yellow, bevel=0.14, seg=3),
        C.box('cab_roof', (1.48, 1.12, 0.12), (0.5, 0.7, 3.22), yellow, bevel=0.06, seg=3),
        C.box('cab_front', (0.05, 0.85, 1.05), (1.205, 0.7, 2.6), glass, bevel=0.03, seg=2),
        C.box('cab_side_l', (1.05, 0.05, 0.85), (0.45, 1.225, 2.65), glass, bevel=0.03, seg=2),
        C.box('cab_side_r', (0.9, 0.05, 0.85), (0.5, 0.175, 2.65), glass, bevel=0.03, seg=2),
        C.box('door_frame', (0.05, 0.03, 1.2), (0.05, 1.235, 2.45), dark),
        C.box('door_handle', (0.15, 0.04, 0.04), (0.15, 1.245, 2.3), chrome, bevel=0.01),
        C.box('wiper', (0.03, 0.03, 0.6), (1.235, 0.9, 2.55), black),
        C.box('guard_front', (0.04, 0.9, 0.04), (1.25, 0.7, 2.25), dark),
        C.box('guard_front2', (0.04, 0.9, 0.04), (1.25, 0.7, 2.95), dark),
        C.cyl('roof_lamp_l', 0.07, 0.08, (1.18, 1.05, 3.3), (0, math.pi / 2, 0), light, verts=10),
        C.cyl('roof_lamp_r', 0.07, 0.08, (1.18, 0.35, 3.3), (0, math.pi / 2, 0), light, verts=10),
        C.box('mirror', (0.06, 0.18, 0.28), (1.25, 1.35, 2.75), dark, bevel=0.03, seg=2),
        beam('mirror_arm', (1.0, 1.22, 2.95), (1.25, 1.35, 2.85), 0.03, 0.03, dark, bevel=0.0),
        # engine grille slats on the hood side + exhaust
        C.cyl('exhaust', 0.07, 0.7, (-1.3, -0.9, 2.45), material=chrome, verts=12),
        C.cyl('exhaust_cap', 0.09, 0.08, (-1.3, -0.9, 2.82), material=dark, verts=12),
        C.cyl('beacon', 0.1, 0.14, (0.3, 0.7, 3.35), material=M('beacon', 'FF9A2E', rough=0.2), verts=12, r2=0.08),
        # step + boom mount
        C.box('step', (0.45, 0.3, 0.06), (0.6, 1.35, 1.15), grey, bevel=0.02, seg=2),
        C.box('boom_mount', (0.6, 0.8, 0.5), (1.0, -0.25, 1.95), dark, bevel=0.08, seg=2),
    ]
    for i in range(5):
        up.append(C.box('louvre', (0.9, 0.03, 0.04), (-0.95, -1.255, 1.25 + i * 0.1), dark))
    # handrails along the right side of the hood
    for x in (-1.65, -0.95, -0.25):
        up.append(C.cyl('rail_post', 0.025, 0.42, (x, -1.17, 2.38), material=yellow, verts=8))
    up.append(C.cyl('rail', 0.03, 1.5, (-0.95, -1.17, 2.6), (0, math.pi / 2, 0), yellow, verts=8))
    for x in (-1.6, -0.3):
        up.append(C.cyl('grab_l', 0.025, 0.4, (x, 1.17, 2.0), material=yellow, verts=8))
    up.append(C.cyl('grab_lt', 0.03, 1.35, (-0.95, 1.17, 2.2), (0, math.pi / 2, 0), yellow, verts=8))
    upper = C.join(up, 'upper')
    C.set_origin(upper, P)

    # ---- boom ("arm"), stick, bucket --------------------------------
    y = -0.25
    B0, BE, B1 = Vector((1.05, y, 2.05)), Vector((2.5, y, 3.55)), Vector((3.95, y, 3.1))
    arm = C.join([beam('boom_a', B0, BE, 0.5, 0.55, yellow, bevel=0.1, ext=0.2, seg=2),
                  beam('boom_b', BE, B1, 0.46, 0.5, yellow, bevel=0.1, ext=0.15, seg=2),
                  C.box('boom_web', (0.5, 0.52, 0.35), tuple(BE), yellow, bevel=0.1, seg=2),
                  C.cyl('boom_lamp', 0.08, 0.1, (2.4, y + 0.3, 3.55), (0, math.pi / 2, 0), light, verts=10),
                  C.box('boom_lamp_b', (0.08, 0.12, 0.18), (2.32, y + 0.3, 3.55), dark, bevel=0.02),
                  beam('hose', (1.3, y + 0.17, 2.4), (2.5, y + 0.17, 3.85), 0.05, 0.05, black, bevel=0.0),
                  beam('hose2', (2.5, y + 0.17, 3.85), (3.9, y + 0.17, 3.42), 0.05, 0.05, black, bevel=0.0),
                  C.cyl('pin_b1', 0.12, 0.62, tuple(B1), (math.pi / 2, 0, 0), steel, verts=12)]
                 + ram('boom_ram_l', (1.45, y + 0.33, 1.55), (2.45, y + 0.33, 3.45), 0.11)
                 + ram('boom_ram_r', (1.45, y - 0.33, 1.55), (2.45, y - 0.33, 3.45), 0.11)
                 + ram('stick_ram', (2.4, y, 3.95), (3.95, y, 3.65), 0.1)[:3], 'arm')
    C.set_origin(arm, B0)
    S1 = Vector((4.35, y, 1.25))
    stick = C.join([beam('stick_beam', B1 + Vector((0, 0, 0.45)), S1, 0.38, 0.42, yellow, bevel=0.08, ext=0.12, seg=2),
                    C.sphere('stick_eye', 0.09, (3.95, y, 3.65), grey, subdiv=1),
                    C.cyl('pin_s1', 0.1, 0.52, tuple(S1), (math.pi / 2, 0, 0), steel, verts=12),
                    beam('link', (4.45, y, 1.75), (4.6, y, 1.35), 0.3, 0.08, dark, bevel=0.02)]
                   + ram('bucket_ram', (4.05, y, 2.95), (4.45, y, 1.75), 0.08), 'stick')
    C.set_origin(stick, B1)
    bucket = bucket_shape('bucket', tuple(S1), 1.0, 0.95, dark)
    C.parent_keep(stick, arm)
    C.parent_keep(bucket, stick)
    C.parent_keep(arm, upper)
    finish([under])
    C.export_usdz('machine_excavator')


# ============================================================================ backhoe
def machine_backhoe():
    C.reset()
    _KMAT.clear()
    objs = C.import_glb(os.path.join(CAR, 'tractor-shovel.glb'))
    C.replace_colormap(objs, os.path.join(CAR, 'Textures', 'colormap_backhoe.png'))
    C.kenney_materials_tidy(objs)
    ren = {'wheel-back-left': 'wheel_rear_left', 'wheel-back-right': 'wheel_rear_right',
           'wheel-front-left': 'wheel_front_left', 'wheel-front-right': 'wheel_front_right',
           'body': 'body', 'shovel': 'loader'}
    for o in objs:
        if o.name in ren:
            o.name = ren[o.name]
            o.data.name = o.name + '_geo'
    C.rotate_all(objs, math.radians(90))
    C.normalize(objs, 4.3, axis='len')        # tractor + front loader 4.3 m
    mn, mx = C.bbox(objs)
    body = bpy.data.objects['body']
    yellow, dark, grey, steel = M('yellow'), M('dark'), M('darkgrey'), M('steel')
    rx = mn.x                                  # rear end of tractor
    y = 0.0
    # rear frame, stabilisers, seat-side swing post
    frame = [C.box('rear_frame', (0.45, 2.0, 0.35), (rx - 0.1, 0, 0.95), dark, bevel=0.05),
             C.box('swing_post', (0.35, 0.5, 0.9), (rx - 0.4, y, 1.2), dark, bevel=0.05)]
    for sgn in (1, -1):
        frame.append(beam('stab_%d' % sgn, (rx - 0.15, sgn * 0.85, 1.0), (rx - 0.35, sgn * 1.25, 0.1), 0.18, 0.2, yellow))
        frame.append(C.box('stab_pad_%d' % sgn, (0.4, 0.35, 0.06), (rx - 0.37, sgn * 1.27, 0.05), dark, bevel=0.02))
    rear = C.join(frame, 'rear_frame')
    C.parent_keep(rear, body)
    B0 = Vector((rx - 0.5, y, 1.4))
    BE = Vector((rx - 1.25, y, 2.45))
    B1 = Vector((rx - 2.15, y, 2.3))
    arm = C.join([beam('boom_a', B0, BE, 0.4, 0.46, yellow, bevel=0.08, ext=0.18, seg=2),
                  beam('boom_b', BE, B1, 0.38, 0.42, yellow, bevel=0.08, ext=0.14, seg=2),
                  ] + ram('boom_ram_l', (rx - 0.55, y + 0.3, 1.0), (rx - 1.2, y + 0.3, 2.35), 0.09)
                 + ram('boom_ram_r', (rx - 0.55, y - 0.3, 1.0), (rx - 1.2, y - 0.3, 2.35), 0.09)
                 + ram('stick_ram', (rx - 1.1, y, 2.8), (rx - 2.15, y, 2.72), 0.08)[:3], 'arm')
    C.set_origin(arm, B0)
    S1 = Vector((rx - 2.5, y, 0.75))
    stick = C.join([beam('stick_beam', B1 + Vector((0.05, 0, 0.4)), S1, 0.32, 0.36, yellow, bevel=0.07, ext=0.1, seg=2),
                    C.sphere('stick_eye', 0.07, (rx - 2.15, y, 2.72), grey, subdiv=1)]
                   + ram('bucket_ram', (rx - 2.2, y - 0.0, 2.2), (rx - 2.6, y, 1.15), 0.065), 'stick')
    C.set_origin(stick, B1)
    bucket = bucket_shape('bucket', tuple(S1), 0.75, 0.7, dark, flip=True)
    C.parent_keep(stick, arm)
    C.parent_keep(bucket, stick)
    C.parent_keep(arm, body)
    finish([o for o in bpy.context.scene.objects if o.name in ('body', 'loader') or o.name.startswith('wheel')])
    C.export_usdz('machine_backhoe')


# ========================================================================== skid steer
def machine_skidsteer():
    C.reset()
    _KMAT.clear()
    yellow, dark, grey, steel = M('yellow'), M('dark'), M('darkgrey'), M('steel')
    glass = M('glass', rough=0.2)
    R = 0.38
    body = [
        C.box('chassis', (2.0, 1.15, 0.55), (-0.05, 0, 0.62), yellow, bevel=0.14, seg=3),
        C.box('engine', (0.75, 1.35, 0.75), (-0.75, 0, 1.15), yellow, bevel=0.2, seg=3),
        C.box('grill', (0.05, 0.9, 0.4), (-1.13, 0, 1.15), dark, bevel=0.02),
        C.box('fender_l', (1.75, 0.42, 0.08), (0.0, 0.72, 0.98), dark, bevel=0.035, seg=2),
        C.box('fender_r', (1.75, 0.42, 0.08), (0.0, -0.72, 0.98), dark, bevel=0.035, seg=2),
        C.box('tower_l', (0.35, 0.16, 0.9), (-0.85, 0.62, 1.45), yellow, bevel=0.06, seg=2),
        C.box('tower_r', (0.35, 0.16, 0.9), (-0.85, -0.62, 1.45), yellow, bevel=0.06, seg=2),
        # cab cage
        C.box('cab_floor', (1.1, 0.95, 0.08), (0.05, 0, 0.95), dark),
        C.box('cab_roof', (1.2, 1.0, 0.1), (0.05, 0, 2.02), yellow, bevel=0.045, seg=3),
        C.box('cab_back', (0.08, 0.95, 1.0), (-0.48, 0, 1.5), dark, bevel=0.02),
        C.box('step', (0.3, 0.7, 0.05), (0.72, 0, 0.42), M('grey'), bevel=0.015, seg=2),
        C.cyl('beacon', 0.07, 0.1, (-0.3, 0.3, 2.12), material=M('beacon', 'FF9A2E', rough=0.2), verts=12, r2=0.06),
        C.cyl('exhaust', 0.045, 0.35, (-0.95, -0.45, 1.65), material=M('chrome', 'E6E9EF'), verts=10),
    ]
    for sgn in (1, -1):
        body += [C.box('lamp_box', (0.08, 0.16, 0.12), (0.55, sgn * 0.42, 2.07), dark, bevel=0.02),
                 C.cyl('lamp', 0.05, 0.04, (0.6, sgn * 0.42, 2.07), (0, math.pi / 2, 0), M('headlight', 'FFF6D0'), verts=10),
                 C.box('tail', (0.04, 0.12, 0.1), (-1.15, sgn * 0.52, 1.35), M('red'), bevel=0.015),
                 C.cyl('grab', 0.02, 0.6, (0.55, sgn * 0.42, 1.5), material=M('steel'), verts=8)]
    for i in range(4):
        body.append(C.box('slat', (0.03, 0.8, 0.03), (-1.16, 0, 1.0 + i * 0.1), M('steel')))
    for px in (0.6, -0.48):
        for py in (0.45, -0.45):
            body.append(C.box('post_%.1f_%.1f' % (px, py), (0.07, 0.07, 1.05), (px, py, 1.5), dark))
    for i, z in enumerate((1.2, 1.4, 1.6, 1.8)):
        body.append(C.box('cage_l%d' % i, (0.95, 0.04, 0.04), (0.06, 0.47, z), dark))
        body.append(C.box('cage_r%d' % i, (0.95, 0.04, 0.04), (0.06, -0.47, z), dark))
    body.append(C.box('cab_glass', (0.04, 0.85, 0.9), (0.62, 0, 1.5), glass))
    body.append(C.box('seat', (0.35, 0.45, 0.35), (-0.25, 0, 1.15), M('black')))
    C.join(body, 'chassis')
    for nm, x in (('front', 0.48), ('rear', -0.58)):
        tire_wheel('wheel_%s_left' % nm, R, 0.32, (x, 0.75, R), True, rim_mat=M('rim_y', 'F2B21C', rough=0.4), lugs=12)
        tire_wheel('wheel_%s_right' % nm, R, 0.32, (x, -0.75, R), False, rim_mat=M('rim_y', 'F2B21C', rough=0.4), lugs=12)
    A0 = Vector((-0.85, 0, 1.85))
    A1 = Vector((1.05, 0, 0.62))
    aparts = []
    for sgn in (1, -1):
        mid = Vector((0.45, sgn * 0.74, 1.6))
        aparts.append(beam('lift_a%d' % sgn, (A0.x, sgn * 0.74, A0.z), mid, 0.13, 0.22, yellow, bevel=0.05, ext=0.08, seg=2))
        aparts.append(beam('lift_b%d' % sgn, mid, (A1.x, sgn * 0.74, A1.z), 0.13, 0.22, yellow, bevel=0.05, ext=0.08, seg=2))
        aparts += ram('lift_ram%d' % sgn, (-0.7, sgn * 0.6, 1.0), (0.2, sgn * 0.6, 1.55), 0.06)
    aparts.append(C.cyl('cross_tube', 0.07, 1.5, (0.55, 0, 1.55), (math.pi / 2, 0, 0), yellow, verts=12))
    arm = C.join(aparts, 'arm')
    C.set_origin(arm, A0)
    # bucket: opening faces +X
    b = []
    bx, bz, W = A1.x, A1.z, 1.75
    b.append(C.box('b_back', (0.08, W, 0.6), (bx + 0.06, 0, bz + 0.05), dark, bevel=0.02))
    b.append(beam('b_bottom', (bx + 0.06, 0, bz - 0.25), (bx + 0.72, 0, bz - 0.5), W, 0.07, dark, bevel=0.0))
    b.append(beam('b_top', (bx + 0.06, 0, bz + 0.35), (bx + 0.35, 0, bz + 0.38), W, 0.07, dark, bevel=0.0))
    for sgn in (1, -1):
        b.append(C.poly_prism('b_side%d' % sgn, [(bx + 0.06, bz + 0.38), (bx + 0.35, bz + 0.4), (bx + 0.75, bz - 0.5),
                                                  (bx + 0.06, bz - 0.28)], 0.05, axis='Y', center=sgn * (W / 2 - 0.025),
                                  material=dark))
    b.append(C.box('b_edge', (0.12, W, 0.04), (bx + 0.76, 0, bz - 0.52), M('steel'), bevel=0.01))
    bucket = C.join(b, 'bucket')
    C.set_origin(bucket, A1)
    C.parent_keep(bucket, arm)
    finish([o for o in bpy.context.scene.objects if o.name == 'chassis' or o.name.startswith('wheel')])
    C.export_usdz('machine_skidsteer')


JOBS = {'truck': truck, 'machine_excavator': machine_excavator, 'machine_backhoe': machine_backhoe,
        'machine_skidsteer': machine_skidsteer}

if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(JOBS)
    for n in want:
        JOBS[n]()
