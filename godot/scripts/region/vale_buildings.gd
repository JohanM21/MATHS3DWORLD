extends "res://scripts/region/vale_formations.gd"
## Reusable building parts in metres, with entrances on local +Z.
const IVORY := Color(.78,.608,.395)
const CHALK := Color(.88,.802,.648)
const WOOD := Color(.223,.097,.038)
const IRON := Color(.095,.076,.072)
const COPPER := Color(.042,.274,.25)
const GOLD := Color(.94,.474,.086)
const COAL := Color(.041,.032,.038)
const HEAT := Color(1.,.207,.018)

func library() -> Dictionary:
	finish.shader = preload("res://shaders/vale_buildings.gdshader")
	finish.set_shader_parameter("oak",preload("res://assets/models/vale/oak.png"))
	finish.set_shader_parameter("masonry",preload("res://assets/models/vale/ashlar.png"))
	finish.set_shader_parameter("pigment",preload("res://assets/models/vale/pigment.png"))
	var parts := {"Beacon":_beacon(),"Library":_library(),"Portico":_portico(),
		"Chalet":_lodge(false),"ReedHouse":_lodge(true),"Furnace":_furnace(),
		"Derrick":_derrick(),"Deck":_deck(),"Reeds":_reeds(),
		"Fence":_fence(),"Net":_net(),"Stores":_stores(),"Warehouse":_warehouse(),
		"TradingHouse":_trading_house(),"Smokehouse":_lodge(true,true)}
	for i in 5:
		parts["Block"+str(i)] = _block(i)
	for i in 3:
		parts["Canvas"+str(i)] = _tent([Color(.64,.09,.049),COPPER,Color(.456,.128,.32)][i])
	return parts

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,k := 0):
	_face(a,b,c,col,k,0.,0.,1.)
	_face(a,c,d,col,k,0.,1.,1.)

func _box(p: Vector3,size: Vector3,col: Color,k := 0):
	var r := size*.5
	for axis in 3:
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		var normal := Vector3.ZERO
		normal[axis] = r[axis]
		u[(axis+1)%3] = r[(axis+1)%3]
		v[(axis+2)%3] = r[(axis+2)%3]
		var q := p+normal
		_quad(q-u-v,q-u+v,q+u+v,q+u-v,col,k)
		q = p-normal
		_quad(q-u-v,q+u-v,q+u+v,q-u+v,col,k)

func _round(p: Vector3,levels: Array,color: Color,k := 0,sides := 12):
	_profile(p,Basis.IDENTITY,sides,levels,color,k)

func _column(p: Vector3,h: float,r: float):
	_round(p,[[-.2,1.45*r],[.35,1.45*r],[.67,r],[h-.88,r*.78],[h-.56,1.18*r],
		[h-.27,1.18*r],[h,1.55*r]],CHALK,0,10)
	_round(p,[[h-1,r],[h-.83,r]],GOLD,2,10)

func _dome(p: Vector3,r: float):
	var levels := []
	for i in 10:
		var a := i*PI/18.
		levels.append([r*sin(a)*.87,r*cos(a)])
	_round(p,levels,COPPER,2,32)
	for i in 12:
		var side := Basis(Vector3.UP,TAU*i/12.).x
		for j in 9:
			_rod(p+side*levels[j][1]+Vector3.UP*levels[j][0],
				p+side*levels[j+1][1]+Vector3.UP*levels[j+1][0],r*.009,GOLD,2)
	_round(p,[[r*.86,r*.065],[r*.94,r*.053],[r*1.19,0]],GOLD,2)

func _block(i: int) -> Mesh:
	# Flat roofs collect rain behind a parapet. Taller blocks have a wind tower.
	_start()
	var h := 8.+4.*i
	var lime: Color = [IVORY,CHALK,Color(.688,.396,.211),Color(.81,.683,.53),IVORY][i]
	_box(Vector3(0,h*.5-.25,0),Vector3(17.5,h+.5,17.5),lime,6)
	for y in [.34,h-.1,h+.58]:
		_box(Vector3.UP*y,Vector3(18.14,.36,18.14),CHALK)
	_box(Vector3.UP*(h+.24),Vector3(17.66,.53,17.66),lime)
	_box(Vector3(0,1.56,8.83),Vector3(2.17,3.12,.18),WOOD,1)
	_box(Vector3(0,3.25,9.08),Vector3(3.2,.27,1.16),CHALK)
	for side in [-1,1]:
		var x: float = 5.25*side
		_box(Vector3(x,4,9.36),Vector3(5.52,.23,1.55),WOOD,1)
		_box(Vector3(x,4.52,10.06),Vector3(5.52,.89,.16),COPPER,1)
		for j in 7:
			_box(Vector3(x-2.61+j*.87,4.56,10.18),Vector3(.108,1.08,.12),WOOD,1)
		_quad(Vector3(x-2.8,3.7,8.8),Vector3(x+2.8,3.7,8.8),Vector3(x+2.8,2.88,11.2),
			Vector3(x-2.8,2.88,11.2),COPPER if i%2 else Color(.58,.095,.044),4)
	if i%2:
		_box(Vector3(-5,h+2.6,-4),Vector3(4.,4.,4.),lime)
		_box(Vector3(-5,h+4.8,-4),Vector3(3.72,1.05,3.72),COAL)
		_box(Vector3(-5,h+5.46,-4),Vector3(4.62,.36,4.62),CHALK)
	else:
		_round(Vector3(4,h+.63,-4),[[0,2.4],[2.5,2.4],[2.5,0]],lime)
		_round(Vector3(4,h+3.1,-4),[[0,2.54],[.84,2.3],[1.55,1.43],[1.94,0]],COPPER,2)
	return tool.commit()

func _portico() -> Mesh:
	_start()
	for x in [-9,-3,3,9]:
		for z in [-3,3]:
			_column(Vector3(x,0,z),8.,.47)
	_box(Vector3.UP*8.46,Vector3(24,.98,8.6),IVORY)
	_box(Vector3.UP*9.12,Vector3(24,.36,9.22),CHALK)
	_box(Vector3.UP*8.55,Vector3(24,.19,8.79),COPPER,2)
	return tool.commit()

func _library() -> Mesh:
	# An open peristyle wraps the reading hall. Leave the gallery walkable.
	_start()
	_box(Vector3.UP*10.8,Vector3(58,22,40),IVORY,6)
	_box(Vector3(0,6,20.1),Vector3(8,12,.32),WOOD,1)
	for s in [-1,1]:
		for j in 11:
			_column(Vector3(-35+7*j,0,28*s),22.,1.24)
		for j in 7:
			_column(Vector3(35*s,0,-21+7*j),22.,1.24)
		var a := Vector3(-38,25,30*s)
		var b := Vector3(38,25,30*s)
		_face(a,b,Vector3(0,34,30*s),IVORY)
		_rod(a,Vector3(0,34,30*s),.61,CHALK)
		_rod(b,Vector3(0,34,30*s),.61,CHALK)
	for y in [22.,24.6]:
		_box(Vector3.UP*y,Vector3(78,.65,64),CHALK)
	_box(Vector3.UP*23.3,Vector3(76,2.4,62),COPPER,2)
	_round(Vector3.UP*24,[[0,21],[14,21],[14.6,22],[15,22],[15,0]],CHALK,6,32)
	_dome(Vector3.UP*39,20.5)
	return tool.commit()

func _beacon() -> Mesh:
	_start()
	var square := Basis(Vector3.UP,PI*.25)
	_profile(Vector3.ZERO,square,4,[[-1,16],[3,16],[4,14],[46,10],[47,12],[50,12],[50,0]],IVORY)
	for side in [-1,1]:
		for j in 8:
			var r: float = side*(9.87-j*.367)
			_box(Vector3(0,6+j*5.5,r),Vector3(1.38,2.6,.72),COAL)
			_box(Vector3(r,6+j*5.5,0),Vector3(.72,2.6,1.38),COAL)
	_round(Vector3.ZERO,[[50,7.8],[51,7.8],[52,6.6],[72,5.2],[74,6.4],[75,6.4],[75,0]],CHALK,0,8)
	for j in 10:
		_column(Basis(Vector3.UP,j*TAU/10.).x*4.6+Vector3.UP*75,11,.48)
	_round(Vector3.UP*75,[[0,3],[2,3.7],[4,2.1],[6,2.8],[10,0]],GOLD,5)
	_round(Vector3.UP*86,[[0,6.1],[1,6.1],[1,0]],IVORY)
	_dome(Vector3.UP*87,5.8)
	return tool.commit()

func _trading_house() -> Mesh:
	# Tall stone guild houses rise above the dense residential blocks.
	_start()
	_box(Vector3.UP*9.9,Vector3(17.5,20.2,17.5),Color(.64,.36,.19),6)
	_box(Vector3.UP*19.84,Vector3(18.27,.64,18.27),CHALK)
	_box(Vector3.UP*26.,Vector3(13.45,12.,13.45),IVORY,6)
	_box(Vector3.UP*32.,Vector3(15.27,.7,15.27),CHALK)
	_round(Vector3.UP*32,[[0,6.2],[5,6.2],[5.3,6.85],[5.8,6.85],[5.8,0]],IVORY,0,16)
	for s in [-1,1]:
		for i in 5:
			_column(Vector3(s*7.92,20,4*i-8),12,.45)
		for i in 3:
			_column(Vector3(4*i-4,20,s*7.92),12,.45)
	_box(Vector3(0,2.1,8.85),Vector3(3.1,4.4,.31),WOOD,1)
	_dome(Vector3.UP*37.8,6.39)
	return tool.commit()

func _warehouse() -> Mesh:
	_start()
	_box(Vector3.UP*3.2,Vector3(17.,6.8,13.),Color(.36,.15,.092))
	for side in [-1,1]:
		var edge := Vector3(9.3*side,6.5,0)
		var peak := Vector3.UP*10.
		var end := Vector3.BACK*7.6
		_quad(edge-end,edge+end,peak+end,peak-end,IRON,2)
		_face(peak+end*side,Vector3(-9.3,6.5,7.6*side),Vector3(9.3,6.5,7.6*side),WOOD,1)
		for j in 5:
			var x := j*3.95-7.9
			_box(Vector3(x,3.3,side*6.6),Vector3(.34,6.6,.41),IRON,2)
			if j<4:
				_box(Vector3(x+2,5.45,6.55),Vector3(2.84,.74,.15),Color(.44,.12,.02),5)
	for j in 3:
		_box(Vector3(-5.4+j*5.4,2.,6.65),Vector3(4.5,4.,.23),WOOD,1)
	return tool.commit()

func _fence() -> Mesh:
	_start()
	for x in [-4.5,-1.5,1.5,4.5]:
		_box(Vector3(x,.63,0),Vector3(.23,1.5,.23),WOOD,1)
		_box(Vector3(x,1.42,0),Vector3(.28,.11,.28),CHALK)
	for h in [.49,1.12]:
		_box(Vector3(0,h,.14),Vector3(9.28,.19,.12),WOOD,1)
	return tool.commit()

func _net() -> Mesh:
	# Fishing nets hang slack between two forked poles above the water.
	_start()
	for x in [-2.8,2.8]:
		_rod(Vector3(x,-2,0),Vector3(x,3.1,0),.13,WOOD,1)
		_lantern(Vector3(x,2.96,.21))
	var last := Vector3.ZERO
	for i in 17:
		var x := i*.35-2.8
		var p := Vector3(x,2.16+x*x*.071,0)
		if i>0:
			_rod(last,p,.041,WOOD,1)
			for j in 5:
				var off := Vector3(0,-.35*j,.13*sin(j*.8))
				var drop := Vector3(0,-.35,.13*(sin((j+1)*.8)-sin(j*.8)))
				_rod(last+off,p+off+drop,.017,IVORY,1)
				_rod(p+off,last+off+drop,.017,IVORY,1)
		last = p
	return tool.commit()

func _stores() -> Mesh:
	_start()
	for j in 5:
		var foot := Vector3((j%3)*1.34-1.34 if j<3 else (j-3.5)*1.34,0. if j<3 else 1.21,0)
		_box(foot+Vector3.UP*.6,Vector3(1.26,1.2,1.22),Color(.39,.212,.081),1)
		for x in [-.5,.5]:
			_box(foot+Vector3(x,.6,0),Vector3(.085,1.24,1.27),IRON,2)
		for z in [-.63,.63]:
			_rod(foot+Vector3(-.57,.1,z),foot+Vector3(.57,1.1,z),.081,WOOD,1)
	return tool.commit()

func _lodge(marsh: bool,tall := false) -> Mesh:
	_start()
	var floor_y := .12 if marsh else 0.
	var eave := 5.38 if not marsh else (5.14 if tall else 3.64)
	var ridge := eave+(3.7 if marsh else 5.28)
	for s in [-1,1]:
		for z in [-4.,0.,4.,5.6]:
			_rod(Vector3(s*4,-2,z),Vector3(s*4,eave,z),.176,WOOD,1)
	_box(Vector3(0,floor_y-.22,.81),Vector3(8.7,.42,10.),WOOD,1)
	_box(Vector3.UP*(eave*.5),Vector3(8.,eave,8.),WOOD if marsh else IVORY,1 if marsh else 0)
	_box(Vector3(0,1.26,4.08),Vector3(1.47,2.56,.19),WOOD,1)
	for sign_x in [-1,1]:
		for y in [1.73] if marsh else [1.7,4.06]:
			for sign_z in [-1,1]:
				var p := Vector3(sign_x*2.35,y,sign_z*4.05)
				_box(p,Vector3(1.49,1.26,.12),Color(.36,.185,.053),5)
				for dx in [-.71,0.,.71]:
					_box(p+Vector3.RIGHT*dx,Vector3(.086,1.32,.19),WOOD,1)
				_box(p+Vector3.DOWN*.64,Vector3(1.76,.13,.45),WOOD,1)
			for z in [-2,2]:
				_box(Vector3(sign_x*4.03,y,z),Vector3(.12,1.16,1.18),COAL)
		var tip := Vector3(0,ridge,sign_x*5.91)
		_face(tip,Vector3(-4.8,eave,tip.z),Vector3(4.8,eave,tip.z),WOOD,1)
		var side := Vector3(5.2*sign_x,eave-.38,0)
		var run := Vector3.BACK*6
		_quad(side-run,side+run,Vector3.UP*ridge+run,Vector3.UP*ridge-run,
			(Color(.192,.129,.054) if tall else Color(.411,.215,.067)) if marsh else Color(.142,.15,.18),8 if marsh else 7)
		_rod(side-run,side+run,.178,WOOD,1)
		for z in [-6.,6.]:
			_rod(side+Vector3.BACK*z,Vector3(0,ridge,z),.19,WOOD,1)
	for y in [.34,eave,2.9]:
		_box(Vector3.UP*y,Vector3(8.25,.25,8.28),WOOD,1)
	if tall:
		_round(Vector3(-1.85,0,1.76),[[6,.66],[9.2,.53],[9.6,.73],[9.6,0]],IRON)
	if marsh:
		_rod(Vector3(0,ridge,-6.8),Vector3(0,ridge,6.8),.25,WOOD,1)
	else:
		_box(Vector3(-2.51,7.,-2),Vector3(1.06,5.61,1.12),IRON)
		_box(Vector3(-2.51,9.94,-2),Vector3(1.32,.34,1.41),CHALK)
		_box(Vector3(0,2.94,4.95),Vector3(8.54,.22,1.83),WOOD,1)
		_box(Vector3(0,3.98,5.74),Vector3(8.54,.15,.16),WOOD,1)
		for j in 17:
			_box(Vector3(j*.5-4,3.45,5.74),Vector3(.14,1.06,.14),WOOD,1)
	_lantern(Vector3(1.36,eave-.12,4.68))
	return tool.commit()

func _tent(dye: Color) -> Mesh:
	_start()
	# Tensioned strips sag between the ridge beam and the side poles.
	for s in [-1,1]:
		_rod(Vector3(0,-.08,s*3.1),Vector3(0,5.47,s*3.1),.093,WOOD,1)
		for z in [-3.1,3.1]:
			var top := Vector3(s*4.4,2.64,z)
			_rod(top,Vector3(s*4.4,-.14,z),.087,WOOD,1)
			_rod(top,Vector3(s*5.78,0,z),.024,WOOD,1)
		for i in 12:
			var z := -3.48+i*.58
			var step := Vector3.BACK*.58
			var a := Vector3(0,5.13,z)
			var b := Vector3(s*2.24,3.31,z)
			var c := Vector3(s*4.56,2.54,z)
			var color := CHALK if i%4==0 else dye
			_quad(a,a+step,b+step,b,color,4)
			_quad(b,b+step,c+step,c,color,4)
			_face(c,c+step,c+step*.5+Vector3.DOWN*.45,color,4)
		_quad(Vector3(4.43*s,2.58,-3.3),Vector3(4.43*s,2.58,1.9),
			Vector3(4.72*s,0,2.1),Vector3(4.72*s,0,-3.4),dye,4)
		_lantern(Vector3(s*3.8,2.77,3.03))
	_quad(Vector3(-4.3,2.58,-3.2),Vector3(4.3,2.58,-3.2),Vector3(4.5,0,-3.2),Vector3(-4.5,0,-3.2),dye,4)
	for i in 5:
		var p := Vector3(-3.2+i*1.52,0,-1.7)
		_round(p,[[0,.32],[.55,.61],[1.14,.47],[1.32,.23],[1.43,.31],[1.43,.21]],IVORY if i%2 else Color(.58,.16,.049))
		_round(p,[[.68,.608],[.8,.59]],COPPER,2)
	return tool.commit()

func _furnace() -> Mesh:
	_start()
	_round(Vector3.ZERO,[[-1,6.7],[2,6.7],[4,5.3],[11,4.8],[14,3.2],[15,3.6],[17,3.6],
		[18,2.8],[35,1.82],[36,2.23],[37,2.23],[37,1.41]],Color(.23,.092,.055),0,16)
	for y in [3.,6.,10.,14.,17.,23.,31.,35.]:
		var w: float = 5.6-.09*(y-4.) if y<12 else (3.73 if y<=17 else 2.92-.053*(y-18.))
		_round(Vector3.ZERO,[[y,w],[y+.54,w]],IRON,2,16)
	for j in 8:
		var axis := Basis(Vector3.UP,j*TAU/8.)
		for y in [1.6,8.3]:
			var p: Vector3 = axis.x*(6.58 if y<3 else 4.99)+Vector3.UP*y
			_rod(p,p+Vector3.UP*1.24,.54,HEAT,5)
		var leg := axis.x*6.38
		_rod(leg,leg+Vector3.UP*11,.28,IRON,2)
		_rod(leg+Vector3.UP*11,axis.x*3.28+Vector3.UP*15,.28,IRON,2)
	_round(Vector3.ZERO,[[36.85,1.72],[36.85,0]],HEAT,5)
	return tool.commit()

func _derrick() -> Mesh:
	_start()
	for s in [-1,1]:
		var a := Vector3(s*2.6,0,-2.1)
		var b := Vector3(s*2.6,0,2.1)
		var top := Vector3(s*1.32,14,0)
		_rod(a,top,.26,WOOD,1)
		_rod(b,top,.26,WOOD,1)
		for k in 6:
			_rod(a.lerp(top,k*.15),b.lerp(top,(k+1)*.15),.13,WOOD,1)
			_rod(b.lerp(top,k*.15),a.lerp(top,(k+1)*.15),.13,WOOD,1)
	_box(Vector3.UP*13.9,Vector3(4,.57,3.2),WOOD,1)
	_rod(Vector3(0,16,-4),Vector3(0,20,10),.35,WOOD,1)
	_rod(Vector3(0,14,0),Vector3(0,19,7),.24,WOOD,1)
	_rod(Vector3(0,14,0),Vector3(0,16,-4),.24,WOOD,1)
	_rod(Vector3(0,20,9.8),Vector3(0,7.3,9.8),.047,IRON)
	for s in [-1,1]:
		_rod(Vector3(0,7.3,9.8),Vector3(1.18*s,5.4,9.8),.062,IRON)
	_box(Vector3(0,4.82,9.8),Vector3(2.42,1.54,2.36),WOOD,1)
	return tool.commit()

func _deck() -> Mesh:
	_start()
	for j in 25:
		_box(Vector3(0,-.087,(j-12)*.4),Vector3(4,.174,.385),WOOD,1)
	for s in [-1,1]:
		for z in [-4.9,0.]:
			_round(Vector3(1.93*s,0,z),[[-10,.159],[.88,.159],[.91,0]],WOOD,1,7)
			_round(Vector3(1.93*s,0,z),[[.62,.175],[.77,.175]],IVORY,1,7)
		_box(Vector3(1.62*s,-.32,0),Vector3(.24,.34,10),WOOD,1)
	return tool.commit()

func _reeds() -> Mesh:
	_start()
	for i in 28:
		var b := Basis(Vector3.UP,i*2.4)
		var p := b.x*.26*sqrt(i)
		var tip := p+Vector3.UP*rng.randf_range(.43,1.86)+b.x*.36
		_face(p-b.z*.091,p+b.z*.091,tip,Color(.21,.281,.067),4)
		if i%6==0:
			_rod(p,tip,.023,WOOD)
			_rod(tip,tip+Vector3.UP*.29,.064,Color(.286,.096,.029))
	return tool.commit()
