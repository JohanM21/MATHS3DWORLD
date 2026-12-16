"""Retargets Mixamo FBX animations (Idle/Walking/Running, downloaded "without
skin" from mixamo.com) onto Avatar1's VRM skeleton, producing baked Idle/Walk/
Run clips -- replaces the hand-tuned procedural cycles in
generate_character_animations.py with real motion-capture data.

Run: blender --background --python retarget_mixamo_animations.py -- <vrm_glb> <idle_fbx> <walk_fbx> <run_fbx> <out_glb> [Name=<fbx> ...]

Optional extra clips are given as Name=path pairs after the five required
arguments, e.g. the stair clips used by player.gd:
  "StairsUp=animations/Ascending Stairs.fbx" "StairsDown=animations/Descending Stairs.fbx"

Retargeting is done per-bone, per-frame, in true WORLD space (each armature's
own object.matrix_world -- e.g. Mixamo FBX import's cm-to-m scale and Y-up to
Z-up rotation -- is applied on every read instead of being baked into the
mesh/armature data, since baking it with transform_apply would rewrite the
rest pose WITHOUT correspondingly adjusting the already-imported animation
keyframes, corrupting the bake): for each mapped bone we compute how much its
orientation changed from ITS OWN rest pose on the Mixamo source (a
roll/axis-independent "world delta"), then apply that same world delta to the
VRM target bone relative to ITS OWN rest pose. This sidesteps the two rigs
having different internal bone-roll conventions, which a naive local-rotation
copy would get wrong.

Root (Hips) translation is kept only on the vertical axis (scaled to this
character's height) and zeroed horizontally, since forward/sideways movement
is driven by the game's own CharacterBody3D, not by root motion.

The vertical part is also DETRENDED: the hips' net rise (or fall) between the
clip's first and last frame is removed linearly over the clip. Stair clips
climb ~2 steps per cycle, which would otherwise snap the body back down at
every loop; the game moves the character up the (ramp) collision itself.
For flat clips (Idle/Walk/Run) the drift is ~0, so they are unchanged.
"""
import bpy
import sys
from mathutils import Matrix, Vector, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
if args[0] == "--dance":
    _, VRM_PATH, dance, OUT_PATH = args
    clips = [("Dance", dance)]
else:
    VRM_PATH, idle, walk, run, OUT_PATH = args[:5]
    clips = [("Idle", idle), ("Walk", walk), ("Run", run)]
    clips += [tuple(a.split("=", 1)) for a in args[5:] if "=" in a]

# Mixamo bone name -> VRM bone name, listed parent-before-child (required so
# FK composes correctly as we pose each bone in order).
BONE_MAP = [
    ("mixamorig:Hips", "J_Bip_C_Hips"),
    ("mixamorig:Spine", "J_Bip_C_Spine"),
    ("mixamorig:Spine1", "J_Bip_C_Chest"),
    ("mixamorig:Spine2", "J_Bip_C_UpperChest"),
    ("mixamorig:Neck", "J_Bip_C_Neck"),
    ("mixamorig:Head", "J_Bip_C_Head"),
    ("mixamorig:LeftShoulder", "J_Bip_L_Shoulder"),
    ("mixamorig:LeftArm", "J_Bip_L_UpperArm"),
    ("mixamorig:LeftForeArm", "J_Bip_L_LowerArm"),
    ("mixamorig:LeftHand", "J_Bip_L_Hand"),
    ("mixamorig:RightShoulder", "J_Bip_R_Shoulder"),
    ("mixamorig:RightArm", "J_Bip_R_UpperArm"),
    ("mixamorig:RightForeArm", "J_Bip_R_LowerArm"),
    ("mixamorig:RightHand", "J_Bip_R_Hand"),
    ("mixamorig:LeftUpLeg", "J_Bip_L_UpperLeg"),
    ("mixamorig:LeftLeg", "J_Bip_L_LowerLeg"),
    ("mixamorig:LeftFoot", "J_Bip_L_Foot"),
    ("mixamorig:LeftToeBase", "J_Bip_L_ToeBase"),
    ("mixamorig:RightUpLeg", "J_Bip_R_UpperLeg"),
    ("mixamorig:RightLeg", "J_Bip_R_LowerLeg"),
    ("mixamorig:RightFoot", "J_Bip_R_Foot"),
    ("mixamorig:RightToeBase", "J_Bip_R_ToeBase"),
]
HIPS_SOURCE, HIPS_TARGET = "mixamorig:Hips", "J_Bip_C_Hips"


def import_fbx_armature(path):
    before = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=path)
    new_objs = [bpy.data.objects[n] for n in bpy.data.objects.keys() if n not in before]
    arm = next(o for o in new_objs if o.type == 'ARMATURE')
    return arm, new_objs


def rest_world(armature, bone_name):
    return armature.matrix_world @ armature.data.bones[bone_name].matrix_local


def pose_world(armature, pbone):
    return armature.matrix_world @ pbone.matrix


def remove_objects(objs):
    actions = {o.animation_data.action for o in objs
               if o.animation_data and o.animation_data.action}
    # The FBX importer gives imported actions a fake user, which would keep
    # them (and the glTF exporter's ACTIONS mode exports every action in the
    # file, not just ones in use) -- clear it so they're actually purged.
    for a in actions:
        if a is not None:
            a.use_fake_user = False
    for o in objs:
        data = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if data is not None and data.users == 0:
            if isinstance(data, bpy.types.Armature):
                bpy.data.armatures.remove(data)
            elif isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
    for a in actions:
        if a is not None and a.users == 0:
            bpy.data.actions.remove(a)


def reset_target(target_pb):
    for pb in target_pb.values():
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()


def retarget_clip(target_arm, target_pb, target_rest, source_arm, source_pb, source_rest,
                   clip_name, hips_scale_z):
    action = bpy.data.actions.new(clip_name)
    action.use_fake_user = True
    target_arm.animation_data.action = action

    src_action = source_arm.animation_data.action
    f_start, f_end = int(src_action.frame_range[0]), int(src_action.frame_range[1])

    # Net vertical drift of the source hips over the clip (stairs: ~2 steps),
    # removed linearly below so the clip loops in place.
    hips_z = []
    for f in (f_start, f_end):
        bpy.context.scene.frame_set(f)
        bpy.context.view_layer.update()
        hips_z.append(pose_world(source_arm, source_pb[HIPS_SOURCE]).translation)
    drift = hips_z[1].z - hips_z[0].z
    span = max(1, f_end - f_start)
    print(f"[retarget] {clip_name}: frames {f_start}-{f_end}, hips drift {drift * hips_scale_z:+.3f} m (removed)")

    reset_target(target_pb)
    for f in range(f_start, f_end + 1):
        bpy.context.scene.frame_set(f)
        bpy.context.view_layer.update()

        for src_name, tgt_name in BONE_MAP:
            spb, tpb = source_pb[src_name], target_pb[tgt_name]
            s_pose_world = pose_world(source_arm, spb)
            s_rest_rot = source_rest[src_name].to_quaternion()
            t_rest_rot = target_rest[tgt_name].to_quaternion()
            delta = s_pose_world.to_quaternion() @ s_rest_rot.inverted()
            want_rot_world = delta @ t_rest_rot

            _, _, scale = tpb.matrix.decompose()
            if tgt_name == HIPS_TARGET:
                dz = s_pose_world.translation.z - source_rest[HIPS_SOURCE].translation.z
                dz -= drift * (f - f_start) / span   # detrend (see module docstring)
                loc_world = target_rest[HIPS_TARGET].translation + Vector((0.0, 0.0, dz * hips_scale_z))
                if clip_name == "Dance":
                    # Preserve side steps and weight shifts while cancelling travel.
                    offset = s_pose_world.translation - hips_z[0].lerp(hips_z[1], (f-f_start)/span)
                    loc_world += Vector((offset.x, offset.y, 0)) * hips_scale_z
            else:
                loc_world = pose_world(target_arm, tpb).translation
            desired_world = Matrix.LocRotScale(loc_world, want_rot_world, scale)
            tpb.matrix = target_arm.matrix_world.inverted() @ desired_world
            bpy.context.view_layer.update()

        for tgt_name, pb in target_pb.items():
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            if tgt_name == HIPS_TARGET:
                pb.keyframe_insert(data_path="location", frame=f)

    return action


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Keyframes inherit this interpolation; avoids touching action.fcurves,
    # whose API moved under Blender 5.x's new layered-action data model.
    bpy.context.preferences.edit.keyframe_new_interpolation_type = 'BEZIER'
    bpy.context.preferences.edit.keyframe_new_handle_type = 'AUTO_CLAMPED'

    bpy.ops.import_scene.gltf(filepath=VRM_PATH)
    target_arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    if target_arm.animation_data is None:
        target_arm.animation_data_create()

    target_pb, target_rest = {}, {}
    for _, tgt_name in BONE_MAP:
        pb = target_arm.pose.bones[tgt_name]
        pb.rotation_mode = 'QUATERNION'
        target_pb[tgt_name] = pb
        target_rest[tgt_name] = rest_world(target_arm, tgt_name)

    hips_scale_z = None

    for clip_name, fbx_path in clips:
        source_arm, new_objs = import_fbx_armature(fbx_path)

        source_pb, source_rest = {}, {}
        for src_name, _ in BONE_MAP:
            pb = source_arm.pose.bones[src_name]
            pb.rotation_mode = 'QUATERNION'
            source_pb[src_name] = pb
            source_rest[src_name] = rest_world(source_arm, src_name)

        if hips_scale_z is None:
            hips_scale_z = (target_rest[HIPS_TARGET].translation.z
                             / source_rest[HIPS_SOURCE].translation.z)

        retarget_clip(target_arm, target_pb, target_rest, source_arm, source_pb, source_rest,
                      clip_name, hips_scale_z)
        print(f"[retarget] baked {clip_name}")

        remove_objects(new_objs)

    reset_target(target_pb)
    target_arm.animation_data.action = None

    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format='GLB',
        export_animations=True,
        export_animation_mode='ACTIONS',
        export_optimize_animation_size=False,
    )
    print(f"[retarget] exported {OUT_PATH} with actions: {[a.name for a in bpy.data.actions]}")


main()
