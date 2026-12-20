extends RefCounted

static func create() -> Dictionary:
	# GLB vertex colours already arrive in linear space. A second sRGB conversion
	# loses violet and blue shadow colours, especially around pupils and fur.
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://shaders/monster_coat.gdshader")
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.roughness = .24
	enamel.clearcoat_enabled = true
	enamel.clearcoat_roughness = .16
	var markings := StandardMaterial3D.new()
	markings.vertex_color_use_as_albedo = true
	markings.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	markings.albedo_color = Color(1.09, 1.09, 1.09)
	return {"MonsterFur": coat, "MonsterEye": enamel, "MonsterGlow": markings}
