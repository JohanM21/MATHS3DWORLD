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

func build() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# x, half width, belt height and roof height
	var sections := [
		Vector4(-2.61,.84,.59,.65),Vector4(-2.37,1.02,.71,.76),
		Vector4(-1.78,1.083,.88,.92),Vector4(-1.32,1.044,.85,.96),
		Vector4(-.47,1.01,.82,1.397),Vector4(.22,1.,.84,1.45),
		Vector4(.67,1.03,.86,1.435),Vector4(1.63,1.09,.93,1.058),
		Vector4(2.16,1.027,.898,.96),Vector4(2.48,.93,.87,.94)]
	var prev := PackedVector3Array()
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
		if i>0:
			for j in row.size()-1:
				var col := PAINT
				if j in [0,12]:
					col = RUBBER
				if j in [4,8] and i in [4,5,6,7] or j in [5,6,7] and i in [4,7]:
					col = GLASS
				if j in [5,6,7] and i in [5,6]:
					col = TRIM
				_face(prev[j],row[j],row[j+1],prev[j+1],col)
		if i==0 or i==sections.size()-1:
			for j in 6:
				_face(row[j],row[j+1],row[12-j],row[13-j],TRIM)
		prev=row
	for side in [-1,1]:
		for x in [-1.745,1.7]:
			_wheel(Vector3(x,.466,side*1.04),side)
		_trim(Vector3(0,.27,side*1.014),Vector3(2.47,.112,.105),RUBBER)
		_trim(Vector3(0,.34,side*1.048),Vector3(2.39,.023,.052),GOLD)
		_trim(Vector3(.29,1.118,side*.857),Vector3(.095,.66,.08),TRIM,Basis(Vector3.RIGHT,-side*.30))
		_trim(Vector3(.03,.737,side*1.01),Vector3(.27,.044,.036),TRIM)
		_trim(Vector3(-.84,.93,side*1.034),Vector3(.21,.105,.28),TRIM)
		_trim(Vector3(-.874,.944,side*1.17),Vector3(.132,.03,.044),GOLD)
		_trim(Vector3(-2.62,.542,side*.586),Vector3(.058,.073,.484),LAMP)
		_trim(Vector3(2.43,.963,side*.79),Vector3(.077,.16,.089),TRIM)
		for j in 5:
			_trim(Vector3(2.493,.35,side*(.42+.099*j)),Vector3(.045,.15,.043),RUBBER)
		for j in 7:
			_trim(Vector3(-1.895+j*.079,.94,side*.49),Vector3(.044,.045,.244),TRIM)
	# Lidar crown, rear spoiler, recessed tail lamps and front air dam.
	_trim(Vector3(.12,1.47,0),Vector3(.41,.094,.72),TRIM)
	_trim(Vector3(.12,1.531,0),Vector3(.34,.038,.65),LAMP)
	_trim(Vector3(2.458,1.06,0),Vector3(.24,.062,2.1),TRIM)
	_trim(Vector3(2.493,.718,0),Vector3(.046,.073,1.82),RED)
	_trim(Vector3(2.497,.465,0),Vector3(.047,.16,.51),METAL)
	_trim(Vector3(-2.614,.356,0),Vector3(.051,.216,.96),RUBBER)
	_trim(Vector3(-2.592,.226,0),Vector3(.19,.07,1.879),TRIM)
	var model := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/meridian_car.gdshader")
	model.surface_set_material(0,mat)
	return model

func _wheel(center: Vector3, side: int) -> void:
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
