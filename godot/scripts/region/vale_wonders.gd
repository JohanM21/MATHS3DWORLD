extends Node3D
## Sunvale's great sights: Aeterna the world tree, a chess game between giants, and
## the leviathans swimming overhead. Meshes come from generate_vale_wonders.py (the
## other chess pieces are the castle's own set, scaled up). A short caption names
## each wonder the first time the player comes near.

const LIBRARY := preload("res://assets/models/vale/wonders.glb")
const PIECE := "res://assets/models/castle/chess_%s_white.glb"
const TREE := Vector3(-372,-1,24)

# Piece, x, z, scale, lean (degrees), yaw (degrees), sink (m), ivory (else basalt).
const GAME := [
	["king",-620,-1900,232.,0.,0.,40.,true],
	["queen",1030,-1890,172.,0.,0.,60.,false],
	["Knight",-1900,-300,120.,5.,115.,16.,true],
	["bishop",1700,250,128.,-6.,0.,50.,false],
	["rook",500,1650,105.,11.,20.,14.,false],
	# Pawns that fell close to home.
	["pawn",-226,424,13.,17.,40.,2.6,true],
	["pawn",236,428,17.,-24.,80.,5.,false],
	["pawn",-560,-120,15.,82.,-35.,-3.,true],
]
const IVORY := Color("d8ccb4")
const BASALT := Color("4a4566")

# Name, x, z, distance that triggers it, caption.
const SIGHTS := [
	["The Seven Arches",-182,6,136,"The lake remembers a river that once ran through the sky."],
	["Aeterna",-372,24,230,"The world tree drinks starlight from the lake. It has not flowered since the seven stars fell."],
	["The Unfinished Game",-226,424,34,"A pawn, taken long ago. Somewhere beyond the mountains, two giants are still thinking."],
	["The White King",-620,-1900,420,"He has not moved in nine thousand years. It is, after all, his turn."],
	["The Black Queen",1030,-1890,420,"She sees every line on the board, and she is in no hurry."],
	["The Wandering Knight",-1900,-300,330,"Two steps forward, one aside. Nobody ever saw him land."],
	["The Patient Bishop",1700,250,330,"All his life he has walked on one colour, and dreamt of the other."],
	["The Leaning Rook",500,1650,300,"The last wall of a kingdom that castled too late."],
	# The great sights of the outer realms (vale_marvels.gd).
	["The Drowned Astrolabe",-2075,-2270,300,"It once told the hour of every star at once. Then someone divided by the sand."],
	["The Limit Gate",0,-3075,330,"Walk toward it all your life and you will always be nearly there. Or simply step through."],
	["Vorrath, Last of the Unknowns",2600,-2110,430,"They solved for him, in the end. The mountain has kept his fire ever since."],
	["The Lotus Court",2520,2230,260,"Each flower opens by chance. Together, they open exactly on time."],
	["The Petal River",0,2800,170,"Follow one petal and it wanders. Follow them all and it is a river."],
	["The Honest Triangle",-2420,1800,330,"Every corner is true. It is only the whole that cannot be."],
]

# Radius of the flight, height, scale, start angle.
const POD := [[790.,415.,1.15,.0],[860.,452.,.42,-.17],[715.,384.,.34,-.12]]
## Metres per second along the circle.
@export var whale_speed := 9.5
@export var whales := true

@onready var vale = get_parent()
@onready var sky = vale.get_node("Enchantment")
@onready var player = vale.get_node("Player")
var _pod: Array[MeshInstance3D] = []
var _seen := {}
var _travel := 0.
var _tick := 0.

func _ready():
	var library := LIBRARY.instantiate()
	_tree(library)
	_game(library)
	_flocks()
	if whales:
		_leviathans(library)
	library.free()

# Each flock is one small, unshadowed draw. Wing joints and banking are
# animated in the vertex shader so the birds never need individual nodes.
func _flocks():
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for s in [-1,1]:
		var shoulder := Vector3(.11*s,0.,0.)
		var wrist := Vector3(.74*s,.14,-.12)
		var elbow := Vector3(.63*s,.12,.19)
		var tip := Vector3(1.46*s,.02,.28)
		var tail := Vector3(.21*s,0,.62)
		var nose := Vector3(0,0,-.52)
		for v in [nose,shoulder,Vector3(0,-.16,.22),shoulder,tail,Vector3(0,-.16,.22),
				shoulder,wrist,elbow,shoulder,elbow,Vector3(0,0,.33),wrist,tip,elbow]:
			tool.add_vertex(v)
	tool.index()
	var bird := tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_flock.gdshader")
	for centre in [Vector3(-105,88,157),Vector3(164,132,68),Vector3(2413,82,2162),
			Vector3(60,138,2848),Vector3(-2820,112,-1640),Vector3(-2440,155,1990)]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = bird
		mm.instance_count = 13
		for i in mm.instance_count:
			# Stagger the two sides of the V and vary each bird's wingbeat.
			var wing := (i+1)>>1
			var gap := wing*(1 if i%2 else -1)
			mm.set_instance_transform(i,Transform3D.IDENTITY)
			mm.set_instance_custom_data(i,Color(gap*4.1+sin(i),wing*5.4+i%2,cos(i*4.7)*3.,i*1.72))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.position = centre
		node.custom_aabb = AABB(Vector3(-154,-19,-154),Vector3(308,38,308))
		node.visibility_range_end = 960.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = 2
		add_child(node)

func _finish(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_wonder.gdshader")
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	mat.set_shader_parameter("pigment",vale.GRAIN)
	return mat

func _show(mesh: Mesh, mat: Material, at: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.transform = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _tree(library: Node):
	var at := Transform3D(Basis.IDENTITY,TREE)
	_show(library.get_node("TreeWood").mesh,_finish(0),at)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/vale_aeterna.gdshader")
	leaves.set_shader_parameter("leaves",preload("res://assets/models/vale/branches.png"))
	_show(library.get_node("TreeLeaves").mesh,leaves,at)
	# Wade between the roots, but not through the trunk.
	vale._post(TREE+Vector3.DOWN*6.,17.,80.)
	sky.motes(3,340,TREE)
	# A pool of its own light on the water and the near shore.
	var glow := OmniLight3D.new()
	glow.name = "TreeLight"
	glow.position = TREE+Vector3.UP*72
	glow.light_color = Color("8fc4ff")
	glow.omni_range = 210.
	glow.omni_attenuation = .8
	glow.light_specular = 0.
	add_child(glow)

func _game(library: Node):
	var finishes := {}
	for ivory in [true,false]:
		finishes[ivory] = _finish(1)
		finishes[ivory].set_shader_parameter("stone",IVORY if ivory else BASALT)
	for row in GAME:
		var mesh: Mesh
		if row[0]=="Knight":
			mesh = library.get_node("Knight").mesh
		else:
			var piece: Node = load(PIECE % row[0]).instantiate()
			mesh = piece.find_children("*","MeshInstance3D",true,false)[0].mesh
			piece.free()
		var size: float = row[3]
		var p := Vector3(row[1],0,row[2])
		p.y = vale.ground_height(p)-row[6]
		var turn := Basis(Vector3.UP,deg_to_rad(row[5]))*Basis(Vector3.BACK,deg_to_rad(row[4]))
		var node := _show(mesh,finishes[row[7]],Transform3D(turn.scaled(Vector3.ONE*size),p))
		node.set_instance_shader_parameter("aura",Color("ffcf7a") if row[7] else Color("b07bff"))
		if size < 30.:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			node.visibility_range_end = 1500.
		# An upright cylinder in the piece's own frame, so fallen pawns block too.
		var tall: float = mesh.get_aabb().size.y*size
		var wall := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.height = tall
		shape.radius = .5*size
		wall.shape = shape
		wall.transform = Transform3D(turn,p+turn.y*tall*.5)
		vale.ground.add_child(wall)

func _leviathans(library: Node):
	var hide := _finish(2)
	for i in POD.size():
		var body := _show(library.get_node("Whale").mesh,hide,Transform3D.IDENTITY)
		body.scale = Vector3.ONE*POD[i][2]
		body.extra_cull_margin = 30.
		body.set_instance_shader_parameter("phase",i*2.3)
		_pod.append(body)
	_swim(0.)

func _swim(delta: float):
	_travel += delta*whale_speed
	for i in _pod.size():
		var row: Array = POD[i]
		var a: float = -.62+row[3]+_travel/POD[0][0]
		var r: float = row[0]+45.*sin(_travel*.0061+i)
		# Head (-Z) along the direction of travel, leaning into the turn.
		_pod[i].position = Vector3(sin(a)*r,row[1]+16.*sin(_travel*.013+i*2.),-120.-cos(a)*r)
		_pod[i].rotation = Vector3(.05*cos(_travel*.013+i*2.),-a-PI*.5,-.10)

func _process(delta: float):
	if sky.port.hall:
		return
	_swim(delta)
	_tick -= delta
	if _tick > 0.:
		return
	_tick = .4
	var glow: OmniLight3D = $TreeLight
	glow.light_energy = 5.5*sky.night
	glow.visible = sky.night>.02
	# Gold once every star is back (vale_circles.gd).
	glow.light_color = Color("ffb45c") if vale.get_node("Circles").awake==127 else Color("8fc4ff")
	if not player.controls_enabled:
		return
	var here := Vector2(player.global_position.x,player.global_position.z)
	for row in SIGHTS:
		if not _seen.has(row[0]) and here.distance_to(Vector2(row[1],row[2])) < row[3]:
			_seen[row[0]] = true
			sky.whisper(row[0],row[4])
			return

## Keeps random trees and cards out of the pieces (vale_realms.gd, kingdom_field.gd).
static func occupied(p: Vector3) -> bool:
	for row in GAME:
		var reach: float = row[3]*(.72 if absf(row[4])<40. else 1.9)+4.
		if Vector2(p.x-row[1],p.z-row[2]).length_squared() < reach*reach:
			return true
	return false
