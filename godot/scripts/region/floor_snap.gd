extends Node3D
## Drops this node (a torch, a brazier, any prop) onto the floor under it,
## once, after the first physics frame: for props placed on uneven generated
## ground (the Discrete region's dunes) whose height the scene doesn't know.
## Region-agnostic; one ray-cast per node, then the script does nothing.

## The ray starts this far above the node's scene position...
@export var probe_up := 15.0
## ...and reaches this far below it.
@export var probe_down := 40.0
## Added to the hit height (negative = sunk into the sand).
@export var offset := 0.0
@export_flags_3d_physics var collision_mask := 1


func _ready() -> void:
	# bodies are only queryable once the physics server has stepped
	await get_tree().physics_frame
	var from := global_position + Vector3.UP * probe_up
	var q := PhysicsRayQueryParameters3D.create(from, global_position - Vector3.UP * probe_down, collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = hit.position.y + offset
