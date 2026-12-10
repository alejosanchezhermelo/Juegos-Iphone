"""Tool-ladder models built from scratch (CC0 with the project):
tool_hand (work-glove cursor), tool_jackhammer, dynamite, dynamite_bundle, detonator,
machine_bucketwheel (rotopala).
Blender space while modelling: Z up, front = +X, left = +Y, metres.
usage: blender -b --python build_tools.py [-- name ...]"""
import bpy, bmesh, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C
import build_vehicles as V
from mathutils import Vector, Matrix

M = C.mat


def capsule(name, p0, p1, r, material, rings=6, seg=12):
    """Smooth capsule between two points (fingers, fuse ends...)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    for v in bm.verts:                       # stretch the sphere into a capsule along Z
        v.co.z += d.length / 2 if v.co.z > 1e-6 else (-d.length / 2 if v.co.z < -1e-6 else 0)
    q = d.to_track_quat('Z', 'Y')
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4(), verts=bm.verts)
    ob = C._new_obj(name, bm, material)
    C.smooth(ob, math.radians(80))
    return ob


def tube(name, pts, r, material, verts=8):
    """Chain of short cylinders + joint spheres along a polyline (fuses, hoses, wires)."""
    parts = []
    for a, b in zip(pts[:-1], pts[1:]):
        parts.append(V.piston(name, a, b, r, material))
        parts.append(C.sphere(name + '_j', r, tuple(b), material, subdiv=1))
    ob = C.join(parts, name)
    C.smooth(ob, math.radians(80))
    return ob


# ============================================================================ tool_hand
def tool_hand():
    """Cartoon work glove, pointing index finger towards +X, palm facing down. ~0.25 m long.
    Origin: centre of the bottom of the bbox (like every model)."""
    C.reset()
    glove, cuff, seam = M('glove', 'F2C14E', rough=0.8), M('glove_cuff', 'F07A1F', rough=0.75), M('glove_seam', 'B9862B', rough=0.8)
    z = 0.035
    parts = [
        C.box('palm', (0.1, 0.095, 0.05), (0.0, 0, z), glove, bevel=0.022, seg=4),
        C.box('palm_pad', (0.07, 0.08, 0.01), (0.0, 0, z - 0.024), seam, bevel=0.004, seg=2),
        # cuff: flared, rolled edge
        C.cyl('cuff', 0.05, 0.07, (-0.085, 0, z), (0, math.pi / 2, 0), cuff, verts=20, r2=0.044, bevel=0.01, seg=3),
        C.cyl('cuff_roll', 0.053, 0.014, (-0.12, 0, z), (0, math.pi / 2, 0), cuff, verts=20, bevel=0.006, seg=2),
        C.cyl('wrist', 0.043, 0.03, (-0.055, 0, z), (0, math.pi / 2, 0), glove, verts=20, bevel=0.008, seg=2),
        # pointing index (two phalanges) + knuckle stitches
        capsule('index1', (0.05, 0.03, z + 0.008), (0.095, 0.032, z + 0.006), 0.0145, glove),
        capsule('index2', (0.095, 0.032, z + 0.006), (0.128, 0.033, z + 0.002), 0.013, glove),
        C.box('stitch', (0.003, 0.02, 0.003), (0.095, 0.032, z + 0.02), seam),
    ]
    # curled middle / ring / little fingers (knuckle forward, tip tucked under the palm)
    for i, (y, r) in enumerate(((0.005, 0.0145), (-0.019, 0.0135), (-0.039, 0.012))):
        parts.append(capsule('f%d_a' % i, (0.048, y, z + 0.008), (0.072, y, z - 0.002), r, glove))
        parts.append(capsule('f%d_b' % i, (0.072, y, z - 0.002), (0.058, y, z - 0.022), r * 0.95, glove))
    # thumb along the side, slightly raised
    parts.append(capsule('thumb1', (0.0, 0.045, z - 0.004), (0.03, 0.06, z + 0.004), 0.016, glove))
    parts.append(capsule('thumb2', (0.03, 0.06, z + 0.004), (0.055, 0.058, z + 0.012), 0.014, glove))
    # back-of-hand seams (work-glove look)
    for y in (-0.022, 0.0, 0.022):
        parts.append(C.box('seam', (0.07, 0.003, 0.003), (0.005, y, z + 0.0255), seam))
    hand = C.join(parts, 'hand')
    C.smooth(hand, math.radians(50))
    V.finish()
    C.export_usdz('tool_hand')


# ======================================================================= tool_jackhammer
def tool_jackhammer():
    """Pneumatic breaker standing on its chisel. Height ~1.1 m. Node 'bit' = chisel (origin at
    the chuck, translate along Y to animate the hammering)."""
    C.reset()
    red, dark, steel, chrome = M('red', 'D8352A'), M('darkgrey'), M('steel'), M('chrome', 'E6E9EF')
    rub = M('rubber', '2E2E34')
    yel = M('yellow')
    B = 0.36                                    # chuck height (top of the bit)
    body = [
        C.cyl('front_head', 0.055, 0.12, (0, 0, B + 0.06), material=dark, verts=16, bevel=0.012, seg=2),
        C.cyl('collar', 0.07, 0.05, (0, 0, B + 0.14), material=steel, verts=16, bevel=0.01),
        C.cyl('cylinder', 0.085, 0.42, (0, 0, B + 0.38), material=red, verts=20, bevel=0.03, seg=3),
        C.cyl('muffler', 0.092, 0.2, (0, 0, B + 0.36), material=M('dark'), verts=20, bevel=0.015, seg=2),
        C.cyl('backhead', 0.075, 0.08, (0, 0, B + 0.63), material=dark, verts=16, bevel=0.015, seg=2),
        C.box('handle_block', (0.1, 0.14, 0.08), (0, 0, B + 0.7), dark, bevel=0.02, seg=2),
        # T handle with rubber grips
        C.cyl('handle_bar', 0.022, 0.62, (0, 0, B + 0.72), (math.pi / 2, 0, 0), chrome, verts=12),
        C.cyl('grip_l', 0.032, 0.17, (0, 0.24, B + 0.72), (math.pi / 2, 0, 0), rub, verts=14, bevel=0.01, seg=2),
        C.cyl('grip_r', 0.032, 0.17, (0, -0.24, B + 0.72), (math.pi / 2, 0, 0), rub, verts=14, bevel=0.01, seg=2),
        # throttle lever under the right grip
        V.beam('lever', (0.0, -0.2, B + 0.68), (0.05, -0.28, B + 0.66), 0.025, 0.015, yel, bevel=0.004),
        # air inlet + hose stub coiling down to the ground
        C.cyl('inlet', 0.025, 0.08, (-0.09, 0, B + 0.6), (0, math.pi / 2, 0), steel, verts=10),
        tube('hose', [(-0.13, 0, B + 0.6), (-0.2, 0, B + 0.55), (-0.25, 0.05, B + 0.3), (-0.25, 0.1, 0.1),
                      (-0.32, 0.12, 0.03), (-0.5, 0.1, 0.03)], 0.022, M('hose', 'F2B21C', rough=0.6)),
        # retainer latch at the front head
        C.box('latch', (0.04, 0.03, 0.1), (0.06, 0, B + 0.06), steel, bevel=0.008),
    ]
    for i in range(4):                          # cooling ribs
        body.append(C.cyl('rib', 0.09, 0.012, (0, 0, B + 0.48 + i * 0.03), material=dark, verts=20))
    C.join(body, 'body')
    # chisel bit (hex shank + flat point): origin at the chuck (top)
    bit = C.join([C.cyl('shank', 0.022, 0.26, (0, 0, B - 0.13), material=steel, verts=6),
                  C.cyl('collar_bit', 0.03, 0.025, (0, 0, B - 0.02), material=steel, verts=12),
                  C.cyl('point', 0.022, 0.1, (0, 0, B - 0.31), material=chrome, verts=6, r2=0.004)], 'bit')
    bit.scale = (1.0, 0.45, 1.0)                # flatten the tip into a chisel
    bpy.context.view_layer.update()
    C.bake_rot_scale([bit])
    C.set_origin(bit, (0, 0, B))
    V.finish([bit])                             # centre on the tool axis (the hose sticks out behind)
    C.export_usdz('tool_jackhammer')


# ============================================================================= dynamite
def stick(name, loc, length=0.2, r=0.017, fuse=True, fuse_pts=None, spark=True):
    red, paper, cap = M('dynamite_red', 'D92B2B', rough=0.55), M('label', 'F3E6C4', rough=0.8), M('cap', '8C1C1C', rough=0.6)
    x, y, z = loc
    parts = [C.cyl(name + '_body', r, length, (x, y, z + length / 2), material=red, verts=16, bevel=0.004, seg=2),
             C.cyl(name + '_label', r + 0.0008, length * 0.35, (x, y, z + length * 0.5), material=paper, verts=16),
             C.cyl(name + '_cap', r * 0.75, 0.006, (x, y, z + length + 0.002), material=cap, verts=12)]
    for k in range(3):                         # printed stripes on the label
        parts.append(C.cyl(name + '_ink', r + 0.0012, 0.004, (x, y, z + length * (0.4 + 0.1 * k)), material=cap, verts=16))
    if fuse:
        pts = fuse_pts or [(x, y, z + length), (x, y, z + length + 0.03), (x + 0.015, y, z + length + 0.06),
                           (x + 0.03, y + 0.01, z + length + 0.08)]
        parts.append(tube(name + '_fuse', pts, 0.0028, M('fuse', '3A3530', rough=0.9)))
        if spark:
            parts.append(C.sphere(name + '_spark', 0.006, pts[-1], M('spark', 'FFB000', rough=0.3), subdiv=1))
    return parts


def dynamite():
    C.reset()
    C.join(stick('d', (0, 0, 0)), 'dynamite')
    V.finish()
    C.export_usdz('dynamite')


def hull2d(pts):
    pts = sorted(set(pts))
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def dynamite_bundle():
    C.reset()
    r, L = 0.017, 0.2
    cs = [(0.0, 0.0193), (-0.0167, -0.0097), (0.0167, -0.0097)]
    parts = []
    top = Vector((0.0, 0.0, L + 0.012))
    for i, (x, y) in enumerate(cs):            # three fuses twisted into one
        parts += stick('s%d' % i, (x, y, 0), L, r, fuse=True,
                       fuse_pts=[(x, y, L), (x * 0.5, y * 0.5, L + 0.012), tuple(top)], spark=False)
    parts.append(tube('fuse_main', [tuple(top), (0.0, 0.0, L + 0.04), (0.02, 0.0, L + 0.07), (0.045, 0.01, L + 0.085)],
                      0.004, M('fuse', '3A3530', rough=0.9)))
    parts.append(C.sphere('spark', 0.008, (0.045, 0.01, L + 0.085), M('spark', 'FFB000', rough=0.3), subdiv=1))
    # two black tape bands around the bundle (2-D convex hull of the 3 sticks)
    ring = []
    for x, y in cs:
        for k in range(24):
            a = 2 * math.pi * k / 24
            ring.append((round(x + (r + 0.0025) * math.cos(a), 5), round(y + (r + 0.0025) * math.sin(a), 5)))
    outline = hull2d(ring)
    for zc in (0.045, 0.155):
        parts.append(C.poly_prism('tape', outline, 0.022, axis='Z', center=zc, material=M('tape', '1E1E22', rough=0.5)))
    C.join(parts, 'dynamite_bundle')
    V.finish()
    C.export_usdz('dynamite_bundle')


# ============================================================================= detonator
def detonator():
    """Plunger detonator box. Node 'plunger' (T handle + rod) has its origin at the top of the
    box: translate it down (local -Y) ~0.14 m to fire."""
    C.reset()
    wood, wood_d = M('wood', 'A86B3C', rough=0.7), M('wood_dark', '7A4A26', rough=0.75)
    dark, brass, steel = M('darkgrey'), M('brass', 'D9A93F', rough=0.3, metal=0.8), M('steel')
    W, D, H = 0.26, 0.2, 0.2
    parts = [C.box('box', (D, W, H), (0, 0, H / 2), wood, bevel=0.012, seg=2),
             C.box('lid', (D + 0.012, W + 0.012, 0.025), (0, 0, H + 0.004), wood_d, bevel=0.008, seg=2),
             C.box('base', (D + 0.02, W + 0.02, 0.02), (0, 0, 0.01), wood_d, bevel=0.006, seg=2),
             C.cyl('guide', 0.028, 0.04, (0, 0, H + 0.035), material=dark, verts=14, bevel=0.006),
             # warning plate on the front
             C.box('plate', (0.006, 0.16, 0.08), (D / 2 + 0.003, 0, H * 0.55), M('warn', 'FFC21A', rough=0.4), bevel=0.003),
             C.box('plate_band', (0.008, 0.16, 0.018), (D / 2 + 0.004, 0, H * 0.55), M('red', 'D8352A'), bevel=0.002)]
    for sgn, col in ((1, 'D8352A'), (-1, '222226')):      # terminals + wire stubs
        y = sgn * 0.09
        parts.append(C.cyl('post', 0.012, 0.03, (-0.05, y, H + 0.03), material=brass, verts=10))
        parts.append(C.cyl('knob', 0.018, 0.014, (-0.05, y, H + 0.048), material=brass, verts=12, bevel=0.004))
        parts.append(tube('wire', [(-0.05, y, H + 0.035), (-0.09, y, H + 0.04), (-0.13, y * 1.1, H - 0.02),
                                   (-0.15, y * 1.2, 0.02), (-0.3, y * 1.4, 0.008)], 0.005, M('wire_%d' % (sgn > 0), col, rough=0.5)))
    for x in (-D / 2 + 0.01, D / 2 - 0.01):               # corner straps
        for y in (-W / 2 + 0.01, W / 2 - 0.01):
            parts.append(C.box('strap', (0.024, 0.024, H - 0.01), (x, y, H / 2), steel, bevel=0.004))
    C.join(parts, 'body')
    pl = C.join([C.cyl('rod', 0.012, 0.2, (0, 0, H + 0.12), material=steel, verts=10),
                 C.cyl('tbar', 0.018, 0.24, (0, 0, H + 0.22), (math.pi / 2, 0, 0), wood_d, verts=12, bevel=0.005),
                 C.cyl('cap_l', 0.022, 0.03, (0, 0.13, H + 0.22), (math.pi / 2, 0, 0), M('red', 'D8352A'), verts=12, bevel=0.006),
                 C.cyl('cap_r', 0.022, 0.03, (0, -0.13, H + 0.22), (math.pi / 2, 0, 0), M('red', 'D8352A'), verts=12, bevel=0.006)],
                'plunger')
    C.set_origin(pl, (0, 0, H + 0.016))
    V.finish()
    C.export_usdz('detonator')


# ===================================================================== bucket-wheel excavator
def lattice(name, a, b, w, h, material, n=None, chord=0.35, brace=0.18):
    """Box-girder truss from a to b (4 chords + zig-zag braces on the two sides and the top)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    fwd = d.normalized()
    side = Vector((0, 1, 0))
    up = fwd.cross(side).normalized() * -1
    if up.z < 0:
        up = -up
    n = n or max(2, int(L / 2.6))
    parts = []
    corners = [(s, t) for s in (-1, 1) for t in (-1, 1)]
    for s, t in corners:
        off = side * (s * w / 2) + up * (t * h / 2)
        parts.append(V.beam(name + '_chord', a + off, b + off, chord, chord, material, bevel=0.06))
    for i in range(n):
        p = a + d * (i / n)
        q = a + d * ((i + 1) / n)
        for s in (-1, 1):                     # side zig-zag
            lo, hi = side * (s * w / 2) - up * h / 2, side * (s * w / 2) + up * h / 2
            u, v = (p + lo, q + hi) if i % 2 == 0 else (p + hi, q + lo)
            parts.append(V.beam(name + '_brace', u, v, brace, brace, material, bevel=0.0))
            parts.append(V.beam(name + '_post', p + lo, p + hi, brace, brace, material, bevel=0.0))
        tl, tr = side * (-w / 2) + up * h / 2, side * (w / 2) + up * h / 2
        parts.append(V.beam(name + '_top', p + tl, p + tr, brace, brace, material, bevel=0.0))
        bl, br = side * (-w / 2) - up * h / 2, side * (w / 2) - up * h / 2
        parts.append(V.beam(name + '_bot', p + bl, p + br, brace, brace, material, bevel=0.0))
    return parts


def bw_bucket(name, mat, teeth_mat):
    """One bucket at the origin, opening towards +X (cutting edge), radial axis = +Z."""
    parts = [C.box(name + '_back', (0.25, 1.6, 1.3), (-0.5, 0, 0.0), mat, bevel=0.08, seg=2)]
    for s in (-1, 1):
        parts.append(C.poly_prism(name + '_side', [(-0.62, -0.65), (0.45, -0.2), (0.45, 0.55), (-0.62, 0.65)],
                                  0.12, axis='Y', center=s * 0.78, material=mat))
    parts.append(V.beam(name + '_floor', (-0.6, 0, -0.6), (0.45, 0, -0.2), 1.6, 0.12, mat, bevel=0.02))
    for k in range(4):
        parts.append(C.box(name + '_tooth', (0.3, 0.16, 0.12), (0.55, -0.6 + k * 0.4, 0.55), teeth_mat, bevel=0.03))
    parts.append(C.box(name + '_lip', (0.12, 1.65, 0.14), (0.42, 0, 0.55), teeth_mat, bevel=0.03))
    return parts


def machine_bucketwheel():
    C.reset()
    yellow, dark, grey, steel = M('yellow'), M('dark'), M('darkgrey'), M('steel')
    orange, black, glass = M('orange'), M('black'), M('glass', 'A9C9F0')
    white = M('white', 'EEF0F2', rough=0.45)
    # ---- undercarriage: two big crawlers + carbody --------------------------------
    parts = []
    TL, TH, TW = 13.0, 3.0, 3.2
    for y in (5.0, -5.0):
        parts.append(V.stadium('track', TL - 0.3, TH - 0.3, TW - 0.2, y, grey, z0=0.15, seg=10))
        parts += V.track_shoes('shoe', TL, TH, TW, y, black, pitch=0.7)
        for x in (-4.5, -2.25, 0, 2.25, 4.5):
            parts.append(C.cyl('roller', 0.55, TW + 0.1, (x, y, 0.75), (math.pi / 2, 0, 0), steel, verts=14))
        parts.append(C.box('track_frame', (TL - 3.0, 0.8, 1.2), (0, y - math.copysign(1.9, y), 1.6), dark, bevel=0.2, seg=2))
    parts.append(C.box('carbody', (8.0, 7.0, 2.0), (0, 0, 2.6), dark, bevel=0.35, seg=2))
    parts.append(C.cyl('turntable', 4.2, 0.9, (0, 0, 4.05), material=grey, verts=32, bevel=0.15, seg=2))
    C.join(parts, 'undercarriage')

    # ---- upper structure: deck, machinery house, A-frame mast, counterweight boom -
    P = Vector((0, 0, 4.5))
    up = [
        C.box('deck', (13.0, 8.5, 2.2), (-1.0, 0, 5.6), yellow, bevel=0.4, seg=3),
        C.box('deck_skirt', (13.2, 8.7, 0.3), (-1.0, 0, 4.55), dark, bevel=0.1),
        C.box('house', (7.0, 6.0, 3.6), (-3.2, 0, 8.5), white, bevel=0.45, seg=3),
        C.box('house_roof', (7.3, 6.3, 0.35), (-3.2, 0, 10.45), dark, bevel=0.15, seg=2),
        C.box('house_band', (7.05, 6.05, 0.5), (-3.2, 0, 7.4), orange, bevel=0.2, seg=2),
        C.box('cab', (2.6, 2.4, 2.2), (2.4, -2.8, 7.8), yellow, bevel=0.3, seg=3),
        C.box('cab_glass', (0.1, 2.0, 1.2), (3.71, -2.8, 8.1), glass, bevel=0.05, seg=2),
        C.box('cab_glass_s', (1.8, 0.1, 1.2), (2.4, -4.0, 8.1), glass, bevel=0.05, seg=2),
        C.cyl('beacon', 0.3, 0.4, (2.4, -2.8, 9.1), material=M('beacon', 'FF9A2E', rough=0.2), verts=12, r2=0.22),
    ]
    for i in range(6):                                    # window strip on the house
        up.append(C.box('win', (0.9, 0.08, 0.9), (-5.8 + i * 1.05, 3.03, 8.9), glass, bevel=0.05))
        up.append(C.box('win', (0.9, 0.08, 0.9), (-5.8 + i * 1.05, -3.03, 8.9), glass, bevel=0.05))
    # A-frame mast (two legs each side) + apex
    apex = Vector((-1.5, 0, 22.0))
    for y in (3.2, -3.2):
        up.append(V.beam('mast_f', (3.0, y, 6.7), apex + Vector((0.3, y * 0.15, 0)), 0.8, 0.8, yellow, bevel=0.12, seg=2))
        up.append(V.beam('mast_r', (-6.0, y, 6.7), apex + Vector((-0.3, y * 0.15, 0)), 0.7, 0.7, yellow, bevel=0.12, seg=2))
        up.append(V.beam('mast_tie', (-4.0, y * 0.6, 13.0), (1.6, y * 0.6, 13.0), 0.35, 0.35, yellow, bevel=0.0))
    up.append(C.box('apex', (1.6, 1.6, 1.0), tuple(apex), dark, bevel=0.25, seg=2))
    up.append(C.cyl('sheave', 0.7, 1.9, tuple(apex + Vector((0, 0, 0.6))), (math.pi / 2, 0, 0), steel, verts=16))
    # counterweight boom (towards -X) with counterweight block
    CW = Vector((-12.2, 0, 9.5))
    up += lattice('cw_boom', (-6.5, 0, 7.5), CW, 3.0, 2.2, yellow, n=4)
    up.append(C.box('counterweight', (4.0, 5.0, 3.6), tuple(CW + Vector((-1.2, 0, -1.2))), dark, bevel=0.5, seg=3))
    up.append(V.beam('cw_cable_a', apex + Vector((-0.5, 0.6, 0)), CW + Vector((0, 0.9, 1.2)), 0.18, 0.18, black, bevel=0.0))
    up.append(V.beam('cw_cable_b', apex + Vector((-0.5, -0.6, 0)), CW + Vector((0, -0.9, 1.2)), 0.18, 0.18, black, bevel=0.0))
    upper = C.join(up, 'upper')
    C.set_origin(upper, P)

    # ---- bucket-wheel boom (pivot = hinge at the deck front) ------------------
    H0 = Vector((4.0, 0, 7.2))
    R = 5.3
    HUB = Vector((17.6, 0, R + 0.35))
    bparts = lattice('boom', H0, HUB + Vector((-1.0, 0, 0.3)), 3.0, 2.6, yellow, n=6)
    # conveyor belt on top of the boom with return rollers
    d = (HUB - H0).normalized()
    upv = Vector((-d.z, 0, d.x))
    c0, c1 = H0 + upv * 1.55, HUB + Vector((-2.5, 0, 0)) + upv * 1.55
    bparts.append(V.beam('belt', c0, c1, 1.6, 0.18, black, bevel=0.0))
    bparts.append(V.beam('belt_load', c0.lerp(c1, 0.05), c0.lerp(c1, 0.9), 1.0, 0.28, M('dirt', '9B6A45'), bevel=0.08))
    for i in range(7):
        p = c0.lerp(c1, (i + 0.5) / 7) - upv * 0.15
        bparts.append(C.cyl('idler', 0.16, 1.9, tuple(p), (math.pi / 2, 0, 0), steel, verts=8))
    # walkway + handrail on the left side of the boom
    w0, w1 = H0 + Vector((0, 1.9, -0.9)), HUB + Vector((-2.0, 1.9, -0.6))
    bparts.append(V.beam('walk', w0, w1, 0.8, 0.12, grey, bevel=0.0))
    for i in range(8):
        p = w0.lerp(w1, i / 7) + Vector((0, 0.38, 0))
        bparts.append(V.beam('rail_post', p, p + Vector((0, 0, 1.1)), 0.08, 0.08, orange, bevel=0.0))
    bparts.append(V.beam('rail', w0 + Vector((0, 0.38, 1.1)), w1 + Vector((0, 0.38, 1.1)), 0.1, 0.1, orange, bevel=0.0))
    # wheel head: axle housing, chute, operator cab hanging at the side
    bparts.append(C.box('head', (3.2, 2.6, 2.4), tuple(HUB + Vector((-1.6, 0, 0.3))), yellow, bevel=0.35, seg=3))
    bparts.append(C.cyl('axle', 0.9, 2.4, tuple(HUB + Vector((0, -1.6, 0))), (math.pi / 2, 0, 0), dark, verts=16, bevel=0.1))
    bparts.append(V.beam('chute', HUB + Vector((-0.5, -1.2, 2.2)), HUB + Vector((-3.0, -0.3, 1.4)), 1.4, 0.9, orange, bevel=0.15, seg=2))
    bparts.append(C.box('op_cab', (2.0, 1.8, 1.9), tuple(HUB + Vector((-5.0, 2.4, -1.1))), white, bevel=0.3, seg=3))
    bparts.append(C.box('op_glass', (0.08, 1.5, 1.0), tuple(HUB + Vector((-3.98, 2.4, -0.95))), glass, bevel=0.04))
    bparts.append(C.box('op_roof', (2.2, 2.0, 0.2), tuple(HUB + Vector((-5.0, 2.4, -0.1))), orange, bevel=0.08, seg=2))
    # suspension cables from the mast apex (in boom space they just follow the boom)
    for y in (0.9, -0.9):
        bparts.append(V.beam('cable', apex + Vector((0.6, y, -0.2)), HUB + Vector((-2.0, y, 1.6)), 0.16, 0.16, black, bevel=0.0))
    boom = C.join(bparts, 'boom')
    C.set_origin(boom, H0)

    # ---- the wheel (origin = hub, spins around Blender Y = USD Z) -------------
    WY = -3.3                                  # wheel plane beside the boom head
    wp = [C.cyl('hub', 1.0, 1.4, (0, 0, 0), (math.pi / 2, 0, 0), dark, verts=20, bevel=0.15, seg=2),
          C.cyl('hub_cap', 0.55, 1.7, (0, 0, 0), (math.pi / 2, 0, 0), steel, verts=16, bevel=0.1)]
    wp.append(V.arch('ring_a', R - 0.55, R - 0.1, 0.35, (0, 0.55, 0), 0, 360, yellow, steps=40))
    wp.append(V.arch('ring_b', R - 0.55, R - 0.1, 0.35, (0, -0.55, 0), 0, 360, yellow, steps=40))
    NB = 12
    for k in range(10):                        # spokes
        a = 2 * math.pi * (k + 0.5) / 10
        u = Vector((math.cos(a), 0, math.sin(a)))
        for y in (0.55, -0.55):
            wp.append(V.beam('spoke', u * 0.9 + Vector((0, y, 0)), u * (R - 0.4) + Vector((0, y, 0)), 0.3, 0.35, yellow, bevel=0.06))
    for k in range(NB):                        # buckets: cutting edge leads (wheel turns -Y = forward cut)
        a = 2 * math.pi * k / NB
        bk = C.join(bw_bucket('bucket%d' % k, orange, steel), 'bk%d' % k)
        # local +Z -> radial, local +X -> tangent direction of rotation
        bk.matrix_world = (Matrix.Rotation(-a, 4, 'Y') @ Matrix.Translation((0, 0, R + 0.1)) @
                           Matrix.Rotation(math.radians(0), 4, 'Y'))
        bpy.context.view_layer.update()
        C.bake_rot_scale([bk])
        wp.append(bk)
    wheel = C.join(wp, 'wheel')
    C.set_origin(wheel, (0, 0, 0))
    wheel.location = HUB + Vector((0, WY, 0))
    bpy.context.view_layer.update()
    C.parent_keep(wheel, boom)
    C.parent_keep(boom, upper)
    V.finish([bpy.data.objects['undercarriage']])
    C.export_usdz('machine_bucketwheel')


JOBS = {'tool_hand': tool_hand, 'tool_jackhammer': tool_jackhammer, 'dynamite': dynamite,
        'dynamite_bundle': dynamite_bundle, 'detonator': detonator, 'machine_bucketwheel': machine_bucketwheel}

if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(JOBS)
    for n in want:
        JOBS[n]()
