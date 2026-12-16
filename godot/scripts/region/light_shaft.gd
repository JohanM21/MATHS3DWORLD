extends MeshInstance3D
## One soft ribbon per fissure. The shader turns it around the sunlight
## direction, avoiding the bright intersection of crossed planes.
@export var length := 33.0
@export var top_width := 2.4
@export var bottom_width := 12.0
@export var sun_slope := Vector2(0.19, -0.095)
@export var pool_light: NodePath
@export var beam_material: Material


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var axis := Vector3(sun_slope.x, -1.0, sun_slope.y)
	var bottom := axis * length
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# UV.y is a signed fraction of the full width. The shader moves
	# the vertices sideways, so reserve enough space for every camera angle.
	for i in [0, 1, 2, 0, 2, 3]:
		var t := 1.0 if i >= 2 else 0.0
		var side := 0.5 if i == 1 or i == 2 else -0.5
		st.set_uv(Vector2(t, side))
		st.set_uv2(Vector2(lerpf(top_width, bottom_width, t), 0.0))
		st.set_normal(axis.normalized())
		st.add_vertex(bottom * t)
	mesh = st.commit()
	custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(bottom).grow(maxf(top_width, bottom_width) * 0.5)
	material_override = beam_material
	# All openings admit the same sun. Start the spot at its original
	# depth below the roof, on the same axis as the visible shaft.
	var spot := get_node_or_null(pool_light) as SpotLight3D
	if spot:
		spot.position = position + axis * (position.y - spot.position.y)
		spot.basis = Basis.looking_at(axis, Vector3.FORWARD)
