extends Node3D
## Root of the core scenes/regions/RegionTemplate.tscn: applies a RegionProfile
## to the region's rig. Every region scene instances the template, sets
## `profile`, then adds its look on top: an optional module scene (e.g.
## scenes/regions/modules/OutdoorGlass.tscn) and/or its own architecture/props.
##
## Nodes are found BY NAME anywhere below this root (WorldEnvironment, Sun,
## FillLight, GlassReflection, Dust, MathField), so they can live in the core,
## in a module or in the region scene itself. A missing node is just skipped,
## and each profile section has an apply_* toggle.
##
## Runs in _enter_tree (not _ready) on purpose: a parent enters the tree before
## its children run _ready, so GlassReflection (copies tonemap/ambient into the
## mirror env) and MathField (instantiates the generator) see the region's
## values, not the template defaults.

@export var profile: RegionProfile

var _applied := false


func _enter_tree() -> void:
	if _applied or profile == null:
		return
	_applied = true
	_apply_environment()
	if profile.apply_lights:
		_apply_lights()
	if profile.apply_ground:
		_apply_glass()
	_apply_dust()
	_apply_maths()


func _node(node_name: String) -> Node:
	# owned = false: also finds nodes inside instanced sub-scenes (modules).
	return find_child(node_name, true, false)


func _apply_environment() -> void:
	var we := _node("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	# Deep-duplicate so the template's shared Environment/Sky stay untouched.
	var env := we.environment.duplicate(true) as Environment
	if profile.apply_environment:
		env.ambient_light_color = profile.ambient_color
		env.ambient_light_energy = profile.ambient_energy
		env.fog_light_color = profile.fog_color
		env.fog_density = profile.fog_density
		env.glow_intensity = profile.glow_intensity
	var sky_mat: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env.sky else null
	if sky_mat and profile.apply_sky:
		sky_mat.set_shader_parameter("top_color", profile.sky_top_color)
		sky_mat.set_shader_parameter("horizon_color", profile.sky_horizon_color)
		sky_mat.set_shader_parameter("ground_color", profile.sky_ground_color)
		sky_mat.set_shader_parameter("star_density", profile.star_density)
		sky_mat.set_shader_parameter("star_brightness", profile.star_brightness)
		sky_mat.set_shader_parameter("star_saturation", profile.star_saturation)
		sky_mat.set_shader_parameter("galaxy_brightness", profile.galaxy_brightness)
		sky_mat.set_shader_parameter("milky_way_strength", profile.milky_way_strength)
		sky_mat.set_shader_parameter("milky_way_normal", profile.milky_way_normal)
		# lower hemisphere mirrors the upper one (for the black-water sea)
		sky_mat.set_shader_parameter("mirror_below_horizon", profile.sky_mirror_below_horizon)
	we.environment = env


func _apply_lights() -> void:
	var sun := _node("Sun") as DirectionalLight3D
	if sun:
		sun.light_color = profile.sun_color
		sun.light_energy = profile.sun_energy
		sun.rotation_degrees = profile.sun_rotation_deg
	var fill := _node("FillLight") as DirectionalLight3D
	if fill:
		fill.light_color = profile.fill_color
		fill.light_energy = profile.fill_energy


func _apply_glass() -> void:
	var refl := _node("GlassReflection")
	if refl == null or refl.glass_material == null:
		return
	var mat := refl.glass_material.duplicate() as ShaderMaterial
	mat.set_shader_parameter("glass_tint", profile.glass_tint)
	mat.set_shader_parameter("tint_strength", profile.glass_tint_strength)
	mat.set_shader_parameter("base_transparency", profile.glass_base_transparency)
	mat.set_shader_parameter("reflection_gain", profile.glass_reflection_gain)
	mat.set_shader_parameter("pane_spacing", profile.pane_spacing)
	mat.set_shader_parameter("pane_line_width", profile.pane_line_width)
	mat.set_shader_parameter("pane_line_color", profile.pane_line_color)
	mat.set_shader_parameter("pane_line_alpha", profile.pane_line_alpha)
	refl.glass_material = mat  # glass_reflection.gd applies it to the terrain in its _ready


func _apply_dust() -> void:
	var dust := _node("Dust") as GPUParticles3D
	if dust == null or dust.draw_pass_1 == null:
		return
	dust.amount = profile.dust_amount
	var quad := dust.draw_pass_1.duplicate() as Mesh
	var mat := quad.surface_get_material(0) as ShaderMaterial
	if mat:
		mat = mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("spark_color", profile.dust_color)
		(quad as PrimitiveMesh).material = mat
	dust.draw_pass_1 = quad


func _apply_maths() -> void:
	var field := _node("MathField")
	if field == null:
		return
	if profile.generator_script:
		field.generator_script = profile.generator_script
	if not profile.tier_colors.is_empty():
		field.tier_colors = profile.tier_colors
	if profile.math_area_size != Vector2.ZERO:
		field.area_size = profile.math_area_size
