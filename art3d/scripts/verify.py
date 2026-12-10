"""Re-open every exported .usdz (with usd-core bundled in Blender AND Blender's USD importer),
report bounding box / relevant nodes / animation, and render art3d/preview_<name>.png.

usage: blender -b --python verify.py -- name1 name2 ...   (no names = all files in Models/)
"""
import bpy, sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import common as C
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
names = args or sorted(f[:-5] for f in os.listdir(C.OUT) if f.endswith('.usdz'))
REPORT = os.path.join(C.TMP, 'verify_report.json')
report = json.load(open(REPORT)) if os.path.exists(REPORT) else {}

KEYS = ('wheel', 'dump_bed', 'arm', 'bucket', 'boom', 'stick', 'cab', 'upper', 'track', 'held_tool',
        'head', 'torso', 'leg', 'loader', 'blade', 'lid', 'door')


def usd_info(path):
    from pxr import Usd, UsdGeom, UsdSkel, Gf
    st = Usd.Stage.Open(path)
    up = UsdGeom.GetStageUpAxis(st)
    mpu = UsdGeom.GetStageMetersPerUnit(st)
    t = Usd.TimeCode.Default()
    if any(p.IsA(UsdSkel.Root) for p in st.Traverse()):
        # skinned file: bake skinning in memory (never saved) so the bbox is the posed mesh
        t0 = st.GetStartTimeCode() if st.HasAuthoredTimeCodeRange() else 0.0
        UsdSkel.BakeSkinning(st.Traverse(), Gf.Interval(t0, t0))
        t = Usd.TimeCode(t0)
    cache = UsdGeom.BBoxCache(t, ['default', 'render'])
    rng = cache.ComputeWorldBound(st.GetPseudoRoot()).ComputeAlignedRange()
    mn, mx = rng.GetMin(), rng.GetMax()
    prims = [p for p in st.Traverse()]
    nodes = [str(p.GetPath()) for p in prims if p.IsA(UsdGeom.Xform)]
    nmesh = 0
    tris = 0
    for p in prims:
        if p.IsA(UsdGeom.Mesh):
            nmesh += 1
            fvc = UsdGeom.Mesh(p).GetFaceVertexCountsAttr().Get() or []
            tris += sum(c - 2 for c in fvc)
    mats = sorted(set(p.GetName() for p in prims if p.GetTypeName() == 'Material'))
    anim = None
    if st.HasAuthoredTimeCodeRange():
        anim = (st.GetStartTimeCode(), st.GetEndTimeCode(), st.GetTimeCodesPerSecond())
    return dict(up=up, mpu=mpu, min=[round(v, 3) for v in mn], max=[round(v, 3) for v in mx],
                size=[round(mx[i] - mn[i], 3) for i in range(3)], nodes=nodes, meshes=nmesh, tris=tris,
                materials=mats, anim=anim, bytes=os.path.getsize(path))


def setup_render(res=640):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE_NEXT'
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    try:
        sc.eevee.use_shadows = True
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = C.hex2lin('BFD9F2')
    bg.inputs['Strength'].default_value = 0.9
    sun = bpy.data.lights.new('sun', 'SUN')
    sun.energy = 3.2
    sun.angle = math.radians(6)
    sun.color = (1.0, 0.96, 0.88)
    so = bpy.data.objects.new('sun', sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    return sc


def ground(size, z=0.0, col='9BCB6B'):
    g = C.box('ground_preview', (size, size, 0.02), (0, 0, z - 0.01), C.mat('ground_prev', col, cull=False))
    return g


def camera_for(mn, mx, direction=(1.0, -1.15, 0.8), ortho=True):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new('cam')
    co = bpy.data.objects.new('cam', cam)
    sc.collection.objects.link(co)
    sc.camera = co
    c = (mn + mx) / 2
    d = Vector(direction).normalized()
    size = (mx - mn).length
    co.location = c + d * size * 3
    co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    if ortho:
        cam.type = 'ORTHO'
        cam.ortho_scale = size * 1.05
    cam.clip_end = size * 10
    return co


for n in names:
    path = os.path.join(C.OUT, n + '.usdz')
    info = usd_info(path)
    C.reset()
    bpy.ops.wm.usd_import(filepath=path, import_cameras=False, import_lights=False)
    objs = [o for o in bpy.context.scene.objects]
    sc = bpy.context.scene
    # Blender's USD importer keeps the file's Y-up coordinates: rotate back to Z-up for rendering
    holder = C.make_root('zup_holder')
    for o in C.top_level(objs):
        o.parent = holder
    holder.matrix_world = C.R_YUP.inverted()
    bpy.context.view_layer.update()
    mn, mx = C.bbox(objs)
    info['blender_import_ok'] = len([o for o in objs if o.type == 'MESH']) > 0
    info['blender_names'] = sorted(o.name for o in objs if any(k in o.name for k in KEYS) and o.type != 'MESH'
                                   or (o.type == 'MESH' and any(k in o.name for k in KEYS) and not o.name.endswith('_geo')))
    report[n] = info
    setup_render()
    if info['anim']:
        # show a representative frame
        sc.frame_set(int(info['anim'][0] + (info['anim'][1] - info['anim'][0]) * 0.35))
        mn, mx = C.bbox(objs)
    ext = mx - mn
    ground(max(ext.x, ext.y) * 6)
    # 1.75 m reference post for scale (grey stick) when the model is not tiny
    if max(ext) > 0.6:
        C.box('ref175', (0.08, 0.08, 1.75), (mn.x - 0.4, mx.y + 0.4, 0.875), C.mat('ref', 'E04848'))
        mn2, mx2 = C.bbox([o for o in bpy.context.scene.objects if o.name != 'ground_preview'])
        mn = Vector((min(mn.x, mn2.x), min(mn.y, mn2.y), 0))
        mx = Vector((max(mx.x, mx2.x), max(mx.y, mx2.y), max(mx.z, 1.75)))
    camera_for(mn, mx)
    sc.render.filepath = os.path.join(C.PREV, 'preview_%s.png' % n)
    bpy.ops.render.render(write_still=True)
    print('VERIFY', n, json.dumps({k: v for k, v in info.items() if k != 'nodes'}))

json.dump(report, open(REPORT, 'w'), indent=1)
