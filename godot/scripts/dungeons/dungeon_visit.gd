extends Node3D
# Only Sunvale portals use this wrapper. Trim the instance before its children
# enter the tree, so other dungeons never register physics, triggers or cards.
const Port := preload("res://scripts/region/spaceport.gd")
const Landing := Port.Landing

func _enter_tree():
	var destination: int = get_tree().get_meta("arrival",Landing.ALGEBRA)
	var world := $World
	var field := $World/MathField
	var keep := ["WorldEnvironment","Player","MathField","MaterialSwap"]
	world.get_node("Player").position = Port.LAND[destination]
	# The hall uses MathField itself. Other areas have their own markers.
	if destination != Landing.ALGEBRA:
		field.problem_count = 0
	if destination != Landing.ALGEBRA and destination != Landing.DUNES:
		$World/Lights/CoolFill.owner = null
		$World/Lights/CoolFill.reparent(world,false)
		keep.append("CoolFill")
	match destination:
		Landing.ALGEBRA:
			keep.append_array(["Castle","Floor","FloorMirror","Moonlight","Lights","Guardians","Floaters","Void"])
			# The hall GLB already has walls flanking the six-metre arch.
			$World/FloorMirror.hidden_paths.append(^"../Beyond")
			$World/Lights/ReflectionProbe.cull_mask &= ~(1 << 2)
		Landing.TEMPLE:
			keep.append("UpperFloor")
			$World/UpperFloor/SigmaTunnel.free()
			# The upper platform and descending staircase share a single GLB.
			_bounds(23.9,-49.9,54.,12.)
		Landing.DUNES:
			keep.append("Discrete")
			$World/Discrete/Gate.free()
			# Stop at the mouth of the shaft while keeping the cave stairs.
			_bounds(88,214,470)
			# Keep the warm environment below the cave, but let ZoneDescent
			# hide its original geometry while exploring the deeper tombs.
			$World/Discrete/Zones/ZoneCave.position = Vector3(0,-40,900)
			$World/Discrete/Zones/ZoneCave.size = Vector3(520,150,1376)
		Landing.ANALYSIS, Landing.FRACTAL:
			keep.append("Analysis")
			var water := $World/Analysis/BlackWater
			# Without the desert well the water bed is continuous. Isolate
			# mutable shader state from any later visit to the connected world.
			water.holes.clear()
			water.water_material = water.water_material.duplicate()
			water.water_material.set_shader_parameter("hole_count",0)
			water.water_material.set_shader_parameter("flight_fade",0.)
			water.get_node("WaterMirror").glass_material = water.water_material
			water.get_node("WaterMirror").hidden_paths.clear()
			if destination == Landing.FRACTAL:
				$World/Analysis/SeaMathArea.free()
				# R and reverse flight return to the DNA approach at z=207/259.
				_bounds(49,202,265)
			else:
				$World/Analysis/FractalSea.free()
				_bounds(999,49,2047)
	for child in world.get_children():
		if not keep.has(String(child.name)):
			child.free()
	# Keep only the markers belonging to the selected dungeon.
	for path in field.extra_areas.duplicate():
		if not field.has_node(path):
			field.extra_areas.erase(path)
	# Build before World enters the tree so MaterialSwap and MathField also
	# pick up the extension. Astra's connected scene keeps its old exits.
	var wing
	match destination:
		Landing.ALGEBRA:
			wing = preload("res://scripts/dungeons/castle_wings.gd").new()
			wing.position.z = -49.2
			wing.rotation.y = PI
		Landing.TEMPLE:
			wing = preload("res://scripts/dungeons/temple_isles.gd").new()
			wing.position = Vector3(0,33,54)
		Landing.DUNES:
			wing = preload("res://scripts/dungeons/desert_depths.gd").new()
			wing.player = $World/Player
			wing.position.z = 700
		_:
			return
	wing.name = "Beyond"
	world.add_child(wing)
	wing.build(field)

# Thin collision walls close open portals and platform edges. The ceiling
# stays open and the normal walk, jump and camera controls still apply.
func _bounds(half_width: float, start: float, end: float, opening := 0.):
	var body := StaticBody3D.new()
	body.name = "Boundary"
	add_child(body)
	for side in [-1,1]:
		_wall(body,Vector3(side*(half_width+.5),32,(start+end)*.5),Vector3(1,100,end-start+2))
		var span := half_width-opening*.5
		_wall(body,Vector3(side*(half_width-span*.5),32,end+.5),Vector3(span,100,1))
	_wall(body,Vector3(0,32,start-.5),Vector3(half_width*2,100,1))

func _wall(body: StaticBody3D, at: Vector3, size: Vector3):
	var wall := CollisionShape3D.new()
	wall.shape = BoxShape3D.new()
	wall.shape.size = size
	wall.position = at
	body.add_child(wall)
