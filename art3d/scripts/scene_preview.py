"""Assemble a test scene from the exported .usdz files (re-imported, so it also checks they open)
and render art3d/scene_preview.png. Blender space: Z up."""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C
from mathutils import Vector, Matrix

src = open(os.path.join(os.path.dirname(__file__), 'verify.py')).read()
exec(src[src.index('def setup_render'):src.index('for n in names:')])

C.reset()


def place(name, loc, rotz=0.0, frame=None):
    before = set(bpy.data.objects)
    bpy.ops.wm.usd_import(filepath=os.path.join(C.OUT, name + '.usdz'), import_cameras=False, import_lights=False)
    new = [o for o in bpy.data.objects if o not in before]
    h = C.make_root('place_' + name)
    for o in C.top_level(new):
        o.parent = h
    h.matrix_world = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rotz), 4, 'Z') @ C.R_YUP.inverted()
    return h


sc = setup_render(1600)
sc.render.resolution_y = 1000
dirt, dirt_dark = C.mat('lot_dirt', 'B07A4C', cull=False), C.mat('pit_dirt', '8E5B37', cull=False)
grass = C.mat('grass', '8CCB5E', cull=False)
# ground with a 8 x 6 m pit, 2.5 m deep
PW, PD, DEPTH = 8.0, 6.0, 2.5
LOT = (22.0, 16.0)
lx, ly = LOT
G = 90.0
C.box('grass_n', (G, (G - ly) / 2, 0.2), (0, ly / 2 + (G - ly) / 4, -0.12), grass)
C.box('grass_s', (G, (G - ly) / 2, 0.2), (0, -ly / 2 - (G - ly) / 4, -0.12), grass)
C.box('grass_e', ((G - lx) / 2, ly, 0.2), (lx / 2 + (G - lx) / 4, 0, -0.12), grass)
C.box('grass_w', ((G - lx) / 2, ly, 0.2), (-lx / 2 - (G - lx) / 4, 0, -0.12), grass)
C.box('lot_n', (lx, (ly - PD) / 2, DEPTH), (0, PD / 2 + (ly - PD) / 4, -DEPTH / 2), dirt)
C.box('lot_s', (lx, (ly - PD) / 2, DEPTH), (0, -PD / 2 - (ly - PD) / 4, -DEPTH / 2), dirt)
C.box('lot_e', ((lx - PW) / 2, PD, DEPTH), (PW / 2 + (lx - PW) / 4, 0, -DEPTH / 2), dirt)
C.box('lot_w', ((lx - PW) / 2, PD, DEPTH), (-PW / 2 - (lx - PW) / 4, 0, -DEPTH / 2), dirt)
C.box('pit_floor', (PW, PD, 0.2), (0, 0, -DEPTH - 0.1), dirt_dark)
pile = C.uvsphere('dirt_pile', 1.0, (-6.0, -4.6, 0), dirt, seg=12, rings=6, scale=(2.0, 1.5, 1.1))
for v in pile.data.vertices:
    v.co.z = max(v.co.z, 0.0)

place('truck', (7.5, 1.5, 0), rotz=90)                    # facing +Y, bed next to the pit
place('machine_excavator', (-7.0, 1.0, 0), rotz=-15)      # arm reaching towards the pit
place('worker_dig', (1.0, -0.5, -DEPTH), rotz=200)        # digging inside the pit
place('worker_carry', (4.6, -4.2, 0), rotz=30)
place('wheelbarrow', (5.8, -3.6, 0), rotz=30)
place('machine_skidsteer', (-2.0, -6.0, 0), rotz=160)
place('relic_glyptodon', (-2.2, 1.4, -DEPTH), rotz=25)
place('gold_nugget', (2.5, 1.8, -DEPTH))
place('bricks', (-9.0, -5.5, 0), rotz=10)
for x, y in ((-PW / 2 - 0.4, -PD / 2 - 0.4), (PW / 2 + 0.4, -PD / 2 - 0.4), (-PW / 2 - 0.4, PD / 2 + 0.4)):
    place('cone', (x, y, 0))
place('tool_shovel', (3.9, -2.5, 0), rotz=40)
place('water_tank', (-10.0, 6.0, 0))
for i in range(7):
    place('fence', (-9.0 + i * 3.0, 8.2, 0), rotz=180)
# neighbourhood behind (house fronts = +X local -> rotate so they face the camera (-Y))
place('house_1', (-13.0, 16.0, 0), rotz=-90)
place('house_2', (0.0, 17.0, 0), rotz=-90)
place('house_3', (13.0, 16.0, 0), rotz=-90)
place('tree_2', (-6.5, 12.0, 0))
place('tree_1', (6.5, 11.5, 0))
place('tree_3', (19.0, 11.0, 0))
place('tree_1', (-19.0, 11.0, 0))
place('tree_3', (-3.0, 11.5, 0))

for f in (sc.frame_current,):
    sc.frame_set(10)

cam = bpy.data.cameras.new('cam')
co = bpy.data.objects.new('cam', cam)
sc.collection.objects.link(co)
sc.camera = co
target = Vector((0.0, 4.0, 0.5))
d = Vector((0.55, -1.0, 0.85)).normalized()
co.location = target + d * 42
co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
cam.lens = 40
cam.clip_end = 400
sc.render.filepath = os.path.join(C.ART, 'scene_preview.png')
bpy.ops.render.render(write_still=True)
print('SCENE OK')
