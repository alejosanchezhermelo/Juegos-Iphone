"""Kenney Mini Characters 'character-worker' (CC0) -> rigid-node rig for SceneKit.

The skinned glTF (every vertex weighted 100% to one bone) is split into one mesh per bone,
each parented to an Xform node that replaces the bone. Kenney's animations (and a custom
'dig' clip) are baked onto those nodes as plain transform animation, which SceneKit plays
reliably from USDZ.  Final frame: Y up, faces +X, left = -Z, right = +Z, height 1.75 m.

Output: worker.usdz (idle loop) + worker_<clip>.usdz (same hierarchy, one clip each).
"""
import bpy, bmesh, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C
from mathutils import Matrix, Vector, Quaternion, Euler

GLB = C.SRC + '/kenney_mini-characters/character-worker.glb'
SHOVEL = C.SRC + '/kenney_survival-kit/tool-shovel.glb'
HEIGHT = 1.75
FPS = 24
NAME = {'root': 'hips', 'leg-left': 'leg_left', 'leg-right': 'leg_right', 'torso': 'torso',
        'arm-left': 'arm_left', 'arm-right': 'arm_right', 'head': 'head'}
# exported clip name -> Kenney action
CLIPS = {'idle': 'idle', 'walk': 'walk', 'run': 'sprint', 'pickup': 'pick-up', 'work': 'interact-right',
         'swing': 'attack-melee-right', 'cheer': 'emote-yes', 'carry': 'holding-both'}


def build():
    C.reset()
    objs = C.import_glb(GLB)
    C.replace_colormap(objs, C.SRC + '/kenney_mini-characters/Textures/colormap_worker.png')
    C.kenney_materials_tidy(objs)
    # hard-hat faces (cell 0,3 shared with the boots) -> new vivid-yellow cell (5,1)
    # torso faces in the blue cell (0,1) -> orange cell (6,1): safety vest over blue overalls
    for o in objs:
        if o.type != 'MESH':
            continue
        gn = {g.index: g.name for g in o.vertex_groups}
        uv = o.data.uv_layers.active.data
        for poly in o.data.polygons:
            us = [uv[i].uv for i in poly.loop_indices]
            u = sum(x[0] for x in us) / len(us)
            v = sum(x[1] for x in us) / len(us)
            cell = (int(u * 512) // 64, int((1 - v) * 512) // 128)
            vg = o.data.vertices[poly.vertices[0]].groups
            bone = gn[max(vg, key=lambda g: g.weight).group] if vg else ''
            shift = None
            if 'head' in o.name and cell == (0, 3):
                shift = (0.625, 0.5)
            elif bone == 'torso' and cell == (0, 1):
                shift = (0.75, 0.0)
            if shift:
                for i in poly.loop_indices:
                    uv[i].uv = (uv[i].uv[0] + shift[0], uv[i].uv[1] + shift[1])
    arm = [o for o in objs if o.type == 'ARMATURE'][0]
    meshes = [o for o in objs if o.type == 'MESH' and o.vertex_groups]
    for o in objs:
        if o.type == 'MESH' and not o.vertex_groups:
            bpy.data.objects.remove(o)
    if arm.animation_data:
        for tr in arm.animation_data.nla_tracks:
            tr.mute = True
    # rest-pose height
    arm.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    mn, mx = C.bbox(meshes)
    s = HEIGHT / (mx.z - mn.z)
    G = C.R_YUP @ Matrix.Rotation(math.radians(90), 4, 'Z') @ Matrix.Diagonal((s, s, s, 1)) @ \
        Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
    arm.data.pose_position = 'POSE'

    # --- nodes replacing bones (translation-only rest transforms)
    nodes, rest = {}, {}
    for b in arm.data.bones:      # parents come first in this list
        e = C.make_root(NAME[b.name])
        e.empty_display_size = 0.1
        e.rotation_mode = 'QUATERNION'
        Wb = G @ arm.matrix_world @ b.matrix_local
        rest[b.name] = Matrix.Translation(Wb.to_translation())
        if b.parent:
            e.parent = nodes[b.parent.name]
        e.matrix_world = rest[b.name]
        bpy.context.view_layer.update()
        nodes[b.name] = e

    # --- split meshes per bone
    for o in meshes:
        gnames = {g.index: g.name for g in o.vertex_groups}
        owner = {}
        for v in o.data.vertices:
            if v.groups:
                owner[v.index] = gnames[max(v.groups, key=lambda g: g.weight).group]
        for bname in set(owner.values()):
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.verts.ensure_lookup_table()
            kill = [f for f in bm.faces if owner.get(f.verts[0].index) != bname]
            bmesh.ops.delete(bm, geom=kill, context='FACES')
            if not bm.faces:
                bm.free()
                continue
            part = '%s_%s' % (NAME[bname], 'head' if 'head' in o.name and bname != 'head' else 'mesh')
            if 'head' in o.name and bname == 'head':
                part = 'head_mesh'
            if bpy.data.objects.get(part):
                part = part + '2'
            me = bpy.data.meshes.new(part + '_geo')
            bm.to_mesh(me)
            for m in o.data.materials:
                me.materials.append(m)
            bm.free()
            me.transform(rest[bname].inverted() @ G @ o.matrix_world)
            ob = bpy.data.objects.new(part, me)
            bpy.context.scene.collection.objects.link(ob)
            ob.parent = nodes[bname]
            ob.matrix_parent_inverse = Matrix.Identity(4)
            ob.matrix_basis = Matrix.Identity(4)
    for o in meshes:
        bpy.data.objects.remove(o)

    # --- hand attachment point + held shovel
    ar = [o for o in bpy.data.objects if o.parent == nodes['arm-right'] and o.type == 'MESH'][0]
    bpy.context.view_layer.update()
    pts = [ar.matrix_world @ v.co for v in ar.data.vertices]
    lowy = min(p.y for p in pts)
    hp = [p for p in pts if p.y < lowy + 0.05]
    hand = Vector((sum(p.x for p in hp) / len(hp), lowy + 0.07, sum(p.z for p in hp) / len(hp)))
    hnode = C.make_root('hand_right')
    hnode.empty_display_size = 0.05
    hnode.parent = nodes['arm-right']
    hnode.matrix_world = Matrix.Translation(hand)
    sobjs = C.import_glb(SHOVEL)
    C.kenney_materials_tidy(sobjs)
    sh = [o for o in sobjs if o.type == 'MESH'][0]
    sh.name = 'held_tool'
    sh.data.name = 'held_tool_geo'
    smn, smx = C.bbox([sh])
    k = 0.9 / (smx.z - smn.z)                  # 0.9 m shovel (chibi proportions)
    # Kenney shovel: blade on top. Flip it (blade down) and grip the shaft 62% up from the tip
    # (0.56 m) so with the arm hanging the blade just rests on the ground.
    grip = Vector(((smn.x + smx.x) / 2, (smn.y + smx.y) / 2, smx.z - 0.62 * (smx.z - smn.z)))
    Ms = Matrix.Rotation(math.radians(180), 4, 'X') @ Matrix.Diagonal((k, k, k, 1)) @ Matrix.Translation(-grip)
    Mtool = Matrix.Rotation(math.radians(90), 4, 'Y') @ C.R_YUP @ Ms    # blade down (-Y), facing +X
    sh.data.transform(Mtool)
    sh.matrix_world = Matrix.Identity(4)
    sh.parent = hnode
    sh.matrix_parent_inverse = Matrix.Identity(4)
    sh.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    return arm, nodes, rest, G


def clear_anim(nodes):
    for e in list(nodes.values()) + [bpy.data.objects['hand_right']]:
        e.animation_data_clear()


def bake_kenney(arm, nodes, rest, G, action_name):
    act = [a for a in bpy.data.actions if a.name.startswith(action_name + '_')][0]
    arm.animation_data.action = act
    n = int(round(act.frame_range[1]))
    Gi = G.inverted()
    sc = bpy.context.scene
    for f in range(0, n + 1):
        sc.frame_set(f)
        world = {}
        for b in arm.data.bones:
            pb = arm.pose.bones[b.name]
            P = arm.matrix_world @ pb.matrix
            B = arm.matrix_world @ b.matrix_local
            world[b.name] = G @ P @ B.inverted() @ Gi @ rest[b.name]
        for b in arm.data.bones:
            e = nodes[b.name]
            L = world[b.name] if not b.parent else world[b.parent.name].inverted() @ world[b.name]
            loc, rot, scl = L.decompose()
            e.location, e.rotation_quaternion, e.scale = loc, rot, scl
            for path in ('location', 'rotation_quaternion', 'scale'):
                e.keyframe_insert(path, frame=f)
    return n


def key_pose(nodes, frame, pose):
    """pose: {node: (rot_euler_degrees(x,y,z), loc_offset)} in the node's local (Y-up) frame."""
    for bname, e in nodes.items():
        rx, ry, rz = pose.get(NAME[bname], ((0, 0, 0), None))[0]
        off = pose.get(NAME[bname], ((0, 0, 0), None))[1]
        base = e.get('rest_loc')
        e.rotation_quaternion = Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_quaternion()
        e.location = Vector(base) + (Vector(off) if off else Vector())
        e.scale = (1, 1, 1)
        for path in ('location', 'rotation_quaternion', 'scale'):
            e.keyframe_insert(path, frame=frame)


def dig(nodes):
    """Custom shovel-digging loop (36 frames @24 fps = 1.5 s). +Z rot swings arms forward,
    -Z rot bends the torso forward."""
    for e in nodes.values():
        e['rest_loc'] = tuple(e.location)
    poses = [
        (0,  {'torso': ((0, 0, -15), None), 'arm_right': ((0, 0, 55), None), 'arm_left': ((-12, 0, 70), None),
              'head': ((0, 0, 10), None)}),
        (8,  {'torso': ((0, 0, -28), None), 'arm_right': ((0, 0, 58), None), 'arm_left': ((-12, 0, 72), None),
              'hips': ((0, 0, 0), (0, -0.06, 0)), 'leg_left': ((0, 0, 18), None), 'leg_right': ((0, 0, -12), None),
              'head': ((0, 0, 22), None)}),
        (14, {'torso': ((0, 0, -30), None), 'arm_right': ((0, 0, 52), None), 'arm_left': ((-12, 0, 66), None),
              'hips': ((0, 0, 0), (0, -0.07, 0)), 'leg_left': ((0, 0, 20), None), 'leg_right': ((0, 0, -14), None),
              'head': ((0, 0, 22), None)}),
        (22, {'torso': ((0, 0, -10), None), 'arm_right': ((0, 0, 85), None), 'arm_left': ((-12, 0, 100), None),
              'head': ((0, 0, 5), None)}),
        (28, {'torso': ((0, 25, -4), None), 'arm_right': ((0, 0, 115), None), 'arm_left': ((-12, 0, 125), None),
              'head': ((0, 12, 0), None)}),
        (36, None),
    ]
    first = poses[0][1]
    for f, p in poses:
        key_pose(nodes, f, p if p is not None else first)
    return 36


def export_clip(name, fname, arm, nodes, rest, G, kind):
    clear_anim(nodes)
    if kind == 'dig':
        n = dig(nodes)
    else:
        n = bake_kenney(arm, nodes, rest, G, kind)
    sc = bpy.context.scene
    # hide armature from export (data is already baked)
    arm.hide_viewport = True
    arm.hide_render = True
    arm.hide_set(True)
    C.export_usdz('worker', animated=True, already_yup=True, frame_range=(0, n), fname=fname)
    return n


if __name__ == '__main__':
    ranges = {}
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['worker'] + list(CLIPS) + ['dig']
    for clip in want:
        arm, nodes, rest, G = build()
        if clip == 'worker':
            n = export_clip('worker', 'worker', arm, nodes, rest, G, 'idle')
        elif clip == 'dig':
            n = export_clip('worker', 'worker_dig', arm, nodes, rest, G, 'dig')
        else:
            n = export_clip('worker', 'worker_' + clip, arm, nodes, rest, G, CLIPS[clip])
        ranges[clip] = n
        print('CLIP', clip, n)
