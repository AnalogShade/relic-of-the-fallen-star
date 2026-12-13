"""Run from the repository root with Blender 4.4 -b -P tools/export_forest_guardian.py."""
from pathlib import Path
from math import cos, pi, radians
import bpy
from mathutils import Matrix, Vector

source = next(Path("3D MODELS/GARDIEN DE LA FORET").rglob("*.fbx"))
dest = Path("godot/assets/enemies/forest_guardian/guardian.glb").resolve()
dest.parent.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(source.resolve()))
scene = bpy.context.scene
arm = bpy.data.objects["Armature"]
model = bpy.data.objects["model"]
bones = arm.pose.bones
hip = bones["mixamorig:Hips"]
for image in bpy.data.images:
    if image.size[0] > 2048:
        image.scale(2048, 2048)
        image.pack()
for action in list(bpy.data.actions):
    action.name = action.name.split("|")[-1]
    if action.name == "Basic_Jump":
        bpy.data.actions.remove(action)
        continue
    action.use_fake_user = True
    # Leave the vertical motion intact. CharacterBody3D owns horizontal travel.
    axes = (arm.matrix_world @ hip.bone.matrix_local).to_3x3()
    curves = [c for c in action.fcurves if c.data_path == hip.path_from_id("location")]
    for keys in zip(*(c.keyframe_points for c in curves)):
        local = axes @ Vector(k.co.y for k in keys)
        local.x, local.y = 0, -0.052
        for k, value in zip(keys, axes.inverted() @ local):
            k.co.y = value
            k.interpolation = "LINEAR"

# Use the walk as a neutral stance. The hips sink first, then the shoulders
# and the head come to rest. Both speaking clips keep the same body pose.
anim = arm.animation_data
anim.action = bpy.data.actions["Walking"]
anim.action_slot = anim.action.slots[0]
scene.frame_set(8)
base = {b.name: b.matrix_basis.copy() for b in bones}
anim.action = None

def bend(name, axis, angle):
    bone = bones["mixamorig:" + name]
    mat = arm.matrix_world @ bone.matrix
    rotated = Matrix.Rotation(radians(angle), 4, axis) @ mat
    rotated.translation = mat.translation
    bone.matrix = arm.matrix_world.inverted() @ rotated
    bpy.context.view_layer.update()

def ease(t):
    t = min(1, max(0, t))
    return t*t*(3-2*t)

def aim(name, tip, direction, amount):
    # Rotate only. This preserves bone lengths and the mesh's original scale.
    bone = bones["mixamorig:" + name]
    end = bones["mixamorig:" + tip]
    segment = arm.matrix_world.to_3x3() @ (end.head - bone.head)
    turn = segment.rotation_difference(Vector(direction))
    mat = arm.matrix_world @ bone.matrix
    rotated = Matrix.Rotation(turn.angle * amount, 4, turn.axis) @ mat
    rotated.translation = mat.translation
    bone.matrix = arm.matrix_world.inverted() @ rotated
    bpy.context.view_layer.update()

for name, length in [("Idle", 96), ("Yield", 54), ("Rest", 108), ("SpeakLeft", 108), ("SpeakRight", 108)]:
    anim.action = bpy.data.actions.new(name)
    anim.action.use_fake_user = True
    for frame in range(0, length+1, 2):
        scene.frame_set(frame)
        for bone in bones:
            bone.matrix_basis = base[bone.name]
        bpy.context.view_layer.update()
        t = frame if name == "Yield" else (0 if name == "Idle" else 54)
        breath = 1-cos(2*pi*frame/length) if name != "Yield" else 0
        sink = ease(t/20) * (1-ease((t-19)/29))
        fall = ease((t-10)/34)
        settle = ease((t-19)/31)
        look = {"SpeakLeft": 1, "SpeakRight": -1}.get(name, 0)
        bend("Spine", "X", 7+21*sink-3*fall+1.2*breath)
        bend("Neck", "X", -5+19*sink+6*settle+17*abs(look)-1.3*breath)
        bend("Neck", "Z", 26*look)
        bend("Head", "Z", 18*look)
        for side, sign in (("Left", 1), ("Right", -1)):
            bend(side+"UpLeg", "X", -44*sink)
            bend(side+"Leg", "X", 66*sink)
            bend(side+"Arm", "X", -10)
            bend(side+"ForeArm", "X", -23)
            if t:
                # A slight ankle splay and asymmetry keep the limbs relaxed.
                aim(side+"UpLeg", side+"Leg", (.15*sign, -.06, -1), settle)
                aim(side+"Leg", side+"Foot", (.11*sign, .16, -1), settle)
                aim(side+"Foot", side+"ToeBase", (.45*sign, -.85, -.3), settle)
                spread = ease((t-7)/34)
                aim(side+"Arm", side+"ForeArm", (sign*.44, .20, -1), spread)
                aim(side+"ForeArm", side+"Hand", (sign*(.8+.23*sign), -.06, -1), spread)
                aim(side+"Hand", side+"HandMiddle4", (sign*.45, -.04, -1), spread)
        bend("Hips", "X", -15*ease(t/15)-77*fall+2*ease((t-44)/10))
        # Ground the back without letting a projecting branch lift the body.
        mesh = model.evaluated_get(bpy.context.evaluated_depsgraph_get())
        floor = sorted((mesh.matrix_world @ v.co).z for v in mesh.data.vertices)[14]
        mat = arm.matrix_world @ hip.matrix
        lift = -floor - 0.015
        lift += settle * (0.285 - mat.translation.z - lift)
        mat.translation += Vector((0, .86*fall, lift))
        hip.matrix = arm.matrix_world.inverted() @ mat
        for b in bones:
            b.keyframe_insert("location")
            b.keyframe_insert("rotation_quaternion")
    anim.action = None
scene.frame_start = 0
scene.frame_end = 140
bpy.ops.export_scene.gltf(filepath=str(dest), export_format="GLB",
                          export_animation_mode="ACTIONS", export_force_sampling=True,
                          export_frame_range=False, export_optimize_animation_size=True)
