extends "res://scripts/region/sigma_tower.gd"

const MINT := Color(.06,1.8,1.32)
const PCB := Color(.018,.15,.145)
const INK := Color(.009,.014,.032)
const POWER := [Color(3,.035,1.5),Color(.035,.48,3.5),Color(2.8,2.1,.015),Color(3.4,.025,.012)]
var arcs: Array[MeshInstance3D] = []
var emitters: Array[Vector3] = []
const HEIGHT := 66.
# Allocate loose nodes only when this arena actually enters the tree.
@onready var platform := MeshInstance3D.new()
var deck_material: ShaderMaterial
@onready var prompt := Label.new()
var riding := false
var tower
var field: Node
var sleds: Array[Node3D] = []
var satellites: Array[Node3D] = []
const LANE := 8.3
const ROUTE := [Vector2(0,11),Vector2(-7,11),Vector2(0,11),Vector2(0,29),Vector2(0,11),Vector2(7,11)]
var elapsed := 0.
var player: CharacterBody3D
var display := ShaderMaterial.new()
@onready var cage := Node3D.new()
var plasma := ShaderMaterial.new()
var last_score := 0
var pulse_age := 10.
const DOCK := Vector3(0, HEIGHT, 23)
@export var spawn_on_ring := false
var chamber := ShaderMaterial.new()
var halo: Node3D

var scouts: Array[Node3D] = []
var flight_time := 0.0

func _fly_scouts() -> void:
	# Separate counter-rotating lanes above the cards and below the reactors.
	for i in scouts.size():
		var inner := i % 2 == 0
		var speed := .134 if inner else -.103
		var angle := i * TAU / 6.0 + flight_time * speed
		var radius := 17.6 if inner else 21.3
		var phase := flight_time * 1.65 + i * 2.4
		var scout := scouts[i]
		scout.position = Vector3(radius*sin(angle), 3.8 + .26*sin(phase) + .25*(i%2), radius*cos(angle))
		# Local -Z follows the tangent, with a slight inward bank.
		scout.rotation = Vector3(.075*cos(phase), angle - signf(speed)*PI/2., -.12*signf(speed))

func _build_seraph() -> void:
	# The chamber's lower cap also closes the data room overhead.
	var room := preload("res://assets/models/seraph.glb").instantiate()
	add_child(room)
	room.position.y = HEIGHT
	chamber.shader = preload("res://shaders/seraph.gdshader")
	chamber.set_shader_parameter("chamber",true)
	var armour := ShaderMaterial.new()
	# Keep reflection and carbon weave calculations off the room surfaces.
	armour.shader = preload("res://shaders/seraph_armour.gdshader")
	halo = room.get_node("Nimbus")
	for mesh in room.get_children():
		mesh.material_override = chamber if mesh.name == &"Chamber" else armour
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Four shared meshes. The inner sockets line up with the shoulder feeds.
	var reactor: MeshInstance3D = room.get_node("Tokamak")
	var fusion := ShaderMaterial.new()
	fusion.shader = armour.shader
	fusion.set_shader_parameter("reactor",true)
	reactor.material_override = fusion
	for i in 4:
		var unit := reactor if i == 0 else reactor.duplicate() as MeshInstance3D
		if i > 0:
			room.add_child(unit)
		unit.rotation.y = PI/4. + i*PI/2.
		unit.position = unit.basis * Vector3(18.55,10.8,0)
	# All six share one vertex-painted mesh and the same chamber reflections.
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/scout.gdshader")
	for i in 6:
		var scout: Node3D = preload("res://assets/models/sigma_scout.glb").instantiate()
		var hull := scout.get_node("Scout") as MeshInstance3D
		hull.material_override = finish
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.add_child(scout)
		scouts.append(scout)
	_fly_scouts()
	# Overlap the walking surfaces at seams. Keep the centre hollow.
	for i in 64:
		frame = Transform3D(Basis(Vector3.UP,i*TAU/64.),Vector3.UP*HEIGHT)
		_solid(Vector3(0,-.5,22),Vector3(3.1,1,16))
		_solid(Vector3(0,1.8,14),Vector3(1.43,3.6,.35))
		_solid(Vector3(0,2,28.6),Vector3(2.86,4,.4))
	frame = Transform3D.IDENTITY

func _ready() -> void:
	player = get_node("../../../../Player")
	if spawn_on_ring:
		# Stand just inside the dock with room behind for the six-metre camera arm.
		player.global_position = to_global(DOCK + Vector3(0,.08,-2.5))
		player.get_node("SpringArm3D").rotation = Vector3(.045,global_rotation.y,0)
		player.get_node("Avatar1").rotation.y = global_rotation.y + PI
	display.shader = preload("res://shaders/data_memory.gdshader")
	# Fit inside the first drum. Keep the second floor's batches separate for culling.
	tower = get_parent()
	_flush(self)
	var deck := BoxMesh.new()
	deck.size = Vector3(80,.5,80)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sigma_arena.gdshader")
	deck.material = mat
	var ground := MeshInstance3D.new()
	ground.mesh = deck
	ground.position.y = -.25
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_solid(ground.position,deck.size)
	deck_material = mat
	mat.set_shader_parameter("data_floor",true)
	for i in 4:
		var colour: Color = POWER[i]
		mat.set_shader_parameter("feed%d"%i,Vector3(colour.r,colour.g,colour.b))
	_build_lift()
	_build_seraph()
	for i in 8:
		frame = Transform3D(Basis(Vector3.UP,i*PI/4.),Vector3.ZERO)
		_bank(i)
	_flush(self)
	# Identical machines share GPU buffers, but travel independently.
	frame = Transform3D.IDENTITY
	var prototype := Node3D.new()
	_gpu(prototype)
	_flush(prototype)
	var designs := [_satellite(3,ROSE),_satellite(6,ICE)]
	for i in 8:
		var pivot := Node3D.new()
		pivot.rotation.y = i*PI/4.
		add_child(pivot)
		var sled := prototype if i == 0 else prototype.duplicate() as Node3D
		pivot.add_child(sled)
		sled.position = Vector3(0,11,-31.25)
		sleds.append(sled)
		for lane in 2:
			var design: Node3D = designs[lane]
			var chip := design if i == 0 else design.duplicate() as Node3D
			pivot.add_child(chip)
			chip.position = Vector3((lane*2-1)*LANE,20,-32)
			satellites.append(chip)
	# Each pylon stands halfway between the two rails it feeds.
	for i in 4:
		var turn := Basis(Vector3.UP,(2*i+.5)*PI/4.)
		frame = Transform3D(turn,turn*Vector3(0,0,-23))
		_pylon(POWER[i])
	_flush(self)
	frame = Transform3D.IDENTITY
	_fusion_core()
	_connect_arcs()

func _fusion_core() -> void:
	# Suspend the plasma above the camera path. The cage rotates as one batch.
	add_child(cage)
	cage.position.y = 14.
	var sphere := SphereMesh.new()
	sphere.radius = 3.65
	sphere.height = 7.3
	plasma.shader = preload("res://shaders/fusion_plasma.gdshader")
	sphere.material = plasma
	var star := MeshInstance3D.new()
	star.mesh = sphere
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cage.add_child(star)
	for i in 12:
		frame = Transform3D(Basis(Vector3.UP,i*TAU/12.),Vector3.ZERO)
		var tint := ICE if i%2 else ROSE
		# Segmented meridians open at the equator to expose the luminous heart.
		for side in [-1,1]:
			for j in 8:
				var a: float = side*(.32+j*.155)
				var radial := Vector3(cos(a),sin(a),0)
				_box(radial*5.,Vector3(.68,.75,.66),INK,a)
				_box(radial*5.36,Vector3(.1,.69,.16),tint,a)
				_box(radial*4.62,Vector3(.12,.67,.53),GOLD,a)
			_box(Vector3(5.1,side*1.52,0),Vector3(1.7,.62,.94),DARK,side*.32)
			_box(Vector3(5.92,side*1.8,0),Vector3(.16,.51,.75),tint,side*.32)
	_flush(cage)
	# Four sweeping conduits bridge the high ceiling and the magnetic cage.
	for i in 4:
		frame = Transform3D(Basis(Vector3.UP,(2*i+.5)*PI/4.+PI/2.),Vector3.ZERO)
		for j in 20:
			var a := (j+.5)*PI/40.
			var center := Vector3(6.+15.*sin(a),34.-15.*cos(a),0)
			_box(center,Vector3(1.14,1.3,1.8),DARK,a)
			for side in [-1,1]:
				_box(center+Vector3(0,0,side*.94),Vector3(1.07,.35,.12),POWER[i],a)
			_box(center+Vector3(sin(a),-cos(a),0)*.69,Vector3(1.,.12,.65),POWER[i],a)
	frame = Transform3D.IDENTITY
	_flush(self)

func _bank(i: int) -> void:
	_box(Vector3(0,18,-37),Vector3(31,36,1),STEEL)
	_solid(Vector3(0,18,-35),Vector3(30,36,2))
	# Server blades, individual drive trays and status lights below the rails.
	var tint: Color = POWER[i >> 1]
	# Expose the feed lines and hexagonal couplers as each GPU leaves its dock.
	_box(Vector3(0,11,-36),Vector3(28,8,.35),INK)
	for side in [-1,1]:
		for ring in 3:
			var radius := 1.25+ring*.64
			for j in 6:
				var a := j*PI/3.
				var center := Vector3(side*7,11,-35.45)+Vector3(cos(a),sin(a),0)*radius
				_box(center,Vector3(.4,radius*1.08,.32),DARK,a)
				_box(center+Vector3(0,0,.18),Vector3(.09,radius*.92,.05),tint if ring!=1 else GOLD,a)
		for j in 9:
			var y := (j-4)*.43
			for x in [2.,11.5]:
				var wire := Vector3(side*x,11+y,-35.6)
				_box(wire,Vector3(4.,.16,.22),DARK)
				_box(wire+Vector3(0,0,.13),Vector3(3.92,.048,.045),tint if j%3 else MINT)
	# Two tiers of removable accelerator cassettes. Recess the rotor plane behind
	# the machined lips so the stacks have real depth at grazing angles.
	var controller := MeshInstance3D.new()
	var fascia := QuadMesh.new()
	fascia.size = Vector2(28.5,6)
	fascia.material = _charged(preload("res://shaders/rack_control.gdshader"),tint)
	controller.mesh = fascia
	controller.transform = frame.translated_local(Vector3(0,3,-34.34))
	controller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(controller)
	for j in 5:
		var x := (j-2)*5.7
		_box(Vector3(x,3,-35.44),Vector3(5.65,6,2.1),INK)
		for row in 2:
			var p := Vector3(x,1.5+3*row,-34.23)
			for side in [-1,1]:
				# Copper bus, slotted heat sink and staggered retaining clips.
				_box(p+Vector3(0,side*1.436,0),Vector3(5.62,.105,.2),DARK)
				_box(p+Vector3(0,side*1.405,.11),Vector3(5.28,.022,.03),Color(.48,.19,.075))
				_box(p+Vector3(side*2.74,0,0),Vector3(.12,2.85,.29),INK)
				_box(p+Vector3(side*2.74,.72,.155),Vector3(.032,.88,.015),tint)
				for k in 13:
					_box(p+Vector3(side*2.49,(k-6)*.117,0),Vector3(.28,.047,.18),DARK)
				for edge in [-1,1]:
					var lip := p+Vector3(side*2.04,edge*.94,.035)
					var angle: float = -side*edge*PI/4.
					_box(lip,Vector3(.72,.15,.23),DARK,angle)
					_box(lip+Vector3(0,0,.12),Vector3(.63,.026,.016),STEEL,angle)
					_box(p+Vector3(side*1.09,edge*1.18,0),Vector3(1.54,.1,.15),DARK)
					_box(p+Vector3(side*1.09,edge*1.15,.082),Vector3(.87,.014,.02),STEEL)
	# Armoured louvres and angled light strips frame both memory walls.
	for side in [-1,1]:
		for j in 12:
			var rib := Vector3(side*12.7,16.9+j*1.38,-33.95)
			_box(rib,Vector3(2.2,.92,1.1),STEEL,side*.48)
			_box(rib+Vector3(0,0,.58),Vector3(1.7,.11,.08),tint,side*.48)
		for h in [16.25,23.75,25.25,32.75]:
			_box(Vector3(side*6.2,h,-34.6),Vector3(12,.18,.4),tint)
	# Twin magnetic guides with alternating angled induction teeth.
	for lane in [-1,0,1]:
		var bottom := 8. if lane == 0 else 16.
		var separation := 3. if lane == 0 else .78
		for side in [-1,1]:
			var x: float = lane*LANE+side*separation
			var spine := Vector3(x,(bottom+33.)*.5,-33.5)
			_box(spine,Vector3(.54,33.-bottom,.66),INK)
			_box(spine+Vector3(0,0,.36),Vector3(.1,33.-bottom,.08),tint)
			for j in int(33.-bottom):
				var claw := Vector3(x+side*.26,bottom+j+.5,-33.12)
				_box(claw,Vector3(.42,.52,.24),STEEL,side*.54)
				_box(claw+Vector3(0,0,.13),Vector3(.29,.07,.04),MINT,side*.54)
			for y in [bottom,33.]:
				_box(Vector3(x,y,-34),Vector3(1,.52,2.1),STEEL)
				_box(Vector3(x,y,-32.92),Vector3(.42,.16,.1),tint)
	for h in [7,15]:
		_box(Vector3(0,h,-34),Vector3(27,.68,2),STEEL)
		_box(Vector3(0,h,-32.97),Vector3(27,.09,.08),GOLD)
		for tooth in 60:
			_box(Vector3(tooth*.44-13,h+.4,-33.2),Vector3(.21,.17,.3),DARK)
	for h in [20,29]:
		var panel := MeshInstance3D.new()
		var plane := QuadMesh.new()
		plane.size = Vector2(26,7)
		plane.material = display
		panel.mesh = plane
		panel.transform = frame.translated_local(Vector3(0,h,-35))
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)
	_text("01    /    DATA CENTER" if i==0 else "MEMORY    //    %02d" % i,24.5,.009,MINT,-34.)
	# Overhead bus bars converge on a luminous octagonal hub.
	for side in [-1,1]:
		_box(Vector3(side*14,18,-34),Vector3(1,35,3),STEEL)
		_box(Vector3(side*14,18,-32.4),Vector3(.13,33,.2),MINT)
		_box(Vector3(side*1.6,34,-22),Vector3(.55,1,29),STEEL)
		_box(Vector3(side*1.6,33.45,-22),Vector3(.16,.12,29),MINT)
	_box(Vector3(0,33,-8),Vector3(7,4,1),STEEL)
	_box(Vector3(0,31,-8),Vector3(7,.2,1.1),GOLD)

func _satellite(arms: int, tint: Color) -> Node3D:
	# A swept three-blade turbine and a six-sided folding crown share the same socket.
	var chip := Node3D.new()
	for side in [-1,1]:
		_box(Vector3(side*.78,0,-.58),Vector3(.68,3.2,1.1),DARK)
		for j in 9:
			_box(Vector3(side*1.14,(j-4)*.32,-.25),Vector3(.46,.13,.35),GOLD)
	_box(Vector3.ZERO,Vector3(2.6,2.6,.38),STEEL,PI/4.)
	_box(Vector3(0,0,.23),Vector3(2.36,2.36,.14),PCB,PI/4.)
	var core := MeshInstance3D.new()
	var wafer := QuadMesh.new()
	wafer.size = Vector2(1.65,1.65)
	var silicon := ShaderMaterial.new()
	silicon.shader = preload("res://shaders/alien_die.gdshader")
	wafer.material = silicon
	core.mesh = wafer
	core.position.z = .34
	chip.add_child(core)
	_flush(chip)
	var rotor := Node3D.new()
	chip.add_child(rotor)
	rotor.position.z = .54
	_track(rotor,1.12,.065,tint,arms)
	for j in arms:
		frame = Transform3D(Basis(Vector3.BACK,j*TAU/arms),Vector3.ZERO)
		var sweep := -.68 if arms == 3 else .22
		_box(Vector3(0,1.47,0),Vector3(.86,.64,.27),INK)
		for k in 5:
			_box(Vector3((k-2)*.14,1.47,.15),Vector3(.06,.48,.06),GOLD)
		for side in [-1,1]:
			var blade := Vector3(side*.43,1.92,.17)
			_box(blade,Vector3(.41,1.24,.32),STEEL,sweep)
			_box(blade+Vector3(0,0,.18),Vector3(.11,1.12,.06),tint,sweep)
	frame = Transform3D.IDENTITY
	_flush(rotor)
	return chip

func _gpu(board: Node3D) -> void:
	# The die sits under two counter-rotating magnetic bearings.
	var die := MeshInstance3D.new()
	var wafer := QuadMesh.new()
	wafer.size = Vector2(2.6,2.6)
	var silicon := ShaderMaterial.new()
	silicon.shader = preload("res://shaders/alien_die.gdshader")
	wafer.material = silicon
	die.mesh = wafer
	die.position.z = 1.26
	board.add_child(die)
	for i in 2:
		var bearing := Node3D.new()
		board.add_child(bearing)
		bearing.position.z = 1.48+i*.34
		_track(bearing,1.92-i*.35,.075,MINT if i==0 else ROSE,i)
		for j in 24:
			frame = Transform3D(Basis(Vector3.BACK,j*TAU/24.),Vector3.ZERO)
			var r := 1.92-i*.35
			_box(Vector3(0,r,0),Vector3(.28,.28,.16),STEEL)
			_box(Vector3(0,r,.09),Vector3(.18,.04,.05),GOLD)
		_flush(bearing)
	frame = Transform3D.IDENTITY
	# Bent coolant manifolds bridge the socket and the fin stacks.
	for side in [-1,1]:
		for end in [-1,1]:
			for lane in 3:
				var path := Curve3D.new()
				var z := 1.1+lane*.18
				path.add_point(Vector3(side*4.2,end*2.6,z),Vector3.ZERO,Vector3(0,end*1.3,0))
				path.add_point(Vector3(side*2.1,end*(3.25+lane*.15),z),Vector3(side*.85,0,0),Vector3(-side*.65,0,0))
				path.add_point(Vector3(side*.96,end*1.68,z),Vector3(side*.36,end*.8,0))
				_pipe(path, MINT if lane==1 else Color(.58,.32,.16))
			for j in 9:
				_box(Vector3(side*(1.85+j*.19),end*2.96,.98),Vector3(.11,.29,.26),GOLD if j%3==0 else STEEL)
	# Open accelerator board with exposed silicon, copper traces and paired memory packages.
	_box(Vector3.ZERO,Vector3(10,8,1),STEEL)
	_box(Vector3(0,0,.6),Vector3(9.6,7.3,.28),PCB)
	_box(Vector3(0,0,.85),Vector3(3.6,3.6,.3),INK)
	_box(Vector3(0,0,1.04),Vector3(3.2,3.2,.12),Color(.42,.51,.61))
	_box(Vector3(0,0,1.16),Vector3(2.6,2.6,.17),Color(.035,.12,.27))
	for side in [-1,1]:
		for j in 26:
			var t := (j-12.5)*.13
			_box(Vector3(side*2.35,t,.76),Vector3(1.2,.028,.03),GOLD)
			_box(Vector3(t,side*2.35,.76),Vector3(.028,1.2,.03),MINT)
			_box(Vector3(side*4.15,t*1.9,.95),Vector3(.81,.13,.42),DARK)
		for j in 6:
			var p := Vector3(side*2.98,(j-2.5)*1.06,.92)
			_box(p,Vector3(1.15,.88,.34),INK)
			for pin in 8:
				_box(p+Vector3((pin-3.5)*.13,.46,0),Vector3(.06,.13,.1),Color(.6,.65,.72))
		_box(Vector3(0,side*3.25,.84),Vector3(6,.14,.12),MINT)
		_box(Vector3(side*3,0,-1.15),Vector3(.8,6.8,1.4),DARK)

func _pipe(path: Curve3D, tint: Color) -> void:
	# Sample the bends into the same shared instance buffers as the board.
	var prev := path.get_point_position(0)
	for i in range(1,21):
		var next := path.sample_baked(path.get_baked_length()*i/20.)
		var d := next-prev
		_box((prev+next)*.5,Vector3(d.length()+.045,.105,.105),tint,atan2(d.y,d.x))
		prev = next

func _process(delta: float) -> void:
	var level := _level()
	var solved: bool = field.solved_count > last_score
	last_score = field.solved_count
	prompt.visible = level >= 0
	prompt.text = "[ E ]    ASCEND    /    01    DATA CENTER" if level == 0 else "[ Q ]    DESCEND    /    00    SIGMA"
	if level == 1:
		prompt.text = "[ E ]    02    SERAPH     /     [ Q ]    00    SIGMA"
	elif level == 2:
		prompt.text = "[ Q ]    DESCEND    /    01    DATA CENTER"
	var altitude := to_local(player.global_position).y
	if altitude > 36:
		flight_time += delta
		_fly_scouts()
		halo.rotation.y += delta*.18
		return
	if altitude < -8:
		return
	elapsed += delta
	# Only answers on this floor launch a wave from the lift to the four towers.
	pulse_age = 0. if solved and not riding else minf(10.,pulse_age+delta)
	deck_material.set_shader_parameter("pulse_age",pulse_age)
	plasma.set_shader_parameter("pulse_age",pulse_age)
	cage.rotation.y = elapsed*.13
	for i in sleds.size():
		# Pause at each docking point before reversing.
		var board := sleds[i]
		board.get_child(1).rotation.z = elapsed*.54+i
		board.get_child(2).rotation.z = -elapsed*.87
		board.get_child(2).rotation.y = .34*sin(elapsed+i)
		# Switch axes only at the junction so the carriage never cuts a corner.
		var phase := fmod(elapsed*.24+i*.79,6.)
		var leg := int(phase)
		var start: Vector2 = ROUTE[leg]
		var point := start.lerp(ROUTE[(leg+1)%ROUTE.size()],smoothstep(.06,.94,phase-leg))
		board.position = Vector3(point.x,point.y,board.position.z)
	for i in satellites.size():
		var chip := satellites[i]
		var phase := fmod(elapsed*(.14+.012*(i%3))+i*.87,2.)
		chip.position.y = lerpf(19.,30.,smoothstep(.06,.94,abs(phase-1.)))
		chip.get_child(chip.get_child_count()-1).rotation.z = elapsed*(.64 if i%2 else -.86)+i

	_connect_arcs()

func _build_lift() -> void:
	field = get_node("../../../../MathField")
	var disk := CylinderMesh.new()
	disk.radial_segments = 96
	disk.top_radius = 5.95
	disk.bottom_radius = 5.95
	disk.height = .48
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/sigma_arena.gdshader")
	disk.material = surface
	platform.mesh = disk
	platform.visible = false
	add_child(platform)
	_track(platform,5.86,.13,MINT,1)
	platform.get_child(0).rotation.x = 0.
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y -= 95
	prompt.add_theme_constant_override("outline_size",6)
	prompt.modulate = MINT

func _level() -> int:
	if riding or not player.get("controls_enabled"):
		return -1
	var p := to_local(player.global_position)
	if absf(p.y-HEIGHT) < .35 and p.distance_to(DOCK) < 6.:
		return 2
	if Vector2(p.x,p.z).length() > 6.:
		return -1
	if absf(p.y+HEIGHT) < .35:
		return 0
	return 1 if absf(p.y) < .35 else -1

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var level := _level()
	var up: bool = event.keycode == KEY_E
	if (up and level in [0,1]) or (event.keycode == KEY_Q and level in [1,2]):
		get_viewport().set_input_as_handled()
		_ride(level,up)

func _ride(level: int, up: bool) -> void:
	# Keep the camera live while the platform owns player movement.
	riding = true
	field.set_process(false)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var arm: SpringArm3D = player.get_node("SpringArm3D")
	var mask := arm.collision_mask
	arm.collision_mask = 0
	platform.visible = true
	var start := to_local(player.global_position)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if level == 2 or (level == 1 and up):
		tween.tween_method(_upper_travel.bind(up,start),0.,1.,8.)
	else:
		tween.tween_method(_travel.bind(level,start),0.,1.,6.)
	await tween.finished
	platform.visible = false
	arm.collision_mask = mask
	player.set_physics_process(true)
	field.set_process(true)
	riding = false

func _upper_travel(t: float, up: bool, start: Vector3) -> void:
	# Slide beneath the reactor before rising. Reverse the same path on descent.
	var u := t if up else 1.-t
	var origin := Vector3.ZERO if up else DOCK
	var centre := Vector3(0,HEIGHT*smoothstep(.38,.93,u),DOCK.z*smoothstep(.11,.38,u))
	centre.y += .16*smoothstep(.06,.11,u)*(1.-smoothstep(.38,.48,u))
	chamber.set_shader_parameter("hatch",6.35*smoothstep(.4,.53,u)*(1.-smoothstep(.93,1.,u)))
	platform.position = centre-Vector3.UP*.22
	player.global_position = to_global(centre+Vector3.UP*.03+(start-origin)*(1.-smoothstep(0.,.07,t)))

func _travel(t: float, level: int, start: Vector3) -> void:
	# Align the gyroscopes before departure and close the hatch after docking.
	var open := smoothstep(0.,.14,t)*(1.-smoothstep(.86,1.,t))
	tower.lift_alignment = open
	deck_material.set_shader_parameter("hatch_radius",open*8.)
	var progress := smoothstep(.14,.86,t)
	var y := lerpf(-HEIGHT,0.,progress if level == 0 else 1.-progress)
	platform.position.y = y-.22
	var offset := start.lerp(Vector3.ZERO,smoothstep(0.,.14,t))
	offset.y = y+.03
	player.global_position = to_global(offset)



func _material(color: Color) -> Material:
	# Leave luminous inserts bright while giving the package and heat sinks a reflective finish.
	if color in POWER or color == MINT or color == GOLD or color == ICE or color == ROSE:
		return super._material(color)
	var metal := ShaderMaterial.new()
	metal.shader = preload("res://shaders/accelerator_metal.gdshader")
	metal.set_shader_parameter("substrate",Vector3(color.r,color.g,color.b))
	metal.set_shader_parameter("circuit_board",color == PCB)
	return metal

func _charged(shader: Shader, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("charge",Vector3(tint.r,tint.g,tint.b))
	return mat

func _pylon(tint: Color) -> void:
	var base := frame
	_solid(Vector3(0,6,0),Vector3(3.8,12,3.8))
	# Stepped octagonal foundation, stacked transformer windings and a floating crystal.
	for j in 20:
		var drum := CylinderMesh.new()
		drum.radial_segments = 8 if j < 4 else 16
		var radius := 2.45-j*.26 if j < 4 else 1.03+.23*cos(j*.8)
		drum.top_radius = radius*.86
		drum.bottom_radius = radius
		drum.height = .34
		drum.material = _material(tint if j in [1,5,9,13,17] else STEEL)
		var coil := MeshInstance3D.new()
		coil.mesh = drum
		coil.transform = base.translated_local(Vector3(0,.18+j*.49,0))
		coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(coil)
	_box(Vector3(0,5,0),Vector3(.85,10,.85),tint)
	for j in 6:
		frame = base*Transform3D(Basis(Vector3.UP,j*TAU/6.),Vector3.ZERO)
		# Split armour vanes flare out to cradle the emitter.
		_box(Vector3(1.51,4.7,0),Vector3(.38,8,.55),DARK)
		_box(Vector3(1.72,4.7,0),Vector3(.06,7.6,.16),tint)
		for k in 6:
			_box(Vector3(1.66,1.65+k*1.14,0),Vector3(.54,.56,.74),STEEL,-.24)
		_box(Vector3(1.94,9.5,0),Vector3(.52,2.5,.57),STEEL,-.38)
		_box(Vector3(2.19,10.22,0),Vector3(.19,2.8,.21),tint,-.23)
		_box(Vector3(2.25,11.43,0),Vector3(.36,1.85,.32),DARK,.18)
		_box(Vector3(2.1,12.4,0),Vector3(.15,.55,.16),tint,.18)
	frame = base
	var crown := Node3D.new()
	crown.transform = base.translated_local(Vector3(0,12,0))
	add_child(crown)
	for j in 2:
		_track(crown,1.45+j*.28,.075,tint,j)
		crown.get_child(j*2).rotation.x = .55+j*1.97
		var spike := CylinderMesh.new()
		spike.radial_segments = 6
		spike.height = 1.48
		spike.top_radius = 0. if j==0 else .86
		spike.bottom_radius = .86 if j==0 else 0.
		spike.material = _material(tint)
		var gem := MeshInstance3D.new()
		gem.mesh = spike
		gem.position.y = .74 if j==0 else -.74
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown.add_child(gem)
		var arc := MeshInstance3D.new()
		var ribbon := QuadMesh.new()
		var mat := _charged(preload("res://shaders/ion_arc.gdshader"),tint)
		mat.set_shader_parameter("seed",arcs.size()*2.13)
		ribbon.material = mat
		arc.mesh = ribbon
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arc)
		emitters.append(crown.position)
		arcs.append(arc)

func _connect_arcs() -> void:
	# Stretch each discharge between its crystal and the moving silicon die.
	for i in arcs.size():
		var target := to_local(sleds[i].to_global(Vector3(0,0,1.35)))
		var span := target-emitters[i]
		var normal := span.cross(Vector3.UP).normalized()
		var up := normal.cross(span).normalized()
		arcs[i].transform = Transform3D(Basis(span,up*5.,normal),emitters[i]+span*.5)
