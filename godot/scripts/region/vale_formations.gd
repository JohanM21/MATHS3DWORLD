extends RefCounted
## Shared, low-poly silhouettes for the outer provinces. UV.x selects a finish
## in vale_wilds, UV.y follows a crystal from its dark root to the bright tip.
var tool := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var finish := ShaderMaterial.new()

func _init():
	rng.seed = 9341
	finish.shader = preload("res://shaders/vale_wilds.gdshader")
	finish.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	finish.set_shader_parameter("pigment",preload("res://assets/models/vale/pigment.png"))

func _start():
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(finish)

func _face(a: Vector3,b: Vector3,c: Vector3,col: Color,kind := 0,h := 0.,k := 0.,l := 0.):
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	tool.set_normal(n)
	tool.set_color(col)
	tool.set_uv(Vector2(kind,h))
	tool.add_vertex(a)
	tool.set_uv(Vector2(kind,k))
	tool.add_vertex(b)
	tool.set_uv(Vector2(kind,l))
	tool.add_vertex(c)

func _profile(origin: Vector3, tilt: Basis, sides: int, levels: Array, col: Color, kind := 0):
	var last: Array[Vector3] = []
	var top: float = levels.back()[0]
	var h := 0.
	for level in levels:
		var ring: Array[Vector3] = []
		var k: float = level[0]/top
		for i in sides:
			var a := TAU*i/sides
			ring.append(origin+tilt*Vector3(cos(a)*level[1],level[0],sin(a)*level[1]))
		if not last.is_empty():
			for i in sides:
				var j := (i+1)%sides
				var shade := col*(.85+.22*rng.randf())
				_face(last[i],last[j],ring[j],shade,kind,h,h,k)
				_face(last[i],ring[j],ring[i],shade,kind,h,k,k)
		last = ring
		h = k

func cluster(col: Color, basalt := false) -> Mesh:
	_start()
	for i in 8:
		var a := TAU*i/7.
		var r := 0. if i==0 else rng.randf_range(.85,1.42)
		var h := 6. if i==0 else rng.randf_range(1.34,4.7)
		var w := .95 if i==0 else rng.randf_range(.34,.71)
		var axis := Basis(Vector3.UP,a)*Basis(Vector3.FORWARD,r*.34 if not basalt else .024)
		var base := Vector3(r*cos(a),0,-r*sin(a))
		if basalt:
			_profile(base,axis,6,[[-2,w],[h-.17,w],[h,w*.87],[h,0]],col)
		else:
			_profile(base,axis,6,[[-1,w*.89],[h*.76,w],[h,0]],col,1)
	return tool.commit()

func pillar() -> Mesh:
	_start()
	var stone := Color(.63,.31,.14)
	var gold := Color(.91,.55,.13)
	_profile(Vector3.ZERO,Basis.IDENTITY,8,[[-3,2],[.4,2],[1,1.48],[1.3,1.14],
		[8,1.01],[8.65,1.63],[9,1.63],[9,0]],stone)
	for y in [1.35,7.88,8.76]:
		var w := 1.68 if y>8 else 1.21
		_profile(Vector3.ZERO,Basis.IDENTITY,8,[[y,w],[y+.21,w]],gold,2)
	_profile(Vector3.UP*9.28,Basis.IDENTITY,4,[[0,0],[1.38,.83],[3.1,0]],Color(.03,.61,.77),1)
	return tool.commit()

func palm() -> Mesh:
	_start()
	var bark := Color(.28,.125,.043)
	var trunk: Array = [[-1,.43]]
	for i in 16:
		trunk.append([.5*i,.33-.005*i])
		trunk.append([.5*i+.14,.29-.005*i])
	_profile(Vector3.ZERO,Basis.IDENTITY,7,trunk,bark)
	for i in 15:
		var b := Basis(Vector3.UP,2.4*i)
		var up := rng.randf_range(2.,6.)
		var col := Color(.07,.31,.106)*rng.randf_range(.59,1.34)
		for j in 9:
			var t := j/9.
			var u := (j+1)/9.
			var a := b*Vector3(4*t,7.6+t*(up-4*t),0)
			var c := b*Vector3(4*u,7.6+u*(up-4*u),0)
			for s in [-1,1]:
				var tip := c+b*Vector3(.51,-.38,s*(.13+.61*sin(PI*u)))
				_face(a,c,tip,col,3,t,u,u)
				_face(a,tip,tip-b.x*.36,col,3,t,u,t)
	return tool.commit()

func sun_steps() -> ArrayMesh:
	# A sloped processional way connects the desert floor to the summit.
	_start()
	var levels: Array = [[-3,72*sqrt(2.)]]
	for i in 22:
		var radius := (72.-i*2.7)*sqrt(2.)
		levels.append([1.62*i,radius])
		levels.append([1.62*(i+1),radius])
	levels.append([35.64,0])
	var axis := Basis(Vector3.UP,PI*.25)
	_profile(Vector3.ZERO,axis,4,levels,Color(.66,.294,.083))
	_profile(Vector3.UP*35.64,axis,4,[[0,8],[.71,8],[1.2,6.8],[14,4.4],[14,0]],Color(.34,.18,.085))
	_profile(Vector3.UP*49.64,axis,4,[[0,4.6],[5,0]],Color(.97,.64,.19),2)
	for s in [-1,1]:
		# Meet the top terrace outside the last riser so no ledge blocks the walk.
		var a := Vector3(0,-.16,s*79)
		var b := Vector3(0,35.68,s*17)
		var d := Vector3(0,35.68,s*11)
		var w := Vector3(7*s,0,0)
		var color := Color(.87,.58,.294)
		_face(a-w,b-w,b+w,color)
		_face(a-w,b+w,a+w,color)
		_face(b-w,d-w,d+w,color)
		_face(b-w,d+w,b+w,color)
		for v in [w,-w]:
			_face(a+v,b+v,b+v-Vector3.UP*5,color)
			_face(a+v,b+v-Vector3.UP*5,a+v-Vector3.UP*5,color)
	return tool.commit()

func cavern() -> ArrayMesh:
	# A continuous ridge encloses three connected chambers. Both the outside
	# and the irregular vault are solid, with two walkable mouths at ground level.
	_start()
	var previous: Array[Vector3] = []
	for j in 65:
		var ring: Array[Vector3] = []
		var z := (j-32)*6.
		var swell := .5+.5*cos(z*TAU/128.)
		var width := 21+26*swell
		var height := 24+32*swell
		for i in 42:
			var outer := i>=21
			var a := PI*(41-i if outer else i)/20.
			var r := (71.+8*sin(z*.081) if outer else width)+rng.randf_range(-3,3)
			var h := (86.+13*cos(z*.043) if outer else height)+rng.randf_range(-5,5)
			ring.append(Vector3(r*cos(a),h*sin(a)-3,z+rng.randf_range(-2.2,2.2)))
		for i in 20:
			var color := Color(.063,.054,.113)*rng.randf_range(.75,1.26)
			if j==0 or j==64:
				_face(ring[i],ring[i+1],ring[40-i],color)
				_face(ring[i],ring[40-i],ring[41-i],color)
			if j>0:
				for k in [i,i+21]:
					var rock := color if k<21 else color*1.93
					_face(previous[k],previous[k+1],ring[k+1],rock)
					_face(previous[k],ring[k+1],ring[k],rock)
		previous = ring
	return tool.commit()
