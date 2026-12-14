extends CharacterBody3D
# Basic third-person controller: WASD move (camera-relative), mouse-look orbit, jump, gravity.
# Placeholder capsule mesh -- will be swapped for the Blender-generated character model later.

const SPEED := 5.0
const RUN_SPEED := 9.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.003

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D
# Rotate only the avatar mesh so the camera (child of root) stays stable.
@onready var avatar: Node3D = $Avatar1

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
# Latch camera yaw when movement starts so camera rotation mid-move doesn't change direction.
var _latched_yaw: float = 0.0
var _was_moving: bool = false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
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

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var has_input := input_dir.length() > 0.1

	# Latch camera yaw on first frame of movement; free-look won't change direction mid-move.
	if has_input and not _was_moving:
		_latched_yaw = spring_arm.global_rotation.y
	_was_moving = has_input

	# Build movement direction from the latched yaw, not the live camera.
	var forward := Vector3(-sin(_latched_yaw), 0.0, -cos(_latched_yaw))
	var right := Vector3(cos(_latched_yaw), 0.0, -sin(_latched_yaw))
	var move_dir := (forward * -input_dir.y + right * input_dir.x)

	var speed := RUN_SPEED if Input.is_action_pressed("run") else SPEED
	if move_dir.length() > 0.01:
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
		# Avatar faces movement direction; camera stays independent.
		var target_angle := atan2(move_dir.x, move_dir.z)
		avatar.rotation.y = lerp_angle(avatar.rotation.y, target_angle, 10.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 4.0 * delta)

	move_and_slide()
