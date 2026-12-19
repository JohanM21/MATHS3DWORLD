extends "res://scripts/math/math_field.gd"
## Sunvale keeps a fixed population around the player. Each card owns its
## creature, so solving, dismissing and recycling use the usual maths flow.

# Scene, tier, scale, hover amplitude and home realm (sunvale.gd region_at: 0 arithmetic,
# 1 number theory, 2 analysis, 3 algebra, 4 probability, 5 discrete maths, 6 geometry).
# Every realm has weak, medium and legendary natives.
const SPECIES := [
	[preload("res://assets/models/monsters/plusling.glb"), 1, 1.48, 0.0, 0],
	[preload("res://assets/models/monsters/fractox.glb"), 2, 1.38, 0.0, 0],
	[preload("res://assets/models/monsters/infinitail.glb"), 3, 1.35, 0.14, 0],
	[preload("res://assets/models/monsters/budbun.glb"), 1, 1.15, 0.0, 5],
	[preload("res://assets/models/monsters/emberlynx.glb"), 2, 1.32, 0.0, 3],
	[preload("res://assets/models/monsters/iceray.glb"), 2, 1.45, 0.13, 2],
	[preload("res://assets/models/monsters/peapod.glb"), 1, 1.35, 0.0, 0],
	[preload("res://assets/models/monsters/solstag.glb"), 3, 1.42, 0.0, 2],
	[preload("res://assets/models/monsters/vespera.glb"), 3, 1.38, 0.16, 5],
	[preload("res://assets/models/monsters/morello.glb"), 1, 0.92, 0.0, 6],
	[preload("res://assets/models/monsters/brineclaw.glb"), 2, 1.12, 0.0, 4],
	[preload("res://assets/models/monsters/monolith.glb"), 3, 1.48, 0.12, 1],
	[preload("res://assets/models/monsters/nectara.glb"), 1, 0.86, 0.095, 5],
	[preload("res://assets/models/monsters/voltusk.glb"), 2, 1.28, 0.0, 1],
	[preload("res://assets/models/monsters/medusol.glb"), 1, 0.88, 0.09, 4],
	[preload("res://assets/models/monsters/citadillo.glb"), 2, 1.02, 0.0, 6],
	[preload("res://assets/models/monsters/pyrewing.glb"), 3, 1.23, 0.0, 3],
	# Pokemon / Pal style species from blender/scripts/generate_kingdom_species.py.
	[preload("res://assets/models/monsters/minuck.glb"), 1, 1.35, 0.0, 0],
	[preload("res://assets/models/monsters/cactorial.glb"), 1, 1.3, 0.0, 1],
	[preload("res://assets/models/monsters/limguin.glb"), 1, 1.25, 0.0, 2],
	[preload("res://assets/models/monsters/xalamander.glb"), 1, 1.45, 0.0, 3],
	[preload("res://assets/models/monsters/toadds.glb"), 1, 1.35, 0.0, 4],
	[preload("res://assets/models/monsters/ladybit.glb"), 1, 1.3, 0.0, 5],
	[preload("res://assets/models/monsters/escargon.glb"), 1, 1.3, 0.0, 6],
	[preload("res://assets/models/monsters/primamba.glb"), 2, 1.3, 0.0, 1],
	[preload("res://assets/models/monsters/integribex.glb"), 2, 1.2, 0.0, 2],
	[preload("res://assets/models/monsters/stochopus.glb"), 2, 1.2, 0.0, 4],
	[preload("res://assets/models/monsters/pavonode.glb"), 2, 1.1, 0.0, 5],
	[preload("res://assets/models/monsters/tessaleon.glb"), 2, 1.35, 0.0, 6],
	[preload("res://assets/models/monsters/zetaphinx.glb"), 3, 1.25, 0.0, 1],
	[preload("res://assets/models/monsters/matrigon.glb"), 3, 1.1, 0.0, 3],
	[preload("res://assets/models/monsters/bellugauss.glb"), 3, 1.05, 0.14, 4],
	[preload("res://assets/models/monsters/icosacorn.glb"), 3, 1.0, 0.0, 6],
]
## Chance that a weak or medium creature is a visitor from another realm instead of
## one of this realm's natives (legendaries never leave home). tier_weights sets how
## rare each tier is.
@export_range(0.0, 1.0) var visitor_chance := 0.3
## Every copy of a species already out divides its chance by 1 + this, for variety.
@export var repeat_penalty := 2.0
## At most this many of one species at once; when a realm's natives are used up the
## slot goes to visitors (one-native realms would otherwise fill with one species).
@export var max_copies := 3
## Creatures face a random way of their own (only their card turns to the camera) and
## now and then look somewhere else. Off: they keep the heading they spawned with.
@export var idle_turns := true
## Seconds between two idle turns (random in this range).
@export var turn_interval := Vector2(5.0, 12.0)
var _heading := {}     # card -> yaw its creature is turning to
var _next_turn := {}   # card -> time of its next idle turn
@onready var _showcase = get_node_or_null("../MonsterShowcase")
# Card -> SPECIES index of the creature it carries. Replaces the fixed ROSTER:
# a card draws a new species from the current realm each time it respawns.
var _kind := {}
const GREETING := [Vector2(-1.85,-2.95), Vector2(2.15,-2.75), Vector2(-5.1,-0.38),
	Vector2(6.2,0.3), Vector2(4.4,7.8)]
var _skins := _materials()
var _pending := {}
var _time := 0.0
var _retry_after := {}
@onready var _dungeons = $"../Dungeons"
var _subjects := [null,preload("res://scripts/math/number_theory_problems.gd").new(),
	preload("res://scripts/math/analysis_problems.gd").new(),preload("res://scripts/math/algebra_problems.gd").new(),
	preload("res://scripts/math/probability_problems.gd").new(),preload("res://scripts/math/discrete_problems.gd").new(),
	preload("res://scripts/math/geometry_problems.gd").new()]
var _region := 0

func _ready() -> void:
	super._ready()
	_subjects[0] = _generator


func _spawn(p: MathProblem, min_distance: float) -> void:
	# The region sets the camera yaw after children enter the tree.
	p.visible = false
	p.set_process(false)
	p.set_physics_process(false)
	_pending[p] = min_distance


func _physics_process(delta: float) -> void:
	if _player.get_node("Spaceport").hall:
		return
	_time += delta
	var eye := get_viewport().get_camera_3d().global_position
	var here := _player.global_position
	var region: int = get_parent().region_at(here)
	if region != _region and not _active:
		# Change the questions together at the border, preserving XP and tiers.
		_region = region
		_generator = _subjects[region]
		_retry_after.clear()
		_dismissed = null
		for p in _problems:
			if p.visible and p.is_available():
				_spawn(p,min_spawn_distance)
	for i in _problems.size():
		var p := _problems[i]
		if p.visible and p.is_available() and p.global_position.distance_to(here) > 32.0:
			_spawn(p, min_spawn_distance)
		if _pending.has(p):
			if _time < _retry_after.get(p, 0.0):
				continue
			var spot := _find_ground(i, p, here, _pending[p])
			if not spot.is_finite():
				# On open water avoid repeating failed terrain queries each tick.
				_retry_after[p] = _time + _rng.randf_range(0.35,0.65)
				continue
			_place(i, p, spot, eye)
			_pending.erase(p)
		if not p.visible:
			continue
		var body := p.get_node("Creature") as Node3D
		var species: Array = SPECIES[_kind.get(p, 0)]
		var phase := _time * 1.9 + i * 1.7
		# No more facing the player: an occasional idle turn to a heading of its own.
		if idle_turns and _time > _next_turn.get(p, 0.0):
			_heading[p] = _heading.get(p, body.rotation.y) + _rng.randf_range(-1.3, 1.3)
			_next_turn[p] = _time + _rng.randf_range(turn_interval.x, turn_interval.y)
		body.rotation.y = lerp_angle(body.rotation.y, _heading.get(p, body.rotation.y), delta * 1.2)
		# Breathe from the feet, or glide vertically for the flying species.
		body.position.y = species[3] * sin(phase * 0.72)
		var breath := 0.018 * sin(phase)
		var growth := smoothstep(0.0, 0.85, p._fade)
		p.get_node("Pivot").visible = here.distance_to(p.global_position) < 7.5
		body.scale = Vector3(1.0-breath*0.5, 1.0+breath, 1.0-breath*0.5) * species[2] * maxf(0.001,growth)


func _place(_i: int, p: MathProblem, spot: Vector3, eye: Vector3) -> void:
	# Draw this respawn's species; swap the creature only if it changed.
	var kind := _pick_species(p)
	var species: Array = SPECIES[kind]
	var body := p.get_node_or_null("Creature") as Node3D
	if body and _kind.get(p, -1) != kind:
		p.remove_child(body)
		body.queue_free()
		body = null
	_kind[p] = kind
	if not body:
		body = species[0].instantiate()
		body.name = "Creature"
		p.add_child(body)
		for mesh in body.find_children("*","MeshInstance3D",true,false):
			mesh.layers = 2 # Skip the lake mirror pass.
			for s in mesh.mesh.get_surface_count():
				var material: Material = mesh.mesh.surface_get_material(s)
				if material and _skins.has(material.resource_name):
					mesh.set_surface_override_material(s,_skins[material.resource_name])
		# The anchor sits just clear of ears, antlers or halo. Lift by half
		# the hologram height plus room for independent bobbing.
		var anchor := body.find_child("CardAnchor",true,false) as Node3D
		p.card_scale = 0.55
		p.float_height = anchor.position.y * species[2] + p.card_height * 0.36 + species[3]
		# A crested card hangs its pendant below the border: lift it by that
		# much (scaled) so the jewel clears ears and horns. Tier is fixed per slot.
		if title_crests:
			p.float_height += MathProblem.crest_drop(species[1]) * p.card_scale
		p.wander_speed = 0.0
		p.probe_height = 0.3
	var tier: int = species[1]
	p.setup(_generator.generate(_rng,tier),spot,_tier_color(tier),_tier_glyph(tier),tier == 3,
		tier if title_crests else 0)
	# Random heading for the creature; the card alone starts turned to the camera.
	body.rotation.y = _rng.randf() * TAU
	_heading[p] = body.rotation.y
	_next_turn[p] = _time + _rng.randf_range(turn_interval.x, turn_interval.y)
	p.get_node("Pivot").rotation.y = atan2(eye.x-spot.x,eye.z-spot.z)


# Tier from tier_weights, then native or visitor (visitor_chance), then a species of
# that group; each copy already out makes the same species less likely, and a species
# at max_copies is skipped (the other group is tried next; legendaries stay home).
func _pick_species(p: MathProblem) -> int:
	var out := {}
	for q in _problems:
		if q != p and q.visible and _kind.has(q):
			out[_kind[q]] = out.get(_kind[q], 0) + 1
	var tier := _pick_tier()
	var visitor := tier < 3 and _rng.randf() < visitor_chance
	for group in [visitor, not visitor]:
		if group and tier == 3:
			continue
		var weights := PackedFloat32Array()
		var total := 0.0
		for k in SPECIES.size():
			var w := 0.0
			var n: int = out.get(k, 0)
			if SPECIES[k][1] == tier and (SPECIES[k][4] != _region) == group and n < max_copies:
				w = 1.0 / (1.0 + repeat_penalty * n)
			weights.append(w)
			total += w
		if total > 0.0:
			var roll := _rng.randf() * total
			for k in weights.size():
				roll -= weights[k]
				if weights[k] > 0.0 and roll <= 0.0:
					return k
	# Every candidate is already out max_copies times: any species will do.
	return _rng.randi() % SPECIES.size()


func _find_ground(i: int, p: MathProblem, here: Vector3, minimum: float) -> Vector3:
	var view := Basis(Vector3.UP,_player.spring_arm.global_rotation.y)
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var offset := Vector2.from_angle(_rng.randf()*TAU) * _rng.randf_range(maxf(minimum,9.0),23.0)
		if attempt == 0 and i < GREETING.size() and not p.has_node("Creature") and not _dungeons.test_at_spawn:
			offset = GREETING[i]
		var point := here + view.x*offset.x - view.z*offset.y
		# Keep clear of the dungeon portals and of the spawn monster showcase (if any).
		if _dungeons.blocks_encounter(point) or (_showcase and _showcase.blocks_encounter(point)):
			continue
		var clear := true
		for other in _problems:
			if other.visible and Vector2(other.global_position.x-point.x,other.global_position.z-point.z).length() < 3.65:
				clear = false
				break
		if not clear:
			continue
		# Reject roofs, water and steep banks on the moving terrain patch.
		# Start below the vaulted crystal roof so encounters can appear inside.
		var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*12,point+Vector3.DOWN*24)
		ray.exclude = p.ray_exclude
		var hit := space.intersect_ray(ray)
		if not hit or hit.collider != get_parent().ground or hit.position.y <= 0.15 or hit.normal.y <= 0.82:
			continue
		# The marsh pool is perched above sea level. Keep encounters on its levees.
		if absf(point.x+2420)<154 and absf(point.z-1940)<148 and hit.position.y<63.72:
			continue
		var owner_id: int = hit.collider.shape_find_owner(hit.shape)
		var surface: CollisionShape3D = hit.collider.shape_owner_get_owner(owner_id)
		if surface.shape is HeightMapShape3D or surface.is_in_group(&"sunvale_trail"):
			return hit.position
	return Vector3.INF

# Godot materials for the Blender slots (vertex colour 'Col' = albedo with baked AO).
func _materials() -> Dictionary:
	var fur := StandardMaterial3D.new()
	fur.vertex_color_use_as_albedo = true
	fur.roughness = .72
	fur.rim_enabled = true      # soft fuzzy edge light, reads as fur
	fur.rim = .15
	fur.rim_tint = .6
	var eye := StandardMaterial3D.new()
	eye.vertex_color_use_as_albedo = true
	eye.roughness = .06
	eye.metallic_specular = .9
	eye.clearcoat_enabled = true
	eye.clearcoat_roughness = .02
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.35,1.35,1.35)   # HDR so the marks stay bright under tonemapping
	# Godot's glTF importer stores vertex colours in sRGB: decode them, or every colour washes out.
	for m in [fur, eye, glow]:
		m.vertex_color_is_srgb = true
	return {"MonsterFur": fur, "MonsterEye": eye, "MonsterGlow": glow}
