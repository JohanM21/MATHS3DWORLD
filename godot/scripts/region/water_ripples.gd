extends Node
## Footstep ripples for black_water.gdshader (modules/BlackWater.tscn).
## Watches a CharacterBody3D (the player) and, while its feet are in the water,
## drops a ripple at each stride (alternating left/right foot), a big one when
## it lands from a jump, a small one when it takes off, and now and then a faint
## one while it stands still. Ripples live in a 16-slot ring buffer sent to the
## shader as (x, z, start time, strength); the shader draws them analytically.
## Reusable: any region can drop it next to a water mesh using that shader.

const MAX_RIPPLES := 16  # must match `ripples[16]` in black_water.gdshader

## The water surface (MeshInstance3D with the black_water material). Its world
## height is the water level; its AABB bounds where steps make ripples.
@export var water_path: NodePath = ^"../Water"
## The shader material to feed (the same one glass_reflection.gd applies).
@export var water_material: ShaderMaterial
## Body to watch. Empty = the scene's node named "Player".
@export var target_path: NodePath
## Body origin -> soles. Player.tscn's origin is already at the feet (it stands
## at y = floor), so 0; raise it for bodies whose origin is their centre.
@export var feet_offset := 0.0
## Feet count as "in the water" from this far below the surface to just above.
@export var max_depth := 0.6
@export var walk_stride := 0.8     # metres between footfalls (walk 5 m/s clip)
@export var run_stride := 1.25     # (run 9 m/s clip)
@export var run_speed := 6.5       # horizontal speed above which strides are runs
@export var foot_spacing := 0.13   # left/right offset of each foot from the centre
@export var step_strength := 1.0
@export var run_strength := 1.4
@export var land_strength := 2.6   # scaled by fall speed
@export var takeoff_strength := 1.0
@export var idle_strength := 0.35
@export var idle_interval := Vector2(2.0, 4.5)  # random seconds between idle ripples

var _water: Node3D
var _body: CharacterBody3D
var _ripples := PackedVector4Array()
var _next := 0
var _count := 0
var _time := 0.0
var _stride_acc := 0.0
var _left_foot := false
var _was_on_floor := true
var _fall_speed := 0.0
var _idle_timer := 3.0
var _last_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_ripples.resize(MAX_RIPPLES)
	_water = get_node_or_null(water_path) as Node3D
	if target_path.is_empty():
		var root := get_tree().current_scene
		_body = root.find_child("Player", true, false) as CharacterBody3D if root else null
	else:
		_body = get_node_or_null(target_path) as CharacterBody3D
	if _body:
		_last_pos = _body.global_position
	_rng.randomize()

func _process(delta: float) -> void:
	# shader clock (per rendered frame, so rings expand smoothly)
	_time += delta
	if water_material:
		water_material.set_shader_parameter("water_time", _time)

func _physics_process(delta: float) -> void:
	if _body == null or _water == null:
		return
	var p := _body.global_position
	var on_floor := _body.is_on_floor()
	var feet_y := p.y - feet_offset
	var level := _water.global_position.y
	var in_water := feet_y > level - max_depth and feet_y < level + 0.35 and _in_bounds(p)
	var hv := Vector2(_body.velocity.x, _body.velocity.z)
	var speed := hv.length()

	if in_water:
		if on_floor and not _was_on_floor:
			# landing: strength grows with the fall speed (a jump lands at ~4.5 m/s)
			add_ripple(p, land_strength * clampf(_fall_speed / 4.5, 0.35, 1.6))
			_stride_acc = 0.0
		elif not on_floor and _was_on_floor and _body.velocity.y > 0.5:
			add_ripple(p, takeoff_strength)  # push-off of a jump
		if on_floor:
			_stride_acc += Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
			var running := speed > run_speed
			var stride := run_stride if running else walk_stride
			if speed > 0.5:
				_idle_timer = _rng.randf_range(idle_interval.x, idle_interval.y)
				if _stride_acc >= stride:
					_stride_acc = fmod(_stride_acc, stride)
					# the foot lands a little ahead of the body, to one side
					var fwd := Vector3(hv.x, 0.0, hv.y) / speed
					var side := Vector3(-fwd.z, 0.0, fwd.x) * (foot_spacing if _left_foot else -foot_spacing)
					_left_foot = not _left_foot
					add_ripple(p + fwd * 0.25 + side, run_strength if running else step_strength)
			else:
				# standing: next step comes after half a stride; faint idle ripples
				_stride_acc = walk_stride * 0.5
				_idle_timer -= delta
				if _idle_timer <= 0.0:
					_idle_timer = _rng.randf_range(idle_interval.x, idle_interval.y)
					add_ripple(p + Vector3(_rng.randf_range(-0.15, 0.15), 0.0,
							_rng.randf_range(-0.15, 0.15)), idle_strength)

	# fastest fall since leaving the floor (for the landing strength)
	if on_floor:
		_fall_speed = 0.0
	else:
		_fall_speed = maxf(_fall_speed, -_body.velocity.y)
	_was_on_floor = on_floor
	_last_pos = p

## Adds a ripple at a world position (xz used). Public: other things (falling
## props, a thrown answer, a splash FX) can call it too.
func add_ripple(world_pos: Vector3, strength: float = 1.0) -> void:
	_ripples[_next] = Vector4(world_pos.x, world_pos.z, _time, strength)
	_next = (_next + 1) % MAX_RIPPLES
	_count = mini(_count + 1, MAX_RIPPLES)
	if water_material:
		water_material.set_shader_parameter("ripples", _ripples)
		water_material.set_shader_parameter("ripple_count", _count)

func _in_bounds(p: Vector3) -> bool:
	var mi := _water as MeshInstance3D
	if mi == null or mi.mesh == null:
		return true
	var box := mi.global_transform * mi.get_aabb()
	return p.x >= box.position.x and p.x <= box.end.x \
			and p.z >= box.position.z and p.z <= box.end.z
