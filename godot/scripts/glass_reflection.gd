extends SubViewport
# Planar reflection rig for the glass ground.
# Renders the scene from a camera mirrored across the ground plane into this
# SubViewport, then hands the resulting texture and the mirror camera's
# view-projection matrix to the glass shader (shaders/glass_ground.gdshader),
# which composites it so the floor is a clean mirror where the reflection is
# bright and stays see-through to the sky where it's dark.

# Terrain glb instance; its mesh may be a child, so we search recursively.
@export var ground_path: NodePath = ^"../Ground/Terrain"
# The glass ShaderMaterial, applied to the terrain mesh at runtime.
@export var glass_material: ShaderMaterial
# Height of the reflecting plane (the ground sits at ~Y=0).
@export var plane_y: float = 0.0
# Render scale vs. the main window (1.0 = full res/sharpest, lower = cheaper).
# Raised 0.35 -> 0.5: at 0.35 the reflection was magnified ~3x and looked soft;
# 0.5 gives a noticeably crisper mirror. Affordable because the main view's heavy
# effects (SSAO/SSIL/SDFGI/SSR/volumetric fog, 4 shadow splits) were turned off
# in Main.tscn, which frees far more GPU time than this costs.
@export var resolution_scale: float = 0.5
# Re-render the reflection every Nth frame. Set to 1 (every frame): at 3, with the
# 30 fps cap, the mirror only refreshed 10x/s, so the player's reflection trailed
# behind and stepped ("laggy"). At 1 the mirror is in lockstep with the camera.
# Raise it again only as a last-resort perf knob (reintroduces the stepping).
@export var update_interval: int = 1

var _mirror_cam: Camera3D
var _ground_mat: ShaderMaterial
var _frame: int = 0

func _ready() -> void:
	# Share the main scene's 3D world so we re-render the very same objects.
	world_3d = get_parent().get_viewport().world_3d
	# Manual control: we trigger a single render (UPDATE_ONCE) every update_interval
	# frames from _process instead of re-rendering every frame (UPDATE_ALWAYS).
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(1152, 648) # replaced each frame to match the window

	# The camera that renders this SubViewport from the mirrored viewpoint.
	_mirror_cam = Camera3D.new()
	_mirror_cam.current = true
	# Don't reflect the glass floor itself (would feed back into its own texture).
	# Terrain is placed on render layer 2 in Main.tscn; exclude it here.
	_mirror_cam.set_cull_mask_value(2, false)
	# PERF: give the mirror camera its own sky-less environment so the reflection
	# does NOT re-render the expensive procedural night sky a second time. That
	# duplicate sky render is the main cause of stutter when sweeping the camera
	# across open sky on weak integrated GPUs (Intel Iris Xe). The floor is
	# see-through to the real sky anyway and the glass shader reads a dark
	# reflection as transparent, so dropping the reflected sky looks the same but
	# costs far less. Geometry (cathedral/player/moon) still reflects normally.
	var refl_env := Environment.new()
	refl_env.background_mode = Environment.BG_COLOR
	refl_env.background_color = Color(0, 0, 0)
	# Match the main view's tonemapping + ambient light (still no sky, so no perf
	# cost). With the default linear tonemap and no ambient, light-coloured
	# geometry (the v2 limestone cathedral) reflected as a blown-out white block.
	var main_env := find_world_3d().environment if find_world_3d() else null
	if main_env:
		refl_env.tonemap_mode = main_env.tonemap_mode
		refl_env.tonemap_white = main_env.tonemap_white
		refl_env.tonemap_exposure = main_env.tonemap_exposure
		refl_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		refl_env.ambient_light_color = main_env.ambient_light_color
		refl_env.ambient_light_energy = main_env.ambient_light_energy
	_mirror_cam.environment = refl_env
	add_child(_mirror_cam)

	# The glb imports as a Node3D wrapping the mesh, so find the MeshInstance3D,
	# apply the glass material to it, and put it on render layer 2 so the mirror
	# camera (above) skips it. Then bind this SubViewport's texture to the shader.
	var ground := get_node_or_null(ground_path)
	var mesh: MeshInstance3D = _find_mesh(ground) if ground else null
	if mesh and glass_material:
		mesh.material_override = glass_material
		mesh.layers = 2
		_ground_mat = glass_material
		_ground_mat.set_shader_parameter("reflection_tex", get_texture())

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var found := _find_mesh(c)
		if found:
			return found
	return null

func _process(_dt: float) -> void:
	var main_cam := get_parent().get_viewport().get_camera_3d()
	if main_cam == null or _ground_mat == null:
		return

	# Only refresh the reflection every update_interval frames (perf gate).
	_frame += 1
	if _frame % max(1, update_interval) != 0:
		return

	# Keep our render size matched to the window aspect (scaled for perf).
	var win: Vector2 = get_parent().get_viewport().get_visible_rect().size
	size = Vector2i(
		max(1, int(win.x * resolution_scale)),
		max(1, int(win.y * resolution_scale)))

	# Mirror the main camera across the horizontal plane y = plane_y:
	# flip Y of both position and orientation.
	var reflect := Transform3D(
		Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)),
		Vector3(0, 2.0 * plane_y, 0))
	_mirror_cam.global_transform = reflect * main_cam.global_transform
	_mirror_cam.fov = main_cam.fov
	_mirror_cam.near = main_cam.near
	_mirror_cam.far = main_cam.far
	_mirror_cam.keep_aspect = main_cam.keep_aspect

	# Feed the mirror camera's view-projection so the shader can look up each
	# ground fragment's reflected pixel.
	var view := Projection(_mirror_cam.global_transform.affine_inverse())
	var proj := _mirror_cam.get_camera_projection()
	_ground_mat.set_shader_parameter("reflection_vp", proj * view)

	# Render exactly one frame now; camera transform + matrix above stay in
	# lockstep with this render so the texture and VP always correspond.
	render_target_update_mode = SubViewport.UPDATE_ONCE
