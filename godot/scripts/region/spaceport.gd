extends Node
# One concourse outside the playable map. Keep the current world and XP alive
# during visits. Arithmetic and Sunvale travel as separate scenes.
const HUB := Vector3(9500, 500, 0) # Beyond the expanded Sunvale terrain and far plane.
const NAMES := ["Arithmetic", "Algebra", "Analysis", "Discrete Maths", "Geometry & Topology", "Meridian City"]
# The first six entries correspond to Astra's gates. Sunvale can also land
# directly at the flight threshold, in the temple aisle or on the sand
# beneath Astra's airborne Discrete arrival (ground y = 3.51).
enum Landing { ARITHMETIC, ALGEBRA, ANALYSIS, DISCRETE, GEOMETRY, MERIDIAN, FRACTAL, TEMPLE, DUNES }
const LAND := [Vector3(0,1,0), Vector3(0,0.3,36), Vector3(0,33.3,90), Vector3(0,13,340),
	Vector3(-250,60.3,0), Vector3(0,.15,144), Vector3(0,33.15,260.1), Vector3(0,34.55,-24),
	Vector3(0,3.72,340)]
const CITY := "res://scenes/regions/Meridian.tscn"
const MAIN := "res://scenes/Main.tscn"
const ALG := "res://scenes/regions/Algebra.tscn"
const DUNGEON := "res://scenes/regions/SunvaleDungeon.tscn"
const VALE := "res://scenes/regions/Sunvale.tscn"
const INK := Color("111d35")
const STEEL := Color("465579")
const PEARL := Color("c7d7ec")
const ICE := Color(.16,1.9,2.6)
const GOLD := Color(2.5,1.15,.22)
const JADE := Color("12ff86")
const ROSE := Color("ff246e")
@onready var player = get_parent()
var left_pressed_at := -1
var travelling := false
var hall: StaticBody3D
var origin: Vector3
var view: Vector3
var facing: float
var previous: Environment
var previous_far: float
var materials := {}
var ships: Array[Node3D] = []
var walkers: Array[Node3D] = []
var hint: Label
var elapsed := 0.0
var gate := -1
var desk := false
var help_until := 0.0
var deck: ShaderMaterial
var kiosk := false
var route := -1
var express: Node3D
var radars: Array[Node3D] = []
var taxis: Array[Node3D] = []
var pads: Array[MeshInstance3D] = []
var readers: Array[MeshInstance3D] = []

# The gate numbers and active blue route remain independent of the wing lights.
func _accent(x: float) -> Color:
	return JADE if x < 0 else ROSE

func _ready():
	set_process(false)
	call_deferred("_arrival")

func _arrival():
	if get_tree().has_meta("arrival"):
		var index: int = get_tree().get_meta("arrival")
		get_tree().remove_meta("arrival")
		_land(index)

func _land(index: int):
	player.global_position = LAND[index]
	player.velocity = Vector3.ZERO
	var face_south := index in [Landing.ANALYSIS,Landing.DISCRETE,Landing.DUNES]
	player.spring_arm.rotation = Vector3(-.2, PI if face_south else 0., 0)
	if index == Landing.FRACTAL:
		player.spring_arm.rotation = Vector3(0,PI,0)
	elif index == Landing.TEMPLE:
		player.spring_arm.rotation = Vector3(.12,PI,0)
	elif index in [Landing.GEOMETRY,Landing.MERIDIAN]:
		player.spring_arm.rotation = Vector3(-.075, PI/2 if index == 4 else 0., 0)
		# A flight can bypass the lift in either direction. Park it at the
		# arrival level so the traveller can always walk the route back.
		get_tree().current_scene.get_node("GeometryTopology/PrismLift").park(index == 4)
	player.avatar.rotation.y = player.spring_arm.rotation.y + PI
	player.reset_physics_interpolation()

func _unhandled_key_input(event):
	if travelling:
		return
	# Match the printed A on AZERTY. On QWERTY a tap travels and a hold
	# still strafes. Inside Sunvale A is free for ordinary movement again.
	if not event.echo and event.keycode == KEY_A and get_tree().current_scene.scene_file_path != VALE:
		var since := left_pressed_at
		left_pressed_at = -1
		if not player.controls_enabled or not player.is_physics_processing() or event.is_command_or_control_pressed() or event.alt_pressed:
			return
		if event.pressed and event.is_action("move_left"):
			left_pressed_at = Time.get_ticks_msec()
		elif event.pressed or (since >= 0 and Time.get_ticks_msec() - since < 240):
			_travel(VALE)
		return
	if not event.pressed or event.echo or not player.controls_enabled or player.flying or not player.is_physics_processing():
		return
	# The street entrance uses the same return point as the global shortcut.
	if event.keycode == KEY_E and not hall and get_tree().current_scene.scene_file_path == CITY and player.global_position.distance_to(Vector3(0,0,160)) < 6.:
		_open()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_T:
		if hall:
			_close()
		else:
			_open()
	elif event.keycode == KEY_E and hall:
		if kiosk:
			# Echo the blue deck route on the selected door across both wings.
			if route >= 0:
				readers[route].set_instance_shader_parameter("selected",false)
			route = (route+1)%NAMES.size()
			readers[route].set_instance_shader_parameter("selected",true)
			deck.set_shader_parameter("start_x",signf(player.global_position.x-HUB.x)*5.45)
			deck.set_shader_parameter("destination",float(-25+10*route))
		elif desk:
			help_until = elapsed + 8
		elif gate >= 0:
			var target := MAIN if gate == 0 else (CITY if gate >= 4 else ALG)
			if target == get_tree().current_scene.scene_file_path:
				_close()
				_land(gate)
			else:
				_travel(target,gate)
	if event.keycode == KEY_T:
		get_viewport().set_input_as_handled()

# Walking through a portal uses the same scene handoff and XP as boarding.
func enter_from_sunvale(destination: Landing):
	if not travelling and not hall:
		_travel(DUNGEON,destination)

func _travel(target: String, destination := -1):
	var tree := get_tree()
	get_viewport().set_input_as_handled()
	travelling = true
	# Finish any pending floor-snap rays before removing the old world.
	await tree.physics_frame
	if not is_inside_tree():
		return
	var field = tree.current_scene.find_child("MathField",true,false)
	if field:
		tree.set_meta("transit_progress", Vector3i(field._xp.level,field._xp.xp,field.solved_count))
	if destination >= 0:
		tree.set_meta("arrival",destination)
	if tree.change_scene_to_file(target) != OK:
		travelling = false
		tree.remove_meta("arrival")
		tree.remove_meta("transit_progress")

func _open():
	origin = player.global_position
	view = player.spring_arm.rotation
	facing = player.avatar.rotation.y
	player.avatar.rotation.y = PI
	previous = player.camera.environment
	# Keep distant region geometry out of both the concourse camera and its
	# floor reflection. The farthest city blocks are within 480 m of the hall.
	previous_far = player.camera.far
	player.camera.far = 480.
	var env: Environment = player.get_world_3d().environment.duplicate()
	env.fog_enabled = true
	env.fog_density = .0028
	env.fog_light_color = Color(.15,.105,.213)
	env.fog_sky_affect = .63
	env.glow_enabled = true
	env.glow_intensity = 1.38
	env.glow_hdr_threshold = .93
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.88,.85,.96)
	env.ambient_light_energy = .54
	player.camera.environment = env
	hall = StaticBody3D.new()
	get_tree().current_scene.add_child(hall)
	hall.global_position = HUB
	_build()
	_contact(hall,Vector3.ZERO,Vector2(1.6,1.1)).name = "PlayerShadow"
	player.global_position = HUB + Vector3(0,.1,8)
	player.velocity = Vector3.ZERO
	player.spring_arm.rotation = Vector3(-.045,0,0)
	player.reset_physics_interpolation()
	hint = Label.new()
	var overlay := CanvasLayer.new()
	overlay.layer = 12
	hall.add_child(overlay)
	overlay.add_child(hint)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -450
	hint.offset_top = -76
	hint.offset_right = 450
	hint.offset_bottom = -6
	hint.size = Vector2(900,70)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_constant_override("outline_size",4)
	set_process(true)
	_process(0.)

func _close():
	route = -1
	deck = null
	set_process(false)
	player.camera.environment = previous
	player.camera.far = previous_far
	player.global_position = origin
	player.spring_arm.rotation = view
	player.avatar.rotation.y = facing
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	hall.queue_free()
	hall = null
	ships.clear()
	radars.clear()
	taxis.clear()
	pads.clear()
	readers.clear()
	walkers.clear()

func _process(delta):
	elapsed += delta
	var p: Vector3 = player.global_position - HUB
	hall.get_node("PlayerShadow").position = Vector3(p.x,.011,p.z)
	hall.get_node("PlayerShadow").visible = p.y < .28
	gate = -1
	for i in 6:
		if p.distance_to(Vector3(-25+10*i,0,15)) < 3.4:
			gate = i
	desk = abs(abs(p.x)-29)<3.6 and abs(p.z)<3
	kiosk = Vector2(absf(p.x)-5.45,p.z).length() < 2.45
	hint.text = "Gate directory beneath either globe      •      [T] Return"
	if route >= 0:
		hint.text = "Follow the blue line to gate 0%d   /   %s      •      [T] Return" % [route+1,NAMES[route]]
	if kiosk:
		hint.text = "[E]   Find a gate" if route < 0 else "0%d    %s     •     [E] Next destination" % [route+1,NAMES[route]]
	if gate >= 0:
		hint.text = "[E]   Board for " + NAMES[gate]
	elif desk:
		hint.text = "[E]   Ask the AI guide for directions"
		if elapsed < help_until:
			hint.text = "Welcome aboard. Face away from the runway and follow the amber lights.\nChoose a numbered gate and press E. T takes you back to your starting point."
	# The elevated track ends beyond both sides of the curtain wall.
	express.position.x = fmod(elapsed*13. + 182.,460.)-230.
	for radar in radars:
		radar.rotate_y(delta*.91)
	# Traffic stays beyond the lift pads, with opposing lanes at different heights.
	for i in taxis.size():
		var direction := 1. if i%2 else -1.
		taxis[i].position.x = direction*(fmod(elapsed*(16.+i%3)+i*81.,360.)-180.)
	# Stagger approach, touchdown, hold and powered ascent.
	for i in ships.size():
		var phase := fmod(elapsed/(35.+i*4)+[.49,.24,.715,.86][i],1.)
		var h := pow(maxf(0.,absf(phase-.5)-.12)/.38,2)
		ships[i].position.y = -4 + 67*h+120*pow(h,4.)
		pads[i].set_instance_shader_parameter("altitude",ships[i].position.y+4.)
		pads[i].set_instance_shader_parameter("departure",1. if phase>.5 else 0.)
		ships[i].rotation.z = -.16*h
		ships[i].position.x = -54+36*i-32*h
		ships[i].get_node("Exhaust").visible = h > .0001
		ships[i].get_node("Exhaust").scale.y = clampf(h*55.,.04,1.)
	for i in walkers.size():
		var t := fmod(elapsed*1.35+i*13,88.)
		walkers[i].position.x = 22-absf(t-44)
		walkers[i].rotation.y = PI/2 if t<44 else -PI/2

func _mat(c: Color):
	if not materials.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c.clamp()
		m.roughness = .32
		if c.r>1 or c.g>1 or c.b>1:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = c
		materials[c] = m
	return materials[c]

func _box(p: Vector3,s: Vector3,c: Color,solid=false,parent=null):
	var n := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	n.mesh = mesh
	n.material_override = _mat(c)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else hall).add_child(n)
	n.position = p
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = s
		col.shape = shape
		hall.add_child(col)
		col.position = p
	return n

func _round(parent,p,bottom,top,height,c):
	var n := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 24
	n.mesh = mesh
	n.material_override = _mat(c)
	parent.add_child(n)
	n.position = p
	return n

func _sign(p,words,scale_px,c=Color.WHITE,yaw=0.):
	var label := Label3D.new()
	label.text = words
	label.font_size = 64
	label.pixel_size = scale_px
	label.outline_size = 2
	label.modulate = c
	hall.add_child(label)
	label.position = p
	label.rotation.y = yaw
	return label

# Soft local occlusion under feet and seats avoids dynamic shadow maps on Iris Xe.
func _contact(parent,p,extent):
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = extent
	patch.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/astra_shadow.gdshader")
	patch.material_override = m
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(patch)
	patch.position = p + Vector3.UP*.009
	return patch

func _person(p,yaw,holo=false,walking=false):
	var body := passenger(hall,p,yaw,holo,walking)
	if walking:
		walkers.append(body)

# Street pedestrians share the passengers' wardrobe and walk animation.
func passenger(parent: Node3D,p: Vector3,yaw: float,holo: bool,walking: bool) -> Node3D:
	var body: Node3D = player.avatar.duplicate()
	parent.add_child(body)
	body.position = p
	body.rotation.y = yaw
	var anim := body.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	if anim:
		# Each passenger has an independent playback position.
		var clip := "Walk" if walking else "Idle"
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		anim.play(clip)
		anim.seek(absf(p.x)*.13,true)
	if holo:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/astra_projection.gdshader")
		m.set_shader_parameter("accent",_accent(p.x))
		for part in body.find_children("*","MeshInstance3D",true,false):
			part.material_override = m
	else:
		_contact(body,Vector3.ZERO,Vector2(1.45,1.1))
		# Vary the wardrobe without duplicating textures or changing the player.
		body.scale *= .94 + fmod(absf(p.x+p.z)*.037,.15)
		for part in body.find_children("*","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				var source = part.get_active_material(i)
				if source is StandardMaterial3D and ("CLOTH" in source.resource_name or "HAIR" in source.resource_name):
					var fabric = source.duplicate()
					var swatch: Color = [Color("bc6538"),Color("487ba8"),Color("924463"),Color("4c897e"),Color("a49772")][absi(int(p.x*3+p.z))%5]
					fabric.albedo_color = swatch
					fabric.emission_enabled = true
					fabric.emission = swatch
					fabric.emission_energy_multiplier = .19 if "Tops" in source.resource_name else .04
					part.set_surface_override_material(i,fabric)
	return body

func _finish(model: Node, hull: bool):
	# Share the finish across matching imported surfaces, including repeated ships.
	for part in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var source = part.get_active_material(i)
			if source.resource_name in ["leaf","fern"]:
				var blade := ShaderMaterial.new()
				blade.shader = preload("res://shaders/astra_leaf.gdshader")
				blade.set_shader_parameter("fern",source.resource_name=="fern")
				part.set_surface_override_material(i,blade)
			elif source.resource_name in ["steel","silver","ceramic","bronze","jade","wine"]:
				var key := str(hull)+str(source.resource_name)
				if not materials.has(key):
					var alloy := ShaderMaterial.new()
					alloy.shader = preload("res://shaders/astra_alloy.gdshader")
					alloy.set_shader_parameter("paint",source.albedo_color)
					alloy.set_shader_parameter("hull",hull)
					materials[key] = alloy
				part.set_surface_override_material(i,materials[key])

func _directory(side: int):
	var x := 5.45*side
	# Suspend the orbital model just above the wayfinding sign.
	var globe := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.22
	sphere.height = 2.44
	globe.mesh = sphere
	var atlas := ShaderMaterial.new()
	atlas.shader = preload("res://shaders/astra_globe.gdshader")
	atlas.set_shader_parameter("accent",_accent(side))
	globe.material_override = atlas
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(globe)
	globe.position = Vector3(x,7.1,0)
	globe.rotation.z = side*.34
	_box(Vector3(x,1.72,0),Vector3(2.12,3.44,1.52),INK,true).visible = false
	_contact(hall,Vector3(x,0,0),Vector2(4,3))
	var scope := ShaderMaterial.new()
	scope.shader = preload("res://shaders/astra_scope.gdshader")
	scope.set_shader_parameter("accent",_accent(side))
	for face in [-1,1]:
		var yaw := 0. if face==1 else PI
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.47,1.52)
		panel.mesh = quad
		panel.material_override = scope
		hall.add_child(panel)
		panel.position = Vector3(x,2.23,face*.71)
		panel.rotation.y = yaw
		_sign(Vector3(x,4.98,face*.2),"GATES",.0054,Color.WHITE,yaw)
		_sign(Vector3(x,4.56,face*.2),"01   —   06",.0037,_accent(side),yaw)
		_sign(Vector3(x,2.84,face*.72),"ASTRA    /    WAYFINDING",.00152,_accent(side),yaw)
		_sign(Vector3(x,1.61,face*.72),"[ E ]    SELECT   GATE",.0016,Color.WHITE,yaw)
	_light(Vector3(x,2.5,1.3),_accent(side),3.7,6.)

func _ceiling():
	# Match the apertures in generate_astra.py. The side discs drive the fans.
	var chart := ShaderMaterial.new()
	chart.shader = preload("res://shaders/astra_orrery.gdshader")
	var vent := ShaderMaterial.new()
	vent.shader = preload("res://shaders/astra_fan.gdshader")
	for side in [-1,0,1]:
		var radius := 3.98 if side == 0 else 2.63
		var face := MeshInstance3D.new()
		var disc := QuadMesh.new()
		disc.size = Vector2.ONE*radius*2.
		face.mesh = disc
		face.material_override = chart if side == 0 else vent
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.add_child(face)
		face.rotation.x = PI/2
		face.position = Vector3(16*side,9.54 if side == 0 else 10.04,-2.4 if side == 0 else -1.2)
		if side:
			face.set_instance_shader_parameter("accent",_accent(side))
		_light(face.position-Vector3.UP*.9,_accent(side) if side else Color("ffae64"),3.1,10.)

func _build():
	_ceiling()
	# Static detailing is baked into shared surfaces. Only simple proxies collide.
	for model in ["concourse","aerodrome"]:
		var section = load("res://assets/models/astra/"+model+".glb").instantiate()
		hall.add_child(section)
		if model == "concourse":
			_finish(section,false)
		else:
			# The city is batched by finish. Cab glazing has a separate interior
			# scale so the control room reads as a single staffed floor.
			var finishes := ["curtain","cab","cladding"]
			for part in section.find_children("*","MeshInstance3D",true,false):
				for index in part.mesh.get_surface_count():
					var finish := finishes.find(part.get_active_material(index).resource_name)
					if finish < 0:
						continue
					var windows := ShaderMaterial.new()
					windows.shader = preload("res://shaders/astra_city.gdshader")
					windows.set_shader_parameter("finish",finish)
					part.set_surface_override_material(index,windows)
			_media(section)
	var floor_mesh = _box(Vector3(0,-.2,0),Vector3(64,.4,32),STEEL,true)
	floor_mesh.name = "Deck"
	var mirror := preload("res://scripts/glass_reflection.gd").new()
	mirror.ground_path = ^"../Deck"
	mirror.glass_material = ShaderMaterial.new()
	mirror.glass_material.shader = preload("res://shaders/astra_floor.gdshader")
	deck = mirror.glass_material
	mirror.plane_y = HUB.y
	mirror.resolution_scale = .38
	hall.add_child(mirror)
	for side in [-1,1]:
		_directory(side)
		_box(Vector3(0,7,side*15.65),Vector3(64,15,.3),INK,true).visible = false
		# Keep the camera and player clear of the vent panels and utility racks.
		_box(Vector3(side*31.16,7,0),Vector3(2.,15,32),INK,true).visible = false
		_box(Vector3(side*29,.55,0),Vector3(4.3,1.1,3.8),INK,true).visible = false
		_person(Vector3(side*29,1.23,.56),-side*PI/2,true)
		for z in [-1.25,1.25]:
			_sign(Vector3(side*27.89,1.52,z),"ASTRA   /   AI\n──────────\n  •   ONLINE",.00118,_accent(side),-side*PI/2)
		_sign(Vector3(side*26.14,4.76,0),"i    /    ASTRA   •   INFORMATION",.0038,PEARL,-side*PI/2)
		_light(Vector3(side*25,5,4),_accent(side),5.5,11.)
		_light(Vector3(side*28,3,0),_accent(side),2.1,5.)
		for row in [9,16,23]:
			var x: int = side*row
			_box(Vector3(x,.66,-8),Vector3(5,1.32,1),INK,true).visible=false
			_contact(hall,Vector3(x,0,-8),Vector2(8,2.2))
			_person(Vector3(x+.38,0,-12),PI+side*.28)
			if row != 16:
				_box(Vector3(x,.41,-7),Vector3(4.83,.82,.84),INK,true).visible = false
				_contact(hall,Vector3(x,0,-7),Vector2(7.5,2.3))
		for z in [-9,9]:
			# The same campaign atlas used in the Sigma tunnel fills the side walls.
			var screen := MeshInstance3D.new()
			var panel := QuadMesh.new()
			panel.size = Vector2(9.,5.)
			screen.mesh = panel
			hall.add_child(screen)
			screen.position = Vector3(30.94*side,4.7,z)
			screen.rotation.y = -side*PI/2
			var ad := StandardMaterial3D.new()
			ad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ad.albedo_texture = preload("res://assets/sigma_ads_tech.png")
			ad.uv1_scale = Vector3(.5,.5,1.)
			ad.uv1_offset = Vector3(.5 if side>0 else 0.,.5 if z>0 else 0.,0.)
			screen.material_override = ad
			_light(Vector3(side*15,4,z-2),_accent(side) if z<0 else Color("ffab59"),4.9,17.)
			_sign(Vector3(30.04*side,9.07,z),"A S T R A     /     C O N C O U R S E      0 1",.005,PEARL,-side*PI/2)
			_light(Vector3(side*27,6,z),_accent(side) if z<0 else Color("fa7854"),3.,8.)
	_light(Vector3(0,6,-6),Color("ffdfa6"),2.4,15.)
	_light(Vector3(0,6,11),Color("ff9574"),2.2,14.)
	_light(Vector3(-8,3,-13),JADE,5.3,13.)
	_light(Vector3(9,4,-13),ROSE,4.7,14.)
	var glass = _box(Vector3(0,7,-16),Vector3(64,15,.05),INK)
	var tint: StandardMaterial3D = _mat(STEEL).duplicate()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(.18,.48,.8,.046)
	glass.material_override = tint
	# Block the spring arm as well as the player in the gaps between gates.
	for x in range(-20,21,10):
		_box(Vector3(x,2.4,15),Vector3(1.,4.8,1.06),INK,true).visible = false
	var scanner := ShaderMaterial.new()
	scanner.shader = preload("res://shaders/astra_lock.gdshader")
	for i in 6:
		var x := -25+10*i
		var pane := MeshInstance3D.new()
		var window := QuadMesh.new()
		window.size = Vector2(3.35,1.24)
		pane.mesh = window
		pane.material_override = scanner
		readers.append(pane)
		pane.set_instance_shader_parameter("accent",_accent(x))
		hall.add_child(pane)
		pane.position = Vector3(x,1.98,15.09)
		pane.rotation.y = PI
		_sign(Vector3(x,2.01,15.06),"0%d"%(i+1),.006,Color.WHITE,PI)
		_light(Vector3(x,2.3,12.4),_accent(x),4.6,6.6)
		_sign(Vector3(x+3.16,5.24,13.06),"0%d"%[i+1],.016,Color.WHITE,PI)
		_sign(Vector3(x-.75,5.24,13.1),NAMES[i].to_upper(),.0074,Color.WHITE,PI)

		_sign(Vector3(x,3.59,14.76),"REGIONAL     •     ACCESS OPEN",.0035,_accent(x),PI)
		for side in [-1,1]:
			_box(Vector3(x+side*3.94,2.4,14.64),Vector3(1,4.8,1.6),INK,true).visible=false
			_box(Vector3(x+side*1.63,.65,13.35),Vector3(.48,1.3,1.6),INK,true).visible=false
	for i in 3:
		_person(Vector3(0,0,[-5.,-2.,2.8][i]),0,false,true)
	_sign(Vector3(12,10.5,-14.5),"A S T R A    /    O R B I T A L      0 1",.009,ICE)
	_board()
	_apron()

func _light(p,c,energy,radius):
	var lamp := OmniLight3D.new()
	hall.add_child(lamp)
	lamp.position = p
	lamp.light_color = c
	lamp.light_energy = energy
	lamp.light_specular = .08
	lamp.omni_range = radius
	lamp.omni_attenuation = .68

func _board():
	_sign(Vector3(-20.,9.12,-7.97),"↗   DEPARTURES      /      18 DEC  2186       •       UTC",.009,GOLD)
	var places := ["Mars   /   Ares City","Saturn   /   Titan","Neptune   /   Triton","Alpha Centauri","TRAPPIST-1 e","Andromeda Galaxy","Whirlpool Galaxy"]
	for i in 8:
		var row := ["TIME","FLIGHT","DESTINATION","DOCK","STATUS"]
		if i:
			row = ["%02d:%02d"%[11+i,i*7],"AX %d"%(106+i*37),places[i-1],"S%02d"%(i+3),["BOARDING","BOARDING","FINAL CALL","ON TIME","ON TIME","DELAYED","ON TIME"][i-1]]
		for j in 5:
			var status: Color = [GOLD,JADE,JADE,ROSE,ICE,ICE,GOLD,ICE][i]
			_sign(Vector3(-20.+[-6.6,-4.4,-.7,3.2,5.9][j],8.41-i*.56,-7.97),row[j],.0065,GOLD if i==0 else status if j==4 else Color.WHITE)

func _media(section: Node3D):
	# Blender empties carry the active panel size and location in the facade.
	var colours := [Color("ad71ff"),JADE,ROSE,Color("ff9933"),Color("caff15")]
	var panel := QuadMesh.new()
	panel.size = Vector2.ONE
	for i in colours.size():
		var anchor := section.find_child("Media%d"%i,true,false)
		if not anchor:
			push_warning("Missing Astra media anchor %d"%i)
			continue
		var screen := MeshInstance3D.new()
		var ad := ShaderMaterial.new()
		ad.shader = preload("res://shaders/astra_media.gdshader")
		ad.set_shader_parameter("campaign",i)
		ad.set_shader_parameter("ink",colours[i])
		screen.mesh = panel
		screen.material_override = ad
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(screen)

func _apron():
	var taxi := preload("res://assets/models/astra/taxi.glb")
	for i in 8:
		var car := taxi.instantiate() as Node3D
		hall.add_child(car)
		car.position = Vector3(0,22+i%2*13,-108-i%2*5)
		car.rotation.y = PI if i%2 else 0.
		taxis.append(car)
	# Each array rotates as a single mesh 9.2 local metres above the ATC cab.
	var array_scene := preload("res://assets/models/astra/radar.glb")
	for mount in [Vector4(-10,28,-78,1.12),Vector4(39,21,-94,.77),Vector4(-64,33,-94,.81),Vector4(97,25,-123,.66)]:
		var radar := array_scene.instantiate() as Node3D
		hall.add_child(radar)
		radar.position = Vector3(mount.x,mount.y+9.2*mount.w,mount.z)
		radar.scale = Vector3.ONE*mount.w
		radar.rotation.y = mount.x
		radars.append(radar)
	express = preload("res://assets/models/astra/express.glb").instantiate()
	hall.add_child(express)
	express.position = Vector3(0,12.66,-144)
	var apron := ShaderMaterial.new()
	apron.shader = preload("res://shaders/astra_pad.gdshader")
	var ring := PlaneMesh.new()
	ring.size = Vector2(30,30)
	for i in 4:
		var ship := Node3D.new()
		hall.add_child(ship)
		ships.append(ship)
		# Match the closer pad centres in generate_astra.py.
		ship.position.z = -39-12*(i%2)
		var pad := MeshInstance3D.new()
		pad.mesh = ring
		pad.material_override = apron
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.add_child(pad)
		pad.position = Vector3(-54+36*i,-4.01,ship.position.z)
		pads.append(pad)
		ship.rotation.y = [.48,-.38,.67,-.6][i]
		var key := OmniLight3D.new()
		ship.add_child(key)
		key.position = Vector3(-5,9,10)
		key.light_color = Color("c1e6ff")
		key.light_energy = 2.7
		key.omni_attenuation = .56
		key.omni_range = 26.
		var livery: Color = [Color("f38e28"),JADE,ROSE,Color("9b67ff")][i]
		_light(ship.position + Vector3(-54+36*i,4,9),livery,7.,21.)
		var liner = load("res://assets/models/astra/orbiter%d.glb"%(i%2)).instantiate()
		ship.add_child(liner)
		_finish(liner,true)
		var registry = _sign(Vector3(4.17,2.91,9.36),"AX   /   %03d"%(143+i*37),.003,Color.WHITE)
		registry.reparent(ship,false)
		for part in liner.find_children("*","MeshInstance3D",true,false):
			for index in part.mesh.get_surface_count():
				if part.get_active_material(index).resource_name == "glass":
					var canopy := StandardMaterial3D.new()
					canopy.albedo_color = Color("071420")
					canopy.metallic_specular = .06
					part.set_surface_override_material(index,canopy)
		var exhaust := Node3D.new()
		var jet := ShaderMaterial.new()
		jet.shader = preload("res://shaders/astra_projection.gdshader")
		jet.set_shader_parameter("plume",true)
		jet.set_shader_parameter("accent",livery)
		exhaust.name = "Exhaust"
		ship.add_child(exhaust)
		exhaust.position.y = .94
		for side in [-1,1]:
			for j in 2:
				var plume = _round(exhaust,Vector3(3+j*3,-4,side*(4.8+3*j)),.12,1.,8.,ICE)
				plume.material_override = jet

