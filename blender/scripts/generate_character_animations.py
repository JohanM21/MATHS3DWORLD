"""Procedurally bakes Idle / Walk / Run cycles onto Avatar1's VRM skeleton.

Run: blender --background --python generate_character_animations.py -- <in_glb> <out_glb>

No motion-capture/Mixamo source is used: each cycle is built by rotating pose
bones around WORLD-space axes (X = left/right, Z = up, Y = forward/back --
derived from the rig's mirrored bone positions), which is robust regardless
of each VRM bone's internal roll/orientation. Knee/elbow fold direction is
detected empirically (whichever sign shortens the limb) instead of guessed,
so joints never hyperextend.
"""
import bpy
import math
import sys
from mathutils import Quaternion, Matrix, Vector

IN_PATH = sys.argv[sys.argv.index("--") + 1]
OUT_PATH = sys.argv[sys.argv.index("--") + 2]
FPS = 30

BONE_NAMES = {
    "hips": "J_Bip_C_Hips",
    "chest": "J_Bip_C_Chest",
    "l_upper_arm": "J_Bip_L_UpperArm",
    "r_upper_arm": "J_Bip_R_UpperArm",
    "l_lower_arm": "J_Bip_L_LowerArm",
    "r_lower_arm": "J_Bip_R_LowerArm",
    "l_hand": "J_Bip_L_Hand",
    "r_hand": "J_Bip_R_Hand",
    "l_upper_leg": "J_Bip_L_UpperLeg",
    "r_upper_leg": "J_Bip_R_UpperLeg",
    "l_lower_leg": "J_Bip_L_LowerLeg",
    "r_lower_leg": "J_Bip_R_LowerLeg",
    "l_foot": "J_Bip_L_Foot",
    "r_foot": "J_Bip_R_Foot",
}

AXIS_X = Vector((1.0, 0.0, 0.0))  # left/right axis -> sagittal (forward/back) swing
AXIS_Y = Vector((0.0, 1.0, 0.0))  # forward/back axis -> ab/adduction, lean
AXIS_Z = Vector((0.0, 0.0, 1.0))  # up axis -> yaw / twist


def rotate_world(pbone, axis, angle_deg):
    """Rotate a pose bone by angle_deg around a WORLD-space axis (order matters:
    call on parents before children so FK inherits correctly)."""
    if abs(angle_deg) < 1e-6:
        return
    q = Quaternion(axis, math.radians(angle_deg))
    loc, rot, scale = pbone.matrix.decompose()
    pbone.matrix = Matrix.LocRotScale(loc, q @ rot, scale)
    bpy.context.view_layer.update()


def translate_world(pbone, offset):
    loc, rot, scale = pbone.matrix.decompose()
    pbone.matrix = Matrix.LocRotScale(loc + offset, rot, scale)
    bpy.context.view_layer.update()


def reset_bones(pbones):
    for pb in pbones:
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()


def detect_fold_sign(armature, pbones, parent_key, child_key, end_key, axis,
                      parent_pose=None, test_angle=40.0):
    """Determine which sign around `axis` makes a limb FOLD (hip/shoulder-to-end
    distance shrinks) rather than hyperextend, so knees/elbows always bend
    the anatomically correct way regardless of bone roll quirks. `parent_pose`,
    if given, is an (axis, angle) world rotation applied to the parent bone
    first, so the test reflects the limb's actual working orientation (e.g. an
    arm already lowered to the side) instead of the raw bind pose."""
    parent_pb, child_pb, end_pb = pbones[parent_key], pbones[child_key], pbones[end_key]

    def reset():
        reset_bones([parent_pb, child_pb])
        if parent_pose:
            rotate_world(parent_pb, parent_pose[0], parent_pose[1])

    reset()
    anchor = (armature.matrix_world @ parent_pb.matrix).to_translation()

    rotate_world(child_pb, axis, test_angle)
    d_plus = ((armature.matrix_world @ end_pb.matrix).to_translation() - anchor).length
    reset()

    rotate_world(child_pb, axis, -test_angle)
    d_minus = ((armature.matrix_world @ end_pb.matrix).to_translation() - anchor).length
    reset()

    return 1.0 if d_plus < d_minus else -1.0


def detect_swing_axis(armature, pbones, bone_key, end_key, candidates, base_pose=None, test_angle=30.0):
    """Pick whichever candidate world axis, rotated at the bone, moves `end_key`
    the most along world Y (forward/back) -- i.e. a real swing, not a roll along
    the limb's own rest direction (which VRM rigs may align with any axis).
    `base_pose`, if given, is an (axis, angle) world rotation applied first, so
    the test reflects the limb's actual working orientation (e.g. an arm
    already lowered to the side) -- a limb swings differently depending on its
    current orientation, so testing from the bind T-pose can pick an axis that
    makes left/right limbs move in sync instead of alternating once lowered."""
    pbone, end_pb = pbones[bone_key], pbones[end_key]

    def reset():
        reset_bones([pbone])
        if base_pose:
            rotate_world(pbone, base_pose[0], base_pose[1])

    reset()
    rest_y = (armature.matrix_world @ end_pb.matrix).to_translation().y

    best_axis, best_dy = candidates[0], -1.0
    for axis in candidates:
        rotate_world(pbone, axis, test_angle)
        dy = abs((armature.matrix_world @ end_pb.matrix).to_translation().y - rest_y)
        reset()
        if dy > best_dy:
            best_dy, best_axis = dy, axis
    return best_axis


def detect_lower_sign(armature, pbones, bone_key, end_key, axis, test_angle=30.0):
    """Determine which sign around `axis` LOWERS `end_key` (decreases world Z),
    i.e. brings a T-posed arm down to hang at the character's side."""
    pbone, end_pb = pbones[bone_key], pbones[end_key]
    reset_bones([pbone])

    rotate_world(pbone, axis, test_angle)
    z_plus = (armature.matrix_world @ end_pb.matrix).to_translation().z
    reset_bones([pbone])

    rotate_world(pbone, axis, -test_angle)
    z_minus = (armature.matrix_world @ end_pb.matrix).to_translation().z
    reset_bones([pbone])

    return 1.0 if z_plus < z_minus else -1.0


def thigh_angle(phase, fwd, back):
    s = math.sin(2 * math.pi * phase)
    return s * fwd if s >= 0 else s * back


def knee_lift(phase):
    """Peaks once per leg-cycle during the forward swing-through, 0 during stance."""
    s = math.sin(2 * math.pi * phase - math.pi / 2)
    return max(0.0, s)


def build_gait_action(armature, pb, name, total_frames, step, knee_sign, elbow_sign, arm_axis,
                       lower_axis, lower_sign_l, lower_sign_r, lower_deg,
                       thigh_fwd, thigh_back, knee_bend, arm_amp, elbow_bend,
                       hip_bob, hip_yaw, torso_counter, lean=0.0):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    armature.animation_data.action = action

    for f in range(0, total_frames + 1, step):
        phase = (f % total_frames) / total_frames
        reset_bones(pb.values())

        l_phase, r_phase = phase, (phase + 0.5) % 1.0
        bob = math.sin(4 * math.pi * phase) * hip_bob
        yaw = math.sin(2 * math.pi * phase) * hip_yaw

        rotate_world(pb["hips"], AXIS_Z, yaw)
        translate_world(pb["hips"], Vector((0.0, 0.0, bob)))

        l_thigh = thigh_angle(l_phase, thigh_fwd, thigh_back)
        r_thigh = thigh_angle(r_phase, thigh_fwd, thigh_back)
        rotate_world(pb["l_upper_leg"], AXIS_X, l_thigh)
        rotate_world(pb["l_lower_leg"], AXIS_X, knee_sign * knee_lift(l_phase) * knee_bend)
        rotate_world(pb["r_upper_leg"], AXIS_X, r_thigh)
        rotate_world(pb["r_lower_leg"], AXIS_X, knee_sign * knee_lift(r_phase) * knee_bend)

        rotate_world(pb["chest"], AXIS_Z, -yaw * torso_counter)
        rotate_world(pb["chest"], AXIS_X, lean)

        # Bring the T-posed arm down to the character's side before swinging it.
        rotate_world(pb["l_upper_arm"], lower_axis, lower_sign_l * lower_deg)
        rotate_world(pb["r_upper_arm"], lower_axis, lower_sign_r * lower_deg)

        # Same-side thigh angle, negated: this already swings each arm opposite
        # its same-side leg (natural contralateral gait), since l_thigh/r_thigh
        # are themselves a half-cycle apart.
        arm_scale = arm_amp / thigh_fwd
        rotate_world(pb["l_upper_arm"], arm_axis, -l_thigh * arm_scale)
        rotate_world(pb["r_upper_arm"], arm_axis, -r_thigh * arm_scale)
        rotate_world(pb["l_lower_arm"], arm_axis, elbow_sign * elbow_bend)
        rotate_world(pb["r_lower_arm"], arm_axis, elbow_sign * elbow_bend)

        for name_key, pbone in pb.items():
            pbone.keyframe_insert(data_path="rotation_quaternion", frame=f)
            pbone.keyframe_insert(data_path="location", frame=f)

    return action


def build_idle_action(armature, pb, name, total_frames, step, arm_axis,
                       lower_axis, lower_sign_l, lower_sign_r, lower_deg,
                       breathe_amp, sway_amp):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    armature.animation_data.action = action

    for f in range(0, total_frames + 1, step):
        phase = (f % total_frames) / total_frames
        reset_bones(pb.values())

        breathe = math.sin(2 * math.pi * phase) * breathe_amp
        sway = math.sin(2 * math.pi * phase + math.pi / 4) * sway_amp
        translate_world(pb["hips"], Vector((0.0, 0.0, breathe * 0.004)))
        rotate_world(pb["chest"], AXIS_X, breathe)

        # Bring the T-posed arm down to the character's side before swaying it.
        rotate_world(pb["l_upper_arm"], lower_axis, lower_sign_l * lower_deg)
        rotate_world(pb["r_upper_arm"], lower_axis, lower_sign_r * lower_deg)
        rotate_world(pb["l_upper_arm"], arm_axis, sway)
        rotate_world(pb["r_upper_arm"], arm_axis, -sway)

        for name_key, pbone in pb.items():
            pbone.keyframe_insert(data_path="rotation_quaternion", frame=f)
            pbone.keyframe_insert(data_path="location", frame=f)

    return action


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    # Keyframes inherit this interpolation; avoids touching action.fcurves,
    # whose API moved under Blender 5.x's new layered-action data model.
    bpy.context.preferences.edit.keyframe_new_interpolation_type = 'BEZIER'
    bpy.context.preferences.edit.keyframe_new_handle_type = 'AUTO_CLAMPED'
    bpy.ops.import_scene.gltf(filepath=IN_PATH)

    armature = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    if armature.animation_data is None:
        armature.animation_data_create()

    pb = {}
    for key, bone_name in BONE_NAMES.items():
        pbone = armature.pose.bones[bone_name]
        pbone.rotation_mode = 'QUATERNION'
        pb[key] = pbone

    knee_sign = detect_fold_sign(armature, pb, "l_upper_leg", "l_lower_leg", "l_foot", AXIS_X)
    # Arms may rest along a different world axis than the legs (e.g. a T-pose
    # rig has arms pointing along X, where legs point along Z) -- rotating a
    # limb around its own rest direction is an invisible roll, not a swing.
    # The rig rests in a T-pose (arms out to the sides). Find the axis/sign
    # that lowers each arm down to hang at the character's side, then
    # re-detect the forward/back swing axis and elbow-fold sign FROM that
    # lowered pose, not the T-pose -- a limb's rotation response changes with
    # its orientation, so reusing the T-pose axis made both arms swing in
    # sync instead of alternating once they were lowered.
    tpose_swing_axis = detect_swing_axis(armature, pb, "l_upper_arm", "l_hand", [AXIS_X, AXIS_Z])
    lower_axis = AXIS_Y if tpose_swing_axis != AXIS_Y else AXIS_X
    lower_sign_l = detect_lower_sign(armature, pb, "l_upper_arm", "l_hand", lower_axis)
    lower_sign_r = detect_lower_sign(armature, pb, "r_upper_arm", "r_hand", lower_axis)
    LOWER_ARM_DEG = 78.0

    lowered_pose = (lower_axis, lower_sign_l * LOWER_ARM_DEG)
    arm_axis = detect_swing_axis(armature, pb, "l_upper_arm", "l_hand", [AXIS_X, AXIS_Z],
                                  base_pose=lowered_pose)
    elbow_sign = detect_fold_sign(armature, pb, "l_upper_arm", "l_lower_arm", "l_hand", arm_axis,
                                   parent_pose=lowered_pose)
    print(f"[anim] detected knee_sign={knee_sign} arm_axis={arm_axis} elbow_sign={elbow_sign} "
          f"lower_axis={lower_axis} lower_sign_l={lower_sign_l} lower_sign_r={lower_sign_r}")

    build_idle_action(armature, pb, "Idle", total_frames=90, step=5,
                       arm_axis=arm_axis,
                       lower_axis=lower_axis, lower_sign_l=lower_sign_l, lower_sign_r=lower_sign_r,
                       lower_deg=LOWER_ARM_DEG, breathe_amp=2.5, sway_amp=3.0)

    build_gait_action(armature, pb, "Walk", total_frames=24, step=2,
                       knee_sign=knee_sign, elbow_sign=elbow_sign, arm_axis=arm_axis,
                       lower_axis=lower_axis, lower_sign_l=lower_sign_l, lower_sign_r=lower_sign_r,
                       lower_deg=LOWER_ARM_DEG,
                       thigh_fwd=28, thigh_back=16, knee_bend=45,
                       arm_amp=22, elbow_bend=15,
                       hip_bob=0.025, hip_yaw=6, torso_counter=1.0)

    build_gait_action(armature, pb, "Run", total_frames=16, step=2,
                       knee_sign=knee_sign, elbow_sign=elbow_sign, arm_axis=arm_axis,
                       lower_axis=lower_axis, lower_sign_l=lower_sign_l, lower_sign_r=lower_sign_r,
                       lower_deg=LOWER_ARM_DEG,
                       thigh_fwd=42, thigh_back=28, knee_bend=70,
                       arm_amp=35, elbow_bend=55,
                       hip_bob=0.05, hip_yaw=10, torso_counter=1.2, lean=6.0)

    reset_bones(pb.values())
    armature.animation_data.action = None

    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format='GLB',
        export_animations=True,
        export_animation_mode='ACTIONS',
        export_optimize_animation_size=False,
    )
    print(f"[anim] exported {OUT_PATH} with actions: {[a.name for a in bpy.data.actions]}")


main()
