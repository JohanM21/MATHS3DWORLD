extends Node3D
## A box-shaped ZONE of a region: while the player is inside it,
##   * `show_inside` nodes are visible (hidden otherwise),
##   * `hide_inside` nodes are hidden (visible otherwise),
##   * optionally the WorldEnvironment blends to this zone's ambient / fog /
##     glow (and back to the region's own values on leaving).
## Use it to stream a big area's visuals (the Discrete cave is only drawn near
## its entrance) and to give one part of a scene its own atmosphere (warm dusty
## fog underground vs the violet night above). Collision isn't touched: hidden
## nodes still collide. Region-agnostic; several zones can be combined (give
## at most one of them `apply_environment` per area). Checks a few times a
## second, no physics Area3D.

## Full box size; the box is centred on this node (axis-aligned, no rotation).
@export var size := Vector3(20, 20, 20)
## Optional cutout relative to the centre, e.g. the sea over a buried room.
@export var cutout := AABB()
## Body to watch. Empty = the scene's node named "Player".
@export var target_path: NodePath
@export var show_inside: Array[NodePath] = []
@export var hide_inside: Array[NodePath] = []
## Seconds between checks (the player moves < 2.5 m in 0.25 s).
@export var check_interval := 0.25

@export_group("Environment")
@export var apply_environment := false
@export var ambient_color := Color(0.6, 0.42, 0.26)
@export var ambient_energy := 0.35
@export var fog_color := Color(0.25, 0.15, 0.08)
@export var fog_density := 0.015
@export var glow_intensity := 1.0
## Blend time when entering / leaving (s).
@export var blend_time := 1.5

var _target: Node3D
var _inside := false
var _timer := 0.0
var _env: Environment
var _outside_env := {}   # the region's own values, captured once
var _tween: Tween


func _ready() -> void:
	var scene := _scene_root()
	_target = get_node_or_null(target_path) as Node3D if not target_path.is_empty() \
		else scene.find_child("Player", true, false) as Node3D
	if apply_environment:
		var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if we and we.environment:
			# region.gd already applied its profile (in _enter_tree): these are the
			# values to come back to
			_env = we.environment
			_outside_env = {
				"ambient_light_color": _env.ambient_light_color,
				"ambient_light_energy": _env.ambient_light_energy,
				"fog_light_color": _env.fog_light_color,
				"fog_density": _env.fog_density,
				"glow_intensity": _env.glow_intensity,
			}
	_inside = _is_inside()
	_apply(false)


# The running scene (falls back to the tree root, e.g. while it's being set up).
func _scene_root() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_tree().root


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = check_interval
	var now := _is_inside()
	if now != _inside:
		_inside = now
		_apply(true)


func _is_inside() -> bool:
	if _target == null:
		return false
	var p := _target.global_position - global_position
	if cutout.has_volume() and cutout.has_point(p):
		return false
	var h := size * 0.5
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z


func _apply(blend: bool) -> void:
	for path in show_inside:
		var n := get_node_or_null(path) as Node3D
		if n:
			n.visible = _inside
	for path in hide_inside:
		var n := get_node_or_null(path) as Node3D
		if n:
			n.visible = not _inside
	if _env == null:
		return
	var goal := _outside_env if not _inside else {
		"ambient_light_color": ambient_color,
		"ambient_light_energy": ambient_energy,
		"fog_light_color": fog_color,
		"fog_density": fog_density,
		"glow_intensity": glow_intensity,
	}
	if _tween:
		_tween.kill()
	if not blend or blend_time <= 0.0:
		for key in goal:
			_env.set(key, goal[key])
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	for key in goal:
		_tween.tween_property(_env, key, goal[key], blend_time)
