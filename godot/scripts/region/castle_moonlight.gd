extends Node3D
## Moonlight through the castle's open windows, faked cheaply:
##   * builds one light shaft (2 crossed additive quads, shaders/light_beam)
##     per window of the +X wall, from the window down to the floor along
##     `moon_dir`;
##   * pushes the same direction/colour/window layout to the floor material
##     (shaders/castle_floor), which draws the matching light pools on the
##     marble analytically.
## No shadow maps, no volumetric fog: a handful of quads + some floor ALU.
## Window layout defaults match blender/scripts/generate_castle_hall.py.

## Direction the moonlight travels (normalised at runtime). -X = from the +X wall.
@export var moon_dir := Vector3(-0.80, -0.56, 0.20)
@export var moon_color := Color(0.65, 0.75, 1.0)
## Floor ShaderMaterial (castle_floor.gdshader) to keep in sync. Optional.
@export var floor_material: ShaderMaterial
## Material for the shafts (light_beam.gdshader).
@export var beam_material: ShaderMaterial
## Window layout of the +X wall.
@export var wall_x := 14.0
@export var first_z := -40.5
@export var spacing := 9.0
@export var count := 10
@export var width := 3.4
@export var sill := 3.6
@export var apex := 11.6


func _ready() -> void:
	var d := moon_dir.normalized()
	if floor_material:
		floor_material.set_shader_parameter("moon_dir", d)
		floor_material.set_shader_parameter("moon_color", moon_color)
		floor_material.set_shader_parameter("win_wall_x", wall_x)
		floor_material.set_shader_parameter("win_first_z", first_z)
		floor_material.set_shader_parameter("win_spacing", spacing)
		floor_material.set_shader_parameter("win_count", float(count))
		floor_material.set_shader_parameter("win_width", width)
		floor_material.set_shader_parameter("win_sill", sill)
		floor_material.set_shader_parameter("win_apex", apex)
	if beam_material == null or d.y >= -0.01:
		return
	beam_material.set_shader_parameter("color", moon_color)
	var quad := QuadMesh.new()   # 1x1 in local XY, UV (0,0)-(1,1)
	var mid_h := (sill + apex) * 0.5
	var height := apex - sill
	for i in count:
		var start := Vector3(wall_x, mid_h, first_z + i * spacing)
		var length := mid_h / -d.y           # reaches the floor (y = 0)
		var centre := start + d * length * 0.5
		# Quad local X -> along the shaft (UV.x 0 at the window), local Y ->
		# across it: once vertical (window height), once horizontal (width).
		for across in [Vector3.UP * height, Vector3(0, 0, width)]:
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = beam_material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# QuadMesh UV.x = 0 at local x = -0.5 -> that end must sit on the window.
			var x_axis: Vector3 = d * length
			var y_axis: Vector3 = across
			var z_axis := x_axis.cross(y_axis).normalized()
			mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), centre)
			add_child(mi)
