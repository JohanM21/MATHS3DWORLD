extends Node3D
# Each rigid assembly shares one draw call, including its illuminated trims.
const INK := Color(.014,.02,.055)
const ALLOY := Color(.14,.21,.33)
const WHITE := Color(.62,.78,.92)
const CYAN := Color(.03,2.,3.)
const PINK := Color(3.,.03,.68)
const UV_LIGHT := Color(2.,.18,5.)
const ADS := [preload("res://assets/sigma_ads_tech.png"),preload("res://assets/sigma_ads_life.png"),preload("res://assets/sigma_ads.png")]
var hardware := ShaderMaterial.new()
var parts: Array[Transform3D] = []
var colors: Array[Color] = []
var tubes: Array[Transform3D] = []
var finishes: Array[Color] = []
var drones: Array[Node3D] = []
var stages: Array[MeshInstance3D] = []
var eyes: Array[MeshInstance3D] = []
var crowns: Array[MeshInstance3D] = []
var clock := 0.

func _ready() -> void:
	hardware.shader = preload("res://shaders/sigma_hardware.gdshader")
	for i in 4:
		var side := 1. if i%2 else -1.
		var front := i<2
		var bay := StaticBody3D.new()
		bay.position = Vector3(side*24,0,24) if front else Vector3(side*32,0,-13)
		bay.rotation.y = -side*(.83 if front else 1.17)
		add_child(bay)
		_scanner(bay,i)
		_drone(i)
	_process(0.)

func _scanner(bay: StaticBody3D,index: int) -> void:
	# Only the raised wafer cradle blocks movement. The crown floats overhead.
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 3.75
	shape.height = 3.4
	collider.shape = shape
	collider.position = Vector3(0,1.7,1)
	bay.add_child(collider)
	var hue := Color(.04,1.9,3.8) if index%2 else Color(.92,.17,3.8)
	var center := Vector3(0,8.35,1)
	var focus := Vector3(0,2.55,1)
	for j in 5:
		var root := Vector3(0,j*.22,1)
		_tube(root,root+Vector3.UP*.22,3.78-j*.34,INK if j%2==0 else hue)
	# Opposing prongs channel energy into the same stationary exposure spot.
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		var elbow := Vector3(side*4.85,5.25,.25)
		var emitter := Vector3(side*3.1,4.35,1)
		_blade(shell,elbow,emitter,.65)
		_tube(emitter,focus,.045,UV_LIGHT)
		# Swept, separated vanes form an open crescent around the lens.
		for j in 5:
			var base := Vector3(side*(2.2+.49*j),7.2-.45*j,.18-.45*j)
			var tip := Vector3(side*(3.25+j*1.25),14.7-j*1.56,-1.7-j*.57)
			_blade(shell,base,tip,1.02-j*.065)
			_blade(shell,base+Vector3(0,.1,1),tip+Vector3(side*.4,-.54,1),.29)
			_bend(center+Vector3(0,0,-1.4),Vector3(side*6,7.8,-3.2),base,.092,ALLOY)
		for j in 3:
			_bend(elbow,Vector3(side*(7.2+j*.64),8,-1),center+Vector3(0,0,-1.65),.054,hue if j==1 else INK)
		_blade(shell,Vector3(side*3.8,.4,.7),Vector3(side*5.7,4.6,.2),.73)
		_blade(shell,Vector3(side*3.6,.48,1.35),Vector3(side*4.32,3.62,2.2),.36)
		var claw := CollisionShape3D.new()
		var post := CapsuleShape3D.new()
		post.radius = .65
		post.height = 4.55
		claw.shape = post
		claw.position = Vector3(side*4.54,2.35,.61)
		claw.rotation.z = -side*.41
		bay.add_child(claw)
	for k in 16:
		var a := TAU*k/16.
		var dir := Vector3(sin(a),cos(a),0)
		_blade(shell,center+dir*1.85,center+dir*(3.12 if k%2 else 3.57)+Vector3.FORWARD*.88,.51)
	_tube(center,focus,.093,UV_LIGHT)
	_xeno_mesh(bay,shell.commit(),hue)
	var lens := SphereMesh.new()
	lens.radius = 1.
	lens.height = 2.
	var eye := _xeno_mesh(bay,lens,hue,true)
	eye.position = center
	eye.scale = Vector3(2.28,2.28,1.77)
	eyes.append(eye)
	# A rotating array of faceted needles focuses the central beam.
	var array := SurfaceTool.new()
	array.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := TAU*k/9.
		var radial := Vector3(sin(a),0,cos(a))
		_blade(array,radial*1.45,radial*.52-Vector3.UP*(1.85 if k%3==0 else 1.33),.31)
	var crown := _xeno_mesh(bay,array.commit(),hue)
	crown.position = Vector3(0,6.27,1)
	crowns.append(crown)
	_flush(bay)
	var wafer := ShaderMaterial.new()
	wafer.shader = preload("res://shaders/sigma_wafer.gdshader")
	var plate := _quad(bay,Vector3(0,2.55,1),Vector2(3.8,3.8),wafer)
	plate.rotation.x = -.99
	# The carrier and wafer translate together beneath the stationary column.
	for j in 48:
		var angle := TAU*j/48.
		var radial := Vector3(cos(angle),sin(angle),0)
		_part(radial*1.94+Vector3(0,0,-.12),Vector3(.19,.27,.25),ALLOY,angle)
		_part(radial*2.04+Vector3(0,0,-.12),Vector3(.035,.22,.11),CYAN if j%4 else INK,angle)
	_part(Vector3(0,0,-.27),Vector3(2.68,2.68,.37),INK)
	_part(Vector3(0,-.42,-.57),Vector3(1.7,.75,.9),ALLOY)
	_flush(plate)
	stages.append(plate)

func _xeno_mesh(parent: Node3D,mesh: Mesh,hue: Color,iris := false) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sigma_xeno.gdshader")
	mat.set_shader_parameter("plasma",Vector3(hue.r,hue.g,hue.b))
	mat.set_shader_parameter("iris",iris)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mat
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

func _blade(surface: SurfaceTool,start: Vector3,tip: Vector3,width: float) -> void:
	# A skewed octahedron with flat facets. All static vanes share one mesh.
	var axis := start.direction_to(tip)
	var right := axis.cross(Vector3.BACK).normalized()*width
	var depth := axis.cross(right)*.66
	var waist := start.lerp(tip,.32)
	var rim := [waist+right,waist+depth,waist-right,waist-depth]
	for i in 4:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i+1)%4]
		for peak: Vector3 in [start,tip]:
			var normal := (b-a).cross(peak-a).normalized()
			if peak==start:
				normal = -normal
			for point: Vector3 in [a,b,peak]:
				surface.set_normal(normal)
				surface.set_uv(Vector2(0. if point==a else (1. if point==b else .5),axis.dot(point-start)/start.distance_to(tip)))
				surface.add_vertex(point)

func _tube(a: Vector3,b: Vector3,r: float,color: Color) -> void:
	var basis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	tubes.append(Transform3D(basis.scaled_local(Vector3(r,a.distance_to(b),r)),(a+b)*.5))
	finishes.append(color)

func _bend(a: Vector3,control: Vector3,b: Vector3,r: float,color: Color) -> void:
	var last := a
	for j in range(1,9):
		var t := j/8.
		var end := a.lerp(control,t).lerp(control.lerp(b,t),t)
		var overlap := last.direction_to(end)*r*.15
		_tube(last-overlap,end+overlap,r,color)
		last = end

func _drone(i: int) -> void:
	var drone := Node3D.new()
	add_child(drone)
	drones.append(drone)
	var tint := CYAN if i%2==0 else PINK
	_part(Vector3.ZERO,Vector3(2.8,1.15,1.9),INK)
	_part(Vector3(0,.42,0),Vector3(2.43,.57,2.1),WHITE)
	_part(Vector3(0,1,0),Vector3(.1,1.2,.1),ALLOY)
	_part(Vector3(0,1.6,0),Vector3(.23,.18,.23),PINK)
	_part(Vector3(0,-.64,0),Vector3(1.2,.36,1.2),tint)
	for side: int in [-1,1]:
		_part(Vector3(side*1.9,.04,0),Vector3(2,.46,.54),ALLOY,.19*side)
		_part(Vector3(0,-.17,side*.97),Vector3(1.65,.21,.11),tint)
		# Ducted lift fans with inset turbine vanes.
		for k in 20:
			var a := TAU*k/20.
			var axis := Vector3(sin(a),0,cos(a))
			var hub := Vector3(side*3,.27,0)
			_part(hub+axis*1.12,Vector3(.38,.47,.21),ALLOY,0,a)
			_part(hub+axis*1.24,Vector3(.35,.12,.08),tint,0,a)
			_part(hub+axis*.57,Vector3(.12,.08,.91),WHITE,0,a+.27)
	_flush(drone)
	var ad := ShaderMaterial.new()
	ad.shader = preload("res://shaders/sigma_ad.gdshader")
	ad.set_shader_parameter("atlas",ADS[i%3])
	ad.set_shader_parameter("offset",float(i))
	_quad(drone,Vector3(0,-6.12,0),Vector2(12,10.66),ad)

func _process(delta: float) -> void:
	clock += delta
	for i in drones.size():
		var side := 1. if i%2 else -1.
		var t := clock*.47+i*1.65
		var drone := drones[i]
		drone.position = Vector3(side*(15.+1.8*sin(t)),(18. if i<2 else 23.)+sin(t*1.3), (12. if i<2 else -24.)+cos(t)*2.)
		drone.rotation.y = -side*.36+.13*sin(t*.71)
		eyes[i].rotation.y = .32*sin(t*1.6)
		crowns[i].rotation.y = t*1.72
		var stage := stages[i]
		stage.position.x = sin(t*1.6)*1.52
		(stage.material_override as ShaderMaterial).set_shader_parameter("stage",stage.position.x/1.9)

func _part(pos: Vector3,size: Vector3,color: Color,roll := 0.,yaw := 0.) -> void:
	var basis := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)
	parts.append(Transform3D(basis.scaled_local(size),pos))
	colors.append(color)

func _flush(parent: Node3D) -> void:
	_batch(parent,BoxMesh.new(),parts,colors)
	if tubes.is_empty():
		return
	var tube := CylinderMesh.new()
	tube.height = 1.
	tube.top_radius = 1.
	tube.bottom_radius = 1.
	tube.radial_segments = 16
	_batch(parent,tube,tubes,finishes)

func _batch(parent: Node3D,primitive: Mesh,transforms: Array[Transform3D],tints: Array[Color]) -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = primitive
	mesh.instance_count = transforms.size()
	for i in transforms.size():
		mesh.set_instance_transform(i,transforms[i])
		mesh.set_instance_custom_data(i,tints[i])
	var display := MultiMeshInstance3D.new()
	display.multimesh = mesh
	display.material_override = hardware
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	transforms.clear()
	tints.clear()

func _quad(parent: Node3D,pos: Vector3,size: Vector2,mat: Material) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	display.mesh = quad
	display.position = pos
	display.material_override = mat
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	return display
