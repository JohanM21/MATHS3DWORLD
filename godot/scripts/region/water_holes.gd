extends Node3D
## Dry openings in a BlackWater sea (modules/BlackWater.tscn): put this script
## on the module's root and list rectangles in `holes`. In each one:
##   * the water is not drawn (black_water.gdshader `holes`, world space);
##   * the walkable bed is cut away: its single 2 km box is replaced by boxes
##     covering the bed MINUS the holes, so stairs can go down through the sea.
## Whatever fills a hole (a stone platform, a stair well) brings its own floor
## and its rim hides the cut water edge. No holes = the bed is left untouched.
## Region-agnostic; runs once in _ready (the sea doesn't move).

const MAX_HOLES := 4  # must match `holes[4]` in black_water.gdshader

## Openings, in this node's LOCAL X/Z (position = min corner, size = extent).
## Example: the Discrete stair well = Rect2(-11.7, 126.3, 23.4, 25.4).
@export var holes: Array[Rect2] = []
## The water's shader material (the same one glass_reflection.gd applies).
@export var water_material: ShaderMaterial
## The bed body; every CollisionShape3D under it is replaced when holes exist.
@export var bed_path: NodePath = ^"Bed"
## Bed extent in local X/Z (must match the module's Bed / Water: 2 km, +Z).
@export var bed_rect := Rect2(-1000, 0, 2000, 2000)
## Bed box top (local y; surface = 0) and thickness, as in BlackWater.tscn.
@export var bed_top := -0.08
@export var bed_thickness := 1.0


func _ready() -> void:
	if holes.is_empty():
		return
	_send_to_shader()
	_cut_bed()


func _send_to_shader() -> void:
	if water_material == null:
		return
	var arr := PackedVector4Array()
	for r in holes.slice(0, MAX_HOLES):
		# local rect corners -> world (min x, min z, max x, max z); the module
		# is only translated (no rotation), as everywhere it's used
		var a := to_global(Vector3(r.position.x, 0.0, r.position.y))
		var b := to_global(Vector3(r.end.x, 0.0, r.end.y))
		arr.append(Vector4(minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z)))
	while arr.size() < MAX_HOLES:
		arr.append(Vector4.ZERO)
	water_material.set_shader_parameter("holes", arr)
	water_material.set_shader_parameter("hole_count", mini(holes.size(), MAX_HOLES))


# Grid decomposition: every hole edge splits the bed into strips along Z and
# cells along X; consecutive cells outside all holes merge into one box per
# strip (one hole -> 4 boxes; a handful of holes stays a few dozen).
func _cut_bed() -> void:
	var bed := get_node_or_null(bed_path)
	if bed == null:
		return
	for c in bed.get_children():
		if c is CollisionShape3D:
			c.queue_free()
	var xs := [bed_rect.position.x, bed_rect.end.x]
	var zs := [bed_rect.position.y, bed_rect.end.y]
	for r in holes:
		xs.append_array([clampf(r.position.x, bed_rect.position.x, bed_rect.end.x),
			clampf(r.end.x, bed_rect.position.x, bed_rect.end.x)])
		zs.append_array([clampf(r.position.y, bed_rect.position.y, bed_rect.end.y),
			clampf(r.end.y, bed_rect.position.y, bed_rect.end.y)])
	xs.sort()
	zs.sort()
	for j in zs.size() - 1:
		var z0: float = zs[j]
		var z1: float = zs[j + 1]
		if z1 - z0 < 0.001:
			continue
		var run_start := NAN
		for i in xs.size() - 1:
			var x0: float = xs[i]
			var x1: float = xs[i + 1]
			if x1 - x0 < 0.001:
				continue
			var free := not _in_hole(Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5))
			if free and is_nan(run_start):
				run_start = x0
			if not free and not is_nan(run_start):
				_add_box(bed, run_start, x0, z0, z1)
				run_start = NAN
		if not is_nan(run_start):
			_add_box(bed, run_start, xs[-1], z0, z1)


func _in_hole(p: Vector2) -> bool:
	for r in holes:
		if r.has_point(p):
			return true
	return false


func _add_box(bed: Node, x0: float, x1: float, z0: float, z1: float) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(x1 - x0, bed_thickness, z1 - z0)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3((x0 + x1) * 0.5, bed_top - bed_thickness * 0.5, (z0 + z1) * 0.5)
	bed.add_child(cs)
