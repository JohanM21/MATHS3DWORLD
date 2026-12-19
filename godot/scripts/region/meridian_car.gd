extends RefCounted
## Low-slung autonomous coupe. Cross sections run from the nose (-X) to the
## tail. All trim, light clusters, tyres and hubs bake into one shared surface.
const RUBBER := Color(.042,.046,.054)
const GLASS := Color(.046,.095,.124)
const TRIM := Color(.17,.18,.2)
const METAL := Color(.55,.61,.66)
const PAINT := Color(.82,.78,.62)
const RED := Color(1.,.04,.015,0.)
const LAMP := Color(.65,.94,1.,0.)
const GOLD := Color(1.,.39,.02,0.)
var st := SurfaceTool.new()

func build(airborne := false, shuttle := false) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# x, half width, belt height and roof height
	var sections := [
		Vector4(-2.61,.84,.59,.65),Vector4(-2.37,1.02,.71,.76),
		Vector4(-1.78,1.083,.88,.92),Vector4(-1.32,1.044,.85,.96),
		Vector4(-.47,1.01,.82,1.397),Vector4(.22,1.,.84,1.45),
		Vector4(.67,1.03,.86,1.435),Vector4(1.63,1.09,.93,1.058),
		Vector4(2.16,1.027,.898,.96),Vector4(2.48,.93,.87,.94)]
	# Long-roof cabs carry the passenger compartment over the rear lift units.
	if shuttle:
		sections[3] = Vector4(-1.32,1.08,.94,1.23)
		sections[4] = Vector4(-.47,1.13,.97,1.87)
		sections[5] = Vector4(.22,1.13,.97,1.93)
		sections[6] = Vector4(1.38,1.12,.97,1.91)
		sections[7] = Vector4(2.07,1.09,.97,1.78)
		sections[8] = Vector4(2.36,1.055,.95,1.48)
	var hull: Array[PackedVector3Array] = []
	for i in sections.size():
		var p: Vector4 = sections[i]
		var w := p.y
		var b := p.z
		var h := p.w
		var row := PackedVector3Array([
			Vector3(p.x,.205,-w*.87),Vector3(p.x,.335,-w*.97),Vector3(p.x,b-.125,-w),
			Vector3(p.x,b,-w*.947),Vector3(p.x,b+.02,-w*.877),
			Vector3(p.x,h-.025,-w*.713),Vector3(p.x,h,-w*.658)])
		for j in range(6,-1,-1):
			row.append(row[j]*Vector3(1,1,-1))
		hull.append(row)
	# Blend neighbouring panel normals along the body. Keep the crease between
	# the belt line and glass sharp so reflected signs follow the metal.
	for i in hull.size():
		var row := hull[i]
		if i>0:
			for j in row.size()-1:
				var col := PAINT
				if j in [0,12]:
					col = RUBBER
				if j in [4,8] and i in [4,5,6,7] or j in [5,6,7] and i in [4,7]:
					col = GLASS
				if j in [5,6,7] and i in [5,6]:
					col = TRIM
				var a := _hull_normal(hull,i-1,j)
				var b := _hull_normal(hull,i,j)
				st.set_color(col)
				for pt in [Vector2i(i-1,j),Vector2i(i,j),Vector2i(i,j+1),
						Vector2i(i-1,j),Vector2i(i,j+1),Vector2i(i-1,j+1)]:
					st.set_normal(a if pt.x<i else b)
					st.add_vertex(hull[pt.x][pt.y])
		if i==0 or i==sections.size()-1:
			for j in 6:
				_face(row[j],row[j+1],row[12-j],row[13-j],TRIM)
	for side in [-1,1]:
		for x in [-1.745,1.7]:
			if airborne:
				_thruster(Vector3(x,.36,side*1.13),side)
			else:
				_wheel(Vector3(x,.466,side*1.04),side)
		_trim(Vector3(0,.27,side*1.014),Vector3(2.47,.112,.105),RUBBER)
		_trim(Vector3(0,.34,side*1.048),Vector3(2.39,.023,.052),GOLD)
		if shuttle:
			for x in [.21,1.34]:
				_trim(Vector3(x,1.43,side*.91),Vector3(.092,1.01,.087),TRIM,Basis(Vector3.RIGHT,-side*.21))
			_trim(Vector3(.77,.74,side*1.13),Vector3(1.88,.18,.045),TRIM)
			_trim(Vector3(.77,.778,side*1.161),Vector3(1.74,.039,.022),GOLD)
		else:
			_trim(Vector3(.29,1.118,side*.857),Vector3(.095,.66,.08),TRIM,Basis(Vector3.RIGHT,-side*.30))
		_trim(Vector3(.03,.737,side*1.01),Vector3(.27,.044,.036),TRIM)
		_trim(Vector3(-.84,.93,side*1.034),Vector3(.21,.105,.28),TRIM)
		_trim(Vector3(-.874,.944,side*1.17),Vector3(.132,.03,.044),GOLD)
		# Recess the segmented projectors in a dark headlamp housing.
		_trim(Vector3(-2.621,.532,side*.571),Vector3(.058,.153,.544),RUBBER)
		for lamp in 4:
			_trim(Vector3(-2.655,.534,side*(.383+lamp*.125)),Vector3(.025,.051,.098),LAMP)
		_trim(Vector3(-2.654,.59,side*.571),Vector3(.019,.017,.504),LAMP)
		if not shuttle:
			_trim(Vector3(2.43,.963,side*.79),Vector3(.077,.16,.089),TRIM)
		for j in 5:
			_trim(Vector3(2.493,.35,side*(.42+.099*j)),Vector3(.045,.15,.043),RUBBER)
		for j in 7:
			_trim(Vector3(-1.895+j*.079,.94,side*.49),Vector3(.044,.045,.244),TRIM)
	# Lidar crown, rear spoiler, recessed tail lamps and front air dam.
	if shuttle:
		_trim(Vector3(.79,1.957,0),Vector3(1.93,.178,1.36),TRIM)
		for j in 8:
			_trim(Vector3(.39+j*.17,2.053,0),Vector3(.097,.05,1.17),RUBBER)
		_trim(Vector3(-.14,1.972,0),Vector3(.11,.073,1.18),GOLD)
	else:
		_trim(Vector3(.12,1.47,0),Vector3(.41,.094,.72),TRIM)
		_trim(Vector3(.12,1.531,0),Vector3(.34,.038,.65),LAMP)
		_trim(Vector3(2.458,1.06,0),Vector3(.24,.062,2.1),TRIM)
	_trim(Vector3(2.493,.718,0),Vector3(.046,.073,1.82),RED)
	_trim(Vector3(2.497,.465,0),Vector3(.047,.16,.51),METAL)
	_trim(Vector3(-2.614,.356,0),Vector3(.051,.216,.96),RUBBER)
	_trim(Vector3(-2.592,.226,0),Vector3(.19,.07,1.879),TRIM)
	if airborne:
		# The elevated traffic exposes its underside from street level.
		_trim(Vector3(0,.204,0),Vector3(4.76,.14,1.56),TRIM)
		for i in 9:
			_trim(Vector3(.24+i*.21,.122,0),Vector3(.098,.046,1.19),RUBBER)
		for side in [-1,1]:
			# Narrow waist between the engine pods, with slotted cooling ducts.
			var vent := Vector3(.26,.545,side*(1.135 if shuttle else 1.032))
			_trim(vent,Vector3(1.64,.29,.12),RUBBER)
			for j in 9:
				_trim(vent+Vector3(j*.142+.12-.72,0,side*.074),Vector3(.034,.256,.052),TRIM,Basis(Vector3.BACK,-.36))
			_trim(vent+Vector3(0,-.157,side*.044),Vector3(1.81,.049,.103),METAL)
			_trim(Vector3(0,.118,side*.723),Vector3(4.38,.043,.046),GOLD)
			_trim(Vector3(2.42,.51,side*1.04),Vector3(.72,.5,.092),PAINT,Basis(Vector3.BACK,.41))
			_trim(Vector3(-.78,.107,side*.32),Vector3(1.73,.14,.53),RUBBER)
			for j in 3:
				_trim(Vector3(-.75,.026,side*(.17+j*.15)),Vector3(1.51,.045,.072),METAL)
			# Vectoring exhaust nozzles, with inset red blades and heat shields.
			_trim(Vector3(2.51,.42,side*.72),Vector3(.34,.43,.48),TRIM)
			_trim(Vector3(2.684,.42,side*.72),Vector3(.03,.34,.41),RUBBER)
			for j in 4:
				_trim(Vector3(2.71,.31+j*.074,side*.72),Vector3(.04,.023,.34),RED)
	var model := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/meridian_car.gdshader")
	model.surface_set_material(0,mat)
	return model

func _hull_normal(hull: Array[PackedVector3Array], i: int, j: int) -> Vector3:
	var axis := hull[mini(i+1,hull.size()-1)][j]-hull[maxi(i-1,0)][j]
	return axis.cross(hull[i][j+1]-hull[i][j]).normalized()

func _thruster(center: Vector3, side: int) -> void:
	# Concentric ceramic casing, recessed fins and ion ring, viewed from below.
	_trim(center,Vector3(.62,.27,.54),TRIM)
	var profile := [Vector2(.001,.31),Vector2(.38,.31),Vector2(.51,.17),
		Vector2(.544,.093),Vector2(.547,.06),Vector2(.526,.046),Vector2(.51,-.14),
		Vector2(.45,-.23),Vector2(.417,-.23),Vector2(.36,-.17),Vector2(.12,-.17),
		Vector2(.12,-.24),Vector2(.001,-.24)]
	var finishes := [TRIM,PAINT,TRIM,METAL,TRIM,RUBBER,METAL,LAMP,TRIM,RUBBER,METAL,LAMP]
	var hub := center+Vector3.BACK*side*.17
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/16.)
		for j in finishes.size():
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var f := hub+Vector3.UP*p.y
			var g := hub+Vector3.UP*q.y
			var color: Color = TRIM if j==9 and i%2 else finishes[j]
			_face(g+b*q.x,f+b*p.x,f+a*p.x,g+a*q.x,color)

func _wheel(center: Vector3, side: int) -> void:
	# Flared wheel arches follow the tyre with a recessed inner lip.
	for j in 20:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,-.32+3.78*j/20.)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,-.32+3.78*(j+1)/20.)
		var lip := center+Vector3.BACK*side*.133
		var root := center-Vector3.BACK*side*.14-Vector3.UP*.13
		_face(lip+a*.492,lip+b*.492,lip+b*.535,lip+a*.535,RUBBER)
		_face(lip+a*.535,lip+b*.535,root+b*.562,root+a*.562,PAINT)
	for j in 9:
		var angle := TAU*j/9.
		var radial := Vector3.RIGHT.rotated(Vector3.BACK,angle)
		var hub := center+Vector3.BACK*side*.134
		_trim(hub+radial*.187,Vector3(.265,.039,.033),METAL,Basis(Vector3.BACK,angle+.18))
		_trim(hub+radial*.079,Vector3(.026,.026,.057),RUBBER)
	var rings := [Vector2(.463,-.171),Vector2(.465,.04),Vector2(.424,.097),
		Vector2(.338,.103),Vector2(.318,.108),Vector2(.283,.113),Vector2(.16,.117),Vector2(.001,.12)]
	for i in 36:
		var a := Vector3(cos(TAU*i/36.),sin(TAU*i/36.),0.)
		var b := Vector3(cos(TAU*(i+1)/36.),sin(TAU*(i+1)/36.),0.)
		for j in rings.size()-1:
			var p: Vector2 = rings[j]
			var q: Vector2 = rings[j+1]
			var f := center+Vector3.BACK*side*p.y
			var g := center+Vector3.BACK*side*q.y
			var color := RUBBER
			if j==3 or j==5 and i%3==0:
				color=METAL
			elif j==6:
				color=TRIM
			_face(f+a*p.x,f+b*p.x,g+b*q.x,g+a*q.x,color)

func _trim(p: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(col)
		st.set_normal(basis*arrays[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(p+basis*arrays[Mesh.ARRAY_VERTEX][i])

func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	for pt in [a,b,c,a,c,d]:
		st.set_color(col)
		st.set_normal(normal)
		st.add_vertex(pt)
