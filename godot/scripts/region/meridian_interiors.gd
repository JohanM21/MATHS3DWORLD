extends RefCounted
## Eight actual display rooms, modelled in local metres. +Z faces the street.
## Each fit-out is built once. Fine inventory never enters the mirror pass.
const WIDTH := 9.6
const HEIGHT := 4.2
const DEPTH := 4.5
const STEEL := Color(.31,.36,.4)
const SILVER := Color(.73,.76,.81)
const INK := Color(.026,.034,.045)
const IRON := Color(.093,.115,.126)
const WHITE := Color(.85,.89,.86)
const BRASS := Color(.71,.347,.082)
const WOOD := Color(.37,.114,.046)
const RUBY := Color(.73,.025,.014)
const TEAL := Color(.01,.39,.45)
const COPPER := Color(.83,.176,.025)
const IVORY := Color(1.,.865,.63)
const FIRE := Color(1.,.185,.018)
const CYAN := Color(.04,.79,1.)
const SOURCES := [Color(1.,.49,.18),Color(.46,.93,1.),Color(1.,.25,.126),Color(1.,.82,.48),Color(.18,.48,1.),Color(1.,.32,.047),Color(1.,.65,.32),Color(.42,.73,1.)]
const NAMES := ["KAI     /     RAMEN","KAZE    +    CLINIC","R E L A Y","24    /    MART","V A N T A","F O R G E","A U R U M","O R B I T A L"]
# UV2.x selects a finish in meridian_interior. UV2.y carries lamp intensity.
enum { MATTE, METAL, TILE, TIMBER, DECK, EMIT, SCOPE, VENTS, BOTTLE, RACK, CONTACT, STONE, PAPER }
var rooms := {}
var primitives := {}
var pane: QuadMesh
var shell: SurfaceTool
var stock: SurfaceTool
var fine := false
var tone: Color
var trim: Color

func place(city, p: Vector3, id: int, width := WIDTH, height := HEIGHT, nameplate := "") -> void:
	if not rooms.has(id):
		_build(id)
	var anchor: Transform3D = city.frame
	var pose := anchor*Transform3D(Basis.from_scale(Vector3(width/WIDTH,height/HEIGHT,1.)),p)
	for i in 3:
		var part := MeshInstance3D.new()
		part.mesh = rooms[id][i] if i<2 else pane
		part.transform = pose
		if i==2:
			part.position.y += height*.5
			part.set_instance_shader_parameter("tint",SOURCES[id])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 100. if i==0 else (28. if i==1 else 47.)
		part.layers = 8 if i==0 else 1
		city.streets.add_child(part)
	# A solid rear wall keeps distant rows closed as their props cull.
	city._box(p+Vector3(0,height*.5,-4.55),Vector3(width,height,.1),INK)
	city.frame = pose
	var sign_text: String = NAMES[id] if nameplate.is_empty() else nameplate
	city._sign(Vector3(0,3.32 if id==2 else 3.015,-4.255),sign_text,.455,SOURCES[id]*2.05,47.)
	if id==0:
		for j in 3:
			city._sign(Vector3(-2.31+j*2.31,2.2,-4.198),["SHIO   /   08","MISO   /   10","SOBA   /   12"][j],.181,IVORY,24.)
	if id==3:
		for j in 4:
			city._sign(Vector3(-3.21+j*2.14,2.51,-3.63),["01   COLD","02   TEA","03   SODA","04   TONIC"][j],.156,IVORY,24.)
	city.frame = anchor

func _build(id: int) -> void:
	if not pane:
		pane = QuadMesh.new()
		pane.size = Vector2(WIDTH,HEIGHT)
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://shaders/meridian_window.gdshader")
		pane.material = glass
	tone = SOURCES[id]
	trim = [WOOD,WHITE,IRON,STEEL,INK,IRON,BRASS,STEEL][id]
	shell = SurfaceTool.new()
	stock = SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	stock.begin(Mesh.PRIMITIVE_TRIANGLES)
	fine = false
	_room(id)
	match id:
		0: _noodle_bar()
		1: _prosthetics()
		2: _repair()
		3: _grocer()
		4: _servers()
		5: _fabricator()
		6,7: _reception(id)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/meridian_interior.gdshader")
	material.set_shader_parameter("tint",tone)
	rooms[id]=[]
	for st in [shell,stock]:
		st.index()
		var mesh: ArrayMesh = st.commit()
		mesh.surface_set_material(0,material)
		rooms[id].append(mesh)
	shell = null
	stock = null

# Reuse primitive vertices. Transform normals separately for nonuniform scaling.
func _part(key: String, p: Vector3, size: Vector3, col: Color, kind: int, light: float, b: Basis) -> void:
	if not primitives.has(key):
		var primitive: PrimitiveMesh
		match key:
			"box": primitive = BoxMesh.new()
			"orb":
				var sphere := SphereMesh.new()
				sphere.radial_segments=14
				sphere.rings=7
				primitive=sphere
			"ring":
				var ring := TorusMesh.new()
				ring.outer_radius=.5
				ring.inner_radius=.462
				ring.rings=36
				ring.ring_segments=6
				primitive=ring
			_:
				var cyl := CylinderMesh.new()
				cyl.radial_segments=10 if key=="pin" else 22
				cyl.height=1.
				cyl.rings=0
				primitive=cyl
		primitives[key]=primitive.get_mesh_arrays()
	var a: Array=primitives[key]
	var st := stock if fine else shell
	st.set_color(col)
	st.set_uv2(Vector2(kind,light))
	var v: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	for i in a[Mesh.ARRAY_INDEX]:
		st.set_normal(b*(n[i]/size).normalized())
		# BoxMesh packs six faces into an atlas. Each physical display needs
		# its own full UV range for waveforms, labels and contact shading.
		if key=="box":
			var pt:=v[i]
			var face:=n[i].abs()
			if face.z>.5:
				st.set_uv(Vector2(.5+pt.x,.5-pt.y))
			elif face.y>.5:
				st.set_uv(Vector2(.5+pt.x,.5+pt.z))
			else:
				st.set_uv(Vector2(.5+pt.z,.5-pt.y))
		else:
			st.set_uv(uv[i])
		st.add_vertex(p+b*(v[i]*size))

func _box(p: Vector3,size: Vector3,c: Color,kind:=MATTE,b:=Basis.IDENTITY) -> void:
	_part("box",p,size,c,kind,0.,b)

func _lit(p: Vector3,size: Vector3,c: Color,strength:=1.6) -> void:
	_part("box",p,size,c,EMIT,strength,Basis.IDENTITY)

func _round(p: Vector3,d: float,h: float,c: Color,kind:=METAL,strength:=1.,b:=Basis.IDENTITY) -> void:
	_part("pin" if d<.2 else "round",p,Vector3(d,h,d),c,kind,strength,b)

func _rod(a: Vector3,b: Vector3,d: float,c: Color,kind:=METAL) -> void:
	var direction := b-a
	var turn := Basis(Quaternion(Vector3.UP,direction.normalized()))
	_round((a+b)*.5,d,direction.length(),c,kind,1.,turn)

func _halo(p: Vector3,d: float,c: Color,b:=Basis.IDENTITY) -> void:
	_part("ring",p,Vector3(d,d*.71,d),c,EMIT,2.,b)

func _shadow(x: float,z: float,w: float,d: float) -> void:
	_box(Vector3(x,.119,z),Vector3(w,.005,d),INK,CONTACT)

func _monitor(p: Vector3,w: float,h: float,c: Color) -> void:
	_box(p,Vector3(w,h,.14),INK,METAL)
	_box(p+Vector3.BACK*.077,Vector3(w-.057,h-.062,.018),c,SCOPE)
	_lit(p+Vector3(w*.42,-h*.48,.075),Vector3(.034,.009,.012),CYAN)

func _room(id: int) -> void:
	var lining: int = [TIMBER,TILE,METAL,TILE,VENTS,METAL,STONE,METAL][id]
	_box(Vector3(0,.052,-2.25),Vector3(9.6,.128,4.5),Color(.28,.296,.29),DECK)
	_box(Vector3(0,4.112,-2.25),Vector3(9.6,.176,4.5),IRON,METAL)
	_box(Vector3(0,2.1,-4.434),Vector3(9.6,4.2,.124),trim,lining)
	var y := 3.32 if id==2 else 3.02
	_box(Vector3(0,y,-4.32),Vector3(5.58,.743,.113),INK,METAL)
	_lit(Vector3(0,y-.363,-4.251),Vector3(5.48,.021,.037),tone)
	for s in [-1,1]:
		_box(Vector3(s*4.74,2.1,-2.25),Vector3(.117,4.2,4.5),trim,lining)
		_box(Vector3(s*4.59,2.07,-.12),Vector3(.22,4.1,.24),IRON,METAL)
		_lit(Vector3(s*4.461,2.13,-.171),Vector3(.033,3.66,.08),tone,.73)
		for j in 3:
			_box(Vector3(s*4.64,2.,-.8-j*1.35),Vector3(.127,4.,.093),IRON,METAL)
		_box(Vector3(s*3.89,3.69,-2.24),Vector3(.68,.48,4.21),STEEL,VENTS)
		_lit(Vector3(s*3.57,3.426,-2.24),Vector3(.054,.051,4.13),tone)
	for j in 3:
		var z := -.56-j*1.62
		_box(Vector3(0,3.846,z),Vector3(8.7,.26,.23),INK,METAL)
		if id!=0 or j!=0:
			_lit(Vector3(0,3.694,z),Vector3(6.88,.056,.117),tone,1.93)
	# Cable trays, pipe collars and glazing fasteners below eye level.
	fine = true
	for j in 5:
		var x := 2.98-j*.245
		_rod(Vector3(x,3.62,-4.33),Vector3(x,3.62,-.09),.071,BRASS if j==2 else STEEL)
	for j in 16:
		_box(Vector3(-4.22+j*.56,3.93,-2.24),Vector3(.042,.14,4.37),STEEL,METAL)
	for s in [-1,1]:
		for j in 6:
			_box(Vector3(4.602*s,.41+j*.62,-.005),Vector3(.11,.047,.03),SILVER,METAL)
	fine = false

func _noodle_bar() -> void:
	_box(Vector3(0,.614,-2.16),Vector3(8.35,1.,.73),WOOD,TIMBER)
	_box(Vector3(0,1.176,-2.16),Vector3(8.6,.128,.94),BRASS,TIMBER)
	_lit(Vector3(0,1.085,-1.774),Vector3(8.28,.036,.055),FIRE)
	_box(Vector3(0,.59,-3.911),Vector3(8.81,.94,.76),STEEL,METAL)
	_box(Vector3(0,1.09,-3.867),Vector3(8.92,.08,.92),SILVER,METAL)
	for i in 3:
		_box(Vector3(-2.31+i*2.31,2.2,-4.254),Vector3(2.16,.52,.094),RUBY,TIMBER)
	for s in [-1,1]:
		for j in 3:
			_box(Vector3(3.96*s,1.62+j*.72,-4.083),Vector3(1.25,.075,.49),WOOD,TIMBER)
	_box(Vector3(4.29,1.24,-3.42),Vector3(.58,2.24,1.09),STEEL,VENTS)
	for j in 6:
		var x := -3.49+j*1.396
		_shadow(x,-1.08,.72,.69)
		_round(Vector3(x,.161,-1.08),.423,.092,INK)
		_round(Vector3(x,.498,-1.08),.113,.62,STEEL)
		_round(Vector3(x,.815,-1.08),.517,.123,RUBY,MATTE)
		_round(Vector3(x,.754,-1.08),.486,.033,BRASS)
		var lantern := Vector3(x,3.18,-1.76)
		_rod(lantern+Vector3.UP*.286,lantern+Vector3.UP*1.,.029,INK)
		_part("orb",lantern,Vector3(.47,.68,.47),IVORY if j%3==0 else FIRE,PAPER,1.34,Basis.IDENTITY)
		for s in [-1,1]:
			_round(lantern+Vector3.UP*s*.338,.287,.066,INK)
		fine = true
		_round(Vector3(x,1.316,-1.99),.314,.14,WHITE,MATTE)
		_round(Vector3(x,1.386,-1.99),.287,.014,WOOD,MATTE)
		for k in 2:
			_rod(Vector3(x+.08,1.39,-1.99),Vector3(x+.23+k*.052,1.67,-2.04),.013,BRASS)
		_round(Vector3(x-.34,1.33,-2.),.118,.18,INK)
		_rod(Vector3(x,.34,-1.08),Vector3(x,.34,-.81),.035,SILVER)
		_round(Vector3(x,1.276,-3.84),.45,.29,STEEL)
		_round(Vector3(x,1.443,-3.84),.497,.038,SILVER)
		_round(Vector3(x,1.49,-3.84),.092,.057,INK)
		fine = false
	fine = true
	for j in 37:
		_box(Vector3(-4.+j*.222,.61,-1.777),Vector3(.059,.875,.044),BRASS,TIMBER)
	for s in [-1,1]:
		for j in 12:
			var p := Vector3(3.52*s+(j%4)*.26*s,1.837+(j/4)*.72,-4.)
			_round(p,.151,.353,TEAL if j%2 else IVORY,BOTTLE)
			_round(p+Vector3.UP*.22,.071,.11,BRASS)

func _arm(p: Vector3,s: int,c: Color,tool: bool) -> void:
	var joints := [p,p+Vector3(.1*s,.48,0),p+Vector3(.73*s,1.15,-.17),p+Vector3(-.18*s,1.61,.14),p+Vector3(-.48*s,1.21,.38)]
	_round(p,.66,.187,IRON)
	for i in 4:
		var a: Vector3 = joints[i]
		var b: Vector3 = joints[i+1]
		var radius := .269-.034*i
		_rod(a,b,radius,c)
		_rod(a.lerp(b,.55),a.lerp(b,.68),radius+.036,INK)
		_rod(a+Vector3.BACK*.154,b+Vector3.BACK*.154,.044,SILVER)
		var joint := Basis(Vector3.RIGHT,PI*.5)
		_round(b,radius+.119,.353,IRON,METAL,1.,joint)
		_round(b+Vector3.BACK*.192,radius+.035,.053,c,METAL,1.,joint)
		_round(b+Vector3.BACK*.226,.091,.022,tone,EMIT,2.,joint)
	var end: Vector3 = joints.back()
	if tool:
		_round(end+Vector3.DOWN*.244,.163,.42,STEEL)
		_round(end+Vector3.DOWN*.502,.018,.138,FIRE,EMIT,3.)
	else:
		_part("orb",end+Vector3.DOWN*.177,Vector3(.29,.326,.139),WHITE,METAL,0.,Basis.IDENTITY)
		for j in 4:
			var knuckle := end+Vector3(-.114+j*.071,-.272,.014)
			_rod(knuckle,knuckle+Vector3.DOWN*.13,.051,WHITE)
			_rod(knuckle+Vector3.DOWN*.13,knuckle+Vector3(0,-.183,.074),.048,SILVER)
		_rod(end+Vector3.DOWN*.13,end+Vector3(.18*s,-.25,.085),.075,WHITE)

func _prosthetics() -> void:
	# Two articulated prostheses flank a reclining treatment bed and scanner.
	for s in [-1,1]:
		var p := Vector3(s*2.76,.115,-1.73)
		_shadow(p.x,p.z,1.88,1.72)
		_round(p+Vector3.UP*.327,1.31,.642,WHITE)
		_round(p+Vector3.UP*.67,1.32,.055,CYAN,EMIT,1.9)
		_arm(p+Vector3.UP*.758,s,WHITE,false)
		_monitor(Vector3(s*2.96,2.02,-4.23),2.1,1.11,CYAN)
		_box(Vector3(s*2.93,.746,-3.87),Vector3(2.65,1.26,.91),WHITE,METAL)
		for j in 4:
			_box(Vector3(s*2.93,.421+j*.267,-3.405),Vector3(2.46,.049,.043),IRON)
	_halo(Vector3(0,1.62,-3.42),2.08,CYAN,Basis(Vector3.RIGHT,PI*.5))
	_round(Vector3(0,.415,-2.29),.72,.59,SILVER)
	_box(Vector3(0,.814,-1.94),Vector3(1.21,.27,1.89),WHITE,METAL)
	_box(Vector3(0,.984,-1.94),Vector3(1.06,.163,1.76),TEAL)
	_box(Vector3(0,1.47,-2.96),Vector3(1.06,1.32,.24),TEAL,MATTE,Basis(Vector3.RIGHT,-.41))
	_box(Vector3(0,2.08,-3.14),Vector3(.66,.36,.33),WHITE)
	fine = true
	for s in [-1,1]:
		for i in 5:
			_lit(Vector3(4.562*s,1.8,-1.-i*.71),Vector3(.086,2.71,.095),CYAN,.68)
		_box(Vector3(.625*s,1.15,-1.94),Vector3(.116,.083,1.52),STEEL,METAL)
		for j in 3:
			_round(Vector3(.625*s,1.,-1.29-.65*j),.052,.27,STEEL)

func _repair() -> void:
	for j in 3:
		_box(Vector3(0,.29+j*.86,-3.81),Vector3(8.89,.083,1.04),STEEL,METAL)
		for i in 7:
			var x := i*1.215-3.65
			var p := Vector3(x,.712+j*.86,-3.72)
			_box(p,Vector3(1.159,.731,.73),STEEL if (i+j)%3 else IRON,METAL)
			_monitor(p+Vector3(-.075,0,.395),.913,.62,[CYAN,IVORY,FIRE,TEAL][(i+j)%4])
			fine = true
			for k in 2:
				_rod(p+Vector3(.473,.103-k*.2,.36),p+Vector3(.473,.103-k*.2,.436),.106,INK)
			fine = false
	for i in 3:
		var p := Vector3(i*2.98-2.98,.11,-1.37)
		_shadow(p.x,p.z,2.67,1.02)
		_box(p+Vector3.UP*.48,Vector3(2.68,.948,.86),IRON,VENTS)
		_box(p+Vector3.UP*1.,Vector3(2.79,.11,1.),COPPER,METAL)
		_monitor(p+Vector3(-.49,1.417,.07),1.,.69,CYAN)
		_box(p+Vector3(.52,1.27,.086),Vector3(.71,.43,.65),STEEL,VENTS)
		fine = true
		for j in 6:
			_box(p+Vector3(-1.11+j*.41,.53,.444),Vector3(.36,.75,.054),STEEL,METAL)
			_lit(p+Vector3(-1.11+j*.41,.79,.48),Vector3(.17,.032,.024),FIRE)
		fine = false
	fine = true
	for j in 6:
		var a := Vector3(-4.3,3.8,-1.83-j*.29)
		for i in 13:
			var u := (i+1)/13.
			var b := Vector3(-4.3+u*5.31,3.8-(.32+.045*j)*sin(PI*u),-1.83-j*.29)
			_rod(a,b,.031,INK if j%3 else RUBY)
			a=b

func _grocer() -> void:
	var products := [TEAL,RUBY,IVORY,BRASS,Color(.11,.35,.21),Color(.166,.181,.64)]
	for i in 4:
		var x := -3.21+i*2.14
		_box(Vector3(x,1.51,-4.01),Vector3(2.093,2.52,.641),IRON,METAL)
		_box(Vector3(x,1.321,-3.67),Vector3(1.97,1.98,.058),WHITE,TILE)
		for s in [-1,1]:
			_lit(Vector3(x+.954*s,1.321,-3.36),Vector3(.024,1.99,.052),IVORY)
		for j in 5:
			var y := .369+j*.392
			_box(Vector3(x,y,-3.49),Vector3(1.89,.054,.379),INK,METAL)
			_lit(Vector3(x,y-.019,-3.294),Vector3(1.832,.024,.021),IVORY,.86)
			fine=true
			for k in 8:
				var p := Vector3(x-.791+.225*k,y+.161,-3.474)
				var ink: Color = products[(i*3+j+k/3)%6]
				if i%2==0:
					_round(p,.156,.266,ink,BOTTLE)
					_round(p+Vector3.UP*.14,.143,.024,SILVER,METAL)
				else:
					_box(p,Vector3(.19,.28,.145),ink,BOTTLE)
			fine=false
	for s in [-1,1]:
		var aisle := Vector3(s*2.45,.115,-1.47)
		_shadow(aisle.x,aisle.z,3.54,1.28)
		_box(aisle+Vector3.UP*.45,Vector3(3.21,.91,.98),IRON,VENTS)
		_box(aisle+Vector3.UP*.94,Vector3(3.27,.09,1.05),IVORY,METAL)
		for j in 3:
			var h := .988+j*.21
			var z := .33-.315*j
			_box(aisle+Vector3(0,h-.107,z),Vector3(3.13,.214,.311),STEEL,METAL)
			_box(aisle+Vector3(0,h,z+.152),Vector3(3.09,.046,.026),INK)
			fine=true
			for i in 10:
				var p := aisle+Vector3((i-4.5)*.298,h,z)
				var col: Color = products[(i/3+j+2*s+6)%6]
				_box(p+Vector3(0,0,.168),Vector3(.13,.036,.009),IVORY)
				if (i/3+j)%2==0:
					_round(p+Vector3.UP*.15,.18,.3,col,BOTTLE)
					_round(p+Vector3.UP*.34,.091,.083,col)
					_round(p+Vector3.UP*.395,.099,.034,SILVER)
				else:
					_box(p+Vector3.UP*.172,Vector3(.246,.345,.216),col,BOTTLE)
			fine=false
		_lit(aisle+Vector3(0,.866,.5),Vector3(3.11,.03,.021),tone)

func _servers() -> void:
	for i in 7:
		var x := (i-3)*1.249
		_box(Vector3(x,1.39,-3.771),Vector3(1.15,2.55,.93),INK,METAL)
		_box(Vector3(x,1.39,-3.296),Vector3(1.07,2.46,.05),CYAN,RACK)
	for s in [-1,1]:
		for i in 2:
			var p := Vector3(s*(2.45+i*1.17),1.71,-1.287)
			_box(p,Vector3(1.12,3.19,1.38),STEEL,VENTS)
			_box(p+Vector3.BACK*.706,Vector3(1.01,2.92,.048),CYAN,RACK)
			_lit(p+Vector3(.54,.02,.71),Vector3(.037,2.97,.047),CYAN,.79)
			fine=true
			for j in 9:
				_box(p+Vector3(0,-1.38+j*.336,.744),Vector3(1.08,.04,.063),IRON,METAL)
			fine=false
		_lit(Vector3(1.55*s,.134,-2.16),Vector3(.039,.043,4.03),CYAN)
		_round(Vector3(0,.41 if s<0 else 3.49,-1.78),1.91,.54,IRON,VENTS)
	for j in 5:
		_halo(Vector3(0,.715+j*.582,-1.78),1.43,CYAN)
	_part("orb",Vector3(0,1.91,-1.78),Vector3(.91,.91,.91),CYAN,SCOPE,1.,Basis.IDENTITY)

func _fabricator() -> void:
	for i in 2:
		var x := -2.04+4.08*i
		_box(Vector3(x,.52,-2.19),Vector3(3.72,.81,2.4),IRON,VENTS)
		_box(Vector3(x,.97,-2.19),Vector3(3.81,.16,2.54),STEEL,METAL)
		_box(Vector3(x,3.37,-2.19),Vector3(3.82,.31,2.36),COPPER,METAL)
		_lit(Vector3(x,3.193,-2.19),Vector3(3.42,.06,.29),IVORY)
		for s in [-1,1]:
			_box(Vector3(x+s*1.76,2.14,-1.12),Vector3(.186,2.37,.19),INK,METAL)
			_lit(Vector3(x+s*1.76,2.14,-1.01),Vector3(.034,2.24,.014),FIRE)
			_arm(Vector3(x+s*.876,1.049,-2.42),s,COPPER,true)
		_round(Vector3(x,1.256,-2.04),1.39,.42,STEEL)
		_halo(Vector3(x,1.478,-2.04),1.2,FIRE)
		_monitor(Vector3(x,.564,-.896),1.18,.54,FIRE)
		fine = true
		for j in 23:
			var a := j*TAU/23.
			var p := Vector3(x+.562*sin(a),1.546,-2.04+.562*cos(a))
			_box(p,Vector3(.12,.22,.141),BRASS,METAL,Basis(Vector3.UP,a))
		fine = false

func _reception(id: int) -> void:
	for j in 17:
		_box(Vector3(-4.4+j*.55,1.37,-4.29),Vector3(.187,2.48,.115),BRASS if id==6 else STEEL,METAL)
	_box(Vector3(0,.61,-3.15),Vector3(4.69,.99,.67),INK,STONE)
	_box(Vector3(0,1.126,-3.15),Vector3(4.85,.13,.76),WHITE,STONE)
	_lit(Vector3(0,1.,-2.807),Vector3(4.62,.041,.045),tone)
	_monitor(Vector3(1.49,1.457,-3.13),.899,.51,tone)
	for s in [-1,1]:
		var x: float = 3.29*s
		_box(Vector3(x,.331,-1.26),Vector3(1.89,.454,1.12),IRON,METAL)
		_box(Vector3(x,.604,-1.26),Vector3(1.99,.171,1.21),WOOD if id==6 else TEAL)
		_box(Vector3(x,.844,-1.72),Vector3(1.99,.477,.183),WOOD if id==6 else TEAL)
		_halo(Vector3(x,2.74,-1.52),1.21,tone)
		_rod(Vector3(x,2.74,-1.52),Vector3(x,4.05,-1.52),.068,BRASS)
		_monitor(Vector3(x,1.99,-4.09),1.612,1.27,tone)
		fine=true
		for j in 6:
			_box(Vector3(x+.28*j-.7,.649,-.66),Vector3(.02,.076,.064),BRASS)
		fine=false
	_halo(Vector3(0,3.53,-2.11),2.25,tone)
	_halo(Vector3(0,3.21,-2.11),1.74,tone)
