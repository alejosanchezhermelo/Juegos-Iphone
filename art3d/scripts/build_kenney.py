"""Kenney (CC0) models -> normalised .usdz: houses, trees, cone, shovel, pickaxe.
usage: blender -b --python build_kenney.py [-- name ...]"""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C

S = C.SRC
SUB = S + '/kenney_city-kit-suburban'
NAT = S + '/kenney_nature-kit'


def flat_recolor(objs, mapping, cull_off=()):
    """Nature Kit uses plain colour materials: recolour by material name."""
    done = {}
    for o in objs:
        if o.type != 'MESH':
            continue
        for i, m in enumerate(o.data.materials):
            if m is None:
                continue
            key = m.name.split('.')[0]
            if key in mapping:
                newname, hexcol = mapping[key]
                if newname not in done:
                    done[newname] = C.mat(newname, hexcol, rough=0.8, cull=key not in cull_off)
                o.data.materials[i] = done[newname]


def single_mesh(objs, name):
    meshes = [o for o in objs if o.type == 'MESH']
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    ob = C.join(meshes, name) if len(meshes) > 1 else meshes[0]
    ob.name = name
    ob.data.name = name + '_geo'
    for o in list(bpy.context.scene.objects):
        if o != ob:
            bpy.data.objects.remove(o)
    C.bake_rot_scale([ob])
    return ob


def house(name, glb, png, length):
    C.reset()
    objs = C.import_glb(os.path.join(SUB, glb))
    C.replace_colormap(objs, os.path.join(SUB, 'Textures', png))
    C.kenney_materials_tidy(objs)
    C.rotate_all(objs, math.radians(90))          # door side (-Y) -> +X
    ob = single_mesh(objs, name)
    C.normalize([ob], length, axis='len')
    C.export_usdz(name)


def simple(name, path, height, rot=90, axis='z', recolor=None, cull_off=(), tidy=True):
    C.reset()
    objs = C.import_glb(path)
    if recolor:
        flat_recolor(objs, recolor, cull_off)
    if tidy:
        C.kenney_materials_tidy([o for o in objs if o.type == 'MESH' and C.kenney_image(o)])
    if rot:
        C.rotate_all(objs, math.radians(rot))
    ob = single_mesh(objs, name)
    C.normalize([ob], height, axis=axis)
    C.export_usdz(name)


EUCALYPTUS = {'leafsGreen': ('leaves', '8DB38B'), 'woodBark': ('bark', 'DCCFB8')}
PALM = {'leafsGreen': ('leaves', '5DBB63'), 'woodBark': ('bark', 'B4895C')}

JOBS = {
    'house_1': lambda: house('house_1', 'building-type-g.glb', 'colormap_house_1.png', 9.5),
    'house_2': lambda: house('house_2', 'building-type-m.glb', 'colormap_house_2.png', 10.0),
    'house_3': lambda: house('house_3', 'building-type-i.glb', 'colormap_house_3.png', 9.0),
    'tree_1': lambda: simple('tree_1', S + '/kenney_road-block-kit/tree.glb', 6.5),
    'tree_2': lambda: simple('tree_2', NAT + '/tree_thin.glb', 13.0, recolor=EUCALYPTUS),
    'tree_3': lambda: simple('tree_3', NAT + '/tree_palmDetailedTall.glb', 8.0, recolor=PALM,
                             cull_off=('leafsGreen',)),
    'cone': lambda: simple('cone', S + '/kenney_car-kit/cone.glb', 0.70),
    'tool_shovel': lambda: simple('tool_shovel', S + '/kenney_survival-kit/tool-shovel.glb', 1.20),
    'tool_pickaxe': lambda: simple('tool_pickaxe', S + '/kenney_survival-kit/tool-pickaxe.glb', 0.95),
}

if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(JOBS)
    for n in want:
        JOBS[n]()
