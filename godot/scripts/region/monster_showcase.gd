extends Node3D
## Monster showcase: stands the kingdom monsters (blender/scripts/generate_monsters.py)
## in a row in front of the player's spawn view, on the ground and turned to face the
## player. Drop-in: one node in any region, all tuning in the exports. Temporary viewing
## aid until the monsters carry the maths cards.

## Monster .glb files, loaded at runtime (a missing import only skips that monster).
@export var monsters: Array[String] = [
	"res://assets/models/monsters/plusling.glb",
	"res://assets/models/monsters/fractox.glb",
	"res://assets/models/monsters/infinitail.glb"]
## Where each monster stands, relative to the spawn view: x = metres to the right, y = metres ahead.
# Between the spawn camera and the player: Sunvale spawns on a hill crest (ground falls away ahead).
@export var spots: Array[Vector2] = [Vector2(-1.5,-3.), Vector2(1.6,-2.6), Vector2(-3.6,-1.2)]
## Display scale per monster (the small ones are enlarged to stand out of the tall meadow grass).
@export var sizes: Array[float] = [1.5, 1.3, 1.]
## Hover bob amplitude per monster (m); 0 = stays on the ground and only breathes.
@export var hover: Array[float] = [0., 0., .12]
@export var player_path: NodePath = ^"../Player"
## Turn the monsters toward the spawn camera (best showcase view) instead of toward the player.
@export var face_camera := true
## Cards of a field that asks blocks_encounter() keep this far (m) clear of each monster's footprint.
@export var clearance := 1.5

var _bodies: Array[Node3D] = []
var _rest: Array[float] = []
var _size: Array[float] = []
var _reach: Array[float] = []   # footprint radius of each monster (m, scaled)
var _placed := false            # lineup stood up (it waits for the spawn view first)
var _time := 0.


func _ready() -> void:
	# Wait for the region to aim the spawn camera and build its terrain collision patch.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player := get_node(player_path) as Node3D
	var yaw: float = player.spring_arm.global_rotation.y
	var view := Basis(Vector3.UP, yaw)
	var mats := _materials()
	for i in monsters.size():
		var scene := load(monsters[i]) as PackedScene
		if scene == null:
			push_warning("Monster showcase: cannot load %s (open the project in the editor once to import it)" % monsters[i])
			continue
		var body := scene.instantiate() as Node3D
		add_child(body)
		var spot := player.global_position + view.x*spots[i].x - view.z*spots[i].y
		body.global_position = _ground(spot, player)
		# Monsters are modelled facing +Z, so use_model_front turns +Z toward the viewer.
		var viewer: Vector3 = player.camera.global_position if face_camera else player.global_position
		var eye := Vector3(viewer.x, body.global_position.y, viewer.z)
		body.look_at(eye, Vector3.UP, true)
		var k: float = sizes[i] if i < sizes.size() else 1.
		body.scale = Vector3.ONE*k
		var reach := 0.5
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var box := mi.get_aabb()
			reach = maxf(reach, maxf(box.size.x, box.size.z)*.5*k)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				if src and mats.has(src.resource_name):
					mi.set_surface_override_material(s, mats[src.resource_name])
		_bodies.append(body)
		_rest.append(body.position.y)
		_size.append(body.scale.x)
		_reach.append(reach)
	_placed = true


## True when point lies on a showcased monster (same interface as the Sunvale dungeons),
## so a maths field can keep its cards from spawning inside the lineup.
func blocks_encounter(point: Vector3) -> bool:
	if not _placed:
		return true   # lineup not stood up yet: the field simply retries a moment later
	for i in _bodies.size():
		var d := _bodies[i].global_position - point
		if Vector2(d.x, d.z).length() < _reach[i] + clearance:
			return true
	return false


func _process(delta: float) -> void:
	_time += delta
	for i in _bodies.size():
		var b := _bodies[i]
		var phase := _time*1.9 + i*1.7
		var amp: float = hover[i] if i < hover.size() else 0.
		# Hovering monsters bob; grounded ones breathe (squash a little, keep their feet planted).
		b.position.y = _rest[i] + amp*_size[i]*sin(phase*.6)
		var breath := .018*sin(phase) if amp == 0. else 0.
		b.scale = Vector3(1.-breath*.5, 1.+breath, 1.-breath*.5)*_size[i]


# Ground under p: a ray down through the region's collision (skipping the player), so monsters
# stand on rocks too; if nothing is hit yet (Sunvale builds terrain collision asynchronously)
# the region's own ground_height() is used when it has one.
func _ground(p: Vector3, player: Node3D) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP*60., p + Vector3.DOWN*60.)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	if get_parent().has_method("ground_height"):
		return Vector3(p.x, get_parent().ground_height(p), p.z)
	return p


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
