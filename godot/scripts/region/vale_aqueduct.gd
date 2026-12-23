extends "res://scripts/region/vale_formations.gd"
## Seven bays over the western lake. The arch ribs, coping and lantern
## galleries share one surface. Only the eight footings obstruct wading.
const START := Vector3(-294,0,6)
const BAY := 32.
const LIME := Color(.265,.221,.171)
const TRIM := Color(.55,.48,.36)
const BLUE := Color(.026,.108,.154)
const GOLD := Color(.78,.41,.081)
const LAMP := Color(1.,.51,.13)

static func reserved(p: Vector2, margin: float) -> bool:
	return absf(p.x-START.x-3.5*BAY)<10.+3.5*BAY+margin and absf(p.y-START.z-4.)<13.+margin

func build(vale):
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_aqueduct.gdshader")
	mat.set_shader_parameter("stone",preload("res://assets/models/vale/ashlar.png"))
	mat.set_shader_parameter("noise_map",vale.GRAIN)
	_start()
	for i in 8:
		var p := Vector3.RIGHT*i*BAY
		_pier(p)
		if i<7:
			_arch(p+Vector3.RIGHT*BAY*.5)
		if i in [0,7]:
			_gallery(p+Vector3.UP*39.)
		else:
			_spire(p+Vector3.UP*39.,1.35 if i in [3,4] else .83)
		vale._box(START+p+Vector3.UP*8.,Vector3(7.5,22.,10.))
	_mount(vale,mat,"Aqueduct",true)
	_start()
	# The river shader uses these same origins for shade, froth and reflection.
	var outlets := Vector2(2.,5.)*BAY+Vector2.ONE*START.x
	vale.lake.set_shader_parameter("span",Vector3(START.x,START.z,BAY))
	vale.lake.set_shader_parameter("outlets",outlets)
	for x in [outlets.x,outlets.y]:
		_fall(Vector3(x-START.x,37.5,6.))
	_mount(vale,mat,"Spillways",false)

func _mount(vale, mat: Material, label: String, solid: bool):
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = mat
	node.position = START
	node.visibility_range_end = 2100.
	if not solid:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vale.add_child(node)

func _panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,kind := 0):
	_face(a,b,c,col,kind)
	_face(a,c,d,col,kind)

func _block(p: Vector3, size: Vector3, col: Color, kind := 0):
	var half := size*.5
	var x := Vector3.RIGHT*half.x
	var z := Vector3.BACK*half.z
	var y := Vector3.UP*half.y
	for pair in [[x,y],[y,z],[z,x]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		var offset := a.cross(b).normalized()*half
		for side in [-1,1]:
			var q: Vector3 = p+offset*side
			var edge: Vector3 = side*b
			_panel(q-a-edge,q-a+edge,q+a+edge,q+a-edge,col,kind)

func _pier(p: Vector3):
	_block(p+Vector3.UP*18.,Vector3(5.4,40.,6.),LIME)
	_block(p+Vector3.UP*1.,Vector3(7.6,6.,10.),LIME*.68)
	_block(p+Vector3.UP*4.,Vector3(7.9,.66,10.4),TRIM)
	for s in [-1,1]:
		var rib: Vector3 = p+Vector3.BACK*3.25*s
		_profile(rib,Basis.IDENTITY,8,[[4,1.66],[5,1.41],[16,1.13],[16.4,1.6],[17.3,1.6],[17.7,1.28],[34,.94],[35.5,1.74],[36,1.74]],TRIM)
		_profile(rib,Basis.IDENTITY,8,[[16.5,1.64],[16.92,1.64]],GOLD,1)
	_block(p+Vector3.UP*36.6,Vector3(7.5,1.8,12.1),TRIM)
	_block(p+Vector3.UP*38.1,Vector3(7.1,1.2,7.5),BLUE)
	_block(p+Vector3.UP*38.92,Vector3(8.,.45,8.),TRIM)

func _arch(mid: Vector3):
	# A shadowed soffit under a double band of projecting voussoirs.
	var back := Vector3.BACK*3.
	var top := mid+Vector3.UP*35.
	for j in 18:
		var a := PI*j/18.
		var b := PI*(j+1)/18.
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		var l := mid+Vector3.UP*17.+u*13.3
		var r := mid+Vector3.UP*17.+v*13.3
		_panel(l+back,l-back,r-back,r+back,LIME*.52)
		for s in [-1,1]:
			var z: Vector3 = back*s
			_panel(l+z,r+z,top+z+Vector3.RIGHT*(r.x-mid.x),top+z+Vector3.RIGHT*(l.x-mid.x),LIME)
			var lip: Vector3 = z*1.12
			_panel(l+z,r+z,r+lip,l+lip,TRIM*.68)
			_panel(l+lip,r+lip,r+lip+v*1.32,l+lip+u*1.32,TRIM*(.84 if j%2 else 1.))
			_panel(l+lip+u*1.32,r+lip+v*1.32,r+z+v*1.7,l+z+u*1.7,BLUE)
	_block(top+Vector3.UP*1.5,Vector3(27.,3.,6.2),LIME)
	_block(top+Vector3.UP*.1,Vector3(27.,.74,7.4),TRIM)
	for s in [-1,1]:
		var rail: Vector3 = top+Vector3.BACK*s*3.1
		_block(rail+Vector3.UP*3.1,Vector3(27.,.63,.69),BLUE)
		_block(rail+Vector3.UP*3.5,Vector3(27.,.18,.78),GOLD,1)
		_block(rail-Vector3.UP*2.,Vector3(1.65,4.6,1.17),TRIM)
		for j in range(-4,5):
			_block(rail+Vector3(j*2.88,1.65,s*.11),Vector3(1.81,1.37,.17),BLUE)
			_block(rail+Vector3(j*2.88,1.65,s*.24),Vector3(.32,.93,.14),LAMP,2)

func _spire(p: Vector3, k: float):
	_profile(p,Basis.IDENTITY.scaled(Vector3.ONE*k),8,[[0,2.1],[.6,2.1],[1,1.36],[5,1.18],[5.3,1.8],[5.8,1.8]],TRIM)
	_profile(p,Basis.IDENTITY.scaled(Vector3.ONE*k),8,[[5.8,1.9],[7,1.1],[11,.16]],BLUE)
	_profile(p,Basis.IDENTITY.scaled(Vector3.ONE*k),8,[[10,.31],[11.3,.51],[13.2,0]],GOLD,1)

func _gallery(p: Vector3):
	_profile(p,Basis.IDENTITY,12,[[0,3.8],[1,5.6],[2,5.6],[2,0]],TRIM)
	for i in 8:
		var foot := p+Basis(Vector3.UP,i*TAU/8.).x*4.4
		_profile(foot,Basis.IDENTITY,6,[[2,.76],[3,.76],[3.3,.45],[10,.45],[11,.87]],TRIM)
	_profile(p,Basis.IDENTITY,12,[[3,0],[6,1.57],[10,0]],LAMP,2)
	_profile(p,Basis.IDENTITY,16,[[11,0],[11,5.9],[12,6.3],[13,5.8],[13,0]],TRIM)
	_profile(p,Basis.IDENTITY,16,[[13,5.5],[15,5.3],[17,4.4],[19,2.7],[21,.64]],BLUE)
	for i in 8:
		var spoke := Basis(Vector3.UP,i*TAU/8.).x
		var base := p+spoke*5.6+Vector3.UP*13.
		var bend := p+spoke*4.58+Vector3.UP*17.
		_rod(base,bend,.14,GOLD,1)
		_rod(bend,p+Vector3.UP*21.6,.14,GOLD,1)
	_profile(p,Basis.IDENTITY,8,[[20,.63],[21,1.3],[23,.46],[29,0]],GOLD,1)

func _fall(lip: Vector3):
	# Horizontal velocity stays constant as the water accelerates downward.
	for j in 14:
		var t := j/14.
		var u := (j+1)/14.
		var a := lip+Vector3(0,-38.*t*t,9.*t)
		var b := lip+Vector3(0,-38.*u*u,9.*u)
		var x := Vector3.RIGHT*(3.+1.8*t*t)
		var y := Vector3.RIGHT*(3.+1.8*u*u)
		_face(a-x,a+x,b+y,Color.WHITE,3,t,t,u)
		_face(a-x,b+y,b-y,Color.WHITE,3,t,u,u)
	# Two irregular crowns of broken water hide the join with the lake.
	var pool := Vector3(lip.x,0,lip.z+9.)
	for i in 2:
		var stretch := Basis.IDENTITY.scaled(Vector3(1.48,1.,1.))
		var height := 1.65+i*1.52
		_profile(pool,stretch,18,[[-.2,5.6-i*1.8],[.44,4.2-i],[height,2.4+i*.44]],Color.WHITE,4)
