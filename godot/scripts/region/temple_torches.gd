extends Node3D

func _ready() -> void:
	# Keep the blue flames and sparks. Only the ceiling opening lights the stone.
	for light in find_children("*", "Light3D", true, false):
		light.hide()
		light.set_process(false)
