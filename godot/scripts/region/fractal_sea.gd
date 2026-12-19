extends Node3D

# Only the entrance lives in world coordinates. Inside, move the fractal
# coordinates around the avatar so flight never runs into the map boundary.
var surface := SurfaceTool.new()
@onready var player = $"../../Player"
@onready var water = $"../BlackWater"
# Only create the flight renderer when this area survives dungeon selection.
@onready var view := SubViewport.new()
var field := ShaderMaterial.new()
@onready var screen := MeshInstance3D.new()
var blend := StandardMaterial3D.new()
var amount := 0.0
var world_mask: int
const FLIGHT_LAYER := 1 << 18
const SIDES := 8
var vertex_count := 0

func _ready() -> void:
	world_mask = player.camera.cull_mask
	for mesh in player.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= FLIGHT_LAYER
	player.spring_arm.rotation = Vector3(-0.15, PI, 0)
	player.avatar.rotation.y = 0
	# Web across the mouth, with the low ends dipping into the sea.
	# Each ring stores its pivot and local axis so the GPU can turn the
	# strands and their crossbars together without rebuilding the web.
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	surface.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for sign_x in [-1, 1]:
		var apex := Vector3(12 * sign_x, 14, 33)
		_web(Vector3(9 * sign_x, -1, 3), apex)
		_web(Vector3(23 * sign_x, -1, 24), apex)
		_web(apex, Vector3(-12 * sign_x, 20, 45))
	_web(Vector3(-12,14,33), Vector3(12,14,33))
	var web := MeshInstance3D.new()
	web.mesh = surface.commit()
	surface.clear()
	web.extra_cull_margin = 2.0
	var silk := ShaderMaterial.new()
	silk.shader = preload("res://shaders/fractal_dna.gdshader")
	web.material_override = silk
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(web)

	# Limit ray marching to a small buffer and switch it off outside the zone.
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var rect := ColorRect.new()
	field.shader = preload("res://shaders/fractal_flight.gdshader")
	rect.material = field
	view.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var quad := QuadMesh.new()
	quad.size = Vector2(50, 50)
	screen.mesh = quad
	screen.layers = 2 # excluded by the water mirror
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blend.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blend.disable_fog = true
	blend.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blend.render_priority = 100
	blend.albedo_texture = view.get_texture()
	screen.material_override = blend
	screen.visible = false
	player.camera.add_child(screen)
	screen.position.z = -8

func _physics_process(_delta: float) -> void:
	var pos: Vector3 = player.global_position
	if not player.flying and pos.z >= 260 and absf(pos.x) < 50 and absf(pos.y - 33) < 4:
		player.flying = true
		player.flight_depth = 0.0
		player.flight_offset = Vector3.ZERO
	elif player.flying and (player.flight_depth < -0.5 or Input.is_key_pressed(KEY_R)):
		player.flying = false
		player.global_position.z = 207.0 if Input.is_key_pressed(KEY_R) else 259.4
		player.velocity = Vector3.ZERO

func _process(_delta: float) -> void:
	var pos: Vector3 = player.global_position
	var on_sea := 1.0 - smoothstep(4, 12, absf(pos.y - 33))
	var fade := smoothstep(210, 260, pos.z) * (1.0 - smoothstep(50, 70, absf(pos.x))) * on_sea
	if player.flying:
		fade = 1.0
	if amount != fade:
		amount = fade
		water.water_material.set_shader_parameter("flight_fade", fade)
		screen.visible = fade > 0
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if fade > 0 else SubViewport.UPDATE_DISABLED
		blend.albedo_color.a = fade
		# Keep underground geometry out of the view when looking down.
		player.camera.cull_mask = FLIGHT_LAYER | 2 if fade >= 1 else world_mask
		water.get_node("WaterMirror").set_process(fade < 1)
	if fade <= 0:
		return
	var camera: Camera3D = player.camera
	var aspect := get_viewport().get_visible_rect().size.aspect()
	view.size = Vector2i(roundi(432 * aspect), 432)
	# Scale the quad to match the camera frustum exactly.
	screen.scale = Vector3(aspect, 1, 1) * (16 * tan(deg_to_rad(camera.fov * 0.5)) / 50)
	field.set_shader_parameter("lens", Vector2(aspect, 1) * tan(deg_to_rad(camera.fov * 0.5)))
	field.set_shader_parameter("orientation", camera.global_basis)
	var eye: Vector3 = camera.global_position - Vector3(0, 36, 254) + player.flight_offset
	field.set_shader_parameter("eye", eye * player.FLIGHT_SCALE)

# Parallel rings follow the bowed spine. Shrinking the orbit at the tips
# locks the anchors in place even where two spans turn in opposite directions.
func _web(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var radius := clampf(length * 0.026, 0.3, 1.7)
	var turns := maxi(2, roundi(length / (radius * 6.0)))
	var steps := turns * 24
	var u := a.direction_to(b).cross(Vector3.UP).normalized()
	var rate := 1.0 / 24.0 if a.x < 0 else -1.0 / 30.0
	var last_blue := -1
	var last_pink := -1
	for i in range(steps + 1):
		var t := float(i) / steps
		var mid := a.lerp(b, t) + Vector3.DOWN * length * 0.24 * t * (1.0 - t)
		var axis := (b - a + Vector3.DOWN * length * 0.24 * (1.0 - 2.0 * t)).normalized()
		var radial := u.rotated(axis, TAU * turns * t)
		var across := axis.cross(radial)
		var taper := smoothstep(0.0, 0.09, minf(t, 1.0 - t))
		var offset := radial * radius * taper
		surface.set_custom(0, Color(mid.x, mid.y, mid.z, rate))
		surface.set_custom(1, Color(axis.x, axis.y, axis.z, 0))
		var width := radius * 0.125 * (0.45 + 0.55 * taper)
		last_blue = _ring(mid + offset, radial, (across - axis * taper).normalized(),
			width, Color(0.045, 0.78, 1.0), last_blue)
		last_pink = _ring(mid - offset, radial, (across + axis * taper).normalized(),
			width, Color(1.0, 0.14, 0.54), last_pink)
		if i % 3 == 0 and taper > 0.25:
			var gold := Color(1.0, 0.64, 0.21)
			var start := _ring(mid - offset, axis, across, radius * 0.053, gold, -1)
			_ring(mid + offset, axis, across, radius * 0.053, gold, start)

# Indexed tube walls share the vertices of adjacent segments.
func _ring(center: Vector3, u: Vector3, v: Vector3, radius: float, tint: Color, previous: int) -> int:
	var first := vertex_count
	surface.set_color(tint)
	for j in range(SIDES):
		var angle := TAU * j / SIDES
		var normal := u * cos(angle) + v * sin(angle)
		surface.set_normal(normal)
		surface.add_vertex(center + normal * radius)
		vertex_count += 1
		if previous >= 0:
			var k := (j + 1) % SIDES
			for index in [previous + j, first + j, first + k, previous + j, first + k, previous + k]:
				surface.add_index(index)
	return first

