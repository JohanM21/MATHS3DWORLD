extends Node
## Replaces imported .glb materials BY NAME with Godot materials/shaders, for
## every mesh under `root` (default: this node's parent). Lets a Blender script
## just name its material slots ("Vault", "Marble", "StainedGlass"...) while the
## real look lives in Godot shaders: one shared material per name, so all
## instances (and the planar-mirror pass) batch on the same material.
##
## Runs once in _ready (children are ready first, so instanced glbs exist).
## Also covers props instanced later only if you call apply() again.

## Material name (as named in Blender) -> replacement Material.
@export var swaps: Dictionary = {}
## Subtree to scan; empty = parent.
@export var root_path: NodePath


func _ready() -> void:
	apply()


func apply() -> void:
	var root: Node = get_node_or_null(root_path) if not root_path.is_empty() else get_parent()
	if root == null or swaps.is_empty():
		return
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and swaps.has(src.resource_name):
				mi.set_surface_override_material(i, swaps[src.resource_name])
