extends StaticBody3D
## Local +X follows the climb. One MultiMesh per finish keeps the ribs inexpensive.
const TOP := Vector3(24, 12, 0)
const LENGTH := 48.0
const SLOPE := 0.463647609
const METAL := 0
const SILVER := 1
const CYAN := 2
const VIOLET := 3
const LED := 4
var batches := [[], [], [], [], []]

func _ready() -> void:
	_stairs()
	_gallery()
	_flush()

func _part(finish: int, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	batches[finish].append(Transform3D(basis * Basis.from_scale(size), center))

func _solid(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.transform = Transform3D(basis, center)
	add_child(collider)

func _stairs() -> void:
	# A smooth ramp clears the old parapet without cutting the temple mesh.
	var tilt := Basis(Vector3.BACK, SLOPE)
	var span := TOP.length()
	_solid(TOP * 0.5 - tilt.y * 0.15, Vector3(span, 0.3, 5.6), tilt)
	for i in 60:
		var step := Vector3(i * 0.4 + 0.2, i * 0.2 + 0.1, 0)
		_part(METAL, step - Vector3.UP * 0.15, Vector3(0.4, 0.3, 5.6))
		_part(SILVER, step + Vector3(-0.18, -0.02, 0), Vector3(0.045, 0.04, 5.6))
		for side: int in [-1, 1]:
			_part(CYAN if side < 0 else VIOLET, step + Vector3(-0.204, -0.06, side * 2.1), Vector3(0.012, 0.035, 0.84))
	for side: int in [-1, 1]:
		var rail := TOP * 0.5 + Vector3.BACK * (2.76 * side)
		_solid(rail + Vector3.UP, Vector3(span, 2.4, 0.16), tilt)
		_part(METAL, rail - Vector3.UP * 0.16, Vector3(span, 0.54, 0.23), tilt)
		_part(SILVER, rail + Vector3.UP, Vector3(span, 0.1, 0.14), tilt)
		_part(CYAN if side < 0 else VIOLET, rail + Vector3.UP * 0.9, Vector3(span, 0.05, 0.09), tilt)
		for j in 11:
			_part(METAL, rail + TOP * (j * 0.1 - 0.5) + Vector3.UP * 0.48, Vector3(0.13, 1, 0.13))

func _panel(mesh: Mesh, center: Vector3, shader: Shader) -> void:
	var panel := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	panel.material_override = mat
	panel.mesh = mesh
	panel.position = center
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)

func _gallery() -> void:
	var mid := TOP + Vector3.RIGHT * LENGTH * 0.5
	var deck := BoxMesh.new()
	deck.size = Vector3(LENGTH, 0.32, 6.4)
	_panel(deck, mid - Vector3.UP * 0.16, preload("res://shaders/gallery_deck.gdshader"))
	_solid(mid - Vector3.UP * 0.16, deck.size)
	# A single skin avoids overlapping transparent panes at the joints.
	var shell := CylinderMesh.new()
	shell.top_radius = 4.5
	shell.bottom_radius = 4.5
	shell.height = LENGTH
	shell.cap_top = false
	shell.cap_bottom = false
	shell.radial_segments = 80
	_panel(shell, mid + Vector3.UP * 3, preload("res://shaders/gallery_glass.gdshader"))
	get_child(-1).rotation.z = PI / 2
	for side: int in [-1, 1]:
		var edge := mid + Vector3.BACK * (side * 3.08)
		# Reuse the LED batch for the handrail and twin overhead light guides.
		_part(LED, edge + Vector3.UP * 0.94, Vector3(LENGTH, 0.032, 0.075))
		for h in [5.4, 5.58]:
			var radius := sqrt(4.32 * 4.32 - (h - 3.0) * (h - 3.0))
			var guide := mid + Vector3(0, h, side * radius)
			_part(METAL, guide + Vector3(0, 0.04, side * 0.04), Vector3(LENGTH, 0.09, 0.09))
			_part(LED, guide, Vector3(LENGTH, 0.045, 0.045))
		_solid(edge + Vector3.UP * 1.5, Vector3(LENGTH, 3.2, 0.2))
		_part(METAL, edge, Vector3(LENGTH, 0.52, 0.48))
		_part(LED, edge + Vector3.UP * 0.27, Vector3(LENGTH, 0.025, 0.09))
		_part(SILVER, edge + Vector3.UP, Vector3(LENGTH, 0.07, 0.09))
		for j in 48:
			_part(LED, edge + Vector3(j - 23.5, 0.012, -side * 0.52), Vector3(0.65, 0.02, 0.1))
		for j in 17:
			_part(METAL, edge + Vector3(j * 3 - 24, 0.6, 0), Vector3(0.1, 0.8, 0.12))
	for j in 9:
		_ring(TOP + Vector3(j * 6, 3, 0), j % 4 == 0)
	# The trefoil now marks the balcony beyond the upper lift doors.
	var end := _shaft(TOP + Vector3.RIGHT * LENGTH)
	_solid(end + Vector3.UP * 1.5, Vector3(0.2, 3.2, 6))
	_part(METAL, end + Vector3.UP, Vector3(0.14, 0.12, 6.2))
	_part(CYAN, end + Vector3.UP * 0.92, Vector3(0.06, 0.04, 6.2))
	for i in 192:
		var a := _knot(TAU * i / 192)
		var b := _knot(TAU * (i + 1) / 192)
		var axis := Basis.looking_at(b - a, Vector3.RIGHT)
		var center := end + Vector3(12, 3, 0) + (a + b) * 0.5
		_part(SILVER, center, Vector3(0.32, 0.32, a.distance_to(b) + 0.04), axis)
		_part(CYAN if i < 96 else VIOLET, center - axis.y * 0.165, Vector3(0.12, 0.03, a.distance_to(b) + 0.02), axis)

func _shaft(entry: Vector3) -> Vector3:
	const Lift = preload("res://scripts/region/geometry_lift.gd")
	var base := entry + Vector3.RIGHT * 4
	var lift := Lift.new()
	lift.name = "PrismLift"
	lift.position = base
	add_child(lift)
	# Four glass walls leave only the two station openings clear.
	var height := Lift.RISE + 7.0
	for side: int in [-1,1]:
		var color := CYAN if side < 0 else VIOLET
		var wall := BoxMesh.new()
		wall.size = Vector3(8.2,height,0.015)
		_panel(wall,base + Vector3(0,height/2,side*3.16),preload("res://shaders/lift_glass.gdshader"))
		var face := BoxMesh.new()
		face.size = Vector3(0.015,Lift.RISE,6.32)
		_panel(face,base + Vector3(side*4.1,Lift.RISE/2 + (7 if side < 0 else 0),0),preload("res://shaders/gallery_glass.gdshader"))
		for x in [-4.02,4.02]:
			var column := base + Vector3(x,height/2,side*3.15)
			_part(METAL,column,Vector3(0.48,height,0.44))
			_part(color,column + Vector3(-signf(x)*0.245,0,-side*0.14),Vector3(0.045,height,0.1))
		for j in 10:
			var band := base + Vector3.UP * (j*6+0.1)
			_part(METAL,band + Vector3.BACK*side*3.2,Vector3(8.4,0.32,0.22))
			_part(color,band + Vector3.BACK*side*3.08,Vector3(7.7,0.055,0.04))
			if (side < 0 and j >= 1) or (side > 0 and j != 8):
				_part(METAL,band + Vector3.RIGHT*side*4.16,Vector3(0.2,0.32,6.4))
				_part(color,band + Vector3.RIGHT*side*4.04,Vector3(0.04,0.055,6))
			# Stacked upward chevrons on the transparent side walls.
			for k in 3:
				for half: int in [-1,1]:
					_part(color,band + Vector3(half*0.56,2.4+k*0.46,side*3.1),Vector3(1.3,0.09,0.05),Basis(Vector3.BACK,-half*0.52))
	var exit := base + Vector3(8,Lift.RISE,0)
	_part(METAL,exit - Vector3.UP*0.2,Vector3(8,0.4,6))
	_solid(exit - Vector3.UP*0.2,Vector3(8,0.4,6))
	for side: int in [-1,1]:
		var rail := exit + Vector3.BACK*side*2.96
		_solid(rail + Vector3.UP*1.5,Vector3(8,3.2,0.12))
		_part(METAL,rail + Vector3.UP,Vector3(8,0.12,0.12))
		_part(CYAN if side < 0 else VIOLET,rail + Vector3.UP*0.92,Vector3(8,0.04,0.07))
		for j in 5:
			_part(SILVER,rail + Vector3(j*2-4,0.5,0),Vector3(0.08,1,0.08))
	return exit + Vector3.RIGHT*4

func _knot(t: float) -> Vector3:
	return Vector3(sin(3*t), cos(t) - 2*cos(2*t), sin(t) + 2*sin(2*t)) * 1.7

func _ring(center: Vector3, major: bool) -> void:
	for i in 64:
		var axis := Basis(Vector3.RIGHT, TAU * i / 64)
		var width := 0.64 if major else 0.18
		_part(METAL, center + axis.y * 4.5, Vector3(width, 0.25, 0.45), axis)
		_part(SILVER, center + axis.y * 4.38, Vector3(width * 0.77, 0.035, 0.432), axis)
		if i % 8 != 0:
			_part(LED, center + axis.y * 4.35, Vector3(width * 0.48, 0.04, 0.43), axis)
		elif major:
			_part(SILVER, center + axis.y * 4.49, Vector3(0.88, 0.45, 0.4), axis)

func _flush() -> void:
	var palette := [Color("252743"), Color("a6bcdc"), Color("34eeff"), Color("bd64ff"), Color.WHITE]
	for i in batches.size():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = palette[i]
		mat.metallic = 0.62
		mat.roughness = 0.28
		if i == CYAN or i == VIOLET:
			mat.emission_enabled = true
			mat.emission = palette[i]
			mat.emission_energy_multiplier = 3.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.use_custom_data = i == LED
		mm.instance_count = batches[i].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j, batches[i][j])
			if i == LED:
				var p: Vector3 = batches[i][j].origin - TOP
				mm.set_instance_custom_data(j, Color(p.x, float(p.z > 0), p.y))
		var part := MultiMeshInstance3D.new()
		part.multimesh = mm
		if i == LED:
			var led := ShaderMaterial.new()
			led.shader = preload("res://shaders/gallery_led.gdshader")
			part.material_override = led
		else:
			part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	batches.clear()
