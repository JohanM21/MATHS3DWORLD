extends CharacterBody3D
# Basic third-person controller: WASD move (camera-relative), mouse-look orbit, jump, gravity.
# Placeholder capsule mesh -- will be swapped for the Blender-generated character model later.

const SPEED := 5.0
const RUN_SPEED := 9.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.003
const DOUBLE_TAP_WINDOW := 0.3  # seconds allowed between taps to count as a double-tap
const DIRECTION_ACTIONS := ["move_forward", "move_back", "move_left", "move_right"]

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

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# glTF import defaults clips to play-once; force Idle/Walk/Run to loop.
	if anim_player != null:
		for clip_name in ["Idle", "Walk", "Run"]:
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

func _update_animation(is_moving: bool, is_running: bool) -> void:
	if anim_player == null:
		return
	var target := "Idle"
	if is_moving:
		target = "Run" if is_running else "Walk"
	# Blend (0.2s) instead of hard-cutting so Idle<->Walk<->Run don't pop.
	if anim_player.current_animation != target and anim_player.has_animation(target):
		anim_player.play(target, 0.2)
