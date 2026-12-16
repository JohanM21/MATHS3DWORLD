extends StaticBody3D

# Each cell owns its mesh batch so distant rooms can be culled independently.
const START := Vector2i(0, 2)
const CORE := Vector2i(2, 2)
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ICE := Color("29edff")
const PINK := Color("ff369f")
const GOLD := Color("ffb532")
const STEEL := Color("8294ce")
var material := ShaderMaterial.new()
var boxes: Array[Transform3D] = []
var inks: Array[Color] = []
var parents := {START: Vector2i(-1, 2)}
var rng := RandomNumberGenerator.new()
var exhibits: Array[MeshInstance3D] = []
var mirror_cube := BoxMesh.new()
var shells: Array[MeshInstance3D] = []
var collectors: ArrayMesh
var drive_ring: ArrayMesh
var rotors: Array[MultiMeshInstance3D] = []
var spin_axes: Array[Vector3] = []
var board := QuadMesh.new()
var portrait := QuadMesh.new()

func _ready() -> void:
	board.size = Vector2(5.5,5.5)
	var pcb := ShaderMaterial.new()
	pcb.shader = preload("res://shaders/processor.gdshader")
	board.material = pcb
	portrait.size = Vector2(3.2,6.4)
	var projection := ShaderMaterial.new()
	projection.shader = preload("res://shaders/relay_idol.gdshader")
	projection.set_shader_parameter("portraits",preload("res://assets/relay_duo.png"))
	portrait.material = projection
	material.shader = preload("res://shaders/hypermaze.gdshader")
	rng.seed = 419
	# One shared mesh and shader for all 24 displays.
	mirror_cube.size = Vector3.ONE * 8.4
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/infinity_cube.gdshader")
	glass.set_shader_parameter("side_length",mirror_cube.size.x)
	mirror_cube.material = glass
	collectors = _shell_mesh(false)
	drive_ring = _shell_mesh(true)
	_carve(START)
	for cell: Vector2i in parents:
		var offset := cell - START
		var p := Vector3(offset.x, 0, offset.y) * 36
		_room(cell, p)
	_skyline()

# A fixed spanning tree gives every room exactly one way home.
func _carve(cell: Vector2i) -> void:
	var choices := DIRS.duplicate()
	while not choices.is_empty():
		var next: Vector2i = cell + choices.pop_at(rng.randi_range(0, choices.size()-1))
		if Rect2i(0, 0, 5, 5).has_point(next) and not parents.has(next):
			parents[next] = cell
			_carve(next)

func _room(cell: Vector2i, p: Vector3) -> void:
	var ink: Color = [ICE, PINK, Color("a374ff"), Color("30ffbe"), Color("ff634e")][cell.y]
	if cell == CORE:
		ink = GOLD
	# START's parent points back to the lift, so the first show faces arrivals.
	if cell == START or cell == CORE:
		var stage := preload("res://scripts/region/dance_stage.gd").new()
		stage.name = "LiftStage" if cell == START else "DanceStage"
		stage.position = p
		# Face the bridge the player arrives from.
		var approach: Vector2i = parents[cell] - cell
		stage.rotation.y = atan2(approach.x,approach.y)
		add_child(stage)
	_box(p + Vector3.DOWN * 0.6, Vector3(24,1.2,24), ink, 1, true)
	var hub := p + Vector3.UP * 12
	# The shell turns above the route, clear of the tallest jump and the door fins.
	if cell != START:
		hub.y += 2.0
		_install_shell(hub, ink, cell.x*1.7 + cell.y)
	for i in 4:
		var neighbor: Vector2i = cell + DIRS[i]
		# Outer windows reveal the machinery from eye level.
		var panorama := not parents.has(neighbor) and not (cell == START and i == 2)
		var home: bool = parents[cell] == neighbor
		var open: bool = home or parents.get(neighbor) == cell
		var rot := Basis(Vector3.UP, -PI*i/2)
		var edge := p + rot.x*12
		# Cantilevered housings frame the view without narrowing the door.
		for side: int in [-1,1]:
			var mount := edge + rot.z*side*6.6 - rot.x*0.68
			var tilt := rot * Basis(Vector3.RIGHT,side*0.56)
			_box(mount+Vector3.UP*9,Vector3(1.7,7,1.3),ink,3,false,tilt)
			_box(mount+Vector3.UP*9-rot.x*0.88,Vector3(0.06,5.9,0.12),ink,2,false,tilt)
			for j in 5:
				var vent := edge + rot.z*side*(7.6+j*0.77) - rot.x*0.34 + Vector3.UP*1.14
				_box(vent,Vector3(0.16,1.65,0.48),ink,3,false,tilt)
		# Low parapets leave a panoramic window between the structural fins.
		for s: int in [-1,1]:
			var wing := edge + rot.z*s*7.5
			_box(wing + Vector3.UP*1.1, Vector3(0.6,2.2,9), ink, 1, true, rot)
			_box(wing + Vector3.UP*2.22, Vector3(0.64,0.06,9), ink, 2, false, rot)
			for j in range(0 if panorama else 3):
				var fin := edge + rot.z*s*(3.45+j*0.94)
				var height := 13.0 - j*1.8
				_box(fin + Vector3.UP*height/2, Vector3(1.1,height,0.76), ink, 1, false, rot)
				_box(fin + Vector3.UP*height/2 - rot.x*0.56, Vector3(0.04,height-1,0.1), ink, 2, false, rot)
			_box(p + rot.x*9 + rot.z*s*5 + Vector3.UP*0.02, Vector3(6,0.035,0.09), ink, 2, false, rot)
		if not open:
			if panorama:
				_barrier(edge+Vector3.UP*1.5,Vector3(0.35,3,6),rot)
				_box(edge+Vector3.UP*0.52,Vector3(0.48,1.04,6),ink,3,false,rot)
				_box(edge+Vector3.UP*1.06,Vector3(0.5,0.055,6),ink,2,false,rot)
				continue
			_box(edge + Vector3.UP*6, Vector3(0.8,12,6), ink, 1, true, rot)
			# Opposing walls show different performers.
			_processor(edge,rot,ink,cell.x*5+cell.y+(i >> 1))
			continue
		# Reserve amber for the return route even in the golden core.
		var accent := GOLD if home else (ICE if cell == CORE else ink)
		_box(edge + Vector3.UP*7, Vector3(1,1,6.4), STEEL, 0, false, rot)
		_sign(edge - rot.x*0.53 + Vector3.UP*7, rot, "LIFT" if home else _id(neighbor), accent)
		for j in 3:
			for s: int in [-1,1]:
				var tip := p + rot.x*(7+j*1.25) + Vector3.UP*0.035
				_line(tip, tip - rot.x*0.62 + rot.z*s*0.85, accent, 0.065)
		if home:
			continue
		var bridge := edge + rot.x*6
		_box(bridge - Vector3.UP*0.3, Vector3(12,0.6,6), ink, 1, true, rot)
		for s: int in [-1,1]:
			var rail := bridge + rot.z*s*2.92
			_barrier(rail + Vector3.UP*1.5, Vector3(12,3,0.16), rot)
			for h in [0.07,1.1]:
				_box(rail + Vector3.UP*h, Vector3(12,0.08,0.14), ink, 2, false, rot)
			for j in 7:
				_box(rail + rot.x*(j*2-6) + Vector3.UP*0.55, Vector3(0.12,1.1,0.14), STEEL, 0, false, rot)
	_batch(p)
	if cell != START:
		# Keep the lift trefoil and leave the floor clear under the exhibits.
		var exhibit := MeshInstance3D.new()
		exhibit.mesh = mirror_cube
		exhibit.position = hub
		exhibit.rotation = Vector3(0.17,cell.x*0.7+cell.y,0.12)
		exhibit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(exhibit)
		exhibits.append(exhibit)

# Use the existing room batch for the raised socket, clamps and projector rails.
func _processor(edge: Vector3, rot: Basis, ink: Color, channel: int) -> void:
	var center := edge - rot.x*0.42 + Vector3.UP*3.0
	var face := rot * Basis(Vector3.UP,-PI/2)
	_display(board,center,face,channel,ink)
	for i in 4:
		var axis := rot * Basis(Vector3.RIGHT,i*PI/2)
		_box(center+axis.y*2.8,Vector3(0.16,0.09,5.67),STEEL,3,false,axis)
		_box(center+axis.y*0.74-rot.x*0.07,Vector3(0.19,0.073,1.48),STEEL,0,false,axis)
		for j in 6:
			var cap := center+axis.y*2.07+axis.z*(1.34+j*0.21)
			_box(cap,Vector3(0.22,0.54,0.16),STEEL,3,false,axis)
			_box(cap-rot.x*0.12,Vector3(0.025,0.32,0.07),ink,2,false,axis)
	var base := center+Vector3.UP*2.96-rot.x*0.18
	_box(base,Vector3(0.54,0.19,4.4),STEEL,3,false,rot)
	_box(base-rot.x*0.28,Vector3(0.03,0.055,3.55),ICE,2,false,rot)
	_display(portrait,base+Vector3.UP*3.02-rot.x*0.29,face,channel,ink)
	for side: int in [-1,1]:
		for j in 11:
			var tick := base+rot.z*side*2.1+Vector3.UP*(0.6+j*0.44)
			_box(tick,Vector3(0.06,0.045,0.4 if j%5==0 else 0.13),ink,2,false,rot)

# Only the phase and circuit colour vary between instances.
func _display(mesh: QuadMesh, pos: Vector3, face: Basis, channel: int, ink: Color) -> void:
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.transform = Transform3D(face,pos)
	panel.visibility_range_end = 48
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.set_instance_shader_parameter("phase",float(channel))
	if mesh == board:
		panel.set_instance_shader_parameter("tint",ink)
	add_child(panel)

func _id(cell: Vector2i) -> String:
	return "CORE" if cell == CORE else "%s  /  %02d" % [char(65+cell.y), cell.x+1]

func _sign(p: Vector3, rot: Basis, title: String, ink: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 84
	label.pixel_size = 0.008
	label.modulate = ink * Color(3,3,3,1)
	label.transform = Transform3D(rot * Basis(Vector3.UP,-PI/2),p)
	label.visibility_range_end = 48
	add_child(label)

# The machinery sits outside the playable footprint. Local Z faces the maze.
func _skyline() -> void:
	_iris(Vector3(212,39,0), Basis(Vector3.UP,-PI/2), 61.0, Color("ff246a"))
	_iris(Vector3(44,29,-137), Basis(Vector3.UP,0.24), 42.0, ICE)
	_iris(Vector3(96,34,142), Basis(Vector3.UP,PI+0.21), 49.0, Color("af58ff"))
	# Hanging power looms run along the two outer edges without crossing the lift.
	for side: int in [-1,1]:
		var ink := PINK if side == 1 else ICE
		for i in 6:
			var anchor := Vector3(i*33-10,32+14*sin(i*2.4),side*103)
			_spindle(anchor, ink, 0.65+0.4*cos(i*2.4))
			if i > 0:
				var previous := Vector3((i-1)*33-10,32+14*sin((i-1)*2.4),side*103)
				_loom(previous,anchor,ink)
		_batch(Vector3(72,20,side*103))

func _iris(p: Vector3, frame: Basis, r: float, ink: Color) -> void:
	# Separate stationary yoke, geared rotor and optical disc. One transform
	# animates the whole rotor instead of updating hundreds of instances.
	for i in 96:
		var b := frame * Basis(Vector3.BACK,TAU*i/96)
		var rim := p + b.y*r
		_box(rim,Vector3(0.067,0.105,0.16)*r,ink,3,false,b)
		_box(rim+b.z*r*0.082,Vector3(0.062,0.012,0.008)*r,ink,2,false,b)
		if i%4 == 0:
			var reach := 0.19 if i%12 else 0.37
			_box(rim+b.y*r*reach/2,Vector3(0.088,reach,0.22)*r,ink,3,false,b)
			_box(rim+b.z*r*0.112+b.y*r*reach/2,Vector3(0.013,reach*0.8,0.01)*r,ICE,2,false,b)
		if i%12 < 9:
			_box(p+b.y*r*1.14-b.z*r*0.13,Vector3(0.076,0.023,0.035)*r,ink,2,false,b)
	_batch(p)
	for i in 48:
		var b := frame * Basis(Vector3.BACK,TAU*i/48)
		var blade := b * Basis(Vector3.BACK,0.42)
		var center := p+b.y*r*0.7
		_box(center,Vector3(0.092,0.44,0.082)*r,ink,3,false,blade)
		_box(center+blade.x*r*0.027+b.z*r*0.044,Vector3(0.008,0.32,0.008)*r,ink,2,false,blade)
		_box(p+b.y*r*0.465+b.z*r*0.06,Vector3(0.057,0.028,0.03)*r,ink,2,false,b)
	var rotor := _batch(p)
	rotors.append(rotor)
	spin_axes.append(frame.z)
	var lens := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE*r*1.1
	lens.mesh = disc
	var optics := ShaderMaterial.new()
	optics.shader = preload("res://shaders/iris_lens.gdshader")
	optics.set_shader_parameter("tint",ink)
	lens.material_override = optics
	lens.transform = Transform3D(frame,p-frame.z*r*0.07)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)

func _spindle(p: Vector3, ink: Color, scale_factor: float) -> void:
	# Asymmetric suspended capacitor banks with long needle contacts.
	for i in 8:
		var b := Basis(Vector3.UP,TAU*i/8)
		var h := (28.0+12.0*sin(i*4.3))*scale_factor
		var fin := p+b.z*3.8+Vector3.UP*(i%3)*1.5
		_box(fin,Vector3(2.8,h,2.4),ink,3,false,b)
		_box(fin+b.z*1.23,Vector3(0.18,h*0.78,0.09),ink,2,false,b)
		_box(fin-Vector3.UP*h*0.7,Vector3(0.28,h*0.55,0.28),STEEL,0,false,b)
		for y in [-3,3]:
			_box(p+b.z*5.2+Vector3.UP*y,Vector3(4.35,0.52,0.52),ink,2,false,b)

func _loom(a: Vector3, b: Vector3, ink: Color) -> void:
	for strand in 4:
		var last := a
		for j in range(1,13):
			var t := j/12.0
			var point := a.lerp(b,t)+Vector3(0,-12-strand*2,strand)*4*t*(1-t)
			var delta := point-last
			var width := 0.13 if strand == 2 else 0.42
			_box((point+last)/2,Vector3(width,width,delta.length()+0.1),ink,2 if strand == 2 else 3,false,Basis.looking_at(delta))
			last = point

func _line(a: Vector3, b: Vector3, ink: Color, width: float) -> void:
	_box((a+b)/2, Vector3(width,width,a.distance_to(b)), ink, 2, false, Basis.looking_at(b-a))

func _box(p: Vector3, size: Vector3, ink: Color, style: int, solid := false, rot := Basis.IDENTITY) -> void:
	boxes.append(Transform3D(rot * Basis.from_scale(size),p))
	inks.append(Color(ink.srgb_to_linear(), float(style)))
	if solid:
		_barrier(p,size,rot)

func _barrier(p: Vector3, size: Vector3, rot: Basis) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(rot,p)
	add_child(collider)

func _batch(origin: Vector3) -> MultiMeshInstance3D:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = boxes.size()
	for i in boxes.size():
		var t := boxes[i]
		t.origin -= origin
		mesh.set_instance_transform(i,t)
		mesh.set_instance_custom_data(i,inks[i])
	var node := MultiMeshInstance3D.new()
	node.position = origin
	node.multimesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	boxes.clear()
	inks.clear()
	return node

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	for i in rotors.size():
		rotors[i].rotate(spin_axes[i], _delta*(0.047 if i == 0 else -0.085))
	# Rotate around each fixed centre, independent of the player's camera.
	for exhibit in exhibits:
		exhibit.rotate_y(_delta*0.23)
	for i in shells.size():
		shells[i].rotate_object_local(Vector3.UP, _delta*(-0.12 if i%2 == 0 else 0.19))

func _install_shell(hub: Vector3, ink: Color, phase: float) -> void:
	for outer in [false,true]:
		var node := MeshInstance3D.new()
		node.mesh = drive_ring if outer else collectors
		node.position = hub
		node.basis = Basis(Vector3.BACK, -0.92 if outer else 0.36) * Basis(Vector3.UP,phase)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_instance_shader_parameter("accent",ink.srgb_to_linear())
		add_child(node)
		shells.append(node)

# Both spherical layers are built once. The cube's farthest corner is at 7.28 m.
func _shell_mesh(outer: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if outer:
		for i in 24:
			var a := TAU*i/24
			_patch(st,9.25,a,0.26,0,0.054,1)
			_patch(st,9.02,a,0.26,0,0.054,1)
			for sign_y: int in [-1,1]:
				# Close the two rails with annular metal flanges.
				_patch(st,9.135,a,0.26,sign_y*0.027,0.0,1)
			if i%3 == 0:
				_patch(st,9.39,a,0.18,0,0.102,0)
	else:
		for side: int in [-1,1]:
			for i in 12:
				var a := TAU*i/12 + side*0.11
				_patch(st,8.35,a,0.517,side*0.26,0.032,1)
				if i%3 != 0:
					_patch(st,8.47,a,0.49,side*0.405,0.235,0)
				_patch(st,8.28,a,0.515,side*1.05,0.045,1)
				if i%2 == 0:
					_patch(st,8.36,a,0.073,side*0.66,0.75,1)
					_patch(st,8.45,a-0.08,0.62,side*1.21,0.245,0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/dyson.gdshader")
	st.set_material(mat)
	st.index()
	return st.commit()

# Tessellate in longitude and latitude so even the wide plates follow the sphere.
func _patch(st: SurfaceTool, radius: float, angle: float, arc: float, lat: float, span: float, rail: int) -> void:
	var nx := ceili(arc*7)
	var ny := maxi(1,ceili(span*7))
	st.set_color(Color(rail,0,0))
	for x in nx:
		for y in ny:
			for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var uv: Vector2 = (Vector2(x,y)+corner)/Vector2(nx,ny)
				var a := angle + arc*uv.x
				var b := lat + span*(uv.y-0.5)
				var n := Vector3(cos(b)*cos(a),sin(b),cos(b)*sin(a))
				st.set_uv(Vector2(uv.y,uv.x) if arc < span else uv)
				if span == 0.0:
					st.set_normal(Vector3.UP*signf(lat))
					st.add_vertex(n*(radius+(uv.y-0.5)*0.23))
				else:
					st.set_normal(n)
					st.add_vertex(n*radius)
