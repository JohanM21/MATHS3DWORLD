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

func _rod(a: Vector3,b: Vector3,r: float,col: Color,kind := 0):
	var axis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_profile(a,axis,6,[[0,r],[a.distance_to(b),r]],col,kind)

func _lantern(top: Vector3):
	var brass := Color(.69,.35,.069)
	_profile(top,Basis.IDENTITY,8,[[-1.02,0],[-.83,.21],[-.76,.21],[-.72,.13],
		[-.3,.14],[-.27,.26],[-.06,.04],[.01,.04]],brass,2)
	_profile(top,Basis.IDENTITY,8,[[-.76,.14],[-.59,.204],[-.32,.18]],Color(1.,.51,.115),5)
	for i in 4:
		var p := top+Basis(Vector3.UP,i*PI*.5).x*.19
		_rod(p-Vector3.UP*.78,p-Vector3.UP*.26,.016,brass,2)

func festival(cloth: Color,region: int) -> Mesh:
	# Catenary ropes carry the lanterns. Each vertical panel has a woven
	# edging and a gold diamond, with the top edge fixed to its crossbar.
	_start()
	var brass := Color(.76,.43,.105)
	var wood := Color(.119,.054,.032)
	for s in [-1,1]:
		var root := Vector3(s*6,0,0)
		_profile(root,Basis.IDENTITY,8,[[-2,.47],[.31,.47],[.56,.31],[1.2,.26],[1.43,.17],[8.93,.117]],wood)
		for h in [.36,1.23,7.88,8.52]:
			var radius := .48 if h<1. else (.34 if h<2. else .18)
			_profile(root+Vector3.UP*h,Basis.IDENTITY,8,[[0,radius],[.14,radius],[.2,radius*.68]],brass,2)
		_profile(root+Vector3.UP*8.9,Basis.IDENTITY,6,[[0,.07],[.28,.22],[.94,0]],brass,2)
		_rod(root+Vector3.UP*8.21,root+Vector3(-s*1.94,8.21,0),.067,brass,2)
		var edge := root+Vector3(-s*.23,8.2,0)
		for i in 12:
			var u := i/12.
			var v := (i+1)/12.
			var a := edge+Vector3(-s*1.51*u,0,0)
			var b := edge+Vector3(-s*1.51*v,0,0)
			var c := a+Vector3(0,-3.12-.91*sin(PI*u),.1*sin(19*u))
			var d := b+Vector3(0,-3.12-.91*sin(PI*v),.1*sin(19*v))
			# Encode the province on the fabric so its embroidery follows every fold.
			_face(a,b,c,cloth,7+region,0.,0.,1.)
			_face(b,d,c,cloth,7+region,0.,1.,1.)
	var last := Vector3.ZERO
	for j in 33:
		var x := (j-16)*.375
		var p := Vector3(x,6.54+x*x*.053,0)
		if j>0:
			_rod(last,p,.027,wood)
		if j in [5,16,27] or (region in [0,4,5] and j in [10,22]):
			_lantern(p)
		elif j%2==1 and region in [0,1,5]:
			_face(p,last,(last+p)*.5+Vector3.DOWN*.51,cloth if j%4==1 else brass,4,0.,0.,1.)
		last = p
	return tool.commit()

func ground_cover(plants: bool) -> Mesh:
	_start()
	if plants:
		for i in 9:
			var b := Basis(Vector3.UP,i*2.4)
			var h := .52+.25*sin(2.2*i)
			var base := b.x*.045
			var tip := b.x*(.47-h*.44)+Vector3.UP*h
			var mid := base.lerp(tip,.5)+Vector3.UP*.11
			var w := b.z*.039
			_face(base-w,base+w,mid+w,Color.WHITE,0,0.,0.,.6)
			_face(base-w,mid+w,mid-w,Color.WHITE,0,0.,.6,.6)
			_face(mid-w,mid+w,tip,Color.WHITE,0,.6,.6,1.)
	else:
		_profile(Vector3.ZERO,Basis.IDENTITY,5,[[-.081,.13],[.035,.16],[.09,.091],[.112,0]],Color.WHITE)
	return tool.commit()

func wagon() -> Mesh:
	# Oak freight cart, with iron tyres, spoke hubs and three coopered casks.
	_start()
	var oak := Color(.243,.095,.034)
	var metal := Color(.081,.071,.064)
	var turn := Basis(Vector3.FORWARD,PI*.5)
	for z in [-.98,.98]:
		_rod(Vector3(-1.1,.56,z),Vector3(1.1,.56,z),.075,metal)
		for s in [-1,1]:
			var hub := Vector3(s*.97,.56,z)
			_profile(hub,turn,16,[[-.055,.46],[-.055,.55],[.055,.55],[.055,.46],[-.055,.46]],oak)
			_profile(hub,turn,16,[[-.065,.55],[.065,.55]],metal)
			_rod(hub-Vector3.RIGHT*.11,hub+Vector3.RIGHT*.11,.12,oak)
			for j in 10:
				var arm := Basis(Vector3.RIGHT,j*TAU/10.).y
				_rod(hub,hub+arm*.48,.029,oak)
	for i in 10:
		var a := Vector3(.157*i-.706,.79,-1.47)
		_rod(a,a+Vector3.BACK*2.94,.104,oak)
	for s in [-1,1]:
		for z in [-1.4,0.,1.4]:
			var support := Vector3(.81*s,.72,z)
			_rod(support,support+Vector3.UP*.89,.066,metal)
		for j in 3:
			var a := Vector3(s*.78,.94+j*.24,-1.46)
			_rod(a,a+Vector3.BACK*2.92,.078,oak)
		var handle := Vector3(s*.47,.71,.95)
		_rod(handle,handle+Vector3(0,-.58,2.4),.065,oak)
	for j in 3:
		var p := Vector3(.16*sin(j*4.),.87,(j-1)*.92)
		_profile(p,Basis.IDENTITY,14,[[0,.35],[.52,.434],[1.04,.35],[1.04,0]],Color(.38,.178,.059))
		for h in [.08,.32,.72,.96]:
			var w := .384 if h<.2 or h>.8 else .423
			_profile(p+Vector3.UP*h,Basis.IDENTITY,14,[[0,w],[.052,w]],metal)
	return tool.commit()

func fungi() -> Mesh:
	# A colony of bell-shaped caps nested against a larger crystal.
	_start()
	for i in 12:
		var axis := Basis(Vector3.UP,i*2.4)*Basis(Vector3.FORWARD,.24)
		var p := axis.x*sqrt(i)*.27
		p.y = -.14
		var h := 1.16/(1.+i*.18)
		_profile(p,axis,6,[[0,.064],[h,.035]],Color(.36,.34,.55))
		_profile(p+axis.y*h,axis,9,[[-.047,0],[0,h*.38],[.14*h,.31*h],[.23*h,.14*h],[.26*h,0]],
			Color(.28,.92,.89) if i%3 else Color(.94,.38,.68),1)
	return tool.commit()

func lilies() -> Mesh:
	_start()
	for i in 14:
		var axis := Basis(Vector3.UP,i*2.4)
		var p := axis.x*sqrt(i)*.45
		var radius := .26+.11*cos(i*3.1)
		for j in 11:
			var a := Basis(Vector3.UP,TAU*j/12.)*axis.x
			var b := Basis(Vector3.UP,TAU*(j+1)/12.)*axis.x
			_face(p,p+a*radius,p+b*radius,Color(.035,.167,.074),3)
		if i%4==0:
			for j in 12:
				var b := Basis(Vector3.UP,j*2.4)
				var tip := p+b.x*(.151-j*.007)+Vector3.UP*(.12+j*.009)
				_face(p-b.z*.046,p+b.z*.046,tip,Color(.93,.354,.52),3)
	return tool.commit()

func planter() -> Mesh:
	_start()
	var stone := Color(.381,.298,.205)
	_profile(Vector3.ZERO,Basis.IDENTITY,12,[[-.08,.91],[.09,.91],[.16,.83],[.4,.91],
		[.43,.97],[.54,.97],[.54,.835],[.43,.835]],stone)
	_profile(Vector3.ZERO,Basis.IDENTITY,12,[[.445,.84],[.445,0]],Color(.064,.037,.016))
	_profile(Vector3.ZERO,Basis.IDENTITY,12,[[.29,.89],[.335,.91]],Color(.64,.36,.081),2)
	return tool.commit()

func wildflowers() -> Mesh:
	_start()
	for i in 19:
		var b := Basis(Vector3.UP,i*2.4)
		var p := b.x*.21*sqrt(i)-Vector3.UP*.14
		var bud := p+b.x*.14+Vector3.UP*(.46+.47*rng.randf())
		var stem := Color(.064,.146,.039)
		_rod(p,bud,.013,stem,3)
		for side in [-1,1]:
			var a := p.lerp(bud,.46)
			_face(a,a+b.x*.114,a+side*b.z*.31+Vector3.UP*.19,stem,3)
		var petals := Color(.87,.244,.347) if i%3 else Color(.91,.72,.47)
		for j in 6:
			var petal := Basis(Vector3.UP,TAU*j/6.)
			var end := bud+petal.x*.103+Vector3.UP*.046
			_face(bud,end+petal.z*.048,end-petal.z*.048,petals,3)
	return tool.commit()

func butte() -> Mesh:
	# Split sandstone columns with eroded necks and projecting hard caps.
	_start()
	for i in 4:
		var offset := Vector3(3.2*cos(i*2.4),-i*2.3,3.2*sin(i*2.4))
		var lean := Basis(Vector3.FORWARD,rng.randf_range(-.13,.13))
		_profile(offset,lean,8,[[-8,4.7],[1,4.1],[3,3.2],[5,3.3],[6,2.6],[11,2.2],
			[12,2.8],[13,2.4],[15,1.9],[16,3.16],[18,3.31],[19,2.94],[19.4,0]],Color(.52,.196,.073))
	return tool.commit()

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
			_profile(base,axis,6,[[-2,w],[h-.17,w],[h,w*.87],[h,0]],col,6)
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
