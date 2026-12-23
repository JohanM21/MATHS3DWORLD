extends Node3D
## Cities and skyline landmarks stay fixed. Only the surrounding woodland
## follows the player, in reproducible cells (collision on the nearest 3x3 only).
const CELL := 168
const WILDS := [
	["Pine","Boulder"],["Butte","Boulder","Boulder"],["Pine","Ice"],
	["Basalt","Basalt","Boulder"],["Elm","Palm","Thicket"],["Bloom","Amber","Thicket"],
	["Quartz","Pine","Shroom","Shroom2"]]
@onready var vale = get_parent()
var forms := preload("res://scripts/region/vale_formations.gd").new()
var rocks := {}
var random := RandomNumberGenerator.new()
var cells := {}
var pending: Array[Vector2i] = []
var center := Vector2i.MAX
var orbits: Array[MeshInstance3D] = []
var crystals := {}
var drift := MultiMeshInstance3D.new()
var last_position := Vector3.INF
@onready var clock = vale.get_node("Enchantment")
# Daylight haze of the current realm. tint_air() shows it under the present sky.
var mist_now := Color("86a7c4")
var ambient_now := Color("b2ccf5")
var density_now := .00041
const MIST := ["83abd0","e8b27c","9fc3ea","6d4a50","86cbc8","e0a0a4","7d6cc0"]
# REALM SKIES: one row per realm (order of region_at). Colours are linear and may
# exceed 1. omen = aurora, nebulae, ash ceiling, rainbow. sun/power tint the light.
const SKIES := [
	{zenith=Vector3(.012,.137,.41),horizon=Vector3(.97,.87,.72),shade=Vector3(.22,.31,.52),crest=Vector3(1.29,1.12,.93),omen=Vector4(0,0,0,.68),sun=Color(1.,.913,.79),power=1.02},
	{zenith=Vector3(.055,.21,.40),horizon=Vector3(1.10,.72,.40),shade=Vector3(.56,.36,.28),crest=Vector3(1.60,1.08,.60),omen=Vector4(0,0,0,0),sun=Color(1.,.84,.58),power=1.06},
	{zenith=Vector3(.012,.050,.24),horizon=Vector3(.44,.66,.98),shade=Vector3(.20,.29,.55),crest=Vector3(1.10,1.16,1.34),omen=Vector4(1,0,0,0),sun=Color(.93,.95,1.),power=.92},
	{zenith=Vector3(.050,.020,.050),horizon=Vector3(.86,.31,.16),shade=Vector3(.130,.050,.062),crest=Vector3(1.05,.34,.14),omen=Vector4(0,0,1,0),sun=Color(1.,.78,.60),power=.95},
	{zenith=Vector3(.010,.225,.42),horizon=Vector3(.55,.98,.94),shade=Vector3(.26,.47,.55),crest=Vector3(1.46,1.30,1.02),omen=Vector4(0,0,0,.8),sun=Color(1.,.94,.78),power=1.03},
	{zenith=Vector3(.150,.130,.42),horizon=Vector3(1.28,.60,.52),shade=Vector3(.52,.25,.45),crest=Vector3(1.62,.88,.70),omen=Vector4(0,0,0,0),sun=Color(1.,.78,.62),power=1.0},
	{zenith=Vector3(.026,.016,.115),horizon=Vector3(.46,.26,.80),shade=Vector3(.150,.088,.32),crest=Vector3(.78,.46,1.05),omen=Vector4(0,1,0,0),sun=Color(.88,.80,1.),power=1.0},
]
var sky_now: Dictionary = SKIES[0].duplicate()
const DENSITY := [.00063,.00058,.00061,.00067,.00049,.00055,.00062]

func _ready():
	random.seed = 8026
	rocks = {"Quartz":forms.cluster(Color(.18,.58,.96)),
		"Amethyst":forms.cluster(Color(.59,.16,.89)),
		"Ice":forms.cluster(Color(.43,.88,.97)),
		"Basalt":forms.cluster(Color(.074,.057,.086),true),
		"Pillar":forms.pillar(), "Palm":forms.palm(),"Butte":forms.butte(),
		"Wagon":forms.wagon(),"Lily":forms.lilies(),"Flowers":forms.wildflowers()}
	rocks.merge(vale.get_node("Marvels").groves())
	_flags(vale.CAPITALS[0],0,0)
	for i in range(1,7):
		var row: Array = vale.WORLD.data.realms[i]
		var mat: ShaderMaterial = vale.materials[0].duplicate()
		mat.set_shader_parameter("roof",Color(row[8]))
		mat.set_shader_parameter("banner",Color(row[9]))
		vale.materials.append(mat)
	preload("res://scripts/region/vale_settlements.gd").new().build(self)
	_cavern(Vector3(-2420,64,2370),1.)
	_cavern(Vector3(-3330,86,2500),.74)
	_landmarks()
	_flush(self)
	_details()
	_weather()
	_ground_cover()

func _details():
	# Separate batches keep small market goods and water plants out of distant views.
	rocks["Fungi"] = forms.fungi()
	rocks["Planter"] = forms.planter()
	var towns := [vale.CAPITALS[0],Vector3(0,44,2700)]
	for city in towns:
		for side in [-1,1]:
			var p: Vector3 = city+Vector3(side*12.3,0,45 if side<0 else 34)
			var yaw := -.21 if side<0 else PI+.17
			_formation("Wagon",p,1.,yaw)
			vale._box(p+Vector3.UP*.87,Vector3(2.,1.74,3.),yaw)
			# Leave the gates, portal sites, benches and tree wells clear.
			for j in [5,21,32,44,55,63,76]:
				var pot: Vector3 = city+Vector3(side*9.1,0,j)
				_formation("Planter",pot,1.,0.)
				_formation("Flowers",pot+Vector3.UP*.46,.82,j)
				vale._post(pot,.92,.94)
		_flush(self)
	# Irregular flower drifts along the lanes and on the central overlook.
	for road: Vector3 in [Vector3(-128,0,368),Vector3(0,0,2928)]:
		for j in 72:
			var side := 1 if j%2==0 else -1
			var x := road.x+side*random.randf_range(4.5,10.)
			var z := road.z+random.randf_range(-74.,15.)
			var p := _floor_at(x,z)
			if p.y>1. and _clear(p,1):
				_formation("Flowers",p,random.randf_range(.41,1.08),j)
		_flush(self)
	for site in [Vector3(-2420,64,2370),Vector3(-3330,86,2500)]:
		var scale_factor := .74 if site.y>70 else 1.
		for j in 82:
			var z := random.randf_range(-189.,189.)
			var side := 1 if j%2==0 else -1
			var p: Vector3 = site+Vector3(side*random.randf_range(6.,13.),0,z)*scale_factor
			p.y = vale.ground_height(p)
			if p.y>=site.y-.15:
				_formation("Fungi",p,random.randf_range(.33,1.05),j*1.7)
		_flush(self)
	for shore in [Vector2(64,112),Vector2(-2870,-1640),Vector2(2470,2220),Vector2(1950,3250)]:
		for i in 1100:
			var p := Vector3(shore.x+random.randf_range(-447.,447.),.036,shore.y+random.randf_range(-215.,215.))
			var h: float = vale.ground_height(p)
			if h>-.19 or h< -2.6 or vale.Aqueduct.reserved(Vector2(p.x,p.z),1.):
				continue
			_formation("Lily",p,random.randf_range(.48,1.36),random.randf()*TAU)
		_flush(self)

func _flags(city: Vector3,style: int,region: int):
	# Reuse one mesh for the entire entrance. The two posts sit outside
	# the navigable lane and the centre lantern clears the tallest cards.
	var dye: Color = vale.materials[style].get_shader_parameter("banner")
	var fabric := forms.festival(dye.srgb_to_linear(),region)
	var sites := [52.]
	if region==5:
		var row: Array = vale.WORLD.data.realms[region]
		sites.append(row[6]-city.z-24)
	for offset in sites:
		var p := _floor_at(city.x,city.z+offset)
		var node := MeshInstance3D.new()
		node.mesh = fabric
		node.position = p
		node.visibility_range_end = 385.
		add_child(node)
		for s in [-1,1]:
			vale._post(p+Vector3.RIGHT*6*s,.34,9.)

func _ground_cover():
	# Small stones, reeds and tussocks use fixed world samples that wrap
	# outside the camera's immediate surroundings. No per-plant nodes.
	for plants in [false,true]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = forms.ground_cover(plants)
		mm.instance_count = 2600 if plants else 4800
		for i in mm.instance_count:
			mm.set_instance_transform(i,Transform3D.IDENTITY)
			mm.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
		var mat: ShaderMaterial = vale._material(preload("res://shaders/vale_cover.gdshader"))
		mat.set_shader_parameter("plants",plants)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.layers = 2
		node.custom_aabb = AABB(Vector3(-4100,-32,-4100),Vector3(8200,1150,8200))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

var _haze_settled := -1 # PERF: region whose haze is fully applied (-1 = blending)
func _light(pos: Vector3,region: int,delta: float):
	# Haze changes gently on foot. Fast travel cuts straight to local light.
	var jump := pos.distance_squared_to(last_position)>900.
	var t := 1. if jump else 1.-exp(-delta*.55)
	last_position = pos
	# PERF: stop rewriting the Environment every frame once the blend is done.
	if region==_haze_settled and not jump:
		return
	var mist := Color(MIST[region])
	var ambient := Color("bdcff1").lerp(mist,.34)
	# Snap the last tiny step so the blend really ends.
	if absf(density_now-DENSITY[region])<2e-7 and _near(mist_now,mist) and _near(ambient_now,ambient):
		t = 1.
		_haze_settled = region
	mist_now = mist_now.lerp(mist,t)
	density_now = lerpf(density_now,DENSITY[region],t)
	ambient_now = ambient_now.lerp(ambient,t)
	for key in sky_now:
		sky_now[key] = lerp(sky_now[key],SKIES[region][key],t)
	tint_air()
	clock.relight()

# The sky shader reads the present palette from global uniforms.
func _paint_sky():
	for key in ["zenith","horizon","shade","crest"]:
		var c: Vector3 = sky_now[key]
		RenderingServer.global_shader_parameter_set("vale_"+key,Vector4(c.x,c.y,c.z,0.))
	RenderingServer.global_shader_parameter_set(&"vale_omen",sky_now.omen)

# Also called by vale_enchantment.gd whenever the sun moves.
func tint_air():
	_paint_sky()
	var air: Environment = clock.air
	air.fog_light_color = clock.haze(mist_now)
	air.fog_density = density_now
	air.ambient_light_color = clock.ambient(ambient_now)
	air.ambient_light_energy = clock.ambient_energy(.62)
	var reflection: Environment = vale.mirror._mirror_cam.environment
	reflection.fog_light_color = air.fog_light_color
	reflection.fog_density = air.fog_density
	reflection.ambient_light_color = air.ambient_light_color
	reflection.ambient_light_energy = air.ambient_light_energy
	reflection.background_color = clock.haze(mist_now.lightened(.36))

func _near(a: Color, b: Color) -> bool:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b) < .002

func _weather():
	# A single small camera-relative batch for snow, sparks and petals.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 460
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_drift.gdshader")
	drift.material_override = mat
	drift.multimesh = mm
	drift.layers = 2
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drift.custom_aabb = AABB(-Vector3.ONE*22,Vector3.ONE*44)
	add_child(drift)
	var plume := MeshInstance3D.new()
	var canvas := QuadMesh.new()
	canvas.size = Vector2(525,670)
	plume.mesh = canvas
	plume.position = Vector3(2640,872,-2570)
	var smoke := ShaderMaterial.new()
	smoke.shader = preload("res://shaders/vale_plume.gdshader")
	smoke.set_shader_parameter("pigment",vale.GRAIN)
	plume.material_override = smoke
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visibility_range_end = 3300.
	plume.layers = 2
	add_child(plume)

func _floor_at(x: float,z: float) -> Vector3:
	var p := Vector3(x,0,z)
	p.y = vale.ground_height(p)
	return p


func _clear(p: Vector3,r: int) -> bool:
	var uv := Vector2i(roundi((p.x+vale.EXTENT)*.5),roundi((p.z+vale.EXTENT)*.5))
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			if vale.data.get_pixelv(uv+Vector2i(x,z)*(r/2)).b>.08:
				return false
	return true

func _formation(kind: String,p: Vector3,s: float,yaw: float,hang := false):
	var b := Basis(Vector3.UP,yaw)
	if hang:
		b = b.rotated(Vector3.RIGHT,PI)
	if not crystals.has(kind):
		crystals[kind] = []
	crystals[kind].append(Transform3D(b.scaled(Vector3.ONE*s),p))

func _flush(parent: Node):
	# POP-IN: tiled batches + per-object fade (vale.spread). Same ranges as before.
	for kind in crystals:
		var end := 155. if kind in ["Wagon","Lily","Fungi","Flowers","Planter"] else 1450.
		for node in vale.spread(rocks[kind],crystals[kind],0.,end,parent):
			node.layers = 2
			if kind.begins_with("Shroom"):
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crystals.clear()

func _solid(mesh: ArrayMesh,c: Vector3,s: float):
	var ridge := MeshInstance3D.new()
	ridge.mesh = mesh
	ridge.position = c
	ridge.scale = Vector3.ONE*s
	ridge.visibility_range_end = 2800.
	add_child(ridge)
	var wall := CollisionShape3D.new()
	var surface := ridge.mesh.create_trimesh_shape()
	surface.backface_collision = true
	wall.shape = surface
	wall.position = c
	wall.scale = Vector3.ONE*s
	# The walkable pyramid ramp can carry creatures just like the terrain.
	if vale.region_at(c)==1:
		wall.add_to_group(&"sunvale_trail")
	vale.ground.add_child(wall)

func _cavern(c: Vector3,size: float):
	_solid(forms.cavern(),c,size)
	var second := size<1.
	if second:
		# Two shallow blue pools flank the raised stone path.
		var pool := MeshInstance3D.new()
		var water := PlaneMesh.new()
		water.size = Vector2(63,215)
		pool.mesh = water
		pool.position = c-Vector3.UP*.43
		pool.layers = 2
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/vale_spring.gdshader")
		mat.set_shader_parameter("pigment",vale.GRAIN)
		pool.material_override = mat
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.visibility_range_end = 330.
		add_child(pool)
		vale._box(c-Vector3.UP*1.35,Vector3(65,1,216))
	for s in [-1,1]:
		for j in 44:
			var z := j*9.22-198.+random.randf_range(-3.,3.)
			var swell := .5+.5*cos(z*TAU/128.)
			var p := c+Vector3(s*(random.randf_range(13.,19.)+swell*random.randf_range(1.,24.)),0,z)*size
			var scale_factor := size*(random.randf_range(.34,2.4)+swell*1.32)
			var kind := "Amethyst" if (j+s)%3==0 else "Quartz"
			if second:
				kind = "Ice" if j%3!=0 else "Quartz"
			_formation(kind,p,scale_factor,z)
			vale._post(p,1.28*scale_factor,4.6*scale_factor)
			var roof := Vector3(s*random.randf_range(1.,11.),22+32*swell,z)
			_formation(kind,c+roof*size,scale_factor*.71,z,true)
		for z in [-208,208]:
			var p := c+Vector3(s*27,0,z)*size
			_formation("Quartz",p,7.4*size,s*1.5)
			vale._post(p,8.*size,35.*size)
	for i in 3:
		var glow := OmniLight3D.new()
		glow.position = c+Vector3(0,10,(i-1)*128)*size
		glow.light_color = Color("b18aff" if i==1 else "48d7ff")
		glow.light_energy = 12.
		glow.omni_range = 83.*size
		glow.omni_attenuation = .39
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 120
		add_child(glow)
	_flush(self)

func _landmarks():
	var steps := forms.sun_steps()
	_solid(steps,Vector3(-3150,52,-2450),1.25)
	_solid(steps,Vector3(-3335,52,-2471),.84)
	_solid(steps,Vector3(-2980,52,-2444),.69)
	for s in [-1,1]:
		for j in 5:
			var p := Vector3(-3150+s*10,52+8.91*j,-2352-15.5*j)
			_formation("Pillar",p,.67,0.)
			vale._post(p,1.,6.)
	# A long arcade crosses the blossom road, with an open centre span.
	for j in range(-5,6):
		vale._put("Span",Vector3(j*36,94,3420),2.,PI*.5,7)
		vale._box(Vector3(j*36,93.25,3420),Vector3(36,1.5,22.7))
		vale._box(Vector3(j*36-18,83,3420),Vector3(5.6,20,21))
	for s in [-1,1]:
		vale._turret("Crown",Vector3(s*198,77,3420),1.37,7)
	vale._draw_batches()
	# Flush landings on either shore. Keep the span collision above the water.
	for j in 7:
		vale._put("Span",Vector3(2479+18*j,8,2320),1.,PI*.5,6)
		vale._box(Vector3(2470+18*j,3.1,2320),Vector3(2.8,8,11.44))
	vale._box(Vector3(2533,7.6,2320),Vector3(126,.8,11.38))
	for s in [-1,1]:
		vale._box(Vector3(2533,8.58,2320+s*5.42),Vector3(126,1.16,.34))
	for isle in [Vector2(2690,2320),Vector2(2110,2160),Vector2(1950,3250)]:
		var p := _floor_at(isle.x,isle.y)
		vale._turret("Spear",p,1.76,6)
		_formation("Ice",p+Vector3.UP*72,1.7,0.)
	vale._draw_batches()
	vale._turret("Luna",Vector3(140,320,-3559),2.1,4)
	vale._draw_batches()
	# A broken sun temple, a glacial observatory and a volcanic crown.
	for j in 31:
		var a := j*TAU/31.
		var p := _floor_at(-2870+251*sin(a),-1640+176*cos(a))
		if p.y<.3 or not _clear(p,9):
			continue
		var s := random.randf_range(1.6,3.7)
		_formation("Pillar",p,s,a)
		vale._post(p,1.41*s,9*s)
	for j in 45:
		var a := j*TAU/45.
		var p := _floor_at(2640+134*sin(a),-2570+134*cos(a))
		if not _clear(p,12):
			continue
		var s := random.randf_range(3.,9.)
		_formation("Basalt",p,s,a)
		vale._post(p,1.42*s,5.5*s)
	for location in [Vector3(140,449,-3559),Vector3(-2870,96,-1640),Vector3(0,224,2700)]:
		for i in 3:
			var hoop := TorusMesh.new()
			hoop.outer_radius = 58.-i*9.
			hoop.inner_radius = hoop.outer_radius-1.6
			hoop.ring_segments = 8
			hoop.rings = 88
			var metal := StandardMaterial3D.new()
			metal.albedo_color = Color("efba5e")
			metal.metallic = .71
			metal.roughness = .29
			metal.emission_enabled = true
			metal.emission = Color(.59,.29,.061)
			var node := MeshInstance3D.new()
			node.mesh = hoop
			node.material_override = metal
			node.position = location
			node.rotation = Vector3(1.22-i*.4,i*1.16,.22)
			node.visibility_range_end = 2800.
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			orbits.append(node)

func _process(delta):
	for i in orbits.size():
		orbits[i].rotation.y += delta*(.039+.023*(i%3))
	if vale.player.get_node("Spaceport").hall:
		drift.visible = false
		_haze_settled = -1 # the hall may change the air; re-blend on return
		return
	var pos: Vector3 = vale.player.global_position
	var region: int = vale.region_at(pos)
	_light(pos,region,delta)
	drift.visible = region in [2,3,5,6]
	if drift.visible:
		drift.position = pos
		drift.material_override.set_shader_parameter("realm",region)
	var next := Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))
	if next != center:
		# On spawn or fast travel the whole ring is new: build it at once (behind
		# the loading/travel cut) instead of letting the far forest stream in.
		var leap := center==Vector2i.MAX or (next-center).length_squared()>8
		center = next
		pending.clear()
		for key in cells.keys():
			if (key-center).length_squared()>KEEP:
				retiring.append(cells[key])
				cells.erase(key)
				posts.erase(key)
		for x in range(-RING,RING+1):
			for z in range(-RING,RING+1):
				var key := center+Vector2i(x,z)
				if cells.has(key) or x*x+z*z>RING*RING:
					continue
				var mid := (Vector2(key)+Vector2.ONE*.5)*CELL
				if mid.length()>985 and maxf(absf(mid.x),absf(mid.y))<4210:
					pending.append(key)
		pending.sort_custom(func(a,b): return (a-center).length_squared()>(b-center).length_squared())
		# Populate the arrival cells immediately (collision under the player).
		while not pending.is_empty() and (leap or (pending.back()-center).length_squared()<=2):
			var key: Vector2i = pending.pop_back()
			_build(key,_plan(key))
		_queue_bodies()
	# PERF: at most one of each costly step per frame, so running across cell
	# borders never stacks work into a single frame.
	_stream_cells()
	if not body_queue.is_empty():
		_add_body(body_queue.pop_back())
	if not retiring.is_empty():
		retiring.pop_back().queue_free()

# PERF + POP-IN: the forest ring reaches past the distant tree cards' fade
# (CELL_FAR), so no woodland appears at the horizon. Only the 3x3 cells around
# the player get collision; far cells are visual only.
const RING := 8          # planted radius, in cells (was 5)
const KEEP := 81         # squared radius before a cell is unloaded
const CELL_FAR := 1100.  # distant cards dissolve before the ring's nearest edge
var retiring: Array[Node] = []
var posts := {}          # key -> [[position, radius, height], ...]
var bodies := {}         # key -> StaticBody3D, near cells only
var body_queue: Array[Vector2i] = []
var plan_task := -1
var plan_key := Vector2i.ZERO
var plan_result: Array = []

func _stream_cells():
	if plan_task >= 0:
		if not WorkerThreadPool.is_task_completed(plan_task):
			return
		WorkerThreadPool.wait_for_task_completion(plan_task)
		plan_task = -1
		# Skip a cell the player has already left behind.
		if not cells.has(plan_key) and (plan_key-center).length_squared()<=RING*RING:
			_build(plan_key,plan_result[0])
	while not pending.is_empty() and cells.has(pending.back()):
		pending.pop_back()
	if pending.is_empty():
		return
	plan_key = pending.pop_back()
	plan_result = [{}]
	var holder := plan_result
	var key := plan_key
	plan_task = WorkerThreadPool.add_task(func(): holder[0] = _plan(key))

func _exit_tree():
	if plan_task >= 0:
		WorkerThreadPool.wait_for_task_completion(plan_task)
		plan_task = -1

func _queue_bodies():
	for key in bodies.keys():
		if maxi(absi(key.x-center.x),absi(key.y-center.y))>2:
			bodies[key].queue_free()
			bodies.erase(key)
	body_queue.clear()
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			var key := center+Vector2i(x,z)
			if not bodies.has(key):
				body_queue.append(key)
	# The player's own cell first (popped from the back).
	body_queue.erase(center)
	body_queue.append(center)

func _add_body(key: Vector2i):
	if bodies.has(key) or not posts.has(key):
		return
	var body := StaticBody3D.new()
	for post: Array in posts[key]:
		var shape := CylinderShape3D.new()
		shape.radius = post[1]
		shape.height = post[2]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = post[0]+Vector3.UP*(shape.height*.5-.4)
		body.add_child(col)
	bodies[key] = body
	add_child(body)

func _reserved(p: Vector3) -> bool:
	# Riddle circles, fallen chess pieces and the great sights.
	if preload("res://scripts/region/vale_marvels.gd").occupied(p):
		return true
	if preload("res://scripts/region/vale_circles.gd").occupied(p) or preload("res://scripts/region/vale_wonders.gd").occupied(p):
		return true
	# Keep the approach to the watchtower free of random buttes and boulders.
	var site := preload("res://scripts/region/vale_watchtower.gd").SITE
	if Vector2(p.x-site.x,p.z-site.z).length_squared() < 470.0 * 470.0:
		return true
	if absf(p.x-2440)<350 and p.z>1680 and p.z<2245:
		return true
	if absf(p.x)<164 and absf(p.z-2700)<185:
		return true
	if absf(p.x+2420)<156 and absf(p.z-1940)<151:
		return true
	if absf(p.x-2410)<120 and absf(p.z+1700)<141:
		return true
	if absf(p.x-2570)<142 and absf(p.z-2320)<12:
		return true
	if absf(p.x-2690)<15 and absf(p.z-2320)<15:
		return true
	if absf(p.x+2420)<88 and absf(p.z-2370)<223:
		return true
	if absf(p.x+3330)<80 and absf(p.z-2500)<166:
		return true
	if absf(p.x+3150)<265 and absf(p.z+2450)<111:
		return true
	if absf(p.x)<214 and absf(p.z-3420)<17:
		return true
	for row in vale.WORLD.data.realms:
		if absf(p.x-row[2])<110 and absf(p.z-row[3])<104:
			return true
	for camp in vale.WORLD.data.camps:
		if absf(p.x-camp[0])<48 and absf(p.z-camp[1])<48:
			return true
	return false

# PERF: runs on a worker thread. Pure placement maths with its own RNG (same
# seed as before, so the forest is unchanged); it only reads the height image
# and layout data and returns plain transforms. Nodes are made in _build().
func _plan(key: Vector2i) -> Dictionary:
	var seeded := RandomNumberGenerator.new()
	var trees := {}  # vale._put batches: [kind, style 0, group] -> transforms
	var forms := {}  # _formation batches: kind -> transforms
	var cols: Array = []
	seeded.seed = hash(key)
	# Clumps of related species leave clearings between stands.
	for j in 14:
		var x := (key.x+seeded.randf())*CELL
		var z := (key.y+seeded.randf())*CELL
		var region: int = vale.region_at(Vector3(x,0,z))
		var pool: Array = WILDS[region]
		var count: int = [4,1,5,3,9,12,3][region]
		var kind: String = pool[seeded.randi()%pool.size()]
		if kind=="Butte" and seeded.randf()<.68:
			kind = "Boulder"
		if region==1 and absf(x+2870)<280 and absf(z+1640)<224:
			kind = "Palm"
			count = 7
		for k in count:
			# Crystals grow as families: one giant with its young close around it.
			var family := kind in ["Ice","Quartz","Basalt"]
			var near := 6.5 if family else 17.
			var p := _floor_at(x+seeded.randfn(0,near),z+seeded.randfn(0,near))
			if maxf(absf(p.x),absf(p.z))>=4080 or p.x*p.x+p.z*p.z<1150000 or p.y<.39:
				continue
			if not _clear(p,6) or _reserved(p):
				continue
			if p.y>315. and kind=="Pine" or p.y>470. and region==3:
				continue
			var s := seeded.randf_range(.72,1.86)
			if family:
				s *= 1.95 if k==0 else .52
			var yaw := seeded.randf()*TAU
			var radius := .39
			if rocks.has(kind):
				if kind=="Butte":
					if not _clear(p,18):
						continue
					radius = 5.2
				elif kind!="Palm":
					s *= 1.63
					radius = 1.22
				if not forms.has(kind):
					forms[kind] = []
				forms[kind].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*s),p))
			else:
				if kind=="Boulder":
					radius = 1.35
					s *= 1.77
				var batch := [kind,0,Vector2i.ZERO]
				if not trees.has(batch):
					trees[batch] = []
				trees[batch].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*s),p))
			if kind=="Thicket":
				continue
			var height := (1.55 if kind=="Boulder" else 5.)*s+.4
			if kind=="Butte":
				height = 17.*s
			cols.append([p,radius*s,height])
	return {"trees":trees,"forms":forms,"posts":cols}

# Main thread: turn a plan into batches. Collision comes later, near cells only.
func _build(key: Vector2i, plan: Dictionary):
	var cell := Node3D.new()
	cells[key] = cell
	posts[key] = plan.posts
	add_child(cell)
	vale.batches = plan.trees
	vale._draw_batches(cell,CELL_FAR)
	crystals = plan.forms
	_flush(cell)
	if maxi(absi(key.x-center.x),absi(key.y-center.y))<=1 and not body_queue.has(key):
		body_queue.append(key)
