"""Write art3d/MODELS.md from the exported .usdz files (system python: pip install usd-core)."""
import os, glob
from pxr import Usd, UsdGeom, UsdShade

ROOT = '/home/user/Juegos-Iphone'
OUT = ROOT + '/ObraEnMarcha/Models'
MD = ROOT + '/art3d/MODELS.md'

ORDER = ['truck', 'worker', 'worker_idle', 'worker_walk', 'worker_run', 'worker_dig', 'worker_work', 'worker_swing',
         'worker_pickup', 'worker_cheer', 'worker_carry', 'tool_shovel', 'tool_pickaxe', 'wheelbarrow',
         'machine_skidsteer', 'machine_backhoe', 'machine_excavator', 'house_1', 'house_2', 'house_3', 'tree_1',
         'tree_2', 'tree_3', 'fence', 'water_tank', 'cone', 'bricks', 'relic_glyptodon', 'relic_coin', 'gold_nugget']
SOURCE = {
    'truck': 'propio (Blender) + ruedas Kenney Car Kit', 'worker': 'Kenney Mini Characters (rig rígido + clip dig propio)',
    'tool_shovel': 'Kenney Survival Kit', 'tool_pickaxe': 'Kenney Survival Kit',
    'wheelbarrow': 'propio + rueda Kenney Car Kit', 'machine_skidsteer': 'propio + ruedas Kenney Car Kit',
    'machine_backhoe': 'Kenney Car Kit tractor-shovel (recoloreado) + brazo propio', 'machine_excavator': 'propio',
    'house_1': 'Kenney City Kit Suburban (building-type-g, techo teja)', 'house_2': 'Kenney City Kit Suburban (building-type-m)',
    'house_3': 'Kenney City Kit Suburban (building-type-i)', 'tree_1': 'Kenney Road Block Kit (tree)',
    'tree_2': 'Kenney Nature Kit (tree_thin, recoloreado "eucalipto")', 'tree_3': 'Kenney Nature Kit (tree_palmDetailedTall, palmera)',
    'fence': 'propio (alambrado olímpico)', 'water_tank': 'propio (tanque elevado)', 'cone': 'Kenney Car Kit (cone)',
    'bricks': 'propio (pallet de ladrillos huecos)', 'relic_glyptodon': 'propio (caparazón fósil)', 'relic_coin': 'propio',
    'gold_nugget': 'propio',
}
KEY = ('wheel', 'dump_bed', 'dump_load', 'arm', 'stick', 'bucket', 'upper', 'undercarriage', 'loader', 'load',
       'chassis', 'body', 'hips', 'torso', 'head', 'leg_', 'hand_right', 'held_tool', 'rear_frame')


def info(path):
    st = Usd.Stage.Open(path)
    cache = UsdGeom.BBoxCache(Usd.TimeCode(0), ['default', 'render'])
    rng = cache.ComputeWorldBound(st.GetPseudoRoot()).ComputeAlignedRange()
    mn, mx = rng.GetMin(), rng.GetMax()
    tris, mats, nodes, texs = 0, set(), [], set()
    for p in st.Traverse():
        if p.IsA(UsdGeom.Mesh):
            tris += sum(c - 2 for c in (UsdGeom.Mesh(p).GetFaceVertexCountsAttr().Get() or []))
        elif p.GetTypeName() == 'Material':
            mats.add(p.GetName())
        elif p.GetTypeName() == 'Shader':
            a = p.GetAttribute('inputs:file')
            if a and a.Get():
                texs.add(os.path.basename(a.Get().path))
        elif p.IsA(UsdGeom.Xform) and p.GetParent() != st.GetPseudoRoot():
            n = p.GetName()
            if any(n.startswith(k) or n == k.rstrip('_') for k in KEY) and not n.endswith('_geo'):
                w = UsdGeom.Xformable(p).ComputeLocalToWorldTransform(Usd.TimeCode(0)).ExtractTranslation()
                path_rel = str(p.GetPath()).split('/', 2)[-1]
                nodes.append((path_rel, tuple(round(v, 2) for v in w)))
    anim = None
    if st.HasAuthoredTimeCodeRange():
        a, b, fps = st.GetStartTimeCode(), st.GetEndTimeCode(), st.GetTimeCodesPerSecond()
        anim = (int(a), int(b), fps, (b - a) / fps)
    return dict(size=[mx[i] - mn[i] for i in range(3)], mn=mn, mx=mx, tris=tris, mats=sorted(mats), nodes=nodes,
                anim=anim, kb=os.path.getsize(path) / 1024, texs=sorted(texs))


files = sorted(glob.glob(OUT + '/*.usdz'), key=lambda f: ORDER.index(os.path.basename(f)[:-5])
               if os.path.basename(f)[:-5] in ORDER else 999)
rows, details = [], []
for f in files:
    n = os.path.basename(f)[:-5]
    i = info(f)
    sx, sy, sz = i['size']
    anim = '%d–%d @%g fps (%.2f s)' % i['anim'] if i['anim'] else '—'
    rows.append('| `%s.usdz` | %.2f × %.2f × %.2f | %d | %.0f KB | %s | %s |' % (
        n, sx, sy, sz, i['tris'], i['kb'], anim, SOURCE.get(n, SOURCE['worker'] if n.startswith('worker') else '')))
    if i['nodes'] and not (n.startswith('worker_')):
        details.append('**%s.usdz** — nodos (ruta bajo `/%s`, posición del pivote en m, Y arriba):\n' % (n, n))
        for path, w in i['nodes']:
            details.append('- `%s` @ (%.2f, %.2f, %.2f)' % ((path,) + w))
        details.append('')

body = open(os.path.join(os.path.dirname(__file__), 'models_notes.md')).read()
table = '\n'.join(['| Archivo | Tamaño X × Y × Z (m) | Triángulos | Peso | Animación | Origen |',
                   '|---|---|---|---|---|---|'] + rows)
open(MD, 'w').write(body.replace('{{TABLE}}', table).replace('{{NODES}}', '\n'.join(details)))
print('wrote', MD)
