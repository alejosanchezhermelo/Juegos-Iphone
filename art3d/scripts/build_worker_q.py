"""Obrero v2: Quaternius 'Ultimate Animated Character Pack' Worker_Male (CC0), skinned (UsdSkel).
Recoloured (casco amarillo, chaleco naranja, camisa clara, pantalón azul, piel), 1.75 m, faces +X.
A shovel ('held_tool') is skinned 100 % to the right fist. Clips baked one per file.
Y-up is obtained with a parent node 'rig' (rotation only on that inner node; /worker itself is clean).
usage: blender -b --python build_worker_q.py [-- clip ...]"""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import common as C
from mathutils import Matrix, Vector

FBX = C.SRC + '/quaternius_ultimate-animated-character/Worker_Male.fbx'
SHOVEL = C.SRC + '/kenney_survival-kit/tool-shovel.glb'
HEIGHT = 1.75
PRE = 'CharacterArmature|CharacterArmature|'
# file suffix -> (source action or custom, fps)
CLIPS = {'worker': ('Idle', 24), 'idle': ('Idle', 24), 'walk': ('Walk', 24), 'run': ('Walk', 40),
         'carry': ('Walk_Carry', 24), 'pickup': ('PickUp', 24), 'work': ('Punch', 24),
         'cheer': ('Victory', 24), 'dig': ('dig', 24), 'swing': ('swing', 24)}
COLORS = {'Skin': ('skin', 'C98D66', 0.6), 'Face': ('eyes', '2B2B33', 0.5), 'Hat': ('helmet', 'FFC21A', 0.35),
          'Vest': ('vest', 'FF6A13', 0.55), 'Shirt': ('shirt', 'E3E9EE', 0.7), 'Pants': ('pants', '3D5A9E', 0.75)}


def build():
    C.reset()
    bpy.ops.import_scene.fbx(filepath=FBX)
    arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
    body = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
    arm.name, body.name = 'skeleton', 'body'
    body.data.name = 'body_geo'
    for i, m in enumerate(body.data.materials):
        key = m.name.split('.')[0]
        if key in COLORS:
            n, h, r = COLORS[key]
            body.data.materials[i] = C.mat(n, h, rough=r)
    body.data.shade_smooth()
    body.data.set_sharp_from_angle(angle=math.radians(40))
    # scale + face +X via the armature object transform
    arm.animation_data.action = bpy.data.actions[PRE + 'Idle']
    bpy.context.scene.frame_set(1)
    arm.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    mn, mx = C.bbox([body])
    s = HEIGHT / (mx.z - mn.z)
    arm.data.pose_position = 'POSE'
    arm.matrix_world = Matrix.Rotation(math.radians(90), 4, 'Z') @ Matrix.Diagonal((s, s, s, 1)) @ arm.matrix_world
    bpy.context.view_layer.update()
    # bake rotation/scale into the data (USD exporter drops the armature object rotation)
    bpy.ops.object.select_all(action='DESELECT')
    for o in (arm, body):
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for act in bpy.data.actions:                # bone-space translations must follow the scale
        for fc in act.fcurves:
            if fc.data_path.endswith('location'):
                for kp in fc.keyframe_points:
                    kp.co.y *= s
                    kp.handle_left.y *= s
                    kp.handle_right.y *= s
    s = 1.0
    # Y-up: parent everything under 'rig' rotated -90 deg about X
    rig = C.make_root('rig')
    arm.parent = rig
    rig.matrix_world = C.R_YUP
    bpy.context.view_layer.update()
    return arm, body


def attach_shovel(arm, ref_action):
    """Shovel skinned 100 % to Fist.R. Its rest placement is solved so that in frame 0 of the
    'dig' clip the shaft runs from the right fist forward-down (blade in front of the feet)."""
    sobjs = C.import_glb(SHOVEL)
    C.kenney_materials_tidy(sobjs)
    sh = [o for o in sobjs if o.type == 'MESH'][0]
    sh.name, sh.data.name = 'held_tool', 'held_tool_geo'
    smn, smx = C.bbox([sh])
    k = 1.05 / (smx.z - smn.z)
    grip = Vector(((smn.x + smx.x) / 2, (smn.y + smx.y) / 2, smn.z + 0.60 * (smx.z - smn.z)))   # Kenney shovel: handle at -Z, blade at +Z
    arm.animation_data.action = ref_action
    bpy.context.scene.frame_set(0)
    pb = arm.pose.bones['Fist.R']
    P = pb.matrix.copy()
    hand = P @ Vector((0, pb.bone.length * 0.5, 0))
    d = Vector((0.72, 0.0, -0.69)).normalized()          # from grip towards the blade
    x_ax = Vector((0, 1, 0))
    y_ax = d.cross(x_ax)
    R = Matrix((x_ax, y_ax, d)).transposed().to_4x4()    # local +Z (blade) -> d
    desired = Matrix.Translation(hand) @ R @ Matrix.Diagonal((k, k, k, 1)) @ Matrix.Translation(-grip)
    rest = pb.bone.matrix_local @ P.inverted() @ desired
    sh.data.transform(rest)
    sh.matrix_world = Matrix.Identity(4)
    sh.parent = arm
    sh.matrix_parent_inverse = Matrix.Identity(4)
    sh.matrix_basis = Matrix.Identity(4)
    vg = sh.vertex_groups.new(name='Fist.R')
    vg.add([v.index for v in sh.data.vertices], 1.0, 'REPLACE')
    md = sh.modifiers.new('skin', 'ARMATURE')
    md.object = arm
    return sh


def rot(arm, bone, axis, deg):
    """Rotate a pose bone around an armature-space axis through its head (after the bake the
    character faces +X, up +Z, right = -Y: +Y rotation bends the torso forward, -Y swings an arm forward)."""
    pb = arm.pose.bones[bone]
    M = pb.matrix.copy()
    h = M.to_translation()
    pb.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ M
    bpy.context.view_layer.update()


def key_all(arm, f):
    for pb in arm.pose.bones:
        pb.keyframe_insert('rotation_quaternion', frame=f)
        pb.keyframe_insert('location', frame=f)


def custom(arm, kind):
    idle = bpy.data.actions[PRE + 'Idle']
    act = bpy.data.actions.new(kind)
    if kind == 'dig':
        # (frame, torso_bend, arms_forward, hips_drop, twist)
        keys = [(0, -18, -45, 0.00, 0), (8, -38, -40, 0.10, 0), (14, -42, -32, 0.13, 0),
                (22, -15, -75, 0.02, 0), (28, -6, -95, 0.0, 30), (36, -18, -45, 0.0, 0)]
    else:   # swing: overhead pick swing
        keys = [(0, -5, -20, 0, 0), (8, 8, -160, 0, 0), (13, -30, -40, 0.08, 0), (18, -25, -30, 0.08, 0),
                (26, -5, -20, 0, 0)]
    for f, bend, fwd, drop, twist in keys:
        arm.animation_data.action = idle
        bpy.context.scene.frame_set(1)
        # freeze idle pose as starting point
        mats = {pb.name: pb.matrix.copy() for pb in arm.pose.bones}
        arm.animation_data.action = act
        for pb in arm.pose.bones:
            pb.matrix = mats[pb.name]
            bpy.context.view_layer.update()
        rot(arm, 'Abdomen', 'Y', -bend * 0.5)
        rot(arm, 'Torso', 'Y', -bend * 0.5)
        if twist:
            rot(arm, 'Torso', 'Z', twist)
        for side, extra in (('R', 0), ('L', -12)):
            rot(arm, 'UpperArm.' + side, 'Y', fwd + extra)
            rot(arm, 'LowerArm.' + side, 'Y', -15)
        if drop:
            hips = arm.pose.bones['Body']
            hips.location = hips.location   # location in bone space; drop via matrix
            M = hips.matrix.copy()
            hips.matrix = Matrix.Translation((0, 0, -drop)) @ M
            bpy.context.view_layer.update()
            for leg in ('UpperLeg.L', 'UpperLeg.R'):
                rot(arm, leg, 'Y', -drop * 150)
                rot(arm, 'LowerLeg.' + leg[-1], 'Y', drop * 300)
        key_all(arm, f)
    return act, keys[-1][0]


def export(clip):
    src, fps = CLIPS[clip]
    arm, body = build()
    sc = bpy.context.scene
    sc.render.fps = fps
    dig_act, dig_end = custom(arm, 'dig')
    attach_shovel(arm, dig_act)
    if src in ('dig', 'swing'):
        act, end = (dig_act, dig_end) if src == 'dig' else custom(arm, src)
        arm.animation_data.action = act
        start = 0
    else:
        act = bpy.data.actions[PRE + src]
        arm.animation_data.action = act
        start, end = int(act.frame_range[0]), int(act.frame_range[1])
    sc.frame_start, sc.frame_end = start, end
    fname = 'worker' if clip == 'worker' else 'worker_' + clip
    C.export_usdz('worker', animated=True, already_yup=True, frame_range=(start, end), fname=fname,
                  skinned=True)


if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(CLIPS)
    for c in want:
        export(c)
