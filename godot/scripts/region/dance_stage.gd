extends Node3D

var performer: Node3D
var player: AnimationPlayer

func _ready() -> void:
	# A flush projector leaves the maths area and walking routes accessible.
	var disc := PlaneMesh.new()
	disc.size = Vector2(6,6)
	var light := ShaderMaterial.new()
	light.shader = preload("res://shaders/dance_stage.gdshader")
	_place(self,disc,light,Vector3.UP*0.045)
	performer = preload("res://assets/characters/MikuDance.glb").instantiate()
	performer.scale = Vector3.ONE*2.35
	performer.position.y = 0.3
	add_child(performer)
	for part: MeshInstance3D in performer.find_children("*","MeshInstance3D"):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as StandardMaterial3D
			if source:
				var signal_mat := ShaderMaterial.new()
				signal_mat.shader = preload("res://shaders/dance_signal.gdshader")
				signal_mat.set_shader_parameter("skin",source.albedo_texture)
				signal_mat.set_shader_parameter("dye",source.albedo_color)
				part.set_surface_override_material(i,signal_mat)
	_headset(performer.find_children("*","Skeleton3D")[0])
	player = performer.find_children("*","AnimationPlayer")[0]
	# Blend back to the opening pose across a short extra beat.
	var clip := player.get_animation("Dance")
	if clip.loop_mode == Animation.LOOP_NONE:
		clip.length += 0.22
		for track in clip.get_track_count():
			if clip.track_get_key_count(track)>0:
				clip.track_insert_key(track,clip.length,clip.track_get_key_value(track,0))
		clip.loop_mode = Animation.LOOP_LINEAR
	player.play("Dance")

func _process(_delta: float) -> void:
	# Stop evaluating the skeleton outside the room and its approach bridges.
	var camera := get_viewport().get_camera_3d()
	var nearby := camera != null and global_position.distance_squared_to(camera.global_position)<1600.0
	visible = nearby
	player.active = nearby and is_visible_in_tree()

func _place(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _headset(rig: Skeleton3D) -> void:
	# Head-local dimensions are in the original VRM's metres.
	var mount := BoneAttachment3D.new()
	rig.add_child(mount)
	mount.bone_name = "J_Bip_C_Head"
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("192045")
	metal.metallic = 0.65
	var led := StandardMaterial3D.new()
	led.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led.albedo_color = Color(0.1,2.4,3.0)
	var ear := Vector3(-0.104,0.05,0.025)
	var elbow := Vector3(-0.09,0.002,0.102)
	var mic := Vector3(-0.025,0.012,0.133)
	for side: int in [-1,1]:
		var pad := _place(mount,SphereMesh.new(),metal,Vector3(0.104*side,ear.y,ear.z))
		pad.scale = Vector3(0.054,0.091,0.091)
		var halo := TorusMesh.new()
		halo.inner_radius = 0.026
		halo.outer_radius = 0.033
		_place(mount,halo,led,pad.position+Vector3.RIGHT*side*0.021).rotation.z = PI/2
	for segment in [[ear,elbow],[elbow,mic]]:
		var a: Vector3 = segment[0]
		var b: Vector3 = segment[1]
		var arm := CylinderMesh.new()
		arm.height = a.distance_to(b)
		arm.top_radius = 0.005
		arm.bottom_radius = 0.005
		_place(mount,arm,metal,(a+b)/2).quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	_place(mount,SphereMesh.new(),metal,mic).scale = Vector3.ONE*0.032
	_place(mount,SphereMesh.new(),led,mic+Vector3.BACK*0.014).scale = Vector3.ONE*0.012
