"""Shared helpers for the Obra en Marcha 3D asset pipeline (Blender 4.2, run headless).

Conventions for every exported model:
  * metres, Y up (USD upAxis = "Y", metersPerUnit = 1)
  * origin at the centre of the base (min Y = 0)
  * the "front" of vehicles / characters looks to +X
  * flat PBR colours (UsdPreviewSurface) or the tiny Kenney colormap texture

Build scripts model in Blender space (Z up, front = +X).  `export_usdz` converts the
whole scene to Y-up *in the data itself* (no rotated root node), so every node in
SceneKit has a clean local frame: wheels spin around their local Z axis, etc.
"""
import bpy, bmesh, math, os, sys, shutil, subprocess
from mathutils import Matrix, Vector, Euler, Quaternion

ROOT = '/home/user/Juegos-Iphone'
ART = ROOT + '/art3d'
PREV = os.environ.get('PREVIEW_DIR', ART)
SRC = ART + '/sources'
OUT = os.environ.get('MODELS_OUT', ROOT + '/ObraEnMarcha/Models')   # override to test builds
TMP = '/tmp/claude-0/s/431543748907/scratchpad/build'
os.makedirs(TMP, exist_ok=True)
os.makedirs(OUT, exist_ok=True)

# Blender Z-up -> USD Y-up : (x, y, z) -> (x, z, -y)
R_YUP = Matrix.Rotation(-math.pi / 2, 4, 'X')


# --------------------------------------------------------------------------- scene
def reset():
    _MATS.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = 24
    sc.unit_settings.system = 'METRIC'
    sc.unit_settings.scale_length = 1.0
    return sc


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    # glTF importer may create bone-shape helper objects that are not linked
    return [o for o in new if o.name in bpy.context.scene.objects]


def top_level(objs):
    return [o for o in objs if o.parent is None or o.parent not in objs]


# ------------------------------------------------------------------------- colours
def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex2lin(h):
    h = h.lstrip('#')
    return tuple(srgb_to_lin(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (1.0,)


# Palette taken from the Kenney colormaps (flat strips) so custom models match them.
PAL = {
    'yellow': 'FFC044', 'yellow_hi': 'FFC214', 'orange': 'FF7E44', 'red': 'CF534F',
    'dark': '38383D', 'darkgrey': '4F5260', 'grey': '868BA1', 'lightgrey': 'A0A8C9',
    'white': 'F4F4F6', 'glass': 'A9C9F0', 'black': '2A2A30', 'rim': 'C9CEDB',
    'brown': 'B06041', 'wood': 'C98A55', 'darkwood': '8A553A', 'skin': 'F2BF99',
    'green': '61CB8B', 'leaf': '5DBB63', 'leaf_dark': '3E9A55', 'bark': '9C6B4B',
    'brick': 'C8553D', 'brick_dark': 'A9442F', 'mortar': 'E2C3AB', 'concrete': 'B9B4AE',
    'dirt': '9B6A45', 'dirt_dark': '7A4F33', 'gold': 'F4C430', 'bronze': 'B8843A',
    'bone': 'E8D9B5', 'bone_dark': 'C2A878', 'bone_spot': 'A98C5E', 'water_blue': '6794D9',
    'tank_black': '3A3B42', 'steel': '9AA0AE', 'cone_orange': 'FF6A2B', 'cone_white': 'FFFFFF',
}

_MATS = {}


# simple PBR presets (roughness, metallic) for the named palette colours
PBR = {'yellow': (0.38, 0.0), 'orange': (0.4, 0.0), 'orange_dark': (0.42, 0.0), 'red': (0.45, 0.0),
       'dark': (0.6, 0.05), 'darkgrey': (0.55, 0.15), 'grey': (0.5, 0.25), 'steel': (0.32, 0.65),
       'chrome': (0.18, 0.8), 'glass': (0.08, 0.1), 'black': (0.85, 0.0), 'rubber': (0.9, 0.0),
       'rim': (0.4, 0.45), 'headlight': (0.15, 0.1), 'dirt': (0.95, 0.0), 'dirt_dark': (0.95, 0.0)}


def mat(name, hexcol=None, rough=None, metal=None, cull=True):
    """Principled material (exported as UsdPreviewSurface). Roughness/metal from PBR presets."""
    if name in _MATS:
        return _MATS[name]
    pr, pm = PBR.get(name, (0.7, 0.0))
    rough = pr if rough is None else rough
    metal = pm if metal is None else metal
    hexcol = hexcol or PAL[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = hex2lin(hexcol)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    m.diffuse_color = hex2lin(hexcol)
    m.use_backface_culling = cull
    _MATS[name] = m
    return m


# ------------------------------------------------------------------ mesh builders
def _new_obj(name, bm, material=None, parent=None, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name + '_geo')
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if material is not None:
        if isinstance(material, (list, tuple)):
            for m in material:
                me.materials.append(m)
        else:
            me.materials.append(material)
    ob.location = loc
    if parent is not None:
        ob.parent = parent
    smooth(ob)
    return ob


SMOOTH_ANGLE = math.radians(35)


def smooth(ob, angle=None):
    """Smooth shading with 'auto smooth' (edges sharper than `angle` stay hard)."""
    me = ob.data
    me.shade_smooth()
    me.set_sharp_from_angle(angle=SMOOTH_ANGLE if angle is None else angle)


def _bevel(bm, width, segments=1, edges=None):
    if width <= 0:
        return
    edges = edges if edges is not None else list(bm.edges)
    bmesh.ops.bevel(bm, geom=edges, offset=width, offset_type='OFFSET', segments=segments,
                    profile=0.5, affect='EDGES', clamp_overlap=True)


def bm_box(size, center=(0, 0, 0), bevel=0.0, seg=1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    _bevel(bm, bevel, seg)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def box(name, size, center=(0, 0, 0), material=None, bevel=0.0, seg=1, parent=None):
    """Box whose geometry is centred at `center` (object origin stays at 0)."""
    return _new_obj(name, bm_box(size, center, bevel, seg), material, parent)


def bm_cyl(r, depth, verts=16, r2=None, bevel=0.0, seg=1, cap=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=verts,
                          radius1=r, radius2=r if r2 is None else r2, depth=depth)
    if bevel > 0:
        # bevel only the rim edges (edges between cap and side)
        rim = [e for e in bm.edges if len(e.link_faces) == 2 and
               abs(e.link_faces[0].normal.z) > 0.9 != abs(e.link_faces[1].normal.z) > 0.9]
        rim = [e for e in bm.edges if len(e.link_faces) == 2 and
               (abs(e.link_faces[0].normal.z) > 0.9) != (abs(e.link_faces[1].normal.z) > 0.9)]
        _bevel(bm, bevel, seg, rim)
    return bm


def xform_bm(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    if scale is not None:
        m = m @ Matrix.Diagonal(Vector(scale)).to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def cyl(name, r, depth, loc=(0, 0, 0), rot=(0, 0, 0), material=None, verts=16, r2=None,
        bevel=0.0, seg=1, parent=None, scale=None):
    bm = bm_cyl(r, depth, verts, r2, bevel, seg)
    xform_bm(bm, loc, rot, scale)
    return _new_obj(name, bm, material, parent)


def sphere(name, r, loc=(0, 0, 0), material=None, subdiv=2, scale=None, parent=None, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    xform_bm(bm, loc, rot, scale)
    return _new_obj(name, bm, material, parent)


def uvsphere(name, r, loc=(0, 0, 0), material=None, seg=12, rings=8, scale=None, parent=None, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    xform_bm(bm, loc, rot, scale)
    return _new_obj(name, bm, material, parent)


def poly_prism(name, pts2d, depth, axis='Y', center=0.0, material=None, bevel=0.0, parent=None):
    """Extrude a 2D polygon (list of (a,b)) along `axis`. For axis 'Y' the points are (x,z)."""
    bm = bmesh.new()
    vs = []
    for a, b in pts2d:
        if axis == 'Y':
            vs.append(bm.verts.new((a, center - depth / 2, b)))
        elif axis == 'X':
            vs.append(bm.verts.new((center - depth / 2, a, b)))
        else:
            vs.append(bm.verts.new((a, b, center - depth / 2)))
    f = bm.faces.new(vs)
    bm.normal_update()
    d = {'Y': (0, depth, 0), 'X': (depth, 0, 0), 'Z': (0, 0, depth)}[axis]
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=Vector(d), verts=nv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _bevel(bm, bevel, 1)
    return _new_obj(name, bm, material, parent)


def join(objs, name):
    objs = [o for o in objs if o is not None]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name + '_geo'
    return ob


def set_origin(ob, point):
    """Move object origin to world `point` without moving geometry (object must be unparented)."""
    bpy.context.view_layer.update()
    point = Vector(point)
    mw = ob.matrix_world.copy()
    local = mw.inverted() @ point
    ob.data.transform(Matrix.Translation(-local))
    ob.matrix_world = mw @ Matrix.Translation(local)


def parent_keep(child, parent):
    bpy.context.view_layer.update()
    mw = child.matrix_world.copy()
    child.parent = parent
    child.matrix_world = mw


def make_root(name):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.empty_display_size = 0.5
    return e


# -------------------------------------------------------------------- transforms
def bake_rot_scale(objs):
    """Bake rotation+scale of every object into its mesh so each node keeps only a
    translation (clean pivots for SceneKit). Processes parents before children."""
    worlds = {o: o.matrix_world.copy() for o in objs}
    done = set()

    def depth(o):
        d = 0
        while o.parent is not None:
            d += 1
            o = o.parent
        return d
    for o in sorted(objs, key=depth):
        W = worlds[o]
        T = Matrix.Translation(W.to_translation())
        if o.type == 'MESH':
            if o.data.users > 1:
                o.data = o.data.copy()
            o.data.transform(T.inverted() @ W)
        o.matrix_world = T
        bpy.context.view_layer.update()
        done.add(o)


def normalize(objs, target=None, axis='len', ground=True, center=True):
    """Uniformly scale a set of objects (world space) so the bbox dimension `axis`
    ('x','y','z','len'=max(x,y)) equals `target`, then put min z at 0 and centre x,y."""
    bpy.context.view_layer.update()
    mn, mx = bbox(objs)
    dims = mx - mn
    s = 1.0
    if target:
        ref = {'x': dims.x, 'y': dims.y, 'z': dims.z, 'len': max(dims.x, dims.y)}[axis]
        s = target / ref
    off = Vector((-(mn.x + mx.x) / 2 if center else 0, -(mn.y + mx.y) / 2 if center else 0,
                  -mn.z if ground else 0))
    M = Matrix.Diagonal((s, s, s, 1)) @ Matrix.Translation(off)
    tops = top_level(objs)
    for o in tops:
        o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()
    bake_rot_scale(objs)
    return s


def rotate_all(objs, angle_z):
    M = Matrix.Rotation(angle_z, 4, 'Z')
    for o in top_level(objs):
        o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()


def bbox(objs):
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type != 'MESH':
            continue
        oe = o.evaluated_get(dg)
        for v in oe.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3):
                mn[i] = min(mn[i], w[i])
                mx[i] = max(mx[i], w[i])
    return mn, mx


# -------------------------------------------------------------- kenney helpers
def kenney_image(ob):
    for m in ob.data.materials:
        if m and m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image:
                    return n.image
    return None


def replace_colormap(objs, png_path, matname='colormap'):
    """Point every Kenney 'colormap' material of objs at a different (edited) png."""
    img = bpy.data.images.load(png_path, check_existing=False)
    img.name = os.path.basename(png_path)
    for o in objs:
        if o.type != 'MESH':
            continue
        for m in o.data.materials:
            if m and m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == 'TEX_IMAGE':
                        n.image = img
    return img


def kenney_materials_tidy(objs, name='colormap'):
    """Unify Kenney materials, make them opaque, culled, roughness ~0.6."""
    for o in objs:
        if o.type != 'MESH':
            continue
        for m in o.data.materials:
            if not m:
                continue
            m.use_backface_culling = True
            m.blend_method = 'OPAQUE'
            if m.use_nodes:
                nt = m.node_tree
                for n in list(nt.nodes):   # drop identity UV Mapping nodes (UsdTransform2d)
                    if n.type == 'MAPPING':
                        src = n.inputs['Vector'].links[0].from_socket if n.inputs['Vector'].links else None
                        dsts = [l.to_socket for l in n.outputs['Vector'].links]
                        nt.nodes.remove(n)
                        if src:
                            for d in dsts:
                                nt.links.new(src, d)
                b = m.node_tree.nodes.get('Principled BSDF')
                if b:
                    b.inputs['Roughness'].default_value = 0.65
                    b.inputs['Metallic'].default_value = 0.0


# ------------------------------------------------------------------------ export
def to_yup(objs=None):
    """Convert the scene data to Y-up in place: world W -> R W R^-1, mesh v -> R v."""
    objs = objs or list(bpy.context.scene.objects)
    worlds = {o: o.matrix_world.copy() for o in objs}
    meshes = set()
    for o in objs:
        if o.type == 'MESH' and o.data not in meshes:
            o.data.transform(R_YUP)
            meshes.add(o.data)

    def depth(o):
        d = 0
        while o.parent is not None:
            d += 1
            o = o.parent
        return d
    for o in sorted(objs, key=depth):
        o.matrix_world = R_YUP @ worlds[o] @ R_YUP.inverted()
        bpy.context.view_layer.update()


def export_usdz(name, animated=False, already_yup=False, frame_range=None, fname=None, skinned=False):
    """Export whole scene to OUT/<fname or name>.usdz with root prim /<name>."""
    sc = bpy.context.scene
    for o in list(sc.objects):
        if o.type in ('CAMERA', 'LIGHT'):
            bpy.data.objects.remove(o)
    if not already_yup:
        to_yup()
    for o in sc.objects:
        if o.type == 'MESH' and not o.data.name.endswith('_geo'):
            o.data.name = o.name + '_geo'
    if frame_range:
        sc.frame_start, sc.frame_end = frame_range
    fname = fname or name
    tdir = os.path.join(TMP, fname)
    shutil.rmtree(tdir, ignore_errors=True)
    os.makedirs(tdir)
    tmp_usdc = os.path.join(tdir, fname + '.usdc')
    # give every texture a unique file name (several Kenney kits all call theirs colormap.png)
    os.makedirs(os.path.join(tdir, 'src'), exist_ok=True)
    used = [im for im in bpy.data.images if im.users > 0 and im.type == 'IMAGE']
    for i, im in enumerate(used):
        base = os.path.splitext(os.path.basename(im.filepath or im.name))[0] or 'tex'
        base = ''.join(ch if ch.isalnum() or ch in '_-' else '_' for ch in base)
        uniq = '%s_%s_%d.png' % (fname, base, i)
        path = os.path.join(tdir, 'src', uniq)
        src = bpy.path.abspath(im.filepath) if im.filepath else ''
        if not im.packed_file and src and os.path.exists(src):
            shutil.copyfile(src, path)
        else:
            im.filepath_raw = path
            im.file_format = 'PNG'
            im.save()
            if im.packed_file:
                im.unpack(method='REMOVE')
        im.filepath = path
        im.name = uniq
    bpy.ops.wm.usd_export(filepath=tmp_usdc, selected_objects_only=False, visible_objects_only=True,
                          export_animation=animated, export_hair=False, export_uvmaps=True,
                          export_normals=True, export_materials=True, generate_preview_surface=True,
                          export_textures=True, overwrite_textures=True, relative_paths=True,
                          convert_orientation=False, root_prim_path='/' + name,
                          export_cameras=False, export_lights=False, export_custom_properties=False,
                          export_armatures=skinned, export_shapekeys=False, only_deform_bones=False,
                          convert_world_material=False, xform_op_mode='TRS')
    from pxr import Usd, UsdGeom, UsdUtils, Sdf
    st = Usd.Stage.Open(tmp_usdc)
    UsdGeom.SetStageUpAxis(st, UsdGeom.Tokens.y)
    UsdGeom.SetStageMetersPerUnit(st, 1.0)
    st.SetDefaultPrim(st.GetPrimAtPath('/' + name))
    for p in st.Traverse():            # drop declared-but-empty xform ops (e.g. on SkelRoot)
        if p.IsA(UsdGeom.Xformable):
            xf = UsdGeom.Xformable(p)
            ops = xf.GetOrderedXformOps()
            if ops and all(op.GetAttr().Get() is None and not op.GetAttr().GetTimeSamples() for op in ops):
                xf.ClearXformOpOrder()
                for op in ops:
                    p.RemoveProperty(op.GetAttr().GetName())
    st.GetRootLayer().Save()
    out = os.path.join(OUT, fname + '.usdz')
    if os.path.exists(out):
        os.remove(out)
    cwd = os.getcwd()
    os.chdir(tdir)
    ok = UsdUtils.CreateNewUsdzPackage(Sdf.AssetPath(tmp_usdc), out)
    os.chdir(cwd)
    print('EXPORTED', out, ok, os.path.getsize(out))
    return out
