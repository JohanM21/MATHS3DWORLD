extends CharacterBody3D
# Basic third-person controller: WASD move (camera-relative), mouse-look orbit, jump, gravity.
# Placeholder capsule mesh -- will be swapped for the Blender-generated character model later.

const SPEED := 5.0
const RUN_SPEED := 9.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.003
const DOUBLE_TAP_WINDOW := 0.3  # seconds allowed between taps to count as a double-tap
const DIRECTION_ACTIONS := ["move_forward", "move_back", "move_left", "move_right"]
const LOOP_CLIPS := ["Idle", "Walk", "Run", "StairsUp", "StairsDown"]

# --- Stairs: walking on a sloped floor that belongs to a node in `stairs_group`
# (the collider or any parent, e.g. an instanced stairs .glb put in that group)
# plays StairsUp / StairsDown instead of Walk / Run. Stairs are collided as
# smooth ramps (see blender/scripts/generate_greek_temple.py), so the slope
# angle tells "on the steps" apart from the flat landings. Opt-in by group so
# ordinary hills (Arithmetic Fields) keep the normal walk.
## Group marking stair colliders. Empty = any slope steeper than the angle below.
@export var stairs_group: StringName = &"stairs"
## Floors steeper than this (degrees) count as stairs.
@export var stairs_min_angle_deg := 15.0
## Horizontal speed multiplier while on stairs (climbing is slower than walking).
@export var stairs_speed_factor := 0.75
## Playback speed of the stair clips when walking / running up or down.
@export var stairs_walk_anim_speed := 1.5
@export var stairs_run_anim_speed := 2.2
## Keeps the body glued to the ramp going down (else it hops off each frame).
@export var floor_snap := 0.5
## The stair clip is kept this long after leaving the slope (no flicker at landings).
@export var stairs_hold_time := 0.15

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D
# Rotate only the avatar mesh so the camera (child of root) stays stable.
@onready var avatar: Node3D = $Avatar1
# Idle/Walk/Run clips are baked into the glb's own AnimationPlayer; its node
# path depends on how the glTF importer structured the scene, so find it
# instead of hardcoding a path.
@onready var anim_player: AnimationPlayer = _find_animation_player()

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
# Latch camera yaw when movement starts so camera rotation mid-move doesn't change direction.
var _latched_yaw: float = 0.0
var _was_moving: bool = false
# Per-direction-key double-tap state, for double-tap-and-hold running.
var _last_tap_time: Dictionary = {}
var _double_tap_running: Dictionary = {}
# Maths system hook: math_field.gd sets this to false while the answer box is
# open, so typed letters (W/A/S/D, Space...) don't walk/jump the character and
# the mouse doesn't orbit the camera. Gravity and slowing down still apply.
var controls_enabled := true
var flying := false
var flight_offset := Vector3.ZERO
var flight_depth := 0.0
# One long cycle of the twists and folds in fractal_flight.gdshader.
const FLIGHT_SCALE := 0.023
const FLIGHT_PERIOD := 64.0 / FLIGHT_SCALE
# Stairs state: +1 going up, -1 going down, 0 not on stairs (see _stairs_direction).
var _stairs_dir := 0
var _stairs_hold := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_snap_length = floor_snap
	# glTF import defaults clips to play-once; force the locomotion clips to loop.
	if anim_player != null:
		for clip_name in LOOP_CLIPS:
			if anim_player.has_animation(clip_name):
				anim_player.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
		if anim_player.has_animation("Idle"):
			anim_player.play("Idle")

func _find_animation_player() -> AnimationPlayer:
	var found := find_children("*", "AnimationPlayer", true, false)
	return found[0] if found.size() > 0 else null

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return  # answering a maths problem: no camera orbit, Esc belongs to the answer box
	# Mouse orbits the spring arm horizontally (yaw) and vertically (pitch, clamped).
	if event is InputEventMouseMotion:
		spring_arm.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		spring_arm.rotation.x -= event.relative.y * MOUSE_SENSITIVITY
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -1.2, 0.6)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if flying:
		# The fractal renderer consumes the displacement, including pitch.
		var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var direction := spring_arm.global_basis * Vector3(axes.x, 0, axes.y)
		direction.y += float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_CTRL))
		var speed_air := 18.0 if Input.is_action_pressed("run") else 6.0
		velocity = direction.limit_length() * speed_air if controls_enabled else Vector3.ZERO
		# Wrap at the shader's repeat distance to retain sub-metre precision.
		flight_depth += velocity.z * delta
		flight_offset = (flight_offset + velocity * delta).posmod(FLIGHT_PERIOD)
		if Vector2(velocity.x, velocity.z).length() > 0.01:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(velocity.x, velocity.z), 10.0 * delta)
		_was_moving = false
		_update_animation(false, false)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta

	if controls_enabled and Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Frozen while typing an answer: no input -> the body glides to a stop below.
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls_enabled else Vector2.ZERO
	var has_input := input_dir.length() > 0.1

	# Latch camera yaw on first frame of movement; free-look won't change direction mid-move.
	if has_input and not _was_moving:
		_latched_yaw = spring_arm.global_rotation.y
	_was_moving = has_input

	# Build movement direction from the latched yaw, not the live camera.
	var forward := Vector3(-sin(_latched_yaw), 0.0, -cos(_latched_yaw))
	var right := Vector3(cos(_latched_yaw), 0.0, -sin(_latched_yaw))
	var move_dir := (forward * -input_dir.y + right * input_dir.x)

	# Double-tap a direction key and keep holding it to run, same as holding "run".
	# (Skipped while typing, so letters typed in the answer box can't arm a run.)
	if controls_enabled:
		for dir_action in DIRECTION_ACTIONS:
			if Input.is_action_just_pressed(dir_action):
				var now := Time.get_ticks_msec() / 1000.0
				if now - _last_tap_time.get(dir_action, -INF) <= DOUBLE_TAP_WINDOW:
					_double_tap_running[dir_action] = true
				_last_tap_time[dir_action] = now
			elif Input.is_action_just_released(dir_action):
				_double_tap_running[dir_action] = false
	else:
		_double_tap_running.clear()
		_last_tap_time.clear()

	var is_running := controls_enabled and (Input.is_action_pressed("run") or _double_tap_running.values().has(true))
	var speed := RUN_SPEED if is_running else SPEED
	# Stairs (detected from last frame's floor) slow the walk a little.
	if _stairs_dir != 0:
		speed *= stairs_speed_factor
	if move_dir.length() > 0.01:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
		# Avatar faces movement direction; camera stays independent.
		var target_angle := atan2(move_dir.x, move_dir.z)
		avatar.rotation.y = lerp_angle(avatar.rotation.y, target_angle, 10.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 4.0 * delta)

	_update_animation(has_input, is_running)
	move_and_slide()
	_update_stairs(move_dir, delta)


# On a stairs ramp after this frame's move? Held briefly so the clip doesn't
# flicker on the edge between a flight and a landing.
func _update_stairs(move_dir: Vector3, delta: float) -> void:
	var dir := _stairs_direction(move_dir)
	if dir != 0:
		_stairs_dir = dir
		_stairs_hold = stairs_hold_time
	else:
		_stairs_hold -= delta
		if _stairs_hold <= 0.0:
			_stairs_dir = 0


# +1 = moving uphill on stairs, -1 = downhill, 0 = flat / not stairs / sideways.
func _stairs_direction(move_dir: Vector3) -> int:
	if not is_on_floor() or move_dir.length() < 0.01:
		return 0
	var n := get_floor_normal()
	if n.angle_to(Vector3.UP) < deg_to_rad(stairs_min_angle_deg):
		return 0
	if stairs_group != &"" and not _floor_in_stairs_group():
		return 0
	# The floor normal leans downhill, so uphill is minus its horizontal part.
	var uphill := Vector3(-n.x, 0.0, -n.z).normalized()
	var along := move_dir.normalized().dot(uphill)
	if absf(along) < 0.3:
		return 0  # walking across the flight: keep the normal walk
	return 1 if along > 0.0 else -1


func _floor_in_stairs_group() -> bool:
	# Short ray down to find the floor body: the slide collision list misses it
	# while floor-snapping down a ramp. Only runs on steep floors while moving.
	var q := PhysicsRayQueryParameters3D.create(global_position + up_direction * 0.3,
		global_position - up_direction * 0.6, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var node := hit.collider as Node
	# Imported .glb: the StaticBody3D is a few levels below the grouped instance.
	for _level in 5:
		if node == null:
			break
		if node.is_in_group(stairs_group):
			return true
		node = node.get_parent()
	return false

func _update_animation(is_moving: bool, is_running: bool) -> void:
	if anim_player == null:
		return
	var target := "Idle"
	var anim_speed := 1.0
	if is_moving:
		target = "Run" if is_running else "Walk"
		# On stairs: the climbing / descending clip (if the avatar has it).
		var stairs_clip := "StairsUp" if _stairs_dir > 0 else "StairsDown"
		if _stairs_dir != 0 and anim_player.has_animation(stairs_clip):
			target = stairs_clip
			anim_speed = stairs_run_anim_speed if is_running else stairs_walk_anim_speed
	anim_player.speed_scale = anim_speed
	# Blend (0.2s) instead of hard-cutting so Idle<->Walk<->Run<->Stairs don't pop.
	if anim_player.current_animation != target and anim_player.has_animation(target):
		anim_player.play(target, 0.2)
