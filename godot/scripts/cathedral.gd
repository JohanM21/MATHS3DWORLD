extends Node3D
## Runtime look tweaks for the horizon cathedral (cathedral.glb, built by
## blender/scripts/generate_cathedral.py). Attach to the Cathedral instance.
##
## Why: the scene's depth fog + volumetric fog turn anything ~460 m away into a
## flat pink silhouette, while the night sky itself is never fogged
## (fog_sky_affect = 0). Exempting the cathedral's materials from fog makes it
## read as crisp as the stars behind it, without touching the global fog the
## rest of the region relies on. Toggle `ignore_fog` to compare.

## Skip depth + volumetric fog on every cathedral surface.
@export var ignore_fog := true
## Multiplier on the stained-glass emission (amber lancets / violet roses).
@export var window_glow := 1.0


func _ready() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			# Duplicate so the imported resource stays untouched (no .glb re-save).
			var mat := src.duplicate() as BaseMaterial3D
			mat.disable_fog = ignore_fog
			if mat.emission_enabled:
				mat.emission_energy_multiplier *= window_glow
			mi.set_surface_override_material(i, mat)
