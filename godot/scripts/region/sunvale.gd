extends Node3D
# The colour map and all settlements use Godot metres, origin in the river valley.
const HEIGHT := preload("res://assets/models/vale/realms.png")
const WORLD := preload("res://assets/models/vale/realms.json")
const GRAIN := preload("res://assets/models/vale/pigment.png")
const MODELS := preload("res://assets/models/vale/sunvale.glb")
const PLANTING := preload("res://assets/models/vale/layout.json")
const Aqueduct := preload("res://scripts/region/vale_aqueduct.gd")
const CAPITALS := [Vector3(64,8,-62), Vector3(-556,58,-344), Vector3(612,40,-472)]
const EXTENT := 4094
const SPAWN := Vector3(-128,88.1,368)
const SPAWN_YAW := -.238
const SPAWN_PITCH := -.125
const ROOFS := ["304e70","7c4130","246965"]
const FLAGS := ["833435","b68953","54446f"]
const TREES := ["Pine","Elm","Amber","Bloom"]

@onready var player = $Player
var data := HEIGHT.get_image()
var meshes := {}
var buildings := {}
var materials: Array[ShaderMaterial] = []
var canopy := ShaderMaterial.new()
var batches := {}
var ground := StaticBody3D.new()
var terrain := CollisionShape3D.new()
var rotors: Array[Node3D] = []
var cutters: Array[Node3D] = []
var meadow: Array[ShaderMaterial] = []
var realms: Node3D # vale_realms.gd, used by vale_enchantment.gd to tint the haze
var lake: ShaderMaterial
var mirror: SubViewport
var steps := PackedVector4Array()
var last_step := Vector3.ZERO
var step_index := 0
var wind_time := 0.
var rng := RandomNumberGenerator.new()

func _enter_tree():
	_was_interpolating = get_tree().physics_interpolation
	get_tree().physics_interpolation = smooth_physics
	_tune_view(true)
	# Ground must exist before MathField casts the first rays under its cards.
	add_child(ground)
	ground.add_child(terrain)
	_patch(terrain,SPAWN,97)
	for city in CAPITALS:
		var square := CollisionShape3D.new()
		ground.add_child(square)
		_patch(square,city,49)
	var field := CollisionShape3D.new()
	ground.add_child(field)
	_patch(field,Vector3(32,0,304),33)

func _ready():
	player.spring_arm.rotation = Vector3(SPAWN_PITCH,SPAWN_YAW,0)
	player.spring_arm.position.y = 2.28
	player.spring_arm.spring_length = 8.25
	player.spring_arm.margin = .34
	player.avatar.rotation.y = PI+SPAWN_YAW
	player.camera.fov = 58
	player.camera.far = 4000
	rng.seed = 1239
	var library := MODELS.instantiate()
	for node in library.get_children():
		if node is MeshInstance3D:
			meshes[String(node.name)] = node.mesh
	library.free()
	for i in 3:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/vale_stone.gdshader")
		mat.set_shader_parameter("roof",Color(ROOFS[i]))
		mat.set_shader_parameter("banner",Color(FLAGS[i]))
		mat.set_shader_parameter("pigment",GRAIN)
		mat.set_shader_parameter("oak",preload("res://assets/models/vale/oak.png"))
		mat.set_shader_parameter("masonry",preload("res://assets/models/vale/ashlar.png"))
		mat.set_shader_parameter("slate",preload("res://assets/models/vale/slate.png"))
		mat.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
		materials.append(mat)
	# Trees use a cutout shader. Solid surfaces keep early depth testing.
	canopy.shader = preload("res://shaders/vale_canopy.gdshader")
	canopy.set_shader_parameter("leaves",preload("res://assets/models/vale/branches.png"))
	canopy.set_shader_parameter("woodland",preload("res://assets/models/vale/woodland.png"))
	canopy.set_shader_parameter("pigment",GRAIN)
	# The outermost grid band extends beyond the 4 km camera range.
	var hills := _plane(448,447,preload("res://shaders/vale_hills.gdshader"))
	hills.material_override.set_shader_parameter("masonry",preload("res://assets/models/vale/ashlar.png"))
	hills.material_override.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	hills.material_override.set_shader_parameter("gravel",preload("res://assets/models/vale/trail_gravel.png"))
	_lake()
	Aqueduct.new().build(self)
	_bridge()
	# The capital shares carved woodwork with the outlying settlements.
	buildings = preload("res://scripts/region/vale_buildings.gd").new().library()
	meshes.merge(buildings)
	_capital()
	_countryside()
	_lakeside()
	_groves()
	_draw_batches()
	_meadow(false)
	_meadow(true)
	# POP-IN: sparser outer grass ring, 14-46 m (see vale_meadow.gdshader).
	_meadow(false,true)
	_meadow(true,true)
	realms = preload("res://scripts/region/vale_realms.gd").new()
	add_child(realms)
	var atlas := preload("res://scripts/region/vale_atlas.gd").new()
	add_child(atlas)

# The map, creature encounters and vegetation use the same borders.
static func region_at(p: Vector3) -> int:
	if p.x*p.x+p.z*p.z < 1350.*1350.:
		return 0
	if absf(p.x) < .55*absf(p.z):
		return 2 if p.z<0 else 5
	if p.x<0:
		return 1 if p.z<0 else 6
	return 3 if p.z<0 else 4

# Off roads and paved ground (the map's blue channel), for hand-placed sights.
func realms_clear(p: Vector3) -> bool:
	for d in [Vector2.ZERO,Vector2(6,0),Vector2(-6,0),Vector2(0,6),Vector2(0,-6)]:
		var uv := Vector2i(roundi((p.x+d.x+EXTENT)*.5),roundi((p.z+d.y+EXTENT)*.5))
		if data.get_pixelv(uv.clamp(Vector2i.ZERO,Vector2i.ONE*EXTENT)).b>.08:
			return false
	return true

func arrive(index: int):
	var row: Array = WORLD.data.realms[index]
	var p := Vector3(row[5],row[7]+.16,row[6])
	# Install the destination floor before moving the character or the camera.
	_patch(terrain,p,97)
	player.global_position = p
	player.velocity = Vector3.ZERO
	# Look across the harbour to include the lighthouse on the western island.
	var yaw := SPAWN_YAW if index==0 else (.47 if index==4 else 0.)
	# Tilted so the great sight of each realm (vale_marvels.gd) is in the frame.
	var pitch: float = [SPAWN_PITCH,-.03,.10,.10,.065,.085,.10][index]
	player.spring_arm.rotation = Vector3(pitch,yaw,0)
	player.avatar.rotation.y = PI+yaw
	player.reset_physics_interpolation()

func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("watershed",HEIGHT)
	mat.set_shader_parameter("pigment",GRAIN)
	return mat

# Crossed grass fans with two or three bending sections. Each plant stays rooted
# while the gust travels through its upper leaves and flower heads.
## outer: the far ring (96 m tile, fewer but 1.6x larger clumps). It grows in
## while the dense inner ring fades out, then fades out itself by 46 m.
func _meadow(flowers: bool, outer := false):
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2.ZERO)
	if flowers:
		var bud := Vector3(0,.43,0)
		tool.add_vertex(Vector3(-.011,-.1,0))
		tool.add_vertex(Vector3(.011,-.1,0))
		tool.add_vertex(bud)
		for i in 5:
			var b := Basis(Vector3.UP,TAU*i/5.)
			# Golden throats open into cupped petals near the camera.
			# Distant heads keep their single-triangle silhouette.
			var left := bud+b*Vector3(.021,.017,.041)
			var right := bud+b*Vector3(-.021,.017,.041)
			tool.set_uv(Vector2(1,0 if outer else 1))
			tool.add_vertex(bud)
			tool.set_uv(Vector2.RIGHT)
			tool.add_vertex(left)
			tool.add_vertex(right)
			if not outer:
				tool.add_vertex(right)
				tool.add_vertex(left)
				tool.add_vertex(bud+b*Vector3(0,.026,.057))
	else:
		for axis in [Vector3.RIGHT,Vector3.BACK]:
			# One bend is enough for the distant tufts. Share vertices across each fan.
			var sections := 2 if outer else 3
			for j in sections:
				for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
					var v: float = (j+uv.y)/sections
					tool.set_uv(Vector2(uv.x,v))
					tool.add_vertex(axis*(uv.x-.5)*.85+Vector3.UP*(v*.62-.15))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	tool.index()
	mm.mesh = tool.commit()
	mm.instance_count = 6100 if flowers else 12700
	if outer:
		mm.instance_count = 4200 if flowers else 9000
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var node := MultiMeshInstance3D.new()
	var mat := _material(preload("res://shaders/vale_meadow.gdshader"))
	meadow.append(mat)
	mat.set_shader_parameter("flowers",flowers)
	if outer:
		mat.set_shader_parameter("tile",96.)
		mat.set_shader_parameter("band",Vector4(14.,21.,36.,46.))
		mat.set_shader_parameter("clump",1.6)
	mat.set_shader_parameter("blades",preload("res://assets/models/vale/blades.png"))
	node.layers = 2 # Never pay for near grass in the water reflection.
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-EXTENT,0,-EXTENT),Vector3(2*EXTENT,160,2*EXTENT))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _plane(width: float, cuts: int, shader: Shader) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * width
	mesh.subdivide_width = cuts
	mesh.subdivide_depth = cuts
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(shader)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-EXTENT,-40,-EXTENT),Vector3(2*EXTENT,1200,2*EXTENT))
	add_child(node)
	return node

func _lake():
	var water := _plane(2*EXTENT,0,preload("res://shaders/vale_river.gdshader"))
	water.name = "Lake"
	water.custom_aabb = AABB(Vector3(-EXTENT,-.15,-EXTENT),Vector3(2*EXTENT,.3,2*EXTENT))
	# Reuse the game's planar mirror for the skyline, hulls and arches.
	# Skip nearby foliage and props in this smaller secondary view.
	mirror = preload("res://scripts/glass_reflection.gd").new()
	mirror.name = "LakeReflection"
	mirror.ground_path = ^"../Lake"
	lake = water.material_override
	mirror.glass_material = lake
	mirror.resolution_scale = .29
	mirror.positional_shadow_atlas_size = 0
	mirror.mesh_lod_threshold = 3.
	mirror.camera_y_min = .05
	mirror.camera_y_max = MIRROR_FADE.y
	mirror.copy_fog = true
	add_child(mirror)
	mirror._mirror_cam.environment.background_color = Color("bed9e5")
	steps.resize(5)
	steps.fill(Vector4(0.,0.,20.,0.))

func _height(x: float, z: float) -> float:
	var p := data.get_pixel(clampi(roundi((x+EXTENT)*.5),0,EXTENT),clampi(roundi((z+EXTENT)*.5),0,EXTENT))
	return (p.r*256.+p.g)*(255./32.)-32.

# Match the filtered watershed sample between grid points for props on slopes.
func ground_height(p: Vector3) -> float:
	var x := floorf(p.x*.5)*2.
	var z := floorf(p.z*.5)*2.
	var t := (p.x-x)*.5
	return lerpf(lerpf(_height(x,z),_height(x+2,z),t),
		lerpf(_height(x,z+2),_height(x+2,z+2),t),(p.z-z)*.5)

# A moving patch gives full terrain collision without a multi-million point physics mesh.
func _patch(node: CollisionShape3D, at: Vector3, width: int):
	var centre := Vector3(snappedf(at.x,2),0,snappedf(at.z,2))
	_apply_patch(node,centre,width,_patch_heights(centre,width))

# PERF: the 97x97 height read (~9,400 pixel lookups) is pure data, so the moving
# patch runs it on a worker thread (Image reads are thread-safe) and only the
# cheap shape swap happens on the main thread. See _stream_patch().
func _patch_heights(centre: Vector3, width: int) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(width*width)
	for j in width:
		for i in width:
			heights[j*width+i] = .5*_height(centre.x+2*i-width+1,centre.z+2*j-width+1)
	return heights

func _apply_patch(node: CollisionShape3D, centre: Vector3, width: int, heights: PackedFloat32Array):
	var map := HeightMapShape3D.new()
	map.map_width = width
	map.map_depth = width
	map.map_data = heights
	node.position = centre
	node.scale = Vector3.ONE*2
	node.shape = map

# Start the next patch early (32 m of the 96 m half-width) so it is ready long
# before the player nears the edge; a teleport (> 80 m) still rebuilds at once.
var _patch_task := -1
var _patch_result: Array = []
var _patch_centre := Vector3.ZERO
func _stream_patch(p: Vector3):
	if _patch_task >= 0:
		if not WorkerThreadPool.is_task_completed(_patch_task):
			return
		WorkerThreadPool.wait_for_task_completion(_patch_task)
		_patch_task = -1
		# Drop a stale patch if arrive() or a respawn moved the player meanwhile.
		if Vector2(p.x-_patch_centre.x,p.z-_patch_centre.z).length() < 80:
			_apply_patch(terrain,_patch_centre,97,_patch_result[0])
	var offset := Vector2(p.x-terrain.position.x,p.z-terrain.position.z).length()
	if offset > 80:
		_patch(terrain,p,97)
	elif offset > 32:
		_patch_centre = Vector3(snappedf(p.x,2),0,snappedf(p.z,2))
		_patch_result = [PackedFloat32Array()]
		var holder := _patch_result
		var centre := _patch_centre
		_patch_task = WorkerThreadPool.add_task(func(): holder[0] = _patch_heights(centre,97))

func _exit_tree():
	if _patch_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_patch_task)
		_patch_task = -1
	get_tree().physics_interpolation = _was_interpolating
	_tune_view(false)

# Smooth motion between 60 Hz physics ticks and the 30 FPS render cap, for
# Sunvale only (lifts in other regions move the player outside physics).
# Turn off here if anything moved from _process ever looks steppy.
@export var smooth_physics := true
var _was_interpolating := false

# PERF: Sunvale draws at most this many 3D pixels (1480x832). Small windows stay
# at full resolution, 1080p renders at 77%. The UI always stays sharp.
@export var max_3d_pixels := 1231360.
## Drop to a 720p budget only under sustained GPU pressure. UI is unaffected.
@export var adaptive_resolution := true
var _reduced := false
var _pressure := 0.
var _timing := false
## Pixel error allowed before a mesh uses a simpler LOD (Godot's default is 1).
@export var lod_threshold := 2.
var _old_view := []

# These are settings of the shared main window: put them back on leaving.
func _tune_view(on: bool):
	var view := get_tree().root
	if on:
		_old_view = [view.scaling_3d_scale,view.mesh_lod_threshold]
		view.mesh_lod_threshold = lod_threshold
		view.size_changed.connect(_fit_resolution)
		_fit_resolution()
	else:
		view.size_changed.disconnect(_fit_resolution)
		if _timing:
			RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),false)
			_timing = false
		view.scaling_3d_scale = _old_view[0]
		view.mesh_lod_threshold = _old_view[1]

const LOW_PIXELS := 1280.*720.

func _fit_resolution():
	var view := get_tree().root
	var pixels := maxf(1.,float(view.size.x)*view.size.y)
	var track := adaptive_resolution and minf(pixels,max_3d_pixels)>LOW_PIXELS
	if track!=_timing:
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),track)
		_timing = track
	_reduced = _reduced and track
	_pressure = 0.
	var budget := LOW_PIXELS if _reduced else max_3d_pixels
	view.scaling_3d_scale = clampf(sqrt(budget/pixels),.5,1.)

# The 30 FPS cap makes wall-clock deltas useless for judging GPU headroom.
# Ignore brief loading spikes and wait for a longer recovery before resizing.
func _budget_frame(ms: float, delta: float):
	if ms<=0.:
		return
	var change := ms<20. if _reduced else ms>34.
	_pressure = maxf(0.,_pressure+minf(delta,.05)*(1. if change else -2.))
	if _pressure >= (5. if _reduced else 1.5):
		_reduced = not _reduced
		_fit_resolution()

# PERF: the live lake mirror fades to a sky and arcade approximation between these camera
# heights and stops above. Drawing it every second frame made the pace uneven.
const MIRROR_FADE := Vector2(14.,24.)

func _process(delta):
	if _timing:
		_budget_frame(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),delta)
	# Shared eye for the per-object fades (vale_reveal.gdshaderinc).
	RenderingServer.global_shader_parameter_set(&"vale_eye",player.camera.global_position)

func _physics_process(delta):
	var p: Vector3 = player.global_position
	for mat in meadow:
		mat.set_shader_parameter("walker",p)
	var eye_y: float = player.camera.global_position.y
	lake.set_shader_parameter("mirror_live",1.-smoothstep(MIRROR_FADE.x,MIRROR_FADE.y,eye_y))
	lake.set_shader_parameter("calm_sky",mirror._mirror_cam.environment.background_color)
	# The oasis, delta and original lake share a single planar reflection.
	var wet := (absf(p.x)<1420 and absf(p.z)<1080) or (p.x>1240 and p.z>0) or p.distance_to(Vector3(-2870,0,-1640))<930.
	mirror.camera_y_max = MIRROR_FADE.y if wet else -1.
	# Remember a few water contacts so old rings stay at the footfall.
	if p.y<.03 and p.y>-.99 and p.distance_to(last_step)>.82:
		steps[step_index] = Vector4(p.x,p.z,0.,1.)
		last_step = p
		step_index = (step_index+1)%steps.size()
	var rippling := false
	for i in steps.size():
		if steps[i].z<3.:
			steps[i].z+=delta
			rippling = true
	if rippling:
		lake.set_shader_parameter("footfalls",steps)
	if not player.get_node("Spaceport").hall:
		# Keep the world edge walkable without snapping an explorer back home.
		if maxf(absf(p.x),absf(p.z)) > EXTENT-28:
			p.x = clampf(p.x,28-EXTENT,EXTENT-28)
			p.z = clampf(p.z,28-EXTENT,EXTENT-28)
			player.global_position = p
		if p.y < -18:
			player.global_position = SPAWN
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()
			p = SPAWN
		_stream_patch(p)
	wind_time += delta
	for rotor in rotors:
		rotor.rotate_object_local(Vector3.BACK,delta*(.37+.065*sin(wind_time*.52)))
	# Moorings keep the hull near its collision shape while it pitches and rolls.
	for i in cutters.size():
		var boat := cutters[i]
		var phase := wind_time*1.16+i*1.85
		boat.position.y = .092*sin(phase)+.032*sin(phase*2.7)
		boat.rotation.z = .038*sin(phase*.83)
		boat.rotation.x = .015*sin(phase*1.31)

func _box(p: Vector3, size: Vector3, yaw := 0.):
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position = p
	node.rotation.y = yaw
	ground.add_child(node)
	return node

func _post(p: Vector3, radius: float, height: float):
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	col.position = p+Vector3.UP*(height*.5-.4)
	ground.add_child(col)

# Group repeated components by kingdom or grove, so distant trees can use a
# separate silhouette and nearby building parts share one draw per mesh.
func _put(kind: String, p: Vector3, scale_factor := 1., yaw := 0., style := 0, group := Vector2i.ZERO):
	var key := [kind,style,group]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_factor),p))

## far_end: where distant tree cards dissolve (vale_realms' wild cells use less,
## matching the edge of their planting ring so no forest appears at the horizon).
func _draw_batches(parent: Node = self, far_end := 1320.):
	for key in batches:
		var kind: String = key[0]
		var transforms: Array = batches[key]
		var tree := kind in TREES
		# Keep city silhouettes across the valley, cull fine street details first.
		var limit := 117. if tree else 2350.
		if kind.begins_with("Joinery"):
			limit = 205.
		elif kind.begins_with("Block"):
			limit = 1100.
		elif kind in ["Reeds","Wagon","Deck","Stores","Fence","Net"]:
			limit = 310.
		if kind in ["Lamp","Pennon","Rosette"]:
			limit = 460.
		elif kind in ["Gable","Villa"]:
			limit = 1260.
		if kind=="Thicket":
			limit = 184.
		elif kind=="Boulder":
			limit = 248.
		elif kind in ["Well","Bench","Market"]:
			limit = 160.
		_instances(kind,key[1],transforms,0.,limit,parent)
		if tree:
			_instances(kind+"Far",0,transforms,117.,far_end,parent)
	batches.clear()

func _instances(kind: String, style: int, transforms: Array, start: float, end: float, parent: Node):
	var mesh: Mesh = meshes.Boulder if kind=="Reef" else meshes[kind]
	# Buildings keep their own mesh materials (null = take them from the mesh).
	var mat: Material = null
	if not buildings.has(kind):
		mat = canopy if kind in TREES or kind=="Thicket" or start>0. else materials[style]
	for node in spread(mesh,transforms,start,end,parent,mat):
		if kind in TREES or kind in ["Thicket","Boulder","Well","Bench","Market"]:
			node.layers = 2
		if start > 0.:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## POP-IN + PERF: one batch per spatial tile instead of one per grove/kingdom.
## Tiles scale with the range (48-320 m) so short-range props are culled in
## small pieces, while each object still fades on its own distance in the shader
## (vale_reveal.gdshaderinc). mat = override material, or null to use the mesh's.
## Returns the new nodes so callers can style them.
func spread(mesh: Mesh, transforms: Array, start: float, end: float, parent: Node, mat: Material = null) -> Array[MultiMeshInstance3D]:
	var tile := clampf(end*.3,48.,320.)
	var tiles := {}
	for t: Transform3D in transforms:
		var key := Vector2i(floori(t.origin.x/tile),floori(t.origin.z/tile))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(t)
	# One cached material copy per (material, range) carries the fade limits.
	var override := mat
	var faded := reveal_material(mat if mat else _single_material(mesh),start,end)
	if faded:
		override = faded
	var nodes: Array[MultiMeshInstance3D] = []
	var reach := mesh.get_aabb().size.length()*.5
	for key in tiles:
		var list: Array = tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		var box := AABB(list[0].origin,Vector3.ZERO)
		var grow := 1.
		for i in list.size():
			mm.set_instance_transform(i,list[i])
			box = box.expand(list[i].origin)
			grow = maxf(grow,list[i].basis.get_scale().x)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = override
		_pad_range(node,start,end,box.size.length()*.5+reach*grow)
		parent.add_child(node)
		nodes.append(node)
	return nodes

# The mesh's material when all its surfaces share one (safe to override).
func _single_material(mesh: Mesh) -> Material:
	var found: Material = null
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if s>0 and m!=found:
			return null
		found = m
	return found

var _reveal_cache := {}
## A copy of `base` with per-object fade limits, or null if its shader has no
## vale_reveal include. Copies are made at build time only, so per-frame
## parameter writes on the originals (walker, realm...) never need mirroring.
func reveal_material(base: Material, start: float, end: float) -> Material:
	if not base is ShaderMaterial or not base.shader or not base.shader.code.contains("vale_reveal"):
		return null
	var key := [base.get_instance_id(),start,end]
	if not _reveal_cache.has(key):
		var copy: ShaderMaterial = base.duplicate()
		copy.set_shader_parameter(&"reveal_begin",start)
		copy.set_shader_parameter(&"reveal_end",end)
		_reveal_cache[key] = copy
	return _reveal_cache[key]

## Node range padded by the tile's radius: Godot measures it from the tile's
## centre, so the node must outlive its farthest object or the fade is cut short.
static func _pad_range(node: GeometryInstance3D, start: float, end: float, radius: float):
	node.visibility_range_begin = maxf(0.,start-radius)
	node.visibility_range_end = end+radius if end>0. else 0.
	node.visibility_range_begin_margin = 0.
	node.visibility_range_end_margin = 0.

func _groves():
	for item in PLANTING.data:
		var kind: String = item[0]
		var p := Vector3(item[1],item[2],item[3])
		var s: float = item[4]
		# Leave the riddle circles and fallen chess pieces clear.
		if preload("res://scripts/region/vale_circles.gd").occupied(p) or preload("res://scripts/region/vale_wonders.gd").occupied(p):
			continue
		# spread() already tiles near trees and distant cards at their own scales.
		# A second 120 m partition split distant stands into hundreds of draws.
		_put(kind,p,s,item[5])
		if kind=="Bloom":
			_put("Well",p)
			_post(p,1.66,.86)
			for j in 7:
				var a := TAU*j/7.
				_put("Thicket",p+Vector3(.92*cos(a),.28,.92*sin(a)),.52,a)
		if kind=="Thicket":
			continue
		if kind in ["Boulder","Reef"]:
			_post(p,1.34*s,1.54*s+.23)
		else:
			_post(p,.4*s,5.*s)

func _lakeside():
	# Mixed stands anchor the rocky island and break up the bare embankment.
	# Stay outside the bridge, the mooring paths and the two jetties.
	for row in [["Elm",-151,84,1.43],["Amber",-160,87,.82],["Elm",-137,85,.74],
			["Pine",-170,94,.85],["Pine",-166,98,1.29],["Amber",-8,33,1.18],
			["Elm",6,36,.88],["Elm",13,31,1.18],["Pine",38,29,1.32],
			["Amber",87,32,.81],["Elm",94,30,1.16],["Elm",131,36,1.06],
			["Pine",140,34,1.33],["Pine",146,39,.79]]:
		var p := Vector3(row[1],0,row[2])
		p.y = ground_height(p)
		_put(row[0],p,row[3],p.x*.73)
		_post(p,.4*row[3],5.*row[3])
		for i in 5:
			var q := p+Basis(Vector3.UP,i*2.4+p.x).x*(1.3+.67*i)
			q.y = ground_height(q)
			_put("Thicket",q,.86+.18*i,i)
	# Find shallow water at each clump, leaving gaps of exposed sand.
	var bank := RandomNumberGenerator.new()
	bank.seed = 882
	for seed_point in [Vector2(-150,90),Vector2(-12,44),Vector2(7,51),Vector2(132,53),Vector2(164,57)]:
		for i in 65:
			var q: Vector2 = seed_point+Vector2.from_angle(bank.randf()*TAU)*bank.randf_range(7.,32.)
			if minf(absf(q.x-24.),absf(q.x-112.))<5. or absf(q.x-64.)<9.:
				continue
			var p := Vector3(q.x,0,q.y)
			p.y = ground_height(p)
			if p.y>-.36 and p.y<.59:
				_put("Reeds",p,bank.randf_range(.66,1.31),i*2.4)

func _bridge():
	# Sink the first planks into the sloping bank for a flush walk onto each pier.
	for start in [Vector3(24,.81,50),Vector3(112,.85,56)]:
		for i in (3 if start.x>64 else 2):
			var p: Vector3 = start+Vector3.BACK*(6+12*i)
			_put("Jetty",p)
			_box(p-Vector3.UP*.15,Vector3(3.54,.3,12))
			for side in [-1,1]:
				for t in [-5.85,-2,2,5.85]:
					_post(p+Vector3(1.66*side,-2,t),.22,3.06)
	for j in 8:
		_put("Span",Vector3(64,8,49+18*j))
		_box(Vector3(64,3.1,58+18*j),Vector3(2.8,8,11.44))
	_box(Vector3(64,7.6,112),Vector3(11.38,.8,144))
	for s in [-1,1]:
		_box(Vector3(64+s*5.42,8.58,112),Vector3(.34,1.16,144))
	# A shallow wading floor lets players reach either beach if they leave the bridge.
	_box(Vector3(0,-1.23,0),Vector3(2*EXTENT,1,2*EXTENT))

func _turret(kind: String, at: Vector3, s: float, style: int):
	_put(kind,at,s,0.,style)
	var r := 4. if kind=="Guard" else (3.3 if kind=="Spear" else 5.7)
	_post(at,r*s,s*15.)

func _house(kind: String, at: Vector3, s: float, yaw: float, style: int):
	_put(kind,at,s,yaw,style)
	_put("Joinery"+kind,at,s,yaw,style)
	var size := Vector3(10,9,12)
	if kind=="Villa":
		size = Vector3(12,13,13)
	elif kind=="Hall":
		size = Vector3(18,21,24)
	_box(at+Vector3.UP*size.y*s*.46,size*s,yaw)

func _ramparts(style: int,c: Vector3):
	# Only the capital and Roseweald are enclosed. Align all four gates
	# with the cross streets, including the routes to neighbouring regions.
	for i in 4:
		var yaw := i*PI*.5
		var b := Basis(Vector3.UP,yaw)
		var gate := c+b.z*(80. if i%2==0 else 92.)
		_put("Gate",gate,1.,yaw,style)
		_box(gate+Vector3.UP*11,Vector3(16,3,4.4),yaw)
		for s in [-1,1]:
			var width := 10 if i%2==0 else 9
			_box(gate+b.x*s*(5.5+(width*8+2.5)*.5),Vector3(width*8+2.5,8,3.54),yaw)
			for j in width:
				var panel: Vector3 = gate+b.x*s*(12+j*8)
				_put("Wall",panel,1.,yaw,style)
				if j%3==0:
					_put("Pennon",panel,1.,yaw,style)
			_turret("Spear",gate+b.x*s*10,.76,style)
			if style>=3:
				_box(gate+b.x*s*6.79+Vector3.UP*5,Vector3(2.5,12,4.4),yaw)
			_turret("Guard",gate+b.x*s*50,.91,style)
			_put("Lamp",gate+b.x*s*5.7+b.z*3.,1.,yaw,style)
	for sx in [-1,1]:
		for sz in [-1,1]:
			_turret("Guard",c+Vector3(92*sx,0,80*sz),1.48,style)

func _capital():
	var c: Vector3 = CAPITALS[0]
	var style := 0
	_ramparts(style,c)
	for sx in [-1,1]:
		for dz in [-67,-32,-17,21,38,61]:
			for dx in [20,37,53,76]:
				if dz<0 and dx<50:
					continue
				var p := c+Vector3(sx*dx,0,dz+rng.randf_range(-1.,1.))
				var angle: float = -sx*PI*.5 if dx==20 or dx==76 else (PI if dz>25 else 0.)
				_house("Villa" if rng.randf()<.41 else "Gable",p,rng.randf_range(.8,1.09),angle,style)
		for z in [8,29,49,68]:
			_put("Lamp",c+Vector3(sx*6.8,0,z),1.04,0.,style)
			_post(c+Vector3(sx*6.8,0,z),.32,3.66)
		# Keep the middle ten metres of the avenue clear for the cards.
		for z in [11,25,48,66]:
			var seat := c+Vector3(sx*8.83,0,z)
			_put("Bench",seat,1.,-sx*PI*.5,style)
			_box(seat+Vector3.UP*.48,Vector3(.89,.96,2.7))
		for x in [20,37,53]:
			var stall := c+Vector3(x*sx,0,29.95)
			_put("Market",stall,1.,0.,style)
			_box(stall+Vector3(0,.57,-.41),Vector3(5.96,1.14,1.21))
		var side_stall := c+Vector3(sx*11.74,0,22)
		_put("Market",side_stall,1.,-sx*PI*.5,style)
		_box(side_stall+Vector3(sx*.41,.57,0),Vector3(1.21,1.14,5.96))
	var keep := c+Vector3(0,0,-36)
	_house("Hall",keep,2.1,0.,style)
	_put("Rosette",keep+Vector3(0,0,25.58),1.,0.,style)
	_turret("Crown",keep+Vector3(0,0,-14),2.75,style)
	for side in [-1,1]:
		_house("Hall",keep+Vector3(side*29,0,-3),1.32,0.,style)
		for t in [Vector3(17,1.65,19),Vector3(28,1.86,-14),Vector3(40,1.1,8)]:
			_turret("Crown" if t.x!=40 else "Spear",keep+Vector3(t.x*side,0,t.z),t.y,style)
		for z in [-22,0,25]:
			_turret("Spear",keep+Vector3(11*side,0,z),1.62 if z<0 else 1.06,style)

func _mill(p: Vector3,yaw: float,style: int):
	_put("Mill",p,1.,yaw,style)
	_post(p,3.88,12.)
	var sails := MeshInstance3D.new()
	sails.mesh = meshes.Sails
	sails.material_override = materials[style]
	sails.rotation.y = yaw
	sails.position = p+sails.basis*Vector3(0,10.45,4.48)
	sails.visibility_range_end = 1450.
	add_child(sails)
	rotors.append(sails)

func _boat(p: Vector3,yaw: float,s: float,style: int):
	var ship := MeshInstance3D.new()
	ship.mesh = meshes.Boat
	ship.material_override = materials[style]
	ship.position = p
	ship.rotation.y = yaw
	ship.scale = Vector3.ONE*s
	ship.visibility_range_end = 1200.
	cutters.append(ship)
	add_child(ship)
	_box(p+Vector3.UP*.46,Vector3(3.91,2.6,14.)*s,yaw)

func _countryside():
	for xy in [Vector2(-72,331),Vector2(166,299),Vector2(-358,325),Vector2(374,300)]:
		var p := Vector3(xy.x,_height(xy.x,xy.y),xy.y)
		var yaw := rng.randf_range(-.65,.65)
		_mill(p,yaw,0)
	for xy in [Vector2(-171,319),Vector2(-190,318),Vector2(254,351)]:
		_house("Gable",Vector3(xy.x,_height(xy.x,xy.y),xy.y),1.,.26,1)
	for p in [Vector3(-32,0,118),Vector3(116,0,105),Vector3(-219,0,133),Vector3(234,0,161)]:
		_boat(p,rng.randf_range(.47,1.31),rng.randf_range(1.02,1.32),cutters.size()%3)
	var moorings := PackedVector4Array()
	for boat in cutters:
		moorings.append(Vector4(boat.position.x,boat.position.z,boat.rotation.y,boat.scale.x))
	lake.set_shader_parameter("moorings",moorings)
