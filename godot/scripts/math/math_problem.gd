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
##
## Title crest (opt-in via setup's `crest_tier`, e.g. Sunvale monsters): MMO-style
## ornaments mounted round the card — two wings, a crown, a pendant (all behind the
## card) and two jewelled clasps in front of its side borders. Richer for harder
## tiers; a tier missing from the layout JSON (tier 1) gets none. Ranks 4 (Celestial)
## and 5 (Eclipse) are for special cards and add lower wings, a spinning halo and
## three ornaments orbiting the card; a part missing from a rank stays hidden. The art is one
## atlas baked by blender/scripts/generate_title_crests.py, which also writes
## each part's atlas rect, quad size and anchor; shaders/title_crest.gdshader
## animates it (light sweep, pulsing gems, aura, wing beat).

signal vanished(problem: Node3D)

const MathExpr := preload("res://scripts/math/math_expr.gd")
const CREST_LAYOUT := preload("res://assets/ui/title_crests.json")
const CREST_SHADER := preload("res://shaders/title_crest.gdshader")
const CREST_ATLAS := preload("res://assets/ui/title_crests.png")
const CREST_GLOW := preload("res://assets/ui/title_crests_glow.png")
# One entry per crest node: [layout part, mirrored (right side), in front of the
# card, beat / swing amplitude in radians, sorting offset (higher = drawn later),
# phase offset]. Lower wings beat out of step; the orbit stops are a third apart.
const CREST_PARTS := [
	["halo", false, false, 0.0, -0.3, 0.0],
	["wing2", false, false, 0.04, -0.1, 2.2], ["wing2", true, false, 0.04, -0.1, 2.2],
	["wing", false, false, 0.05, 0.0, 0.0], ["wing", true, false, 0.05, 0.0, 0.0],
	["crown", false, false, 0.0, 0.3, 0.0], ["pendant", false, false, 0.08, 0.0, 1.3],
	["clasp", false, true, 0.0, 0.0, 0.0], ["clasp", true, true, 0.0, 0.0, 0.0],
	["orbit", false, true, 0.0, 0.2, 0.0], ["orbit", false, true, 0.0, 0.2, TAU / 3.0],
	["orbit", false, true, 0.0, 0.2, TAU * 2.0 / 3.0],
]
# Shared by every card: [behind the card (priority 0), in front (priority 2)],
# and one QuadMesh per tier/part size.
static var _crest_materials: Array[ShaderMaterial] = []
static var _crest_meshes := {}

enum State { SPAWNING, WANDER, FOCUSED, VANISHING }

## Card centre height above the floor (the avatar is ~1.6 m tall; the card
## then spans ~1.1–2.2 m, readable from the third-person camera).
@export var float_height := 1.6
@export var bob_amplitude := 0.12
@export var bob_speed := 1.1
## Drift speed (m/s) — slow, so it's easy to walk up to.
@export var wander_speed := 0.55
# In Sunvale the creature moves the whole encounter, including its floor point.
var external_motion := false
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
# Giant encounters move their card out to the visible side of the creature.
# Other regions keep the normal centre-based interaction distance.
var encounter_radius := 0.0
var encounter_floor_offset := 0.0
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
# Title crest nodes (built on the first crested setup, then reused; hidden when
# a later problem has no crest).
var _crest_nodes: Array[MeshInstance3D] = []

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
## `crest_tier` > 0 mounts that tier's title crest round the card (0 = none).
func setup(problem: Dictionary, pos: Vector3, color: Color, glyph: String, is_legendary := false,
		crest_tier := 0) -> void:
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
	_setup_crest(crest_tier, w)  # after sizing: the crest hugs the card's border

	state = State.SPAWNING
	_fade = 0.0
	_highlight = 0.0
	_highlight_target = 0.0
	_apply_fade()
	_apply_highlight()
	visible = true
	set_process(true)
	set_physics_process(not external_motion)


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


## How far (card units) the tier's crest pendant hangs below the card's border,
## so a field can lift crested cards clear of what is underneath (0 = no crest).
static func crest_drop(tier: int) -> float:
	return float((CREST_LAYOUT.data as Dictionary).get(str(tier), {}).get("pendant", {}).get("drop", 0.0))


# Mounts the tier's crest round a card `card_w` wide, or hides it (no layout
# for this tier). Each part's layout anchor is its attach point seen from the
# quad centre: the wing root / crown base / pendant top / clasp centre.
func _setup_crest(tier: int, card_w: float) -> void:
	var layout: Dictionary = (CREST_LAYOUT.data as Dictionary).get(str(tier), {})
	for node in _crest_nodes:
		node.visible = false
	if layout.is_empty():
		return
	if _crest_nodes.is_empty():
		_build_crest_nodes()
	# Rank extras (generate_title_crests.py RANK_FX): aura colour, iridescent enamel,
	# orbit ellipse beyond the border + speed, halo spin.
	var aura: Color = Color(layout["aura"][0], layout["aura"][1], layout["aura"][2]) if layout.has("aura") else _tint
	var orbit: Array = layout.get("orbit_path", [0.0, 0.0, 0.0])
	# The card's visible border (math_card.gdshader keeps 0.12 m for its glow).
	var hx := card_w * 0.5 - 0.12
	var hy := card_height * 0.5 - 0.12
	var mid := _card.position.y
	var attach := {"wing": Vector2(-hx, mid), "wing2": Vector2(-hx, mid), "crown": Vector2(0.0, mid + hy),
		"halo": Vector2(0.0, mid + hy), "pendant": Vector2(0.0, mid - hy), "clasp": Vector2(-hx, mid),
		"orbit": Vector2(0.0, mid)}
	for i in CREST_PARTS.size():
		var spec: Array = CREST_PARTS[i]
		# Skip parts this rank lacks (and any non-part rank extra sharing the name).
		if not (layout.get(spec[0]) is Dictionary):
			continue
		var part: Dictionary = layout[spec[0]]
		var node := _crest_nodes[i]
		node.visible = true
		var size := Vector2(part.size[0], part.size[1])
		var anchor := Vector2(part.anchor[0], part.anchor[1])
		var key := "%d/%s" % [tier, spec[0]]
		if not _crest_meshes.has(key):
			var quad := QuadMesh.new()
			quad.size = size
			_crest_meshes[key] = quad
		node.mesh = _crest_meshes[key]
		# Right-hand parts are the left art mirrored (scale.x = -1), so the wing
		# beat in the shader mirrors too.
		var side := -1.0 if spec[1] else 1.0
		var at: Vector2 = attach[spec[0]] * Vector2(side, 1.0) - anchor * Vector2(side, 1.0)
		node.scale = Vector3(side, 1.0, 1.0)
		node.position = Vector3(at.x, at.y, 0.02 if spec[2] else -0.03)
		if spec[0] == "orbit":
			node.position.z = 0.05  # over the clasps where they cross
		var uv: Array = part.uv
		node.set_instance_shader_parameter(&"region", Vector4(uv[0], uv[1], uv[2], uv[3]))
		node.set_instance_shader_parameter(&"tint", aura)
		var hinge: Array = part.get("hinge", part.anchor)
		node.set_instance_shader_parameter(&"hinge", Vector2(hinge[0], hinge[1]))
		node.set_instance_shader_parameter(&"flap", spec[3])
		node.set_instance_shader_parameter(&"phase", _phase + spec[5])
		node.set_instance_shader_parameter(&"spin", float(layout.get("spin", 0.0)) if spec[0] == "halo" else 0.0)
		node.set_instance_shader_parameter(&"iridescence", float(layout.get("iridescence", 0.0)))
		# Orbiting ornaments circle just outside the card's border (ellipse round its centre).
		node.set_instance_shader_parameter(&"orbit", Vector3(hx + orbit[0], hy + orbit[1], orbit[2])
				if spec[0] == "orbit" else Vector3.ZERO)


func _build_crest_nodes() -> void:
	if _crest_materials.is_empty():
		for priority in [0, 2]:  # behind the card (1) / over it, under the labels' text (3)
			var mat := ShaderMaterial.new()
			mat.shader = CREST_SHADER
			mat.render_priority = priority
			mat.set_shader_parameter(&"atlas", CREST_ATLAS)
			mat.set_shader_parameter(&"glow_mask", CREST_GLOW)
			_crest_materials.append(mat)
	for spec in CREST_PARTS:
		var mi := MeshInstance3D.new()
		mi.name = "Crest_%d_%s%s" % [_crest_nodes.size(), spec[0], "_R" if spec[1] else ""]
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = _card.visibility_range_end
		mi.layers = _card.layers
		mi.material_override = _crest_materials[1 if spec[2] else 0]
		# Crown over the wings, upper wings over the lower ones, halo behind all.
		mi.sorting_offset = spec[4]
		_pivot.add_child(mi)
		_crest_nodes.append(mi)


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

	if not external_motion:
		_drift(delta)

	# --- hover bob + gentle sway, and turn the card towards the camera (yaw only)
	_pivot.position.y = float_height + sin(_clock * bob_speed + _phase) * bob_amplitude
	_pivot.rotation.z = sin(_clock * 0.7 + _phase) * 0.035
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position - _pivot.global_position
		var yaw := atan2(d.x, d.z)  # local +Z (text front) points at the camera
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, yaw, minf(1.0, face_turn_speed * delta))


func _drift(delta: float) -> void:
	var desired := Vector3.ZERO
	if is_available():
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
	for mi in _crest_nodes:  # crest fades with its card (no-op on uncrested cards)
		mi.set_instance_shader_parameter(&"fade", _fade)
	# Label3D rebuilds its mesh when modulate changes: only done during fades.
	_expr_label.modulate.a = _fade
	_expr_label.outline_modulate.a = _fade * 0.9
	_task_label.modulate.a = _fade
	_task_label.outline_modulate.a = _fade * 0.9


func _apply_highlight() -> void:
	for mi in [_card, _halo]:
		mi.set_instance_shader_parameter(&"highlight", _highlight)
	for mi in _crest_nodes:  # gems and aura brighten when looked at
		mi.set_instance_shader_parameter(&"highlight", _highlight)
