extends RefCounted
## Each vehicle uses one indexed surface. X runs nose to tail, Z across the axle.
const BLACK := Color(.014,.019,.025)
const TYRE := Color(.038,.041,.045)
const GLASS := Color(.025,.081,.13)
const TRIM := Color(.12,.14,.17)
const METAL := Color(.51,.58,.64)
const PAINT := Color(.82,.78,.62)
const RED := Color(1.,.017,.006,0.)
const HEAD := Color(.52,.87,1.,0.)
const GOLD := Color(1.,.28,.012,0.)
const AXLES := [-1.57,1.53]
var st := SurfaceTool.new()
var flying := false
var van := false

func build(airborne := false, shuttle := false) -> ArrayMesh:
	flying = airborne
	van = shuttle
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		_body(s)
		_fascia(s,false)
		_fascia(s,true)
		for x in AXLES:
			if flying:
				_duct(Vector3(x,.41,s*1.17),s)
			else:
				_wheel(Vector3(x,.39,s*.929),s)
		_details(s)
	# Recess the flat battery tray between the axles.
	_box(Vector3(0,.179,0),Vector3(4.61,.085,1.475),TRIM)
	if flying:
		for i in 10:
			_box(Vector3(-1.62+.36*i,.13,0),Vector3(.288,.041,1.2),BLACK)
			_box(Vector3(-1.76+.36*i,.103,0),Vector3(.021,.017,1.12),METAL)
		for s in [-1,1]:
			_box(Vector3(0,.121,s*.64),Vector3(4.46,.06,.076),METAL)
			_box(Vector3(0,.086,s*.64),Vector3(3.92,.013,.024),HEAD)
			for j in 3:
				_box(Vector3(.41,.104,s*(.16+.135*j)),Vector3(2.56,.049,.043),TRIM)
			_box(Vector3(-1.98,.094,s*.36),Vector3(.22,.063,.34),TRIM)
			_box(Vector3(-1.98,.058,s*.36),Vector3(.13,.027,.063),GOLD)
	st.index()
	var model := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/meridian_car.gdshader")
	mat.set_shader_parameter("district",preload("res://assets/meridian_ads.png"))
	model.surface_set_material(0,mat)
	return model

# Loft panel strips independently. Smooth the normals along the crown and
# the length of the car, but keep the pressed crease at each panel boundary.
func _skin(rows: Array, finishes: Array, creases: Array = []) -> void:
	for i in rows.size()-1:
		for j in finishes.size():
			var col: Color = finishes[j]
			st.set_color(col)
			for offset in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var a: int = i+offset.x
				var b: int = j+offset.y
				var tangent: Vector3 = rows[mini(rows.size()-1,a+1)][b]-rows[maxi(0,a-1)][b]
				var crosswise: Vector3 = rows[a][j+1]-rows[a][j]
				if b>0 and b<finishes.size() and b not in creases:
					crosswise = rows[a][b+1]-rows[a][b-1]
				st.set_normal(tangent.cross(crosswise).normalized())
				st.add_vertex(rows[a][b])

func _body(s: int) -> void:
	# Spline stations describe the taper, shoulder and hood, in metres.
	var stations := PackedVector4Array([
		Vector4(-2.44,.823,.563,.615), Vector4(-2.19,.982,.689,.69),
		Vector4(-1.62,1.061,.818,.788), Vector4(-1.16,1.013,.804,.861),
		Vector4(-.47,.969,.787,.881), Vector4(.34,.98,.827,.901),
		Vector4(1.11,1.047,.894,.934), Vector4(1.6,1.09,.92,.949),
		Vector4(2.15,1.019,.872,.94), Vector4(2.39,.918,.84,.944)])
	var shell := []
	var canopy := []
	var lip := []
	var last := stations.size()-1
	for i in last:
		var steps := 3 if flying else 8
		for j in range(steps+int(i==last-1)):
			var v := stations[i].cubic_interpolate(stations[i+1],stations[maxi(0,i-1)],stations[mini(i+2,last)],j/float(steps))
			var x := v.x
			var w := v.y
			var belt := v.z
			var deck := v.w
			var dx := minf(absf(x-AXLES[0]),absf(x-AXLES[1]))
			var arch := 0. if flying else 1.-smoothstep(.418,.49,dx)
			var bottom := lerpf(.173,.388+sqrt(maxf(.0,.44*.44-dx*dx)),arch)
			belt = maxf(belt,bottom+.064)
			deck = maxf(deck,bottom+.026)
			var side := w+.039*arch
			var hip := lerpf(bottom,belt,.61)
			var row := [
				Vector3(x,.174,s*.721),Vector3(x,bottom,s*(side-.109)),Vector3(x,bottom+.014,s*(side-.038)),
				Vector3(x,lerpf(bottom,hip,.29),s*(side-.02)),Vector3(x,hip,s*(side-.043)),
				Vector3(x,lerpf(hip,belt,.66),s*side),Vector3(x,belt,s*(side-.009)),
				Vector3(x,belt+.023,s*w*.931),Vector3(x,deck-.022,s*w*.775),
				Vector3(x,deck-.047,s*w*.59),Vector3(x,deck-.016,s*w*.501),
				Vector3(x,deck,0)]
			shell.append(row)
			# The canopy narrows at both ends. Its separate windscreen bows
			# forward at the centre, with a continuous seal around the glass.
			if x>=-1.16 and x<=2.15:
				var ramp := clampf((x+1.16)/(1.11 if van else 1.37),0.,1.)
				var tail := clampf((2.15-x)/(.5 if van else 1.55),0.,1.)
				var lift := sin(ramp*PI*.5)*sin(tail*PI*.5)
				var roof := deck+.008+lift*(.945 if van else .486)
				var c := w*(.76+.122*lift)
				var z := c*(.90-.151*lift)
				var bow := -.135*(1.-ramp)+.125*(1.-tail)
				var low := lerpf(deck-.024,belt+.074,lift)
				canopy.append([Vector3(x,belt,s*w*.889),Vector3(x,low,s*c),
					Vector3(x,lerpf(low,roof,.54),s*lerpf(c,z,.38)),
					Vector3(x,roof-.045*lift,s*z),Vector3(x+bow*.52,roof-.012*lift,s*z*.88),
					Vector3(x+bow,roof,0)])
				lip.append([Vector3(x,low,s*c),Vector3(x,low-.024,s*(c+.006))])
	_skin(shell,[BLACK,BLACK,TRIM,PAINT,PAINT,PAINT,PAINT,PAINT,PAINT,PAINT,PAINT],[1,2,3,4,7,9])
	_skin(canopy,[BLACK,GLASS,GLASS,GLASS,GLASS],[1,3])
	_skin(lip,[METAL])
	# Rocker, recessed intake and sculpted camera mirror.
	var skirt := []
	for p in [Vector3(-1.1,.23,1.),Vector3(-.84,.19,1.018),Vector3(.53,.19,1.044),Vector3(.93,.39,1.07),Vector3(1.04,.55,1.074)]:
		skirt.append([p*Vector3(1,1,s), (p+Vector3(0,.043,0))*Vector3(1,1,s),
			(p+Vector3(0,.071,-.056))*Vector3(1,1,s),Vector3(p.x,.146,s*.928)])
	_skin(skirt,[TRIM,METAL,BLACK],[1,2])
	_box(Vector3(.19,.729,s*.966),Vector3(.225,.03,.044),BLACK)
	_box(Vector3(-.72,.92,s*.96),Vector3(.085,.04,.235),TRIM,Basis(Vector3.RIGHT,-s*.43))
	var mirror := []
	for p in [Vector3(-.846,.011,1.124),Vector3(-.798,.046,1.124),Vector3(-.694,.053,1.124),Vector3(-.68,.005,1.124)]:
		var arc := []
		for i in 11:
			var a := TAU*i/10.
			arc.append(Vector3(p.x,.986+sin(a)*p.y,s*(p.z+cos(a)*p.y*2.35)))
		mirror.append(arc)
	_skin(mirror,[TRIM,PAINT,PAINT,PAINT,PAINT,BLACK,BLACK,BLACK,BLACK,TRIM])
	_box(Vector3(-.793,.978,s*1.222),Vector3(.065,.012,.02),GOLD)

func _fascia(s: int, rear: bool) -> void:
	# Wrap the lighting and intake lips around the corners of the bumpers.
	var rows := []
	var dir := 1. if rear else -1.
	var width := .918 if rear else .823
	for t in [0.,.29,.43,.48,.68,.85,.96,1.]:
		var x: float = dir*((2.39 if rear else 2.44)+.127*(1.-t*t))
		var z: float = s*t*width
		var h: float = (.94 if rear else .617)-t*t*(.082 if rear else .044)
		var lower: float = .193+.038*t*t
		rows.append([Vector3(dir*(2.25 if rear else 2.28),.164,z),
			Vector3(x+dir*.028,.144,z),Vector3(x+dir*.03,lower,z),
			Vector3(x,lower+.029,z),Vector3(x-dir*.047,h-.23,z),
			Vector3(x,h-.202,z),Vector3(x+dir*.009,h-.143,z),
			Vector3(x+dir*.011,h-.119,z),Vector3(x+dir*.012,h-.071,z),
			Vector3(x+dir*.01,h-.055,z),Vector3(x,h-.027,z),
			Vector3(x-dir*.026,h,z),Vector3(dir*(2.31 if rear else 2.36),h+.017,z)])
	_skin(rows,[BLACK,TRIM,PAINT,BLACK,TRIM,PAINT,RED if rear else BLACK,BLACK,RED if rear else HEAD,BLACK,PAINT,PAINT],[1,2,3,4,5,6,7,8,9,10])
	# Return the end of the bumper into the wing so the airframes are
	# closed when viewed from the road directly underneath them.
	var corner := []
	for v: Vector3 in rows.back():
		corner.append(Vector3(v.x-dir*.142,v.y,s*(width-.032)))
	_skin([rows.back(),corner],[BLACK,TRIM,PAINT,TRIM,BLACK,PAINT,BLACK,BLACK,BLACK,TRIM,PAINT,PAINT],[1,2,3,4,5,6,7,8,9,10])
	for j in 5:
		var z := .449+.068*j
		var t := z/width
		var x := dir*((2.39 if rear else 2.44)+.127*(1.-t*t)+.014)
		_box(Vector3(x,(.846 if rear else .521)-t*t*(.082 if rear else .044),s*z),
			Vector3(.016,.03,.043),RED if rear else HEAD,Basis(Vector3.UP,-s*dir*.21*t))
	for j in 3:
		_box(Vector3(dir*(2.451 if rear else 2.495),.252+j*.046,s*.39),Vector3(.023,.014,.696),TRIM,Basis(Vector3.UP,-s*dir*.15))
	if rear:
		for j in 4:
			_box(Vector3(2.4,.225,s*(.29+j*.146)),Vector3(.305,.17,.018),TRIM,Basis(Vector3.BACK,.29))
		_box(Vector3(2.471,.493,s*.24),Vector3(.08,.212,.48),TRIM)
		_box(Vector3(2.519,.493,s*.161),Vector3(.022,.137,.322),BLACK)
		_box(Vector3(2.532,.565,s*.16),Vector3(.015,.009,.32),HEAD)
		for j in 5:
			_box(Vector3(2.486,.37+.047*j,s*.611),Vector3(.034,.009,.308),TRIM,Basis(Vector3.UP,s*.19))
	else:
		# Flush side marker on the tapered front wing.
		_box(Vector3(-2.24,.586,s*.971),Vector3(.144,.024,.016),GOLD,Basis(Vector3.UP,s*.28)*Basis(Vector3.BACK,.29))

func _details(s: int) -> void:
	# Split pillars, flush sills, canards and a kick-up at the tail.
	for j in (2 if van else 1):
		var x := .39+j*.86
		var pillar := []
		for t in [0.,.5,1.]:
			var p := Vector3(x-.13*t,.89+t*(.932 if van else .45),s*(.884+.048*j-.211*t+.018*sin(t*PI)))
			pillar.append([p-Vector3.RIGHT*.043,p+Vector3.RIGHT*.043])
		_skin(pillar,[BLACK])
	for j in 3:
		_box(Vector3(2.273,.951,s*(.45+j*.155)),Vector3(.062,.069,.021),TRIM)
	_box(Vector3(2.285,.995,s*.462),Vector3(.149,.035,.925),TRIM,Basis(Vector3.BACK,.105))
	if van:
		_box(Vector3(.68,1.88,s*.56),Vector3(1.41,.054,.047),TRIM)
		_box(Vector3(.68,1.914,s*.56),Vector3(1.28,.016,.028),GOLD)
	if flying:
		for j in 8:
			_box(Vector3(-.48+j*.142,.508,s*.966),Vector3(.048,.27,.078),TRIM,Basis(Vector3.BACK,-.44))
		_box(Vector3(0,.308,s*.987),Vector3(1.64,.027,.039),GOLD)

func _wheel(center: Vector3, s: int) -> void:
	var arch := []
	for i in 37:
		var a := -.45+(PI+.9)*i/36.
		var r := Vector3(cos(a),sin(a),0)
		var z := Vector3.BACK*s
		arch.append([center+r*.424-z*.138,center+r*.426+z*.171,
			center+r*.441+z*.186,center+r*.46+z*.182,center+r*.465+z*.149,
			center+r*.453+z*.048,center+r*.415-z*.081])
	_skin(arch,[BLACK,BLACK,TRIM,PAINT,PAINT,PAINT],[1,2,4,6])
	# Rounded tread shoulders, polished rim, inset brake disc and hub.
	var rings := [Vector2(.01,-.156),Vector2(.365,-.155),Vector2(.389,-.12),
		Vector2(.39,.087),Vector2(.381,.128),Vector2(.35,.149),
		Vector2(.312,.152),Vector2(.303,.151),Vector2(.295,.153),
		Vector2(.277,.153),Vector2(.274,.134),Vector2(.268,.063),
		Vector2(.236,.063),Vector2(.234,.101),Vector2(.082,.101),
		Vector2(.075,.147),Vector2(.048,.151),Vector2(.001,.151)]
	_lathe(center,rings,[BLACK,TYRE,TYRE,TYRE,TYRE,TYRE,BLACK,TYRE,METAL,TRIM,BLACK,BLACK,TRIM,TRIM,BLACK,METAL,TRIM],s,48)
	for j in 10:
		var a := TAU*j/10.
		var spoke := []
		for v in [Vector3(.059,.151,.018),Vector3(.124,.132,.022),Vector3(.254,.149,.041),Vector3(.287,.149,.026)]:
			var r := Vector3.RIGHT.rotated(Vector3.BACK,a+v.x*.84)
			var q := Vector3(-r.y,r.x,0)
			var p: Vector3 = center+r*v.x+Vector3.BACK*s*v.y
			spoke.append([p-q*v.z-Vector3.BACK*s*.029,p-q*v.z,
				p+q*v.z*.5,p+q*v.z,p+q*v.z-Vector3.BACK*s*.033])
		_skin(spoke,[BLACK,TRIM,METAL,BLACK],[1,2,3])
		if j%2==0:
			_box(center+Vector3(cos(a)*.06,sin(a)*.06,s*.153),Vector3(.014,.014,.013),BLACK)
	_box(center+Vector3(.189,0,s*.113),Vector3(.068,.206,.023),Color(.66,.042,.016))

func _duct(center: Vector3, s: int) -> void:
	# Oval nacelles, counter-swept stators and a ceramic exhaust lip.
	var rings := [Vector2(.001,.267),Vector2(.25,.275),Vector2(.455,.211),
		Vector2(.514,.118),Vector2(.531,.064),Vector2(.537,.046),
		Vector2(.535,.023),Vector2(.51,-.153),Vector2(.455,-.234),
		Vector2(.42,-.238),Vector2(.401,-.218),Vector2(.39,-.151),
		Vector2(.128,-.147),Vector2(.111,-.266),Vector2(.078,-.27),Vector2(.001,-.266)]
	_lathe(center,rings,[TRIM,PAINT,PAINT,TRIM,HEAD,BLACK,TRIM,METAL,BLACK,HEAD,TRIM,BLACK,TRIM,METAL,HEAD],0,24)
	for i in 12:
		var a := i*TAU/12.
		var r := Vector3.RIGHT.rotated(Vector3.UP,a)
		_box(center+r*.241-Vector3.UP*.172,Vector3(.243,.028,.052),TRIM,Basis(Vector3.UP,a+.32))
	var spar := []
	for p in [Vector3(-.69,.019,.286),Vector3(-.421,.089,.151),Vector3(.302,.112,.147),Vector3(.715,.038,.286)]:
		var root := center+Vector3(p.x,.116,-s*p.z)
		spar.append([root-Vector3.BACK*s*.292-Vector3.UP*p.y,root-Vector3.UP*p.y,
			root+Vector3.UP*p.y,root+Vector3.UP*p.y-Vector3.BACK*s*.292])
	_skin(spar,[TRIM,PAINT,TRIM],[1,2])

func _lathe(center: Vector3, profile: Array, colors: Array, side: int, steps: int) -> void:
	var rows := []
	var axis := Vector3.BACK*side if side else Vector3.UP
	for i in steps+1:
		var r := Vector3.RIGHT.rotated(axis,TAU*i/steps)
		var row := []
		for p in profile:
			row.append(center+r*p.x+axis*p.y)
		rows.append(row)
	_skin(rows,colors,[1,6,8,9,10,11,12,13,14,15])

var trim_mesh := BoxMesh.new()
func _box(p: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var arrays := trim_mesh.get_mesh_arrays()
	st.set_color(col)
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal(basis*arrays[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(p+basis*(size*arrays[Mesh.ARRAY_VERTEX][i]))
