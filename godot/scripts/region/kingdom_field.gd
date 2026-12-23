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
	# Sunvale guardians. Only the first two tiers can visit other realms.
	[preload("res://assets/models/monsters/pipplet.glb"), 1, 1.08, 0.0, 0],
	[preload("res://assets/models/monsters/quillip.glb"), 1, 0.94, 0.075, 3],
	[preload("res://assets/models/monsters/flurrit.glb"), 1, 1.05, 0.0, 2],
	# Allow for the wider knuckle stance and the new wing and tail spans.
	[preload("res://assets/models/monsters/kilnuckle.glb"), 2, 1.4, 0.0, 1],
	[preload("res://assets/models/monsters/sabloom.glb"), 2, 1.34, 0.0, 5],
	[preload("res://assets/models/monsters/rillisk.glb"), 2, 1.39, 0.105, 4],
	[preload("res://assets/models/monsters/orreryx.glb"), 3, 2.38, 0.0, 0],
	[preload("res://assets/models/monsters/vitrayl.glb"), 3, 1.95, 0.12, 6],
	[preload("res://assets/models/monsters/torravane.glb"), 3, 2.34, 0.15, 2],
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
## Wild creatures take short walks between rests. The showcase stays in formation.
@export var roaming := true
## Pick a new direction after a rest. Obstructions also trigger a turn.
@export var idle_turns := true
## Seconds of travel between rests.
@export var turn_interval := Vector2(5.0, 12.0)

class Roam:
	var heading: float
	var destination: Vector3
	var depart: float
	var rest_at: float
	var speed := 0.0
	var phase := 0.0
	var blend := 0.0
	var animation: AnimationPlayer
	var skeleton: Skeleton3D
	var clip: StringName

	func _init(body: Node3D, at: Vector3, start: float, duration: float):
		heading = body.rotation.y
		destination = at
		depart = start
		rest_at = start + duration
		animation = body.find_children("*","AnimationPlayer",true,false)[0]
		skeleton = body.find_children("*","Skeleton3D",true,false)[0]
		clip = &"Walk" if animation.has_animation(&"Walk") else (
				&"Hop" if animation.has_animation(&"Hop") else &"Glide")
		# The field drives the clip by distance, including when a creature slows.
		animation.play(clip)
		animation.pause()
		skeleton.reset_bone_poses()

	func animate(delta: float, distance: float, size: float) -> void:
		if distance == 0.0 and blend == 0.0:
			return
		blend = move_toward(blend,1.0 if distance > 0 else 0.0,delta*6.0)
		# All exported walk cycles advance half a model metre per second.
		var elapsed := distance * 2.0 / size
		if clip == &"Glide" and distance > 0:
			elapsed = delta
		phase = fposmod(phase+elapsed,animation.current_animation_length)
		animation.seek(phase,true)
		if blend < 1.0:
			# Ease back onto all feet instead of freezing mid-stride.
			for i in skeleton.get_bone_count():
				var rest := skeleton.get_bone_rest(i)
				skeleton.set_bone_pose(i,rest.interpolate_with(skeleton.get_bone_pose(i),blend))
		if blend == 0.0:
			phase = 0.0

var _roam: Dictionary[MathProblem,Roam] = {}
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
@onready var _circles = get_node_or_null("../Circles") # riddle stones (vale_circles.gd)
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
		_wander(p,body,here,delta,pace)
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
			p.float_height += MathProblem.crest_drop(_crest_rank(kind)) * p.card_scale
		p.encounter_radius = 0.0
		p.encounter_floor_offset = 0.0
		p.get_node("Pivot").position = Vector3.ZERO
		if _footprint(kind) > 2.4 or species[1] == 3:
			p.float_height = 2.15
			p.card_scale = 0.72
		p.external_motion = true
		p.probe_height = 0.3
	var tier: int = species[1]
	p.setup(_generator.generate(_rng,tier),spot,_tier_color(tier),_tier_glyph(tier),tier == 3,
		_crest_rank(kind) if title_crests else 0)
	# Random heading for the creature; the card alone starts turned to the camera.
	body.rotation.y = _rng.randf() * TAU
	_roam[p] = Roam.new(body,p.global_position,_time+_rng.randf_range(.6,2.4),
			_rng.randf_range(turn_interval.x, turn_interval.y))
	p.get_node("Pivot").rotation.y = atan2(eye.x-spot.x,eye.z-spot.z)
	p.reset_physics_interpolation()


# Title crest rank: the problem tier (2 Knight, 3 Royal), raised for special
# legendaries: giants (scale >= 3.2) wear Celestial (4), the Sunvale guardians Eclipse (5).
const ECLIPSE_SPECIES := ["orreryx", "vitrayl", "torravane"]
func _crest_rank(kind: int) -> int:
	var species: Array = SPECIES[kind]
	if species[1] < 3:
		return species[1]
	if species[0].resource_path.get_file().get_basename() in ECLIPSE_SPECIES:
		return 5
	return 4 if species[2] >= 3.2 else 3


func _wander(p: MathProblem, body: Node3D, here: Vector3, delta: float, pace: float) -> void:
	var walk := _roam[p]
	var size: float = SPECIES[_kind[p]][2]
	var radius := _footprint(_kind[p])
	var pos := p.global_position
	var toward := (here-pos).slide(Vector3.UP)
	# Don't make the player chase a puzzle or turn it away during an answer.
	if not roaming or p.state != MathProblem.State.WANDER or toward.length() < interact_distance+radius+.9:
		walk.speed = 0.0
		walk.animate(delta,0.0,size)
		return
	var distance := 0.0
	body.rotation.y = rotate_toward(body.rotation.y,walk.heading,delta*2.6*pace)
	if _time >= walk.depart and absf(angle_difference(body.rotation.y,walk.heading)) < .001:
		# Check the path in short segments. Only probe the terrain when the
		# previous segment ends, then interpolate height along the next one.
		var blocked := false
		# Use an absolute tolerance even several kilometres from the origin.
		if (walk.destination-pos).slide(Vector3.UP).length_squared() < .000001:
			var forward := Basis(Vector3.UP,walk.heading).z
			var next := _ground_point(p,pos+forward*.32,radius)
			blocked = not next.is_finite() or absf(next.y-pos.y) > .21
			if not blocked:
				var chest := pos+Vector3.UP*clampf(size*.36,.18,.95)
				var ray := PhysicsRayQueryParameters3D.create(chest,chest+forward*(.32+minf(radius,1.2)))
				ray.exclude = p.ray_exclude
				blocked = not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if not blocked:
				walk.destination = next
		if blocked or _time >= walk.rest_at:
			walk.destination = pos
			walk.speed = 0.0
			if blocked or idle_turns:
				var turn := _rng.randf_range(1.7,3.8) if blocked else _rng.randf_range(-1.6,1.6)
				walk.heading = wrapf(body.rotation.y+turn,-PI,PI)
				if toward.length() > 25.0 and not blocked:
					walk.heading = atan2(toward.x,toward.z)
			walk.depart = _time + _rng.randf_range(1.2,3.4)
			walk.rest_at = walk.depart + _rng.randf_range(turn_interval.x,turn_interval.y)
		else:
			var speed := clampf(.54*size,.39,1.26)
			walk.speed = move_toward(walk.speed,speed,delta*2.0)
			var gap := (walk.destination-pos).slide(Vector3.UP).length()
			distance = minf(gap,walk.speed*delta)
			p.global_position = walk.destination if distance >= gap else pos.lerp(walk.destination,distance/gap)
	walk.animate(delta,distance,size)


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
	for attempt in 12:
		var offset := Vector2.from_angle(_rng.randf()*TAU) * _rng.randf_range(maxf(minimum,9.0+radius),23.0+radius*.55)
		if attempt == 0 and radius < 2.0 and i < GREETING.size() and not p.has_node("Creature") and not _dungeons.test_at_spawn:
			offset = GREETING[i]
		var point := _ground_point(p,here + view.x*offset.x - view.z*offset.y,radius)
		if point.is_finite():
			return point
	return Vector3.INF


# Spawn and walking use the same exclusions, even on the elevated marsh pool.
func _ground_point(p: MathProblem, point: Vector3, radius: float) -> Vector3:
	if _circles and _circles.blocks_encounter(point):
		return Vector3.INF
	if _dungeons.blocks_encounter(point) or (_showcase and _showcase.blocks_encounter(point,radius)):
		return Vector3.INF
	for other in _problems:
		if other == p or not other.visible:
			continue
		var gap := maxf(3.65,radius + _footprint(_kind[other]) + 0.6)
		if (other.global_position-point).slide(Vector3.UP).length_squared() < gap*gap:
			return Vector3.INF
	# Start below the vaulted crystal roof so encounters can appear inside.
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*12,point+Vector3.DOWN*24)
	ray.exclude = p.ray_exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit or hit.collider != get_parent().ground or hit.position.y <= 0.15 or hit.normal.y <= 0.82:
		return Vector3.INF
	if absf(point.x+2420)<154 and absf(point.z-1940)<148 and hit.position.y<63.72:
		return Vector3.INF
	var owner_id: int = hit.collider.shape_find_owner(hit.shape)
	var surface: CollisionShape3D = hit.collider.shape_owner_get_owner(owner_id)
	if surface.shape is HeightMapShape3D or surface.is_in_group(&"sunvale_trail"):
		return hit.position
	return Vector3.INF

# Field and showcase share the same palette and lighting.
func _materials() -> Dictionary:
	return preload("res://scripts/region/monster_materials.gd").create()
