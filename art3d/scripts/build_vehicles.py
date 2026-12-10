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


def mound(name, size, base_center, material=None):
    """Rounded dirt heap: origin at the centre of its flat base (scale local up 0..1 = fill)."""
    ob = C.uvsphere(name, 1.0, material=material or M('dirt'), seg=14, rings=8)
    for v in ob.data.vertices:
        v.co.z = max(0.0, v.co.z)
        v.co.x *= size[0] / 2
        v.co.y *= size[1] / 2
        v.co.z *= size[2]
    ob.location = base_center
    return ob


_KMAT = {}


def piston(name, p0, p1, r, material, parent=None):
    """Cylinder between two points (hydraulic ram)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    rot = d.to_track_quat('Z', 'Y').to_euler()
    return C.cyl(name, r, d.length, loc=(p0 + p1) / 2, rot=rot, material=material, verts=8, parent=parent)


def beam(name, p0, p1, w, h, material, bevel=0.05, ext=0.0, parent=None):
    """Bevelled box from p0 to p1 (w = size across Y, h = thickness), extended by `ext` at both ends."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    q = d.to_track_quat('X', 'Z')
    bm = C.bm_box((d.length + 2 * ext, w, h), (0, 0, 0), bevel, 1)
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
    yellow, orange, dark, grey = M('yellow'), M('orange'), M('darkgrey'), M('grey')
    black, glass, white, red = M('black'), M('glass', rough=0.2), M('white'), M('red')
    light = M('headlight', 'FFF4C2')
    R = 0.55
    # chassis rails + bumper
    parts = [
        C.box('chassis', (6.1, 1.1, 0.35), (-0.15, 0, 0.78), dark, bevel=0.04),
        C.box('bumper', (0.3, 2.45, 0.38), (3.2, 0, 0.62), dark, bevel=0.07, seg=2),
        C.box('rear_bar', (0.15, 2.2, 0.18), (-3.18, 0, 0.62), dark, bevel=0.04),
        # front fenders / steps
        C.box('fender_l', (1.4, 0.5, 0.18), (2.15, 1.05, 1.22), dark, bevel=0.06),
        C.box('fender_r', (1.4, 0.5, 0.18), (2.15, -1.05, 1.22), dark, bevel=0.06),
        C.box('step_l', (0.5, 0.25, 0.08), (2.95, 1.12, 0.62), grey, bevel=0.02),
        C.box('step_r', (0.5, 0.25, 0.08), (2.95, -1.12, 0.62), grey, bevel=0.02),
        # rear mudguards
        C.box('guard_l', (2.4, 0.55, 0.1), (-1.78, 1.02, 1.2), dark, bevel=0.04),
        C.box('guard_r', (2.4, 0.55, 0.1), (-1.78, -1.02, 1.2), dark, bevel=0.04),
        # cab (cab-over)
        C.box('cab', (1.75, 2.35, 1.85), (2.3, 0, 2.15), yellow, bevel=0.16, seg=2),
        C.box('cab_roof', (1.45, 2.05, 0.16), (2.2, 0, 3.12), yellow, bevel=0.06),
        C.box('windshield', (0.06, 2.0, 0.75), (3.16, 0, 2.55), glass, bevel=0.02),
        C.box('win_l', (0.95, 0.06, 0.6), (2.45, 1.16, 2.55), glass, bevel=0.02),
        C.box('win_r', (0.95, 0.06, 0.6), (2.45, -1.16, 2.55), glass, bevel=0.02),
        C.box('grille', (0.06, 1.5, 0.55), (3.16, 0, 1.6), dark, bevel=0.02),
        C.box('lamp_l', (0.06, 0.32, 0.18), (3.17, 0.92, 1.55), light, bevel=0.02),
        C.box('lamp_r', (0.06, 0.32, 0.18), (3.17, -0.92, 1.55), light, bevel=0.02),
        C.box('stripe', (0.04, 2.1, 0.08), (3.16, 0, 1.95), dark),
        C.box('mirror_l', (0.1, 0.08, 0.35), (3.05, 1.35, 2.45), dark, bevel=0.02),
        C.box('mirror_r', (0.1, 0.08, 0.35), (3.05, -1.35, 2.45), dark, bevel=0.02),
        C.box('mirror_arm_l', (0.05, 0.2, 0.05), (3.05, 1.24, 2.6), dark),
        C.box('mirror_arm_r', (0.05, 0.2, 0.05), (3.05, -1.24, 2.6), dark),
        C.cyl('beacon', 0.12, 0.14, (2.2, 0, 3.27), material=M('beacon', 'FF9A2E', rough=0.3), verts=10),
        C.cyl('exhaust', 0.07, 1.6, (1.28, -0.95, 2.1), material=grey, verts=8),
        C.box('tank', (0.7, 0.35, 0.45), (0.55, 0.85, 0.85), grey, bevel=0.06),
        C.box('tail_l', (0.06, 0.25, 0.14), (-3.27, 0.85, 0.66), red),
        C.box('tail_r', (0.06, 0.25, 0.14), (-3.27, -0.85, 0.66), red),
    ]
    C.join(parts, 'chassis')

    # ---- dump bed (pivot = rear hinge) -----------------------------------
    hinge = Vector((-3.05, 0, 1.12))
    L0, L1 = -3.2, 1.25           # bed x range
    W, H, FZ = 2.5, 1.25, 1.12    # width, wall height, floor z
    t = 0.1
    bparts = [
        C.box('bed_floor', (L1 - L0, W, 0.16), ((L0 + L1) / 2, 0, FZ + 0.08), orange, bevel=0.04),
        C.box('bed_side_l', (L1 - L0, t, H), ((L0 + L1) / 2, W / 2 - t / 2, FZ + H / 2 + 0.08), orange, bevel=0.04),
        C.box('bed_side_r', (L1 - L0, t, H), ((L0 + L1) / 2, -W / 2 + t / 2, FZ + H / 2 + 0.08), orange, bevel=0.04),
        C.box('bed_front', (t * 1.5, W, H + 0.35), (L1 - 0.07, 0, FZ + (H + 0.35) / 2 + 0.08), orange, bevel=0.04),
        C.box('bed_canopy', (0.55, W, 0.1), (L1 + 0.2, 0, FZ + H + 0.38), orange, bevel=0.03),
        C.box('tailgate', (t * 1.4, W - 0.05, H - 0.05), (L0 + 0.06, 0, FZ + H / 2 + 0.1), M('orange_dark', 'E8662F'), bevel=0.04),
        # rims / ribs on the sides
        C.box('rim_l', (L1 - L0 + 0.05, 0.18, 0.12), ((L0 + L1) / 2, W / 2 - 0.02, FZ + H + 0.08), yellow, bevel=0.03),
        C.box('rim_r', (L1 - L0 + 0.05, 0.18, 0.12), ((L0 + L1) / 2, -W / 2 + 0.02, FZ + H + 0.08), yellow, bevel=0.03),
    ]
    for i, x in enumerate((-2.2, -1.0, 0.2)):
        bparts.append(C.box('rib_l%d' % i, (0.1, 0.06, H - 0.1), (x, W / 2 + 0.02, FZ + H / 2 + 0.06), yellow))
        bparts.append(C.box('rib_r%d' % i, (0.1, 0.06, H - 0.1), (x, -W / 2 - 0.02, FZ + H / 2 + 0.06), yellow))
    bed = C.join(bparts, 'dump_bed')
    C.set_origin(bed, hinge)
    # dirt load inside the bed (scale its local up axis 0..1 to show the fill level)
    load = mound('dump_load', (L1 - L0 - 0.25, W - 0.25, H * 0.95), ((L0 + L1) / 2 - 0.05, 0, FZ + 0.16))
    C.parent_keep(load, bed)

    # ---- wheels (Kenney Car Kit wheel-truck) -----------------------------
    for nm, x in (('front', 2.15), ('rear1', -1.2), ('rear2', -2.38)):
        kwheel('wheel_%s_left' % nm, 'wheel-truck.glb', R, (x, 1.0, R), True)
        kwheel('wheel_%s_right' % nm, 'wheel-truck.glb', R, (x, -1.0, R), False)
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


def machine_excavator():
    C.reset()
    _KMAT.clear()
    yellow, dark, grey, steel = M('yellow'), M('dark'), M('darkgrey'), M('steel')
    glass, black = M('glass', rough=0.2), M('black')
    # ---- undercarriage (static) --------------------------------------
    parts = []
    for side, y in (('l', 1.0), ('r', -1.0)):
        parts.append(stadium('track_' + side, 3.8, 0.85, 0.62, y, dark))
        for i in range(5):
            x = -1.2 + i * 0.6
            parts.append(C.cyl('roller_%s%d' % (side, i), 0.13, 0.66, (x, y, 0.24), (math.pi / 2, 0, 0), grey, verts=10))
        for x in (-1.5, 1.5):
            parts.append(C.cyl('idler_%s%d' % (side, x > 0), 0.3, 0.68, (x, y, 0.425), (math.pi / 2, 0, 0), steel, verts=12))
        for i in range(12):   # track shoes on top
            x = -1.55 + i * 0.282
            parts.append(C.box('shoe_%s%d' % (side, i), (0.09, 0.64, 0.05), (x, y, 0.86), black))
    parts.append(C.box('carbody', (2.8, 1.4, 0.4), (0, 0, 0.55), grey, bevel=0.05))
    parts.append(C.cyl('turntable', 0.95, 0.22, (0, 0, 0.86), material=grey, verts=20))
    under = C.join(parts, 'undercarriage')

    # ---- upper structure (pivot on the slewing ring) -----------------
    P = Vector((0, 0, 0.97))
    up = [
        C.box('deck', (3.0, 2.5, 0.85), (-0.35, 0, 1.42), yellow, bevel=0.12, seg=2),
        C.box('counterweight', (0.75, 2.5, 0.95), (-1.95, 0, 1.5), dark, bevel=0.25, seg=3),
        C.box('hood', (1.5, 1.35, 0.42), (-0.95, -0.55, 2.05), yellow, bevel=0.1, seg=2),
        C.box('cab', (1.35, 1.05, 1.35), (0.55, 0.7, 2.5), yellow, bevel=0.1, seg=2),
        C.box('cab_roof', (1.45, 1.12, 0.1), (0.55, 0.7, 3.2), dark, bevel=0.03),
        C.box('cab_front', (0.05, 0.85, 1.0), (1.23, 0.7, 2.55), glass, bevel=0.01),
        C.box('cab_side_l', (1.0, 0.05, 0.8), (0.5, 1.23, 2.65), glass, bevel=0.01),
        C.box('cab_side_r', (0.8, 0.05, 0.8), (0.6, 0.17, 2.65), glass, bevel=0.01),
        C.cyl('exhaust', 0.06, 0.6, (-1.25, -0.95, 2.5), material=dark, verts=8),
        C.cyl('beacon', 0.1, 0.12, (0.4, 0.7, 3.31), material=M('beacon', 'FF9A2E', rough=0.3), verts=10),
        C.box('rail', (1.6, 0.05, 0.05), (-0.9, -1.15, 2.55), dark),
        C.box('rail_p1', (0.05, 0.05, 0.45), (-1.6, -1.15, 2.33), dark),
        C.box('rail_p2', (0.05, 0.05, 0.45), (-0.2, -1.15, 2.33), dark),
        C.box('boom_mount', (0.5, 0.7, 0.45), (1.0, -0.25, 1.95), dark, bevel=0.05),
    ]
    upper = C.join(up, 'upper')
    C.set_origin(upper, P)

    # ---- boom ("arm"), stick, bucket --------------------------------
    y = -0.25
    B0, BE, B1 = Vector((1.05, y, 2.05)), Vector((2.5, y, 3.55)), Vector((3.95, y, 3.1))
    arm = C.join([beam('boom_a', B0, BE, 0.5, 0.55, yellow, ext=0.2),
                  beam('boom_b', BE, B1, 0.46, 0.5, yellow, ext=0.15),
                  piston('boom_cyl', (1.45, y + 0.33, 1.55), (2.1, y + 0.33, 3.0), 0.11, grey),
                  piston('boom_rod', (2.1, y + 0.33, 3.0), (2.45, y + 0.33, 3.5), 0.06, steel),
                  piston('boom_cyl2', (1.45, y - 0.33, 1.55), (2.1, y - 0.33, 3.0), 0.11, grey),
                  piston('boom_rod2', (2.1, y - 0.33, 3.0), (2.45, y - 0.33, 3.5), 0.06, steel),
                  piston('stick_cyl', (2.4, y, 3.9), (3.4, y, 3.85), 0.1, grey),
                  C.cyl('pin_b1', 0.12, 0.6, tuple(B1), (math.pi / 2, 0, 0), steel, verts=10)], 'arm')
    C.set_origin(arm, B0)
    S1 = Vector((4.35, y, 1.25))
    stick = C.join([beam('stick_beam', B1 + Vector((0, 0, 0.45)), S1, 0.38, 0.42, yellow, ext=0.12),
                    piston('stick_rod', (3.4, y, 3.85), (3.95, y, 3.65), 0.05, steel),
                    piston('bucket_cyl', (4.05, y, 2.9), (4.4, y, 1.75), 0.08, grey),
                    C.cyl('pin_s1', 0.1, 0.52, tuple(S1), (math.pi / 2, 0, 0), steel, verts=10)], 'stick')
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
    arm = C.join([beam('boom_a', B0, BE, 0.4, 0.46, yellow, ext=0.18),
                  beam('boom_b', BE, B1, 0.38, 0.42, yellow, ext=0.14),
                  piston('boom_cyl', (rx - 0.55, y + 0.3, 1.0), (rx - 1.0, y + 0.3, 2.0), 0.09, grey),
                  piston('boom_rod', (rx - 1.0, y + 0.3, 2.0), (rx - 1.2, y + 0.3, 2.35), 0.05, steel),
                  piston('boom_cyl2', (rx - 0.55, y - 0.3, 1.0), (rx - 1.0, y - 0.3, 2.0), 0.09, grey),
                  piston('boom_rod2', (rx - 1.0, y - 0.3, 2.0), (rx - 1.2, y - 0.3, 2.35), 0.05, steel),
                  piston('stick_cyl', (rx - 1.1, y, 2.8), (rx - 1.85, y, 2.85), 0.08, grey)], 'arm')
    C.set_origin(arm, B0)
    S1 = Vector((rx - 2.5, y, 0.75))
    stick = C.join([beam('stick_beam', B1 + Vector((0.05, 0, 0.4)), S1, 0.32, 0.36, yellow, ext=0.1),
                    piston('stick_rod', (rx - 1.85, y, 2.85), (rx - 2.15, y, 2.72), 0.045, steel)], 'stick')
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
        C.box('chassis', (2.0, 1.15, 0.55), (-0.05, 0, 0.62), yellow, bevel=0.1, seg=2),
        C.box('engine', (0.75, 1.35, 0.75), (-0.75, 0, 1.15), yellow, bevel=0.14, seg=2),
        C.box('grill', (0.05, 0.9, 0.4), (-1.13, 0, 1.15), dark),
        C.box('fender_l', (1.75, 0.42, 0.08), (0.0, 0.72, 0.98), dark, bevel=0.03),
        C.box('fender_r', (1.75, 0.42, 0.08), (0.0, -0.72, 0.98), dark, bevel=0.03),
        C.box('tower_l', (0.35, 0.16, 0.9), (-0.85, 0.62, 1.45), yellow, bevel=0.05),
        C.box('tower_r', (0.35, 0.16, 0.9), (-0.85, -0.62, 1.45), yellow, bevel=0.05),
        # cab cage
        C.box('cab_floor', (1.1, 0.95, 0.08), (0.05, 0, 0.95), dark),
        C.box('cab_roof', (1.2, 1.0, 0.1), (0.05, 0, 2.02), yellow, bevel=0.04),
        C.box('cab_back', (0.08, 0.95, 1.0), (-0.48, 0, 1.5), dark),
    ]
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
        kwheel('wheel_%s_left' % nm, 'wheel-dark.glb', R, (x, 0.73, R), True)
        kwheel('wheel_%s_right' % nm, 'wheel-dark.glb', R, (x, -0.73, R), False)
    A0 = Vector((-0.85, 0, 1.85))
    A1 = Vector((1.05, 0, 0.62))
    aparts = []
    for sgn in (1, -1):
        mid = Vector((0.45, sgn * 0.74, 1.6))
        aparts.append(beam('lift_a%d' % sgn, (A0.x, sgn * 0.74, A0.z), mid, 0.13, 0.22, yellow, ext=0.08))
        aparts.append(beam('lift_b%d' % sgn, mid, (A1.x, sgn * 0.74, A1.z), 0.13, 0.22, yellow, ext=0.08))
        aparts.append(piston('lift_cyl%d' % sgn, (-0.7, sgn * 0.62, 1.0), (0.2, sgn * 0.62, 1.55), 0.06, grey))
    aparts.append(C.cyl('cross_tube', 0.07, 1.5, (0.55, 0, 1.55), (math.pi / 2, 0, 0), yellow, verts=8))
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
