extends Node3D

const SITE := Vector3(-2560, 54, -3440)
const SIZE := 1.5

func _ready() -> void:
	position = SITE
	scale = Vector3.ONE * SIZE
	var model := preload("res://assets/models/vale/watchtower.glb").instantiate()
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/vale_watchtower_stone.gdshader")
	model.get_child(0).material_override = stone
	add_child(model)

	# The buried footing and three separate pylons leave walkable gaps between them.
	var vale := get_parent()
	# Sunvale owns these shapes outside the scaled model.
	vale._post(SITE + Vector3.DOWN * 95 * SIZE, 116 * SIZE, 102 * SIZE)
	vale._post(SITE + Vector3.UP * 6 * SIZE, 107 * SIZE, 78 * SIZE)
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
		var width := Vector3(76,110,86) if direction == Vector3.FORWARD else Vector3(86,110,76)
		vale._box(SITE + (direction * 178.0 + Vector3.DOWN * 50) * SIZE, width * SIZE)

	# A shallow funnel wraps the crown without changing the rest of Sunvale's sky.
	var clouds := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1480,1480)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	clouds.mesh = plane
	clouds.position.y = 956
	clouds.extra_cull_margin = 115
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/vale_watchtower.gdshader")
	mist.set_shader_parameter("noise_map",preload("res://assets/models/vale/pigment.png"))
	clouds.material_override = mist
	add_child(clouds)

	# A camera-facing glint catches the sun at the upper gallery.
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	# The billboard shader sets its own basis in camera space.
	quad.size = Vector2(382,382) * SIZE
	star.mesh = quad
	star.position = Vector3(-42,525,36)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flare := mist.duplicate() as ShaderMaterial
	flare.set_shader_parameter("glint",true)
	star.material_override = flare
	add_child(star)
