extends Node3D
# Each gate selects an arrival in the original connected world.
const Landing := preload("res://scripts/region/spaceport.gd").Landing
const Portal := preload("res://scripts/dungeons/portal.gd")
const ROUTES := [
	["Desert", Color("ff9952"), Landing.DUNES],
	["Lake", Color("43dbff"), Landing.ANALYSIS],
	["Fractal", Color("cd79ff"), Landing.FRACTAL],
	["Castle", Color("ff5084"), Landing.ALGEBRA],
	["Greek Temple", Color("ffde86"), Landing.TEMPLE],
]
@export var test_at_spawn := true
@export_range(10,3600) var relocation_seconds := 180
@onready var vale = get_parent()
@onready var player = vale.get_node("Player")
@onready var spaceport = player.get_node("Spaceport")
var gates: Array[Node3D] = []
var frame: Mesh
var elapsed := 0.
var shift := 0
var sites: Array[Vector3] = []

func _ready():
	# Six clear sites on the three city avenues, with one vacant at a time.
	for z in [24,62]:
		for city in vale.CAPITALS:
			sites.append(city+Vector3(0,0,z))
	for route in ROUTES:
		var gate := Portal.new()
		if not frame:
			frame = gate.make_frame()
		gate.name = route[0]
		gate.build(route[0],route[1],frame)
		add_child(gate)
		gates.append(gate)
	_place_gates()

func _place_gates():
	for i in gates.size():
		var gate := gates[i]
		if test_at_spawn:
			# Face the overlook from the uphill side. The slope toward the lake stays open.
			gate.rotation.y = vale.SPAWN_YAW+PI
			var p: Vector3 = vale.SPAWN+gate.basis*Vector3((2-i)*5.35,0,-16.)
			p.y = vale.ground_height(p)
			gate.position = p
		else:
			gate.position = sites[(i+shift)%sites.size()]
			gate.rotation.y = 0

func blocks_encounter(point: Vector3) -> bool:
	# Leave room for the player's approach as well as the three-metre
	# auto-open radius of the monsters' answer panels.
	if test_at_spawn:
		var p: Vector3 = Basis(Vector3.UP,-vale.SPAWN_YAW)*(point-vale.SPAWN)
		var approach := p.z > 10. and p.z < 21. and absf(p.x) < 14.
		var overlook := p.z > -27. and p.z < 3. and absf(p.x) < minf(14.,5.-.65*p.z)
		return approach or overlook
	# Reserve the empty site too, so no encounter can block the next shift.
	for site in sites:
		if point.distance_squared_to(site) < 81.:
			return true
	return false

func _physics_process(delta):
	if spaceport.hall or spaceport.travelling or not player.controls_enabled:
		return
	var p: Vector3 = player.global_position
	for i in gates.size():
		if gates[i].contains(p):
			spaceport.enter_from_sunvale(ROUTES[i][2])
			return
	# Wait until the player has cleared the approaches before moving a gate.
	if not test_at_spawn:
		elapsed += delta
		if elapsed >= relocation_seconds and not blocks_encounter(p):
			elapsed = 0.
			shift = (shift+1)%sites.size()
			_place_gates()
