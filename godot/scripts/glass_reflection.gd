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

# --- PERF gating (added for the Analysis black sea; several mirrors can now
# share a scene and each one only renders while it can actually be seen).
# Render only while the main camera's height is inside this range, e.g. the
# hall mirror stops while you are upstairs, the sea mirror while in the hall.
@export var camera_y_min: float = -1.0e9
@export var camera_y_max: float = 1.0e9
# Skip the render while the mirror surface's AABB is outside the main
# camera's frustum (nothing to see -> no second scene render).
@export var only_when_on_screen: bool = true
# Nodes that this mirror must NOT reflect (e.g. geometry under the water
# plane, which a mirrored camera would wrongly draw over the reflection).
# Their meshes are moved to hide_layer, which only this mirror's camera culls:
# the main camera and the other mirrors still see them.
@export var hidden_paths: Array[NodePath] = []
@export_range(3, 20) var hide_layer: int = 3
# The mirrored camera sits under the plane, where occluders built for the
# normal view (e.g. the upper floor's box occluder) wrongly hide what's above.
# (own name: "use_occlusion_culling" is already the Viewport property it sets)
@export var mirror_occlusion_culling: bool = true
# Copy the main environment's depth fog so reflections fade like the real
# objects (needed over big open water; off by default = previous look).
@export var copy_fog: bool = false

var _mirror_cam: Camera3D
var _ground_mat: ShaderMaterial
var _frame: int = 0
var _ground_mesh: MeshInstance3D

func _ready() -> void:
	# Share the main scene's 3D world so we re-render the very same objects.
	world_3d = get_parent().get_viewport().world_3d
	# Manual control: we trigger a single render (UPDATE_ONCE) every update_interval
	# frames from _process instead of re-rendering every frame (UPDATE_ALWAYS).
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	use_occlusion_culling = mirror_occlusion_culling  # Viewport flag, see export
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
		if copy_fog:
			refl_env.fog_enabled = main_env.fog_enabled
			refl_env.fog_light_color = main_env.fog_light_color
			refl_env.fog_light_energy = main_env.fog_light_energy
			refl_env.fog_density = main_env.fog_density
			refl_env.fog_height = main_env.fog_height
			refl_env.fog_height_density = main_env.fog_height_density
	_mirror_cam.environment = refl_env
	add_child(_mirror_cam)

	# Per-mirror exclusions (see hidden_paths). Deferred: instanced glbs may
	# still be adding their children when this runs.
	if not hidden_paths.is_empty():
		_mirror_cam.set_cull_mask_value(hide_layer, false)
		_hide_from_mirror.call_deferred()

	# The glb imports as a Node3D wrapping the mesh, so find the MeshInstance3D,
	# apply the glass material to it, and put it on render layer 2 so the mirror
	# camera (above) skips it. Then bind this SubViewport's texture to the shader.
	var ground := get_node_or_null(ground_path)
	var mesh: MeshInstance3D = _find_mesh(ground) if ground else null
	_ground_mesh = mesh
	if mesh and glass_material:
		mesh.material_override = glass_material
		mesh.layers = 2
		_ground_mat = glass_material
		_ground_mat.set_shader_parameter("reflection_tex", get_texture())

func _hide_from_mirror() -> void:
	for p in hidden_paths:
		var n := get_node_or_null(p)
		if n:
			_set_layer_recursive(n, 1 << (hide_layer - 1))

# Geometry only (Light3D is a VisualInstance3D too: leave lights alone).
func _set_layer_recursive(n: Node, mask: int) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = mask
	for c in n.get_children():
		_set_layer_recursive(c, mask)

# True if the world-space AABB touches the camera frustum. Godot's frustum
# planes point outward: if the box's most-inside corner is above any plane,
# the whole box is outside.
func _aabb_in_frustum(cam: Camera3D, box: AABB) -> bool:
	for pl: Plane in cam.get_frustum():
		var c := Vector3(
			box.position.x if pl.normal.x > 0.0 else box.end.x,
			box.position.y if pl.normal.y > 0.0 else box.end.y,
			box.position.z if pl.normal.z > 0.0 else box.end.z)
		if pl.is_point_over(c):
			return false
	return true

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

	# Visibility gates (camera height range + surface on screen). While gated
	# the last texture/matrix pair stays bound (consistent, just not refreshed).
	var cam_y := main_cam.global_position.y
	if cam_y < camera_y_min or cam_y > camera_y_max:
		return
	if only_when_on_screen and _ground_mesh and not _aabb_in_frustum(
			main_cam, _ground_mesh.global_transform * _ground_mesh.get_aabb()):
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
