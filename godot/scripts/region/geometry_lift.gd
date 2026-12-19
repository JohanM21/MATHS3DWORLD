extends AnimatableBody3D
## The player rides this physics body through move_and_slide, including on descent.
const RISE := 48.0
const DURATION := 9.0
var player: CharacterBody3D
var dock: Vector3
var elapsed := 0.0
var moving := false
var upstairs := false
var armed := true
var deck := ShaderMaterial.new()
var readout := Label3D.new()
var doors: Array[CollisionShape3D] = []

func _ready() -> void:
	dock = position
	player = get_tree().root.find_child("Player", true, false) as CharacterBody3D
	_box(Vector3(0,-0.23,0), Vector3(8,0.46,6))
	deck.shader = preload("res://shaders/geometry_lift.gdshader")
	_mesh(self, Vector3(0,-0.23,0), Vector3(8,0.46,6), deck)
	for side: int in [-1,1]:
		var color := Color("19eaff") if side < 0 else Color("ff319e")
		var neon := StandardMaterial3D.new()
		neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		neon.albedo_color = color * 2.0
		_box(Vector3(0,1.6,side*3.0), Vector3(8,3.4,0.14))
		for y in [0.14,1.0]:
			_mesh(self, Vector3(0,y,side*2.96),Vector3(8,0.05,0.075),neon)
		for x in [-3.88,0,3.88]:
			_mesh(self, Vector3(x,0.52,side*2.96),Vector3(0.07,1,0.07),neon)
		# The two light bars travel with their collision gate.
		var door := _box(Vector3(side*4,1.6,0),Vector3(0.12,3.4,6))
		doors.append(door)
		for y in [-0.67,-0.52]:
			_mesh(door,Vector3(0,y,0),Vector3(0.065,0.037,6),neon)
	readout.pixel_size = 0.006
	readout.font_size = 56
	readout.outline_size = 9
	readout.modulate = Color("9fffff")
	readout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(readout)
	_docked()

func _box(center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = center
	add_child(shape_node)
	return shape_node

func _mesh(holder: Node3D, center: Vector3, size: Vector3, mat: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = center
	holder.add_child(part)

func park(at_top: bool) -> void:
	moving = false
	armed = true
	upstairs = at_top
	position = dock + Vector3.UP * (RISE if upstairs else 0.)
	deck.set_shader_parameter("progress",1. if upstairs else 0.)
	_docked()

func _docked() -> void:
	for i in 2:
		var open := (i == 1) == upstairs
		doors[i].disabled = open
		doors[i].visible = not open
	readout.position = Vector3(-3.92 if upstairs else 3.92,2.35,0)
	readout.text = "▼  RETURN   [E]" if upstairs else "▲  ASCEND   48 M"
	deck.set_shader_parameter("direction", -1.0 if upstairs else 1.0)

func _aboard() -> bool:
	if not is_instance_valid(player):
		return false
	var p := to_local(player.global_position)
	return absf(p.x) < 3.15 and absf(p.z) < 3 and absf(p.y) < 0.2 and player.is_on_floor()

func _unhandled_key_input(event: InputEvent) -> void:
	if not moving and event.pressed and not event.echo and event.keycode == KEY_E and _aboard():
		_depart()

func _depart() -> void:
	moving = true
	armed = false
	elapsed = 0.0
	for door in doors:
		door.disabled = false
		door.visible = true

func _physics_process(delta: float) -> void:
	if not moving:
		if not is_instance_valid(player):
			return
		# Re-arm only after stepping onto the balcony or back into the tunnel.
		if absf(to_local(player.global_position).x) > 4.35:
			armed = true
		if armed and _aboard():
			_depart()
		return
	elapsed = minf(DURATION, elapsed + delta)
	var t := smoothstep(0.0, DURATION, elapsed)
	var fraction := 1.0 - t if upstairs else t
	position = dock + Vector3.UP * RISE * fraction
	deck.set_shader_parameter("progress", fraction)
	readout.text = "%s   %02d M" % ["▼" if upstairs else "▲", roundi(RISE * fraction)]
	if elapsed >= DURATION:
		moving = false
		upstairs = not upstairs
		_docked()
