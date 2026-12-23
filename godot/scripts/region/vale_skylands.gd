extends Node3D

const LIBRARY := preload("res://assets/models/vale/skylands.glb")

# Positions are in world metres. Keep the palace above the lake skyline at spawn.
const ISLES := [
	Vector3(-610, 245, -415), Vector3(-342, 177, -255), Vector3(-219, 217, -694),
	Vector3(433, 201, -475), Vector3(615, 262, -575), Vector3(501, 164, -106),
	Vector3(-804, 224, 586), Vector3(-560, 298, 703), Vector3(284, 217, 927),
	Vector3(855, 258, 384), Vector3(-1089, 283, -924), Vector3(1090, 284, -1015)
]

func _ready() -> void:
	var library := LIBRARY.instantiate()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/vale_skylands.gdshader")
	material.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	material.set_shader_parameter("pigment",get_parent().GRAIN)
	_place(library.get_node("Palace").mesh, material, Vector3(-34, 254, -789), 1.0, -.2)
	for i in ISLES.size():
		var p: Vector3 = ISLES[i]
		# Allow room for the hanging rocks and waterfalls above high terrain.
		var size := .48 + .17 * ((i * 3 + 2) % 5)
		p.y = maxf(p.y, get_parent().ground_height(p) + 120.0 * size)
		_place(library.get_node("Isle%d" % (i % 3)).mesh, material, p, size, i * 1.7)
	library.free()

func _place(mesh: Mesh, material: Material, p: Vector3, size: float, yaw: float) -> void:
	# One shared surface per landmark, no physics or shadow pass.
	var island := MeshInstance3D.new()
	island.mesh = mesh
	island.material_override = material
	island.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island.position = p
	island.rotation.y = yaw
	island.scale = Vector3.ONE * size
	add_child(island)
