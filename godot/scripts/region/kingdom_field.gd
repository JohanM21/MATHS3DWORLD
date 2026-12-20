extends "res://scripts/math/math_field.gd"
## Sunvale keeps a fixed population around the player. Each card owns its
## creature, so solving, dismissing and recycling use the usual maths flow.

# Scene, tier, scale, hover amplitude and home realm (sunvale.gd region_at: 0 arithmetic,
# 1 number theory, 2 analysis, 3 algebra, 4 probability, 5 discrete maths, 6 geometry).
# Scale follows each silhouette. Keep small ground dwellers above the grass
# and leave space for the card above each guardian's tallest ornament.
const SPECIES := [
	[preload("res://assets/models/monsters/plusling.glb"), 1, 1.08, 0.0, 0],
	[preload("res://assets/models/monsters/fractox.glb"), 2, 1.34, 0.0, 0],
	[preload("res://assets/models/monsters/infinitail.glb"), 3, 3.58, 0.14, 0],
	[preload("res://assets/models/monsters/budbun.glb"), 1, 0.93, 0.0, 5],
	[preload("res://assets/models/monsters/emberlynx.glb"), 2, 1.84, 0.0, 3],
	[preload("res://assets/models/monsters/iceray.glb"), 2, 1.65, 0.13, 2],
	[preload("res://assets/models/monsters/peapod.glb"), 1, 0.91, 0.0, 0],
	[preload("res://assets/models/monsters/solstag.glb"), 3, 2.86, 0.0, 2],
	[preload("res://assets/models/monsters/vespera.glb"), 3, 2.08, 0.16, 5],
	[preload("res://assets/models/monsters/morello.glb"), 1, 0.81, 0.0, 6],
	[preload("res://assets/models/monsters/brineclaw.glb"), 2, 1.21, 0.0, 4],
	[preload("res://assets/models/monsters/monolith.glb"), 3, 3.94, 0.12, 1],
	[preload("res://assets/models/monsters/nectara.glb"), 1, 0.59, 0.095, 5],
	[preload("res://assets/models/monsters/voltusk.glb"), 2, 2.02, 0.0, 1],
	[preload("res://assets/models/monsters/medusol.glb"), 1, 0.56, 0.09, 4],
	[preload("res://assets/models/monsters/citadillo.glb"), 2, 1.75, 0.0, 6],
	[preload("res://assets/models/monsters/pyrewing.glb"), 3, 2.48, 0.0, 3],
	# Pokemon / Pal style species from blender/scripts/generate_kingdom_species.py.
	[preload("res://assets/models/monsters/minuck.glb"), 1, 1.03, 0.0, 0],
	[preload("res://assets/models/monsters/cactorial.glb"), 1, 1.12, 0.0, 1],
	[preload("res://assets/models/monsters/limguin.glb"), 1, 1.04, 0.0, 2],
	[preload("res://assets/models/monsters/xalamander.glb"), 1, 1.51, 0.0, 3],
	[preload("res://assets/models/monsters/toadds.glb"), 1, 1.19, 0.0, 4],
	[preload("res://assets/models/monsters/ladybit.glb"), 1, 0.97, 0.0, 5],
	[preload("res://assets/models/monsters/escargon.glb"), 1, 1.07, 0.0, 6],
	[preload("res://assets/models/monsters/primamba.glb"), 2, 1.91, 0.0, 1],
	[preload("res://assets/models/monsters/integribex.glb"), 2, 1.79, 0.0, 2],
	[preload("res://assets/models/monsters/stochopus.glb"), 2, 1.42, 0.0, 4],
	[preload("res://assets/models/monsters/pavonode.glb"), 2, 1.24, 0.0, 5],
	[preload("res://assets/models/monsters/tessaleon.glb"), 2, 1.43, 0.0, 6],
	[preload("res://assets/models/monsters/zetaphinx.glb"), 3, 2.53, 0.0, 1],
	[preload("res://assets/models/monsters/matrigon.glb"), 3, 3.58, 0.0, 3],
	[preload("res://assets/models/monsters/bellugauss.glb"), 3, 3.22, 0.14, 4],
	[preload("res://assets/models/monsters/icosacorn.glb"), 3, 2.13, 0.0, 6],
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
var _bounds := {}


func species_scale(scene: PackedScene) -> float:
	for entry in SPECIES:
		if entry[0] == scene:
			return entry[2]
	return 1.0


# Read each imported mesh once. Its origin is between the feet, so a long
# tail can sweep much farther than half the length of the bounding box.
func _footprint(kind: int) -> float:
	if not _bounds.has(kind):
		var model: Node3D = SPECIES[kind][0].instantiate()
		var mesh: MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
		var box := mesh.get_aabb()
		_bounds[kind] = AABB(box.position * SPECIES[kind][2],box.size * SPECIES[kind][2])
		model.free()
	var bounds: AABB = _bounds[kind]
	var size := bounds.position.abs().max(bounds.end.abs())
	return maxf(size.x,size.z)


# Use the front and back lengths independently. A tail behind the body
# should never push the puzzle several metres out in front of the face.
func _reach(bounds: AABB, direction: Vector3, yaw: float) -> float:
	var axis := direction.rotated(Vector3.UP,-yaw)
	var length := bounds.end.z if axis.z > 0 else bounds.position.z
	return Vector2(axis.x*bounds.size.x*.5,axis.z*length).length()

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
			# Choose first so the ground search accounts for wings and tails.
			var kind := _pick_species(p)
			var spot := _find_ground(i, p, here, _pending[p], _footprint(kind))
			if not spot.is_finite():
				# On open water avoid repeating failed terrain queries each tick.
				_retry_after[p] = _time + _rng.randf_range(0.35,0.65)
				continue
			_place(kind, p, spot, eye)
			_pending.erase(p)
		if not p.visible:
			continue
		var body := p.get_node("Creature") as Node3D
		var species: Array = SPECIES[_kind.get(p, 0)]
		var large: bool = species[1] == 3 or _footprint(_kind[p]) > 2.4
		var pace := 0.46 if large else 1.0
		var phase := _time * 1.9 * pace + i * 1.7
		# No more facing the player: an occasional idle turn to a heading of its own.
		if idle_turns and _time > _next_turn.get(p, 0.0):
			_heading[p] = _heading.get(p, body.rotation.y) + _rng.randf_range(-1.3, 1.3)
			_next_turn[p] = _time + _rng.randf_range(turn_interval.x, turn_interval.y)
		body.rotation.y = lerp_angle(body.rotation.y, _heading.get(p, body.rotation.y), delta * 1.2 * pace)
		# Breathe from the feet, or glide vertically for the flying species.
		body.position.y = species[3] * sin(phase * 0.72)
		var breath := 0.018 * sin(phase)
		var growth := smoothstep(0.0, 0.85, p._fade)
		var pivot := p.get_node("Pivot") as Node3D
		if large:
			# Project the horizontal bounds toward the camera. The player
			# can read the card without looking above a nine-metre head.
			var toward := (eye - p.global_position).slide(Vector3.UP)
			var approach := (here - p.global_position).slide(Vector3.UP).normalized()
			var bounds: AABB = _bounds[_kind[p]]
			var reach := _reach(bounds,toward.normalized(),body.rotation.y)
			p.encounter_radius = _reach(bounds,approach,body.rotation.y)
			var offset := toward.normalized() * clampf(toward.length()-2.5,0.0,reach+0.35)
			pivot.position.x = offset.x
			pivot.position.z = offset.z
			# On hills the player reaches the near edge several metres
			# above or below the feet. Sample the ground at that edge.
			var edge := p.global_position + approach * p.encounter_radius
			p.encounter_floor_offset = get_parent().ground_height(edge) - p.global_position.y
			p.float_height = 2.15 + get_parent().ground_height(p.global_position + offset) - p.global_position.y
		pivot.visible = here.distance_to(p.global_position) < 7.5 + p.encounter_radius
		body.scale = Vector3(1.0-breath*0.5, 1.0+breath, 1.0-breath*0.5) * species[2] * maxf(0.001,growth)


func _place(kind: int, p: MathProblem, spot: Vector3, eye: Vector3) -> void:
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
		p.encounter_radius = 0.0
		p.encounter_floor_offset = 0.0
		p.get_node("Pivot").position = Vector3.ZERO
		if _footprint(kind) > 2.4 or species[1] == 3:
			p.float_height = 2.15
			p.card_scale = 0.72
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


func _find_ground(i: int, p: MathProblem, here: Vector3, minimum: float, radius: float) -> Vector3:
	var view := Basis(Vector3.UP,_player.spring_arm.global_rotation.y)
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var offset := Vector2.from_angle(_rng.randf()*TAU) * _rng.randf_range(maxf(minimum,9.0+radius),23.0+radius*.55)
		if attempt == 0 and radius < 2.0 and i < GREETING.size() and not p.has_node("Creature") and not _dungeons.test_at_spawn:
			offset = GREETING[i]
		var point := here + view.x*offset.x - view.z*offset.y
		# Keep clear of the dungeon portals and of the spawn monster showcase (if any).
		if _dungeons.blocks_encounter(point) or (_showcase and _showcase.blocks_encounter(point,radius)):
			continue
		var clear := true
		for other in _problems:
			if not other.visible:
				continue
			var gap := maxf(3.65,radius + _footprint(_kind[other]) + 0.6)
			if Vector2(other.global_position.x-point.x,other.global_position.z-point.z).length() < gap:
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

# Field and showcase share the same palette and lighting.
func _materials() -> Dictionary:
	return preload("res://scripts/region/monster_materials.gd").create()
