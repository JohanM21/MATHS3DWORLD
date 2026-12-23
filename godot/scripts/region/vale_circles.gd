extends Node3D
## The Seven Lost Stars. Each realm hides a ring of seven standing stones with a
## riddle in the realm's own branch of maths. There is nothing to type: touch the
## stones in the right order by walking to them. A solved ring lights its star in the
## sky (vale_stars), pays XP and is remembered in user://sunvale_stars.cfg. A white
## stag appears within reach of an unsolved ring and leads the way.
## When all seven burn again, Aeterna flowers in gold.

const SAVE := "user://sunvale_stars.cfg"
const RING := 7.6        # radius of the stones (m)
const TOUCH := 1.75      # how close counts as a touch
const HEAR := 15.        # the riddle is heard inside this distance
const REWARD := 60

# Star name, x, z, colour, riddle, stones in the right order, stones that lie.
const CIRCLES := [
	["Star of Counting",-86,441,"ffd27a","From the least to the greatest.",
		["12 ÷ 6","√25","2³","3²","4 × 3","5² − 8","100 ÷ 5"],[]],
	["Star of Primes",-2311,-1901,"ff9d57","Only the primes will answer. Call the smallest first.",
		["13","29","53","97"],["51","57","91"]],
	["Star of the Infinite",-69,-2571,"a9d8ff","As x travels to infinity, the slowest is left behind first.",
		["ln x","√x","x","x²","eˣ","x!","xˣ"],[]],
	["Star of the Unknown",2288,-1672,"ff6b5a","Wake the roots of (x² − 5x + 6)(x² − 2x − 15) = 0, smallest first.",
		["−3","2","3","5"],["−5","1","6"]],
	["Star of Chance",2387,2622,"6df0b4","From the rarest chance to the surest.",
		["two dice:\ndouble six","three coins:\nall heads","one die:\na six","one card:\na heart","one coin:\nheads","one die:\nnot a six","the sun\nreturns"],[]],
	["Star of Sequences",168,2760,"ff9cc4","The path begins 3, 5. Every step is the sum of the two before.",
		["3","5","8","13","21"],["11","18"]],
	["Star of Form",-2309,2095,"b79bff","From the fewest faces to the most.",
		["tetrahedron","square\npyramid","cube","pentagonal\nprism","octahedron","dodecahedron","icosahedron"],[]],
]

@onready var vale = get_parent()
@onready var sky = vale.get_node("Enchantment")
@onready var player = vale.get_node("Player")
@onready var field = vale.get_node("MathField")

var awake := 0                 # bit mask of solved circles
var _rings: Array[Dictionary] = []
var _stag := MeshInstance3D.new()
var _presence := 0.
var _leaving := false
var _rest := 7.                # seconds before the stag shows itself again
var _guided := -1
var _near := -1
var _flat: Shader

func _ready():
	var save := ConfigFile.new()
	if save.load(SAVE) == OK:
		awake = int(save.get_value("stars","awake",0)) & 127
	var library := preload("res://assets/models/vale/wonders.glb").instantiate()
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/vale_wonder.gdshader")
	stone.set_shader_parameter("kind",3)
	stone.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	stone.set_shader_parameter("pigment",vale.GRAIN)
	for i in CIRCLES.size():
		_raise(i,library,stone)
	_stag.mesh = library.get_node("Stag").mesh
	_stag.material_override = _spirit(0)
	_stag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stag.visible = false
	add_child(_stag)
	library.free()
	_publish()

func _exit_tree():
	RenderingServer.global_shader_parameter_set(&"vale_stars",0.)

func _publish():
	RenderingServer.global_shader_parameter_set(&"vale_stars",float(awake))

func _spirit(mode: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_spirit.gdshader")
	if mode > 0:
		# Only the stag writes depth. A beam that did would hide the labels behind it.
		if not _flat:
			_flat = Shader.new()
			_flat.code = mat.shader.code.replace("depth_draw_always","depth_draw_never")
		mat.shader = _flat
	mat.set_shader_parameter("mode",mode)
	mat.set_shader_parameter("pigment",vale.GRAIN)
	return mat

func _solved(i: int) -> bool:
	return (awake>>i)&1 == 1

func _count() -> int:
	var n := 0
	for i in CIRCLES.size():
		n += int(_solved(i))
	return n

func _floor(x: float, z: float) -> Vector3:
	var p := Vector3(x,0,z)
	p.y = vale.ground_height(p)
	return p

# ---------------------------------------------------------------- building

func _raise(i: int, library: Node, stone: Material):
	var row: Array = CIRCLES[i]
	var tint := Color(row[3])
	var c := _floor(row[1],row[2])
	var ring := {"centre":c,"stones":[],"values":[],"step":0,"inside":-1}
	var altar := _mesh(library.get_node("Altar").mesh,stone,c,tint)
	altar.name = "Altar%d" % i
	ring.altar = altar
	var plinth := CollisionShape3D.new()
	plinth.shape = CylinderShape3D.new()
	plinth.shape.radius = 2.1
	plinth.shape.height = 2.4
	plinth.position = c+Vector3.UP*.2
	vale.ground.add_child(plinth)
	# The same shuffle on every visit, so a hint stays true.
	var words: Array = row[5]+row[6]
	var rng := RandomNumberGenerator.new()
	rng.seed = 91+i*17
	for j in range(words.size()-1,0,-1):
		var k := rng.randi_range(0,j)
		var swap = words[j]
		words[j] = words[k]
		words[k] = swap
	for j in words.size():
		var a := TAU*j/words.size()+.3*i
		var p := _floor(c.x+RING*sin(a),c.z+RING*cos(a))
		var node := _mesh(library.get_node("Menhir").mesh,stone,p,tint)
		node.rotation.y = a
		node.scale = Vector3.ONE*rng.randf_range(.92,1.1)
		vale._post(p,.72,3.6)
		var label := Label3D.new()
		label.text = words[j]
		label.font_size = 76 if words[j].length()<8 else 46
		label.outline_size = 16
		label.pixel_size = .0085
		label.modulate = tint.lightened(.55)
		label.outline_modulate = Color(.07,.04,.18)
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		label.position = p+Vector3.UP*4.35
		label.visibility_range_end = 46.
		add_child(label)
		ring.stones.append(node)
		ring.values.append(words[j])
	ring.line = _light_ring(c,tint)
	# A thread of light marks the place from afar, and becomes a pillar once solved.
	var beam := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(9,420)
	quad.center_offset = Vector3(0,210,0)
	beam.mesh = quad
	beam.material_override = _spirit(1)
	beam.position = c
	beam.extra_cull_margin = 10.
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.set_instance_shader_parameter("aura",tint)
	add_child(beam)
	ring.beam = beam
	_rings.append(ring)
	_light(i,1. if _solved(i) else 0.)

func _mesh(mesh: Mesh, mat: Material, p: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = p
	node.visibility_range_end = 480.
	node.set_instance_shader_parameter("aura",tint)
	add_child(node)
	return node

# Ribbons of light that follow the ground between the altar and the stones.
func _light_ring(c: Vector3, tint: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CUTS := 96
	for band in [[RING+1.1,RING+1.9],[3.2,3.8]]:
		for j in CUTS:
			for uv in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var u: float = (j+uv.x)/CUTS
				var r: float = lerpf(band[0],band[1],uv.y)
				var p := _floor(c.x+r*sin(u*TAU),c.z+r*cos(u*TAU))
				tool.set_uv(Vector2(u,uv.y))
				tool.add_vertex(p-c+Vector3.UP*.09)
	var node := _mesh(tool.commit(),_spirit(2),c,tint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# Whole ring at once: 0 asleep, 1 solved.
func _light(i: int, value: float):
	var ring := _rings[i]
	for node in ring.stones:
		node.set_instance_shader_parameter("lit",value)
	ring.altar.set_instance_shader_parameter("lit",value)
	ring.line.set_instance_shader_parameter("presence",value)
	ring.beam.set_instance_shader_parameter("presence",lerpf(.16,1.,value))

# ---------------------------------------------------------------- playing

func _physics_process(_delta):
	if sky.port.hall or not player.controls_enabled:
		return
	var p: Vector3 = player.global_position
	var best := -1
	for i in _rings.size():
		if p.distance_squared_to(_rings[i].centre) < 3600.:
			best = i
	if best < 0:
		_near = -1
		return
	var ring := _rings[best]
	var c: Vector3 = ring.centre
	# Only one ring can be near: every grass layer shares its clearing.
	for mat in vale.meadow:
		mat.set_shader_parameter("clearing",Vector4(c.x,c.z,RING+3.4,0.))
	var away := Vector2(p.x-c.x,p.z-c.z).length()
	if away > HEAR+4.:
		_near = -1
	elif away < HEAR and _near != best:
		_near = best
		if _solved(best):
			sky.whisper(CIRCLES[best][0],"It burns in the sky again, because of you.",Color(CIRCLES[best][3]),4.)
		else:
			sky.whisper(CIRCLES[best][0],CIRCLES[best][4],Color(CIRCLES[best][3]),9.)
	if _solved(best):
		return
	var touched := -1
	for j in ring.stones.size():
		var q: Vector3 = ring.stones[j].position
		if Vector2(p.x-q.x,p.z-q.z).length() < TOUCH:
			touched = j
	if touched != ring.inside:
		ring.inside = touched
		if touched >= 0:
			_touch(best,touched)

func _touch(i: int, j: int):
	var ring := _rings[i]
	var order: Array = CIRCLES[i][5]
	var place := order.find(ring.values[j])
	if place >= 0 and place < ring.step:
		return # already singing
	var tint := Color(CIRCLES[i][3])
	if place != ring.step:
		ring.step = 0
		_light(i,0.)
		sky.whisper("The stones fall silent",CIRCLES[i][4],Color("b9a9d8"),7.)
		return
	ring.step += 1
	_wake(ring.stones[j])
	ring.altar.set_instance_shader_parameter("lit",float(ring.step)/order.size())
	ring.line.set_instance_shader_parameter("presence",float(ring.step)/order.size())
	if ring.step < order.size():
		sky.whisper("%d of %d" % [ring.step,order.size()],CIRCLES[i][4],tint,5.)
		return
	awake |= 1<<i
	var save := ConfigFile.new()
	save.set_value("stars","awake",awake)
	save.save(SAVE)
	_light(i,1.)
	_publish()
	field.award_xp(REWARD)
	if _count() == CIRCLES.size():
		sky.whisper("The sky is whole","Seven stars burn over Sunvale. On the lake, Aeterna is flowering in gold.",Color("ffdf8f"),11.)
	else:
		sky.whisper(CIRCLES[i][0]+"  ·  %d of 7" % _count(),"It rises, and takes its old place above the mountains.  +%d XP" % REWARD,tint,8.)

func _wake(node: MeshInstance3D):
	var tween := create_tween()
	tween.tween_method(func(v): node.set_instance_shader_parameter("lit",v),0.,1.6,.35)
	tween.tween_method(func(v): node.set_instance_shader_parameter("lit",v),1.6,1.,.8)

## Cards and creatures keep out of the rings (kingdom_field.gd).
func blocks_encounter(point: Vector3) -> bool:
	return occupied(point)

static func occupied(p: Vector3) -> bool:
	for row in CIRCLES:
		if Vector2(p.x-row[1],p.z-row[2]).length_squared() < 324.:
			return true
	return false

# ---------------------------------------------------------------- the white stag

func _process(delta: float):
	if sky.port.hall:
		_stag.visible = false
		_presence = 0.
		return
	if not _stag.visible:
		_rest -= delta
		if _rest <= 0.:
			_rest = 1.2
			_appear()
		return
	var p: Vector3 = player.global_position
	var gap := p.distance_to(_stag.position)
	# It waits, then unravels when you come close or lose the way.
	if _presence >= 1. and (gap<9. or gap>62. or _solved(_guided)):
		_leaving = true
	_presence = move_toward(_presence,0. if _leaving else 1.,delta*(1.1 if _leaving else .8))
	_stag.set_instance_shader_parameter("presence",_presence)
	if _leaving and _presence <= 0.:
		_stag.visible = false
		_leaving = false
		_rest = .9

func _appear():
	var p: Vector3 = player.global_position
	_guided = -1
	var best := 640.
	for i in _rings.size():
		var d := p.distance_to(_rings[i].centre)
		if not _solved(i) and d < best:
			best = d
			_guided = i
	# No ring within reach, or already standing at it.
	if _guided < 0 or best < 24.:
		return
	var goal: Vector3 = _rings[_guided].centre
	var heading := atan2(goal.x-p.x,goal.z-p.z)
	var stride := minf(27.,best-11.)
	for turn in [0.,.3,-.3,.6,-.6,.95,-.95]:
		var spot := _floor(p.x+sin(heading+turn)*stride,p.z+cos(heading+turn)*stride)
		if spot.y<.5 or absf(spot.y-p.y)>15. or preload("res://scripts/region/vale_wonders.gd").occupied(spot):
			continue
		_stag.position = spot
		# Its body points along the way, its head is turned back toward you.
		_stag.rotation.y = atan2(p.x-goal.x,p.z-goal.z)+.55
		_stag.set_instance_shader_parameter("aura",Color(CIRCLES[_guided][3]).lerp(Color("a8d4ff"),.65))
		_presence = 0.
		_stag.visible = true
		if not has_meta("met"):
			set_meta("met",true)
			sky.whisper("A white stag is watching you","Seven stars have fallen from Sunvale's sky. Follow it to the nearest.",Color("cfe6ff"),8.)
		return
