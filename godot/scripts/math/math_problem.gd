extends Node3D
## One floating maths problem (scenes/MathProblem.tscn): a neon card with the
## expression, hovering just above the floor and drifting slowly around the
## region. Spawned, recycled and focused by math_field.gd.
##
## States: SPAWNING (fades in while already drifting) -> WANDER -> FOCUSED
## (player is answering: glides to a stop) -> back to WANDER, or VANISHING
## (solved / revealed: grows and fades out, then emits `vanished` so the
## field can recycle this node as a new problem elsewhere).
##
## Legendary (hardest tier, chosen by math_field.gd): star sparkles around the
## rim with a "shiny" corner glint (Pivot/Sparkles, legendary_sparkle*.gdshader),
## holographic foil on the card and extra rays/beads in the floor circle — all
## driven by a `legendary` instance uniform, so normal cards pay nothing.
##
## PERF: no physics body or Area3D — the field does one cheap distance/angle
## test per problem per frame. The floor height is ray-cast only every
## `ground_check_interval` s, shader values are pushed only when they change,
## nothing casts shadows, and every part has a visibility range.

signal vanished(problem: Node3D)

const MathExpr := preload("res://scripts/math/math_expr.gd")

enum State { SPAWNING, WANDER, FOCUSED, VANISHING }

## Card centre height above the floor (the avatar is ~1.6 m tall; the card
## then spans ~1.1–2.2 m, readable from the third-person camera).
@export var float_height := 1.6
@export var bob_amplitude := 0.12
@export var bob_speed := 1.1
## Drift speed (m/s) — slow, so it's easy to walk up to.
@export var wander_speed := 0.55
## How fast it speeds up / glides to a stop (m/s²).
@export var acceleration := 0.9
## How fast the card turns to face the camera.
@export var face_turn_speed := 3.0
## Seconds between floor ray-casts (follows hills; flat ground = constant).
@export var ground_check_interval := 0.5
## Empty space around the text on the card (metres, each side).
@export var card_padding := Vector2(0.5, 0.0)
@export var card_height := 1.3
# Creature encounters use smaller holograms so the body remains visible.
var card_scale := 1.0
@export var spawn_time := 1.0
@export var vanish_time := 0.9

var state := State.SPAWNING
## The problem Dictionary (see arithmetic_problems.gd).
var data: Dictionary = {}
## Wander area (set by math_field.gd).
var area_center := Vector3.ZERO
var area_radius := 40.0
## Full X/Z size of a rectangular area (indoor regions); ZERO = use the circle.
var area_size := Vector2.ZERO
## Bodies the floor ray must ignore (the player).
var ray_exclude: Array[RID] = []
## The spawn floor ray starts this high above the spawn point (MathField
## `floor_probe_height`; lowered when another floor lies above the area).
var probe_height := 50.0

var _velocity := Vector3.ZERO
var _target := Vector3.ZERO
var _floor_y := 0.0
var _ground_timer := 0.0
var _clock := 0.0
var _phase := 0.0
var _fade := 0.0
var _highlight := 0.0
var _highlight_target := 0.0
var _tint := Color(0.4, 0.9, 1.0)
var legendary := false
var _rng := RandomNumberGenerator.new()

@onready var _pivot: Node3D = $Pivot
@onready var _card: MeshInstance3D = $Pivot/Card
@onready var _expr_label: Label3D = $Pivot/Expression
@onready var _task_label: Label3D = $Pivot/Task
@onready var _halo: MeshInstance3D = $Halo
@onready var _sparkles: GPUParticles3D = $Pivot/Sparkles


func _ready() -> void:
	_rng.randomize()
	_phase = _rng.randf() * TAU
	_ground_timer = _rng.randf() * ground_check_interval  # stagger ray-casts between problems
	# Own copy of the placement material: it holds this card's size.
	_sparkles.process_material = _sparkles.process_material.duplicate()


## (Re)initialises this card with a new problem at `pos` (node must be in the tree).
func setup(problem: Dictionary, pos: Vector3, color: Color, glyph: String, is_legendary := false) -> void:
	data = problem
	legendary = is_legendary
	_tint = color
	global_position = pos
	_floor_y = _probe_floor(pos, pos.y + probe_height, pos.y - 50.0, pos.y)
	global_position.y = _floor_y
	_velocity = Vector3.ZERO
	_pick_target()

	# `prompt` (e.g. an equation from algebra_problems.gd) is machine syntax too:
	# pretty-print it side by side, like the source.
	_expr_label.text = MathExpr.display_prompt(problem.prompt) if problem.has("prompt") \
		else MathExpr.display(problem.get("source", ""))
	_task_label.text = "%s   %s" % [glyph, String(problem.get("task", "Solve")).to_upper()]
	if legendary:
		_task_label.text = "%s   ✦ %s ✦" % [glyph, String(problem.get("task", "Solve")).to_upper()]
	_expr_label.modulate = Color(1.0, 1.0, 1.0)
	_task_label.modulate = color.lightened(0.25)

	# Size the card to the text (unit quad scaled; the shader gets the size too).
	var w := maxf(_text_width(_expr_label), _text_width(_task_label)) + card_padding.x * 2.0
	w = maxf(w, 2.0)
	_card.scale = Vector3(w, card_height, 1.0)
	_card.set_instance_shader_parameter(&"card_size", Vector2(w, card_height))
	for mi in [_card, _halo]:
		mi.set_instance_shader_parameter(&"tint", color)
		mi.set_instance_shader_parameter(&"legendary", 1.0 if legendary else 0.0)
	_setup_sparkles(w)

	state = State.SPAWNING
	_fade = 0.0
	_highlight = 0.0
	_highlight_target = 0.0
	_apply_fade()
	_apply_highlight()
	visible = true
	set_process(true)
	set_physics_process(true)


# Sparkles only exist on legendary cards; the rim follows the card's border
# (the quad minus the shader's 0.12 m glow margin).
func _setup_sparkles(card_w: float) -> void:
	_sparkles.visible = legendary
	if not legendary:
		_sparkles.emitting = false
		return
	var half := Vector2(card_w, card_height) * 0.5 - Vector2(0.12, 0.12)
	(_sparkles.process_material as ShaderMaterial).set_shader_parameter(&"half_size", half)
	_sparkles.visibility_aabb = AABB(Vector3(-half.x - 0.6, -half.y - 0.6, -0.5), Vector3(half.x * 2.0 + 1.2, half.y * 2.0 + 1.6, 1.0))
	_sparkles.restart()
	_sparkles.emitting = true


## Can the player start answering it right now?
func is_available() -> bool:
	return state == State.WANDER or state == State.SPAWNING


## The player is answering: glide to a stop and face them.
func focus() -> void:
	# Approaching during spawn must not freeze a partly invisible encounter.
	if state == State.SPAWNING:
		_fade = 1.0
		_pivot.scale = Vector3.ONE * card_scale
		_apply_fade()
	state = State.FOCUSED
	_highlight_target = 1.0


func is_vanishing() -> bool:
	return state == State.VANISHING


## Answer box closed without solving: resume drifting.
func release() -> void:
	if state == State.FOCUSED:
		state = State.WANDER
		_pick_target()


## Solved (bright flash) or revealed/skipped: grow, fade out, then recycle.
func vanish(solved: bool) -> void:
	state = State.VANISHING
	_sparkles.emitting = false  # the last sparkles fade out on their own
	_highlight_target = 1.0
	if solved:
		for mi in [_card, _halo]:
			mi.set_instance_shader_parameter(&"tint", Color(0.55, 1.0, 0.75))


## Brighter glow while the player looks at it from nearby (set by the field).
func set_highlight(on: bool) -> void:
	if state == State.WANDER or state == State.SPAWNING:
		_highlight_target = 1.0 if on else 0.0


func _process(delta: float) -> void:
	_clock += delta

	# --- spawn / vanish fades
	match state:
		State.SPAWNING:
			_fade = minf(1.0, _fade + delta / spawn_time)
			_pivot.scale = Vector3.ONE * card_scale * (0.7 + 0.3 * _fade)
			_apply_fade()
			if _fade >= 1.0:
				state = State.WANDER
		State.VANISHING:
			_fade = maxf(0.0, _fade - delta / vanish_time)
			_pivot.scale = Vector3.ONE * card_scale * (1.0 + 0.6 * (1.0 - _fade))
			_apply_fade()
			if _fade <= 0.0:
				visible = false
				set_process(false)
				set_physics_process(false)
				vanished.emit(self)
				return

	# --- highlight easing (only pushes shader values while it changes)
	if not is_equal_approx(_highlight, _highlight_target):
		_highlight = move_toward(_highlight, _highlight_target, delta * 3.0)
		_apply_highlight()

	# --- slow drift towards a random point of the area
	var desired := Vector3.ZERO
	if state == State.WANDER or state == State.SPAWNING:
		var to := _target - global_position
		to.y = 0.0
		if to.length() < 1.0:
			_pick_target()
		else:
			desired = to.normalized() * wander_speed
	_velocity = _velocity.move_toward(desired, acceleration * delta)
	var pos := global_position + _velocity * delta
	pos.y = lerpf(pos.y, _floor_y, minf(1.0, delta * 4.0))
	global_position = pos

	# --- hover bob + gentle sway, and turn the card towards the camera (yaw only)
	_pivot.position.y = float_height + sin(_clock * bob_speed + _phase) * bob_amplitude
	_pivot.rotation.z = sin(_clock * 0.7 + _phase) * 0.035
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position - _pivot.global_position
		var yaw := atan2(d.x, d.z)  # local +Z (text front) points at the camera
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, yaw, minf(1.0, face_turn_speed * delta))


func _physics_process(delta: float) -> void:
	# Ray-casts belong in the physics step (space state is safe to query here).
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = ground_check_interval
		var p := global_position
		_floor_y = _probe_floor(p, _floor_y + 6.0, _floor_y - 20.0, _floor_y)


func _probe_floor(at: Vector3, from_y: float, to_y: float, fallback: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, from_y, at.z), Vector3(at.x, to_y, at.z))
	q.exclude = ray_exclude
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else fallback


func _pick_target() -> void:
	_target = area_point(_rng, area_center, area_radius, area_size)


## Uniform random point of the wander area: a rectangle of full size `size`
## when set (e.g. a castle nave, so cards never drift into walls), else a disc.
## Shared with math_field.gd's spawn points.
static func area_point(rng: RandomNumberGenerator, center: Vector3, radius: float, size: Vector2) -> Vector3:
	if size != Vector2.ZERO:
		return center + Vector3((rng.randf() - 0.5) * size.x, 0.0, (rng.randf() - 0.5) * size.y)
	var ang := rng.randf() * TAU
	var r := sqrt(rng.randf()) * radius
	return center + Vector3(cos(ang) * r, 0.0, sin(ang) * r)


func _text_width(label: Label3D) -> float:
	if label.font == null:
		return label.text.length() * label.font_size * 0.5 * label.pixel_size
	return label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size


func _apply_fade() -> void:
	for mi in [_card, _halo]:
		mi.set_instance_shader_parameter(&"fade", _fade)
	# Label3D rebuilds its mesh when modulate changes: only done during fades.
	_expr_label.modulate.a = _fade
	_expr_label.outline_modulate.a = _fade * 0.9
	_task_label.modulate.a = _fade
	_task_label.outline_modulate.a = _fade * 0.9


func _apply_highlight() -> void:
	for mi in [_card, _halo]:
		mi.set_instance_shader_parameter(&"highlight", _highlight)
