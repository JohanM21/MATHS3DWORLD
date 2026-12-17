extends Node3D

func _ready() -> void:
	# Use the sculpted palm marker so mirrored statues share the same flame scene.
	var palm: Node3D = $Statue.find_child("Palm", true, false)
	$Fire.position = to_local(palm.global_position)
