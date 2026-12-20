extends RefCounted
## Each block gets its own footprint, street furniture and skyline. Keep the
## same placement frame and batching as Meridian, including the mirror layer.
var city
const DARK := Color(.022,.028,.034)
const STEEL := Color(.14,.17,.19)
const PEARL := Color(.78,.78,.68)
const BRASS := Color(.78,.35,.08)
const CRIMSON := Color(.66,.031,.023)
const GLASS := 1
const LIGHT := 3
const GOLD := Color(2.6,1.32,.36)
const IVORY := Color(2.1,1.94,1.52)
const JADE := Color(.05,1.92,1.06)
const PINK := Color(3.21,.045,.93)
const RED := Color(3.76,.043,.019)
const BLUE := Color(.035,.46,3.8)
const ICE := Color(.086,1.42,2.52)
const LILAC := Color(.89,.18,2.81)
const SODIUM := Color(3.25,.62,.045)
const IRON := Color(.081,.104,.123)

func build(center: Vector3, id: int) -> void:
	city.frame = Transform3D(Basis.IDENTITY,center)
	if id%4==0:
		_harbour(id)
	elif id<4:
		_gardens(id)
	else:
		_market(id)
	city._flush()

func core_color(id: int) -> Color:
	return {5:RED,6:LILAC,7:ICE,9:BLUE,10:PINK,11:GOLD}[id]

# Smooth light transitions across the crossroads. The camera override is
# released at the edge of town, before either destination takes over.
func light_street(p: Vector3, env: Environment, lamps: Array[OmniLight3D]) -> void:
	var west := smoothstep(56.,103.,-p.x)
	var east := smoothstep(56.,103.,p.x)
	var port := smoothstep(55.,103.,-p.z)
	var south := smoothstep(51.,110.,p.z)
	var fog := Color("393052").lerp(Color("214760"),south)
	fog = fog.lerp(Color("345459"),west).lerp(Color("63233a"),east).lerp(Color("523d32"),port)
	env.fog_light_color = fog
	env.fog_density = .0061+.0017*port+.0012*east-.0014*west
	lamps[0].light_color = Color("ff5588").lerp(Color("ffd594"),west).lerp(Color("ff5736"),east).lerp(Color("ff941e"),port)
	lamps[1].light_color = Color("5fbaff").lerp(Color("41ffbe"),west).lerp(Color("ff42ce"),east).lerp(Color("bfe2ff"),port)

func _turn(anchor: Transform3D, side: int) -> void:
	city.frame = anchor*Transform3D(Basis(Vector3.UP,side*PI/2.),Vector3.ZERO)

func promenade_walkers(nearby: Dictionary, p: Vector3, time: float) -> void:
	# Stay between the benches and the plinth. The market circuit goes
	# around the ends of the arcade rather than through the stalls.
	if p.distance_squared_to(Vector3(-120,0,40))<2116.:
		for i in 6:
			var direction := 1. if i%2 else -1.
			var angle := i*1.04+direction*time*.134
			var r := 10.1+direction*.53
			var pos := Vector3(-120+r*sin(angle),0,40+r*cos(angle))
			nearby["garden%d"%i] = Transform3D(Basis(Vector3.UP,angle+direction*PI/2.),pos)
	if absf(p.x-120.)<36.:
		for i in 28:
			var t := fposmod(time*(1.29+.05*(i%3))+i*16.58,464.)
			var s := 1. if t<232. else -1.
			var z := 40.+s*(116.-fmod(t,232.))
			if absf(z-p.z)<31.:
				var pos := Vector3(120.+s*minf(1.43+.58*sin(i*7.),116.-absf(z-40.)),0,z)
				nearby["market%d"%i] = Transform3D(Basis(Vector3.UP,PI if s>0 else 0.),pos)

func _mass(p: Vector3, size: Vector3, ink: Color, finish := 0) -> void:
	city._box(p,size,ink,finish)
	city._solid(p,size,true)

func _strip(p: Vector3, size: Vector3, neon: Color) -> void:
	city._box(p,size,neon,LIGHT)

func _post(p: Vector3, height: float, width: float, ink: Color) -> void:
	var middle := p+Vector3.UP*height*.5
	var size := Vector3(width,height,width)
	city._box(middle,size,ink)
	city._solid(middle,size)

func _beam(a: Vector3, b: Vector3, width: float, ink: Color, kind := 0) -> void:
	var mount: Transform3D = city.frame
	var span := b-a
	var up := Vector3.RIGHT if absf(span.normalized().y)>.99 else Vector3.UP
	city.frame = mount*Transform3D(Basis.looking_at(span,up),(a+b)*.5)
	city._box(Vector3.ZERO,Vector3(width,width,span.length()+.01),ink,kind)
	city.frame = mount

# Landmark towers above the downtown retail floors. All upper floors start
# above the pedestrian collision boxes. Street signs are placed from the curb.
func landmark(id: int, hue: Color) -> void:
	var anchor: Transform3D = city.frame
	if id==7:
		# The airport hotel spirals up from a drum to a cantilevered sky lounge.
		city._rotunda(Vector3(-3,20,0),44.,44.,81.,ICE)
		for j in 17:
			city.frame = anchor*Transform3D(Basis(Vector3.UP,j*.082),Vector3(-3,33+j*3.86,0))
			city._box(Vector3.ZERO,Vector3(32,.82,35),PEARL)
			for s in [-1,1]:
				city._box(Vector3(s*14.,1.77,14.),Vector3(1.,3.84,1.),IRON)
				_strip(Vector3(s*8.,-.44,17.57),Vector3(14.,.074,.12),ICE)
		city.frame = anchor
		city._drum(Vector3(-3,104,0),19.,6.,IVORY,GLASS)
		for y in [101.,107.]:
			city._drum(Vector3(-3,y,0),20.,.76,PEARL,0)
			city._drum(Vector3(-3,y-.47,0),20.03,.12,GOLD,LIGHT)
		return
	if id==5:
		# An open frame between two red structural pylons. The sky is visible
		# through the centre from North Pier and the main crossing.
		for s in [-1,1]:
			var foot := Vector3(s*15,20,0)
			city._box(foot+Vector3.UP*75.,Vector3(14,150,33),RED,GLASS)
			for j in 6:
				_beam(foot+Vector3(-6,25*j,17),foot+Vector3(6,25*j+25,17),1.2,CRIMSON)
				_beam(foot+Vector3(6,25*j,17),foot+Vector3(-6,25*j+25,17),1.2,CRIMSON)
			for q in [-1,1]:
				city._box(foot+Vector3(q*6.5,74,17.6),Vector3(1.54,151,1.75),IRON)
				_strip(foot+Vector3(q*6.5,74,18.54),Vector3(.34,149,.17),RED)
		for y in [58,115,161]:
			city._box(Vector3(0,y,0),Vector3(46,8,26),ICE,GLASS)
			city._box(Vector3(0,y-4,0),Vector3(46.6,.85,27),CRIMSON)
		city._sign(Vector3(0,115,13.2),"V E C T O R",3.42,IVORY,250.)
		return
	# A long portrait display sits in a deep backlit recess with a service spine.
	var height := 152. if id==10 else 104.
	city._box(Vector3(0,20+height*.5,0),Vector3(40,height,40),hue,GLASS)
	for side in 4:
		_turn(anchor,side)
		for j in range(0,int(height)-8,9):
			city._box(Vector3(0,25+j,20.36),Vector3(41,.95,1.2),IRON)
			if j%27==0:
				_strip(Vector3(0,24.6+j,21.),Vector3(37,.12,.17),hue)
		for s in [-1,1]:
			city._box(Vector3(s*18,21+height*.5,21.),Vector3(2.17,height+2.,2.46),PEARL)
			_strip(Vector3(s*18,20+height*.5,22.37),Vector3(.39,height,.28),IVORY)
		if side in [0,3]:
			city._box(Vector3(-3,65,23),Vector3(25,63,5.1),DARK)
			city._screen(Vector3(-3,68,25.89),22.7,51.4)
			for s in [-1,1]:
				_strip(Vector3(-3+s*12,68,25.66),Vector3(.18,54,.36),hue)
			city._sign(Vector3(-3,39.6,25.64),"P U L S E" if id==10 else "O R B I T A L",2.84,hue,202.)
	# Rooftop aircraft lights, slatted crown and tall stabilising fin.
	city.frame = anchor
	for j in 5:
		city._box(Vector3(0,height+20+j*1.35,0),Vector3(45-j,.7,44-j),PEARL)
	city._box(Vector3(14,height*.5+29,11),Vector3(6,height+18,10),STEEL)
	_strip(Vector3(14,height+38.5,11),Vector3(.97,.68,.97),RED)

# Side-on illuminated fins make each block recognisable along the avenue.
# The bracket, face and bent tubes stay in the same draw as the podium.
func upper_street(k: int,hue: Color,y: float) -> void:
	var id := k/4
	var anchor: Transform3D = city.frame
	if k%3!=0 or k==24:
		var title: String = {5:"VECTOR",6:"RELAY",7:"LUMEN",9:"NOVA",10:"PULSE",11:"ORBIT"}[id]
		var neon: Color = {5:RED,6:ICE,7:GOLD,9:BLUE,10:PINK,11:JADE}[id]
		var h := 12.6 if title.length()==6 else 11.46
		var p := Vector3(5.41,8.18+h*.5,29.24)
		city._box(p,Vector3(.66,h,3.54),DARK)
		city._box(p+Vector3.BACK*1.78,Vector3(.84,h,.18),CRIMSON if id%2==0 else BRASS)
		_strip(p+Vector3.BACK*1.9,Vector3(.24,h-.39,.09),neon)
		for s in [-1,1]:
			var arm: Vector3 = p+Vector3(0,s*(h*.5-.38),-1.25)
			city._box(arm,Vector3(.96,.32,6.35),STEEL)
			_beam(arm+Vector3(0,0,-2.),arm+Vector3(0,-s*1.56,1.),.19,STEEL)
		for s in [-1,1]:
			city.frame=anchor*Transform3D(Basis(Vector3.UP,s*PI*.5),p)
			city._sign(Vector3(0,-1.35,.365),"\n".join(title.split("")),1.035,IVORY if id%2 else neon,135.)
			# District crests use different polygon counts and inner strokes.
			var sides := 4+id%4
			var crest := Vector3(0,h*.5-2.16,.41)
			for j in sides:
				var a := TAU*j/sides
				var b := TAU*(j+1)/sides
				_beam(crest+Vector3(sin(a),cos(a),0)*1.32,crest+Vector3(sin(b),cos(b),0)*1.32,.126,neon,LIGHT)
			for j in (1+id%3):
				var stroke := crest+Vector3((j-.5*(id%3))*.45,0,0)
				_beam(stroke+Vector3(-.14,-.59,0),stroke+Vector3(.14,.59,0),.128,IVORY,LIGHT)
			for j in 3:
				_strip(Vector3(0,-h*.5+.29+j*.16,.37),Vector3(2.84-j*.46,.063,.071),neon)
		city.frame=anchor
	# Stagger projecting work platforms, stairs and service spines.
	if not city._wraps_left(k) and k%4 in [0,3]:
		var levels := mini(4,2+(k*7)%5)
		_fire_escape(Vector3(-16.5,y,27.87),levels,3.44,BRASS if id==11 else CRIMSON,hue)
	elif k%4==1:
		# Twin flying buttresses with independent glazing behind them.
		for i in 2:
			var p := Vector3(-6.+i*8.,y+.31,27.7)
			_beam(p,p+Vector3(4.,12.,-2.),.74,STEEL)
			_beam(p+Vector3(0,0,.4),p+Vector3(4.,12.,-1.6),.14,hue,LIGHT)
			_beam(p+Vector3(4.,12.,-2.),p+Vector3(4.,12.,-9.),.8,STEEL)

# Open steel treads, stringers, landing doors and a continuous handrail.
# Runs alternate in plan. They start well above the pedestrian paths.
func _fire_escape(base: Vector3,levels: int,rise: float,paint: Color,neon: Color) -> void:
	for j in range(levels+1):
		var a := base+Vector3.UP*rise*j
		var s := 1 if j%2==0 else -1
		var landing := a+Vector3(-s*3.47,0,0)
		city._box(landing,Vector3(1.86,.19,3.83),paint)
		city._box(landing+Vector3(0,1.27,-1.76),Vector3(1.64,2.54,.48),IRON)
		_strip(landing+Vector3(0,2.32,-1.502),Vector3(1.21,.081,.083),neon)
		for q in [-1,1]:
			city._box(landing+Vector3(q*.86,.53,1.84),Vector3(.079,1.06,.079),STEEL)
		city._box(landing+Vector3(0,1.04,1.84),Vector3(1.82,.073,.073),paint)
		_beam(landing+Vector3(0,-1.87,-1.73),landing+Vector3(0,0,1.73),.16,STEEL)
		if j==levels:
			break
		var start := a+Vector3(-2.61*s,0,.83*s)
		var span := Vector3(s*5.22,rise,0)
		var steps := ceili(rise/.224)
		for i in steps:
			city._box(start+span*((i+.5)/steps),Vector3(5.26/steps,.103,1.55),STEEL)
		for q in [-1,1]:
			var rail := start+Vector3(0,0,q*.765)
			_beam(rail,rail+span,.184,paint)
			_beam(rail+Vector3.UP,rail+span+Vector3.UP,.077,paint)
			for i in 4:
				city._box(rail+Vector3.UP*.5+span*(i/3.),Vector3(.055,1.,.055),STEEL)

func terminal_front(k: int, hue: Color) -> void:
	var nameplate := "ORBITAL   /   RENTALS" if k>=44 else "LUMEN   •   HOTEL"
	for j in 4:
		var x := j*10.-15.
		var suite: int = [1,7,4,5][j] if k>=44 else [0,6,6,3][j]
		city.interiors.place(city,Vector3(x,0,26.11),suite,9.75,4.2,"L U M E N" if suite==6 else "")
		city._box(Vector3(x,5.46,26.15),Vector3(9.93,2.52,.21),hue,GLASS)
		for q in 4:
			city._box(Vector3(x+q*2.5-5.,3.3,26.24),Vector3(.31 if q==0 else .094,6.6,.27),BRASS)
		city._box(Vector3(x,6.87,27.28),Vector3(9.96,.54,3.2),PEARL)
		_strip(Vector3(x,6.57,28.76),Vector3(9.84,.078,.16),hue)
	for s in [-1,1]:
		_post(Vector3(6.6*s,0,27.5),6.74,.56,BRASS)
		_strip(Vector3(6.6*s,3.4,27.81),Vector3(.074,6.1,.08),IVORY)
	city._box(Vector3(0,5.9,28.55),Vector3(12.7,1.4,.48),IRON)
	city._sign(Vector3(0,5.87,28.82),nameplate,.9,IVORY)
	_lobby(26.63,hue)
	if k in [47,31]:
		city._charging_bay(k)
	for x in [-17.,17.]:
		_planter(Vector3(x,0,31.77),6.3 if k==47 else 5.2,hue)

func _lobby(depth: float, accent: Color) -> void:
	for s in [-1,1]:
		city._box(Vector3(s*1.013,.177,depth-.18),Vector3(1.98,.354,.82),IRON)
		city._box(Vector3(s*.088,1.96,depth+.17),Vector3(.104,3.7,.1),BRASS)
		for y in [.92,1.94]:
			city._box(Vector3(s*.34,y,depth-.19),Vector3(.058,.058,.91),BRASS)
		_strip(Vector3(s*.088,1.96,depth+.242),Vector3(.048,3.45,.055),accent)
		city._box(Vector3(s*.34,1.43,depth+.26),Vector3(.054,1.19,.12),BRASS)
		city._box(Vector3(s*2.15,1.92,depth),Vector3(.2,3.84,.56),BRASS)
	city._box(Vector3(0,3.92,depth),Vector3(4.44,.27,.54),BRASS)
	_strip(Vector3(0,3.81,depth+.28),Vector3(4.04,.05,.077),IVORY)

# West side. Recessed entrances leave room for a pedestrian court facing
# Prism. Its centre block is open on every side, with a suspended orrery.
func _gardens(id: int) -> void:
	var anchor: Transform3D = city.frame
	if id==2:
		_plaza()
		return
	var hotel := id==3
	var width := 36. if hotel else 41.
	var edge := width*.5
	var ink := GOLD if hotel else JADE
	city._solid(Vector3(0,6,0),Vector3(width,12,width))
	city._occlude(Vector3(0,6,0),Vector3(width-9.4,12,width-9.4))
	city._box(Vector3(0,8.1,0),Vector3(width,7.8,width),ink,GLASS)
	for side in 4:
		_turn(anchor,side)
		for s in [-1,1]:
			city._box(Vector3(s*(edge+5.)*.5,2.1,edge-2.25),Vector3(edge-5.,4.2,4.5),ink,GLASS)
		for j in 9:
			if j==4:
				continue
			var x := (j-4)*4.
			city._box(Vector3(x,5.9,edge+.22),Vector3(.32,11.8,.72),BRASS)
			_strip(Vector3(x,5.9,edge+.594),Vector3(.038,10.8,.04),IVORY)
		city._box(Vector3(0,4.56,edge+3.1),Vector3(19,.65,6.6),PEARL)
		# Slatted soffit with recessed pairs of warm downlights over the doors.
		for i in 23:
			var u := (i-11)*.792
			city._box(Vector3(u,4.19,edge+3.1),Vector3(.16,.18,6.17),BRASS)
			if i%4==1:
				_strip(Vector3(u,4.09,edge+3.2),Vector3(.093,.042,4.83),IVORY)
		city._box(Vector3(0,5.28,edge+6.02),Vector3(18,1.14,.42),DARK)
		city._sign(Vector3(0,5.3,edge+6.26),"A U R U M    /    SUITES" if hotel else "PRISM   •   EXCHANGE",.94,ink)
		for s in [-1,1]:
			_post(Vector3(8.68*s,0,edge+5.4),4.4,.51,BRASS)
			_strip(Vector3(8.68*s,2.4,edge+5.68),Vector3(.24,3.8,.09),ink)
			_planter(Vector3(s*16.,0,25.9),6.2+side*.56,ink)
		city.interiors.place(city,Vector3(0,0,edge+.12),6 if hotel else 7,10.,4.2,"A U R U M" if hotel else "P R I S M")
		_lobby(edge+.82,ink)
		if side==1 and hotel:
			city._charging_bay(13)
	city.frame = anchor
	if hotel:
		# Three curving tiers with deep cantilevered balcony rims.
		for floor_index in 19:
			var y := 12.+floor_index*3.85
			var radius := 22.-floor_index*.39
			city._drum(Vector3(0,y+1.93,0),radius-1.42,3.86,GOLD,GLASS)
			city._drum(Vector3(0,y,0),radius,.84,PEARL,0)
			# Thin lip at the edge instead of lighting the entire soffit.
			city._drum(Vector3(0,y-.14,0),radius+.045,.089,GOLD*.67,LIGHT)
			# Brass parapets and planted balcony boxes follow the shrinking
			# facet width. Leave alternate rooms open to the view.
			for j in 20:
				city.frame=anchor*Transform3D(Basis(Vector3.UP,PI*j/10.),Vector3.UP*y)
				var span := 2.*radius*tan(PI/20.)
				city._box(Vector3(0,1.49,radius-.16),Vector3(span,.103,.119),BRASS)
				city._box(Vector3(span*.49,1.02,radius-.16),Vector3(.081,1.18,.082),BRASS)
				if floor_index<10 and (j+floor_index)%4==0:
					city._box(Vector3(0,.68,radius-.29),Vector3(span*.91,.59,.65),IRON)
					_foliage(Vector3(0,.92,radius-.23),span*.9)
			city.frame=anchor
		city._drum(Vector3(0,86,0),15.,2.34,BRASS,0)
		city._drum(Vector3(0,87.46,0),13.,.58,IVORY,LIGHT)
	else:
		# Fanned office slabs rise towards the outer edge of the city.
		for j in 4:
			var x := 15.6-j*10.4
			var h := 46.+j*23.
			var level := Vector3(x,12+h*.5,0)
			city._box(level,Vector3(10.27,h,37.-j*4.),JADE,GLASS)
			for s in [-1,1]:
				city._box(level+Vector3(4.7,0,s*(18.5-j*2)),Vector3(.91,h+1.3,1.08),PEARL)
				_strip(level+Vector3(4.74,0,s*(19.1-j*2)),Vector3(.18,h,.16),JADE)
			for q in 3:
				city._box(Vector3(x,12+h+q*1.14,0),Vector3(10.62,.49,38.2-j*4.),PEARL)
		for j in 8:
			city._box(Vector3(21,17+j*4,0),Vector3(1.7,.45,37.9),PEARL)
		# Emerald diagrid on the east wall, white structural shoes on the mullions.
		for j in 4:
			var a := Vector3(22.1,13.,-18.+j*9.)
			for i in 3:
				for s in [-1,1]:
					var foot := a+Vector3(0,i*14.,4.5-4.5*s)
					_beam(foot,foot+Vector3(0,14.,9.*s),.414,PEARL)
					_beam(foot+Vector3(.223,0,0),foot+Vector3(.223,14.,9.*s),.08,JADE,LIGHT)
				city._box(a+Vector3(0,7.+i*14.,4.5),Vector3(.88,1.4,.86),BRASS)
		city._box(Vector3(0,33,16.3),Vector3(18.,5.,4.9),IRON)
		city._sign(Vector3(0,33,18.87),"P R I S M",3.41,IVORY,180.)

# A single shared trough mesh. Fold each lanceolate leaf along its spine
# and vary the hue, height and way it falls over the outer edge.
var foliage: ArrayMesh
func _foliage(p: Vector3,w: float) -> void:
	if not foliage:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 107:
			var a := i*2.4
			var root := Vector3(fmod(i*.618,1.)-.5,0,.18*cos(i*4.3))
			var reach := Vector3(.055*cos(a),.31+.28*cos(i*1.243),.47*sin(a)+.21)
			var mid := root+reach*.56+Vector3.UP*.27
			var tip := root+reach-Vector3.UP*(.27+.32*sin(i*1.71))
			var edge := Vector3(.025*sin(a),0,.1*cos(a))
			var shade := Color(.012,.061,.024).lerp(Color(.106,.29,.098),.5+.5*cos(i*2.17))
			for s in [-1,1]:
				st.set_color(shade*.15)
				st.add_vertex(root)
				st.set_color(shade)
				st.add_vertex(mid)
				st.set_color(shade*.53)
				st.add_vertex(mid+edge*s-Vector3.UP*.08)
				st.add_vertex(mid+edge*s-Vector3.UP*.08)
				st.set_color(shade*.9)
				st.add_vertex(mid)
				st.set_color(shade*1.17)
				st.add_vertex(tip)
		st.index()
		foliage=st.commit()
		foliage.surface_set_material(0,crown.surface_get_material(0))
	var planter := MeshInstance3D.new()
	planter.mesh=foliage
	planter.transform=city.frame*Transform3D(Basis.from_scale(Vector3(w,1.,1.)),p)
	planter.visibility_range_end=82.
	planter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.streets.add_child(planter)

func _plaza() -> void:
	var anchor: Transform3D = city.frame
	# Raised base and shallow concentric reflecting basin. The open paths
	# lie on the road mesh so the player and camera cross at grade.
	city._drum(Vector3(0,.27,0),6.5,.54,PEARL,0)
	city._drum(Vector3(0,.565,0),6.42,.09,JADE,LIGHT)
	city._drum(Vector3(0,.63,0),6.07,.08,IRON,0)
	for j in 4:
		city.frame = anchor*Transform3D(Basis(Vector3.UP,j*PI/4.),Vector3.ZERO)
		city._solid(Vector3(0,.42,0),Vector3(5.2,.84,12.76))
	# Tilted bronze orbital rings sit on two stone saddles.
	for j in 3:
		var r := 6.32-j*1.34
		var axis := Basis(Vector3.UP,j*1.13)*Basis(Vector3.RIGHT,1.19+j*.35)
		for i in 48:
			city.frame = anchor*Transform3D(axis*Basis(Vector3.UP,TAU*i/48.),Vector3.UP*7.52)
			city._box(Vector3(0,0,r),Vector3(.132*r,.38,.31),BRASS)
			_strip(Vector3(0,0,r-.167),Vector3(.129*r,.144,.069),JADE if j==1 else GOLD)
	for side in 4:
		_turn(anchor,side)
		for s in [-1,1]:
			_planter(Vector3(16*s,0,22),7.2+.63*s,JADE)
			_post(Vector3(22*s,0,22),8.,.87,PEARL)
			_strip(Vector3(22*s,4,22.46),Vector3(.16,7.6,.1),GOLD)
			var seat := Vector3(9.7*s,0,15)
			city._solid(seat+Vector3.UP*.43,Vector3(5.32,.86,1.2))
			for j in 3:
				city._box(seat+Vector3(j*2.3-2.3,.24,0),Vector3(.19,.48,1.16),IRON)
				city._box(seat+Vector3(j*2.3-2.3,.61,.5),Vector3(.09,.84,.12),BRASS,0)
			for j in 8:
				city._box(seat+Vector3(0,.49,.136*j-.54),Vector3(5.3,.084,.122),Color(.41,.164,.061))
			for j in 3:
				city._box(seat+Vector3(0,.68+.13*j,.444),Vector3(5.3,.107,.079),BRASS)
			_strip(seat+Vector3(0,.404,-.48),Vector3(4.81,.035,.041),GOLD)
		city._box(Vector3(0,8,22),Vector3(45.1,.86,2.5),PEARL)
		_strip(Vector3(0,7.53,22.98),Vector3(44,.087,.11),IVORY)
		for j in 10:
			city._box(Vector3(-20+j*4.44,8.52,22),Vector3(.29,.26,4.14),BRASS)
		city._sign(Vector3(0,8,23.28),"O R R E R Y      G A R D E N S",.68,JADE)
	# Four branching arches support an open oculus above the orrery.
	# Curved fins cast an alternating bronze and ivory silhouette.
	for j in 64:
		var a := TAU*j/64.
		city.frame=anchor*Transform3D(Basis(Vector3.UP,a),Vector3.ZERO)
		var inner := Vector3(0,16.1,10.64)
		var mid := Vector3(0,14.4,16.45)
		var edge := Vector3(0,9.12,21./maxf(absf(sin(a)),absf(cos(a))))
		_beam(inner,mid,.33,PEARL)
		_beam(mid,edge,.24,BRASS)
		if j%4==0:
			_beam(inner-Vector3.UP*.18,mid-Vector3.UP*.18,.106,GOLD,LIGHT)
			_beam(mid-Vector3.UP*.144,edge-Vector3.UP*.144,.078,JADE,LIGHT)
		city._box(inner,Vector3(1.09,.73,.46),BRASS)
		_strip(inner-Vector3.UP*.378,Vector3(1.07,.062,.28),IVORY)
		city._box(mid,Vector3(1.67,.43,.33),PEARL)
		_beam(edge,edge+Vector3(0,-1.13,.97),.226,BRASS)
	city.frame = anchor
	city._drum(Vector3(0,1.11,0),1.72,.94,BRASS,0)
	var sun := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.16
	sphere.height = 2.32
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = GOLD
	sphere.material = lamp
	sun.mesh = sphere
	sun.layers = 8
	sun.position = anchor*Vector3(0,7.52,0)
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.streets.add_child(sun)

# A single shared mesh of individual drooping, split palm fronds. Each tree
# gets a different crown angle and trunk height. No texture or shadow pass.
var crown: ArrayMesh
func _planter(p: Vector3, height: float, hue: Color) -> void:
	_mass(p+Vector3.UP*.43,Vector3(2.6,.86,2.54),PEARL)
	city._box(p+Vector3.UP*.88,Vector3(2.39,.09,2.33),DARK)
	_strip(p+Vector3.UP*.71,Vector3(2.63,.045,2.57),hue)
	city._solid(p+Vector3.UP*height*.5,Vector3(.35,height,.35))
	if not crown:
		crown = _fronds()
	var anchor: Transform3D = city.frame
	for j in 3:
		city.frame=anchor*Transform3D(Basis(Vector3.UP,j*TAU/3.),p)
		_foliage(Vector3(0,.91,.53),1.62)
	city.frame=anchor
	var leaves := MeshInstance3D.new()
	leaves.mesh = crown
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.visibility_range_end = 122.
	var scale_y := Vector3(1,(height-.86)/5.,1)
	var crown_basis := Basis(Vector3.UP,p.x*.23+height)*Basis.from_scale(scale_y)
	leaves.transform = city.frame*Transform3D(crown_basis,p+Vector3.UP*height)
	city.streets.add_child(leaves)

func _fronds() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Diamond leaf scars and a slight bend break up the trunk silhouette.
	for j in 28:
		for i in 9:
			var shade := .42+.21*cos(i*.7)+.073*sin(j*2.14+i)
			for q in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
				var t: float = (j+q.y)/28.
				var a: float = (i+q.x+(j+q.y)*.5)*TAU/9.
				var r: float = .22-.093*t+.031*fmod(j+q.y,2.)
				st.set_color(Color(.166,.093,.051)*shade*(.68+q.y))
				st.add_vertex(Vector3(r*cos(a)+.082*sin(PI*t),t*5.-5.,r*sin(a)))
	for i in 22:
		var r := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var sideways := r.cross(Vector3.UP)
		var length_m := 3.48-.092*i
		var previous := Vector3.ZERO
		for j in range(1,16):
			var t := j/15.
			var centre := r*t*length_m+Vector3.UP*((2.24+i*.07)*t-(3.4-i*.048)*t*t)
			var spread := (.14+.41*sin(PI*t))*(1.-t*.32)
			var green := Color(.019,.069,.038)*(.49+.43*sin(i*1.16+j*.07)+.66*t)
			st.set_color(Color(.128,.152,.057))
			for v in [previous-sideways*.027,previous+sideways*.027,centre+sideways*.026,centre+sideways*.026,centre-sideways*.026,previous-sideways*.027]:
				st.add_vertex(v)
			for s in [-1,1]:
				var tip: Vector3 = centre+sideways*spread*s+r*.35-Vector3.UP*(.31+.12*cos(j*2.))
				st.set_color(green)
				st.add_vertex(previous)
				st.add_vertex(centre)
				st.set_color(green*1.45)
				st.add_vertex(tip)
			previous=centre
	st.index()
	var mesh := st.commit()
	var leaf := StandardMaterial3D.new()
	leaf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaf.vertex_color_use_as_albedo = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,leaf)
	return mesh

# North Pier. Low sheds leave the overhead crane and the refinery visible
# from the train line. The lanes between the container stacks stay walkable.
func _harbour(id: int) -> void:
	var anchor: Transform3D = city.frame
	if id==4:
		for i in 4:
			for j in 3:
				var p := Vector3(-18+i*11,0,-18+j*16)
				for k in range(1+(i*3+j*5)%4):
					_container(p+Vector3.UP*(k*2.75),i*12+j*4+k,k==0)
		_gantry()
	elif id==0:
		_mass(Vector3(-5,7,0),Vector3(32,14,46),IRON)
		for j in 3:
			var base := Vector3(-14+j*9,14,j*13-13)
			var h := 45.+j*14.
			city._drum(base+Vector3.UP*h*.5,4.,h,STEEL,0)
			for i in 6:
				city._drum(base+Vector3.UP*((i+.6)*h/6.),4.34,1.48,CRIMSON,0)
			city._drum(base+Vector3.UP*h,4.23,.38,SODIUM,LIGHT)
			city._haze(base+Vector3.UP*(h+14.55),j,Color(.77,.49,.26),true)
			# Narrow inspection cages, catwalks and aircraft warning lights.
			for y in [h*.32,h*.65,h-.97]:
				city._drum(base+Vector3.UP*y,4.83,.24,IRON,0)
				for i in 12:
					city.frame=anchor*Transform3D(Basis(Vector3.UP,i*TAU/12.),base+Vector3.UP*y)
					city._box(Vector3(0,.61,4.57),Vector3(.081,1.21,.081),BRASS)
					city._box(Vector3(0,1.21,4.57),Vector3(2.46,.081,.081),BRASS)
				city.frame=anchor
			for s in [-1,1]:
				city._box(base+Vector3(.59*s,h*.5,4.42),Vector3(.14,h,.17),BRASS)
			for i in int(h/.51):
				city._box(base+Vector3(0,i*.51,4.42),Vector3(1.19,.084,.085),STEEL)
			for s in [-1,1]:
				_strip(base+Vector3(3.77*s,h+.33,0),Vector3(.32,.43,.32),RED)
			var drum := Vector3(18,0,15*j-15)
			city._drum(drum+Vector3.UP*9.,5.4,18.,PEARL,0)
			for k in 3:
				city.frame = anchor*Transform3D(Basis(Vector3.UP,k*PI/3.),drum)
				city._solid(Vector3(0,9,0),Vector3(5.3,18,10.76))
			city.frame = anchor
			for y in [1.,9.,17.]:
				city._drum(drum+Vector3.UP*y,5.63,.43,BRASS,0)
			_beam(drum+Vector3.UP*16,base+Vector3.UP*2.,1.43,CRIMSON)
			var plaque := drum+Vector3(5.54,12.41,0)
			city.frame=anchor*Transform3D(Basis(Vector3.UP,PI*.5),plaque)
			city._box(Vector3.ZERO,Vector3(6.,3.86,.94),IRON)
			city._sign(Vector3(0,.28,.49),"O₂   /   0%d"%(j+1),1.2,IVORY,121.)
			_strip(Vector3(0,-1.04,.49),Vector3(5.65,.093,.088),SODIUM)
			city.frame=anchor
			for s in [-1,1]:
				city._drum(drum+Vector3(4.09,9,3.98*s),.27,18.,CRIMSON,0)
				for q in 6:
					city._drum(drum+Vector3(4.09,1.+3.*q,3.98*s),.36,.16,STEEL,0)
	else:
		var high := id==12
		var h := 27. if high else 15.
		_mass(Vector3(0,h*.5,0),Vector3(44,h,43),IRON)
		for side in 4:
			_turn(anchor,side)
			var z := 22.2 if side%2 else 21.7
			for j in 3:
				var p := Vector3((j-1)*13.84,0,z)
				var nameplate := "AX   /   %02d"%(id*4+side*3+j)
				city._box(p+Vector3.UP*4.,Vector3(11.9,8,.53),STEEL)
				for q in 18:
					city._box(p+Vector3(0,.27+q*.43,.31),Vector3(11.85,.076,.16),DARK)
				for s in [-1,1]:
					city._box(p+Vector3(6.13*s,4.16,.41),Vector3(.52,8.32,.87),BRASS)
					for i in 6:
						city._box(p+Vector3(6.13*s,.37+i*.44,.87),Vector3(.5,.2,.043),DARK,0,-.55)
				city._box(p+Vector3(0,8.48,.78),Vector3(13.13,.53,2.38),STEEL)
				_strip(p+Vector3(0,8.17,1.89),Vector3(8,.12,.19),IVORY)
				city._sign(p+Vector3(0,9.79,.21),nameplate,1.52,SODIUM)
				city._box(p+Vector3(0,h-2.,.24),Vector3(13.56,2.63,1.05),IVORY,GLASS)
				if high:
					_beam(p+Vector3(-6,11,.37),p+Vector3(6,23,.37),.68,BRASS)
					_beam(p+Vector3(6,11,.37),p+Vector3(-6,23,.37),.68,BRASS)
					var fan := p+Vector3(0,17,1.43)
					city._box(fan,Vector3(7.21,7.21,1.73),IRON)
					city._box(fan+Vector3.BACK*.91,Vector3(6.62,6.62,.12),Color(.41,.34+j*.014,.26),city.FAN)
					for s in [-1,1]:
						_strip(fan+Vector3(3.47*s,.0,.93),Vector3(.086,6.87,.14),ICE)
				# Door status, control pedestal, jamb lights and safety notices.
				for s in [-1,1]:
					_strip(p+Vector3(s*5.79,4.16,.52),Vector3(.061,7.95,.067),SODIUM if j==1 else IVORY)
				city._box(p+Vector3(-5.41,1.79,.55),Vector3(.67,1.22,.55),DARK)
				for q in 3:
					_strip(p+Vector3(-5.41,2.1-.29*q,.84),Vector3(.46,.13,.021),RED if q==j else IRON)
				city._box(p+Vector3(0,5.62,.451),Vector3(7.16,1.15,.064),DARK)
				city._sign(p+Vector3(0,5.62,.5),["KEEP    CLEAR","ROBOTIC    LOADING","RESTRICTED"][j],.48,IVORY,64.)
			city._box(Vector3(0,h,z),Vector3(46,1.22,2.28),BRASS)
			if side%2==1:
				city._printer(Vector3(0,0,25.9),id+side)
		city.frame = anchor
		if high:
			city._tower(Vector3(0,h,-8),36.,20.,59.,SODIUM)
		else:
			# Sloping truss roofs over the maintenance bays.
			for j in 8:
				var z := j*6.-21.
				for s in [-1,1]:
					_beam(Vector3(22*s,h,z),Vector3(0,h+6.,z),.72,BRASS)
					_beam(Vector3(11*s,h,z),Vector3(11*s,h+3.,z),.36,STEEL)
			city._box(Vector3(0,h+3.,0),Vector3(2.,6.,43.),STEEL)
			_strip(Vector3(0,h+6.04,0),Vector3(.17,.17,43.),SODIUM)
	# Reflectors mark the edges of the loading apron.
	for side in 4:
		_turn(anchor,side)
		for q in [-1,1]:
			var p := Vector3(18*q,0,26.4)
			_mass(p+Vector3.UP*.43,Vector3(7,.86,.72),PEARL)
			city._box(p+Vector3.UP*.84,Vector3(7,.19,.82),CRIMSON)
			for i in 7:
				city._box(p+Vector3(i-3,.42,.386),Vector3(.41,.89,.06),IRON,0,-.48)
			_strip(p+Vector3(0,.89,.44),Vector3(1.43,.098,.074),SODIUM)
		if side%2==1:
			city._exhaust(id+side,SODIUM)
	city.frame = anchor

func _container(p: Vector3, number: int, ground: bool) -> void:
	var ink: Color = [CRIMSON,Color(.052,.37,.45),BRASS,STEEL,Color(.27,.44,.17)][number%5]
	city._box(p+Vector3.UP*1.36,Vector3(4.,2.68,12.),ink)
	if ground:
		city._solid(p+Vector3.UP*1.37,Vector3(4.14,2.74,12.16))
	for s in [-1,1]:
		for i in 15:
			city._box(p+Vector3(s*2.02,1.36,i*.79-5.53),Vector3(.098,2.52,.23),ink*.62)
		for i in 4:
			city._box(p+Vector3(i*.93-1.39,1.36,s*6.04),Vector3(.066,2.68,.083),STEEL)
		city._box(p+Vector3(0,2.63,6*s),Vector3(4.1,.19,.22),DARK)
	city._box(p+Vector3(0,1.76,6.14),Vector3(2.42,.51,.08),DARK)
	city._sign(p+Vector3(0,1.76,6.195),"MP   %04d"%(7600+number),.41,IVORY,55.)

func _gantry() -> void:
	# Stays continue past the travelling beam to the outside of each leg.
	for s in [-1,1]:
		for q in [-1,1]:
			var apex := Vector3(23*s,30.,19*q)
			city._box(apex-Vector3.UP*3.1,Vector3(1.48,6.36,1.4),BRASS)
			_strip(apex+Vector3.UP*.13,Vector3(.61,.33,.62),RED)
			_beam(apex,Vector3(10*s,26.,5*q),.136,IRON)
			_beam(apex,Vector3(23*s,23.,-2*q),.14,IRON)
			for i in 23:
				city._box(Vector3(23.86*s,.48+i*.68,19*q),Vector3(.14,.11,1.07),STEEL)
		city._box(Vector3(s*23.85,8.26,19.5),Vector3(.16,16.51,.115),BRASS)
	for s in [-1,1]:
		for q in [-1,1]:
			var foot := Vector3(23*s,0,19*q)
			_post(foot,23.,1.58,BRASS)
			_beam(foot+Vector3.UP*13.,foot+Vector3(0,23,-7*q),1.04,BRASS)
			_strip(foot+Vector3(0,11.5,.84*q),Vector3(.18,20,.14),SODIUM)
		city._box(Vector3(23*s,23,0),Vector3(2.84,2.6,49.),BRASS)
		for y in [22.,26.]:
			city._box(Vector3(0,y,5*s),Vector3(54.,.82,1.35),BRASS)
		for j in 14:
			_beam(Vector3(j*3.8-26.6,22+4*(j%2),5*s),Vector3(j*3.8-22.8,26-4*(j%2),5*s),.51,BRASS)
	city._box(Vector3(-2,26,0),Vector3(9,3,13),STEEL)
	city._box(Vector3(-2,23.5,6.5),Vector3(5,3.8,3),ICE,GLASS)
	for j in 5:
		city._box(Vector3(j*1.19-4.38,23.5,8.05),Vector3(.12,3.82,.13),BRASS)
	for s in [-1,1]:
		_strip(Vector3(-2,21.5,6.5*s),Vector3(4.75,.28,1.46),IVORY)
		city._haze(Vector3(-2,21.2,6.5*s),-1,SODIUM)
		city._box(Vector3(-2,14.9,5.24*s),Vector3(4.34,.49,.57),BRASS)
		for i in 6:
			city._box(Vector3(i*.66-3.68,14.91,5.55*s),Vector3(.32,.54,.064),DARK,0,-.52)
	city._box(Vector3(-2,14.88,0),Vector3(2.77,.35,10.36),IRON)
	city._sign(Vector3(-2,27.1,6.61),"NORTH   /   04",.95,SODIUM)
	for s in [-1,1]:
		for q in [-1,1]:
			city._box(Vector3(-2+1.81*s,20.,4.89*q),Vector3(.078,11,.078),STEEL)
	_container(Vector3(-2,12,0),54,false)

# East market. A lit pedestrian cut runs down the centre of all three
# blocks. The covered arcade, residential canyon and open bazaar share it.
func _market(id: int) -> void:
	var anchor: Transform3D = city.frame
	var arcade := id==14
	var open := id==15
	var hue := PINK if arcade else (RED if open else LILAC)
	for s in [-1,1]:
		var x: float = 16.8*s
		var h := 9. if open else 17.
		# Opposing shops share a narrow opaque service passage. Only that
		# passage occludes the rooms behind it, never the glazing itself.
		city._solid(Vector3(x,h*.5,0),Vector3(17.2,h,49.))
		city._occlude(Vector3(x,h*.5,0),Vector3(7.92,h,49.))
		city._box(Vector3(x,(h+4.58)*.5,0),Vector3(17.2,h-4.58,49.),CRIMSON if arcade else IRON)
		for q in [-1,1]:
			city._box(Vector3(x,2.29,q*24.22),Vector3(17.2,4.58,.55),IRON)
		if not open:
			# Apartments alternate between enclosed loggias and service floors.
			var count := (9 if s==1 else 5) if arcade else (13 if s==-1 else 17)
			city._box(Vector3(x,h+count*2.33,0),Vector3(15.7,count*4.66,43.7),hue,GLASS)
			for j in count:
				var p := Vector3(x,h+j*4.66,0)
				city._box(p,Vector3(18.6,.64,45.),CRIMSON if j%4==0 else STEEL)
				for k in 6:
					var window := p+Vector3(-8.57*s,1.26,k*7.23-18.)
					city._box(window,Vector3(1.46,1.9,6.53),IRON)
					if (k+j)%3!=0:
						_strip(window+Vector3(-.77*s,.85,0),Vector3(.09,.083,5.92),hue if k%2 else IVORY)
				city._box(p+Vector3(-8.6*s,2.25,22.26),Vector3(1.53,4.84,1.47),CRIMSON)
				_strip(p+Vector3(-8.6*s,2.25,23.04),Vector3(.39,4.2,.11),RED)
			city._box(Vector3(x,h+count*4.66,0),Vector3(18.,1.4,46.),STEEL)
			# Apartments facing the avenues get a service stair and banks of
			# projecting winter gardens with individual balcony rails.
			city.frame=anchor*Transform3D(Basis(Vector3.UP,s*PI*.5),Vector3(x+8.6*s,0,0))
			_fire_escape(Vector3(-12.2,17.,1.17),mini(count,5),4.66,CRIMSON,hue)
			for j in count:
				var y := 17.+j*4.66
				for i in 3:
					if (i+j+id)%4==1:
						continue
					var bay := Vector3(-2.+8.*i,y,1.15)
					var wall: Color = [CRIMSON,STEEL,Color(.06,.25,.23),BRASS][(j/3+i+id)%4]
					city._box(bay,Vector3(7.7,.39,4.1),wall)
					city._box(bay+Vector3(3.57,2.,0),Vector3(.32,4.54,4.),wall)
					city._box(bay+Vector3(0,.68,1.91),Vector3(7.67,.88,.14),IRON)
					city._box(bay+Vector3(0,1.38,1.93),Vector3(7.68,.083,.086),wall)
					for q in 5:
						city._box(bay+Vector3(q*1.79-3.59,.78,1.93),Vector3(.078,1.19,.079),wall)
					if (j+i)%3==0:
						_strip(bay+Vector3(0,-.224,1.38),Vector3(5.4,.08,.084),IVORY)
					if (j+i)%2==0:
						city._box(bay+Vector3(-2.44,1.,2.21),Vector3(1.84,1.32,.68),STEEL)
						city._box(bay+Vector3(-2.61,1.,2.57),Vector3(1.19,1.19,.11),STEEL,city.FAN)
			city.frame=anchor
		else:
			_lantern_roofs(x)
		for q in [-1,1]:
			_turn(anchor,0 if q==1 else 2)
			var xx: float = x*q
			city._screen(Vector3(xx,4.2,24.94),11.42,6.52)
			city._box(Vector3(xx,8.15,25.32),Vector3(17.4,.57,2.4),CRIMSON)
			_strip(Vector3(xx,7.83,26.31),Vector3(16.23,.093,.19),hue)
			if not open:
				city._screen(Vector3(xx,26.4,25.),11.52,25.)
				city._box(Vector3(xx,22.,23.),Vector3(12.7,21.,3.45),DARK)
			city.frame = anchor
		# Street face and interior stalls look in opposite directions.
		for outside in [false,true]:
			var normal: int = s if outside else -s
			city.frame = anchor*Transform3D(Basis(Vector3.UP,normal*PI/2.),Vector3(x+normal*8.6,0,0))
			for j in 5:
				_kiosk(Vector3(j*9.58-19.16,0,0),j+id+s+3*int(outside),hue,outside)
			if outside and s==1:
				city._exhaust(id,hue)
		city.frame = anchor
		if arcade:
			for j in 4:
				var p := Vector3(s*(4.4+.86*j),6.94,0)
				city._box(p,Vector3(.69,.48,50.),CRIMSON)
				_strip(p-Vector3.UP*.26,Vector3(.36,.093,49.8),PINK if j%2 else IVORY)
	if arcade:
		city._box(Vector3(0,7.69,0),Vector3(17.,1.2,50.),CRIMSON)
		for j in 37:
			city._box(Vector3(0,7.04,j*1.35-24.),Vector3(8.45,.17,.42),DARK)
		# Suspended display rails, power feeders and backlit exit arrows.
		for s in [-1,1]:
			for j in 3:
				city._box(Vector3((2.61+j*.29)*s,6.84,0),Vector3(.177,.19,49.),STEEL)
			for j in 9:
				city._box(Vector3(2.94*s,6.75,j*6.-24.),Vector3(1.07,.26,.23),CRIMSON)
		for j in 3:
			var z := j*17.-17.
			city._box(Vector3(0,5.08,z),Vector3(4.05,.86,.27),DARK)
			for s in [-1,1]:
				city._box(Vector3(1.57*s,6.13,z),Vector3(.079,1.75,.081),STEEL)
				city.frame=anchor*Transform3D(Basis(Vector3.UP,PI if s<0 else 0.),Vector3(0,5.08,z))
				city._sign(Vector3(0,0,.151),"↑   LANTERN   ROW" if s<0 else "↑    SABLE   09",.327,IVORY,66.)
				_strip(Vector3(0,-.36,.16),Vector3(3.86,.043,.037),JADE)
				city.frame=anchor
		for z in [-24.,-12.,0.,12.,24.]:
			city._box(Vector3(0,6.32,z),Vector3(17.,1.08,.61),IRON)
			_strip(Vector3(0,5.74,z),Vector3(11.56,.082,.39),RED)
			for s in [-1,1]:
				_beam(Vector3(7.5*s,4.,z),Vector3(5.5*s,6.4,z),.61,CRIMSON)
	else:
		var y := 6.43 if open else 10.1
		for j in 7:
			var z := j*7.5-22.5
			city._cable(Vector3(-8.3,y,z),Vector3(8.3,y,z),1.31,.048)
			for i in 9:
				var u := .1+.1*i
				var p := Vector3(16.6*u-8.3,y-4.*1.31*u*(1.-u)-.43,z)
				var tint := SODIUM*.63 if (j+i)%3 else hue*.69
				city._drum(p,.267,.61,tint,LIGHT)
				city._box(p,Vector3(.37,.84,.37),DARK)
				for s in [-1,1]:
					city._box(p+Vector3.UP*.316*s,Vector3(.46,.065,.46),IRON)
		if open:
			for s in [-1,1]:
				_planter(Vector3(3.84*s,0,18*s),4.3,RED)
		else:
			for z in [-14,12]:
				city._box(Vector3(0,23,z),Vector3(21,4.5,4.8),LILAC,GLASS)
				city._box(Vector3(0,20.6,z),Vector3(21,.48,5.4),CRIMSON)
	for side in [0,2]:
		_turn(anchor,side)
		city._box(Vector3(0,8.23,25.),Vector3(17.1,2.67,1.24),DARK)
		_strip(Vector3(0,9.5,25.68),Vector3(16.9,.12,.08),hue)
		var title: String = ["S A B L E    /    09","R U B Y    A R C A D E","L A N T E R N    R O W"][id-13]
		city._sign(Vector3(0,8.18,25.66),title,1.24,hue,151.)
	city.frame = anchor

# Lantern Row has a folded copper roof and raised clerestories. The linked
# pitches turn up at the eaves; the centre remains open to the lanterns.
func _lantern_roofs(x: float) -> void:
	var copper := Color(.044,.27,.25)
	city._box(Vector3(x,11.,0),Vector3(13.4,4.,47.),SODIUM,GLASS)
	for j in 3:
		var y := 10.1+3.26*j
		var radius := 10.14-1.83*j
		if j>0:
			city._box(Vector3(x,y+.74,0),Vector3(radius*1.39,3.8,46.-j*2.),SODIUM,GLASS)
		for s in [-1,1]:
			var a := Vector3(x,y+3.84,0)
			var b := Vector3(x+radius*.8*s,y,0)
			var c := Vector3(x+radius*s,y+.71,0)
			for q in [[a,b],[b,c]]:
				var delta: Vector3 = q[1]-q[0]
				city._box((q[1]+q[0])*.5,Vector3(delta.length()+.123,.43,50.-2.*j),copper,0,atan2(delta.y,delta.x))
				for z in [-1,1]:
					var off := Vector3(0,0,(25.09-j)*z)
					_beam(q[0]+off,q[1]+off,.33,BRASS)
					_beam(q[0]+off+Vector3(0,0,.17*z),q[1]+off+Vector3(0,0,.17*z),.097,SODIUM,LIGHT)
			_strip(c-Vector3.UP*.23,Vector3(.14,.08,49.8-2.*j),RED if j==0 else GOLD)
			for i in 15:
				var rib := Vector3(0,.23,(i-7)*(3.5-.15*j))
				_beam(a+rib,b+rib,.17,BRASS)
				_beam(b+rib,c+rib,.17,BRASS)
	for s in [-1,1]:
		var p := Vector3(x,20.44,22*s)
		city._box(p,Vector3(.28,5.3,.28),BRASS)
		for j in 4:
			city._drum(p+Vector3.UP*(.77+j*.54),.89-.18*j,.135,GOLD,LIGHT)

func _kiosk(p: Vector3, id: int, hue: Color, outside: bool) -> void:
	var shop: int = [0,3,2,1,0,4,5,3,0,2,3][id%11]
	var neon := IVORY if id%3==0 else hue
	city.interiors.place(city,p+Vector3.BACK*.06,shop,9.45,4.6)
	city._box(p+Vector3(-4.76,2.27,-.11),Vector3(.22,4.56,.37),IRON)
	city._box(p+Vector3(0,4.8,1.19),Vector3(9.52,.42,2.74),CRIMSON)
	if shop in [0,3]:
		for j in 12:
			city._box(p+Vector3(j*.78-4.3,4.52,2.46),Vector3(.756,.54,.22),PEARL if j%2 else CRIMSON)
	else:
		for j in 3:
			city._box(p+Vector3(0,4.38+j*.157,2.51),Vector3(9.27,.087,.33),IRON)
		city._box(p+Vector3(2.56,2.21,.26),Vector3(.076,4.38,.22),STEEL)
		city._box(p+Vector3(-2.51,2.21,.26),Vector3(.076,4.38,.22),STEEL)
	city._box(p+Vector3(0,5.45,.59),Vector3(8.56,1.12,.84),DARK)
	city._sign(p+Vector3(0,5.48,1.06),city.SHOPS[shop],.6,neon,68.)
	_strip(p+Vector3(0,4.26,2.11),Vector3(8.34,.066,.15),neon)
	_post(p+Vector3(-4.52,0,1.75),4.7,.35,CRIMSON)
	_strip(p+Vector3(-4.52,2.74,1.95),Vector3(.058,3.54,.065),hue)
	if not outside:
		# Two-sided blades face the length of the market, above head height.
		var anchor: Transform3D = city.frame
		var blade := p+Vector3(-3.88,3.37,2.51)
		city._box(blade,Vector3(.21,1.22,2.34),DARK)
		city._box(blade+Vector3(0,.84,-.63),Vector3(.076,.65,.075),STEEL)
		_strip(blade+Vector3(0,0,1.18),Vector3(.24,1.22,.043),neon)
		for s in [-1,1]:
			city.frame = anchor*Transform3D(Basis(Vector3.UP,s*PI/2.),blade)
			var title: String = ["NOODLES","OPTICS","REPAIR","MART","LINK","PARTS"][shop]
			city._sign(Vector3(0,.13,.12),title,.36,neon,54.)
			_strip(Vector3(0,-.27,.124),Vector3(1.75,.026,.023),hue)
		city.frame = anchor
	if outside and id%2==0:
		return
	if shop==0 or shop==3:
		_mass(p+Vector3(0,.52,1.26),Vector3(6.11,1.04,1.13),IRON)
		city._box(p+Vector3(0,1.09,1.26),Vector3(6.28,.13,1.28),BRASS)
		_strip(p+Vector3(0,.87,1.86),Vector3(5.82,.047,.061),hue)
		for j in 4:
			var cup := p+Vector3(j*.22-2.33,1.255,1.57)
			city._drum(cup,.079,.208,PEARL if j%2 else CRIMSON,0)
		city._box(p+Vector3(1.22,1.21,1.51),Vector3(1.15,.087,.57),DARK)
		city._drum(p+Vector3(1.22,1.39,1.51),.235,.32,STEEL,0)
		city._box(p+Vector3(1.22,1.47,1.51),Vector3(.69,.06,.085),DARK)
		city._haze(p+Vector3(.87,2.94,1.22),id,IVORY)
		for j in 3:
			var stool := p+Vector3(1.46*j-1.42,0,2.36)
			_post(stool,.62,.18,STEEL)
			city._drum(stool+Vector3.UP*.65,.35,.136,CRIMSON,0)
	else:
		for j in 2:
			var unit := p+Vector3(-2.87+1.85*j,0,1.14)
			_mass(unit+Vector3.UP*1.34,Vector3(1.78,2.68,1.3),IRON)
			city._screen(unit+Vector3(0,1.74,1.01),1.39,.94)
			_strip(unit+Vector3(0,2.51,.71),Vector3(1.54,.09,.16),hue)
			city._box(unit+Vector3(0,.64,.71),Vector3(1.38,.36,.15),DARK)
			_strip(unit+Vector3(.5,1.08,.74),Vector3(.16,.047,.21),JADE)
			city._box(unit+Vector3(0,.434,.85),Vector3(1.45,.083,.48),STEEL)
			for q in 5:
				city._box(unit+Vector3(-.57+q*.196,1.083,.698),Vector3(.143,.121,.11),PEARL if q==j else STEEL)
				city._box(unit+Vector3(0,.127+q*.048,.676),Vector3(1.21,.021,.071),DARK)
			city._sign(unit+Vector3(-.128,2.369,.667),"MRD     /     %02d   -   %d"%[id,j],.121,IVORY,22.)

func gallery_pier(foot: Vector3, side: int) -> void:
	var ink := BRASS if side==1 else STEEL
	_post(foot,15.2,.88,ink)
	_beam(foot+Vector3.UP*10.,foot+Vector3(4.,15.,0),.55,ink)
	_strip(foot+Vector3(.456,5.51,0),Vector3(.068,7.36,.19),GOLD if side==0 else SODIUM)
	for j in 4:
		city._box(foot+Vector3.UP*(.33+j*.39),Vector3(1.,.26,1.),IRON)

# Cross-street landmarks use the same metre grid as the road markings.
func boulevards() -> void:
	var anchor := Transform3D.IDENTITY
	# A maintenance gantry crosses above the high air-taxi lane downtown.
	for y in [51.,59.]:
		city._box(Vector3(0,y,42),Vector3(62,1.22,7.86),IRON)
		_strip(Vector3(0,y-.48,46.01),Vector3(58,.17,.24),PINK)
	city._box(Vector3(0,55,42),Vector3(55,7.7,6.42),ICE,GLASS)
	for i in 12:
		_beam(Vector3(i*4.5-27,51+8*(i%2),45.61),Vector3(i*4.5-22.5,59-8*(i%2),45.61),.65,STEEL)
	city._box(Vector3(0,55,46.24),Vector3(26,5.86,1.36),DARK)
	city._sign(Vector3(0,55.55,46.97),"P U L S E     •     2 4",2.86,PINK,208.)
	city._sign(Vector3(0,53.35,46.97),"S K Y     T E R M I N A L",1.17,IVORY,208.)
	city._flush()
	# LED transit conduits stop short of every north-south flight path.
	for x in [-120,-40,40,120]:
		city.frame = Transform3D(Basis.IDENTITY,Vector3(x,0,-80))
		_conduit(x)
		for s in [-1,1]:
			var p := Vector3(5 if x==120 else 0,0,s*8)
			for j in 10:
				city._box(p+Vector3(0,.61+j*.33,0),Vector3(1.72,.18,1.71),BRASS if j%2 else DARK)
			_beam(p+Vector3(0,8,0),Vector3(p.x,13,3.8*s),.81,BRASS)
			_strip(p+Vector3(0,6.52,-s*.81),Vector3(1.21,.17,.18),SODIUM)
		city._flush()
	# The eastern approach passes beneath a red covered road. Shorter bands
	# and staggered signs mark each end of the arcade from the intersection.
	for i in 5:
		var x := 98.+i*10.75
		var p := Vector3(x,14.4,0)
		city._box(p,Vector3(3.21,1.74,33),CRIMSON)
		for s in [-1,1]:
			_beam(p+Vector3(0,-6,14*s),p+Vector3(0,-.8,7*s),.86,CRIMSON)
			for j in [-1,1]:
				_strip(p+Vector3(j*.97,-.94,8.52*s),Vector3(.26,.17,9.52),PINK)
			for j in 7:
				city._box(p+Vector3(.0,-.93,(4.56+j*1.21)*s),Vector3(1.72,.17,.48),IRON)
		_strip(p+Vector3(0,-.92,0),Vector3(.46,.083,7.3),IVORY)
		for j in [-1,1]:
			_strip(p+Vector3(.89*j,-.92,0),Vector3(.088,.083,7.3),RED)
	for s in [-1,1]:
		city._box(Vector3(119.5,14.6,10*s),Vector3(48,2.1,2.4),IRON)
		_strip(Vector3(119.5,13.43,s*8.94),Vector3(47,.17,.32),RED)
	city.frame = Transform3D(Basis(Vector3.UP,-PI/2.),Vector3(96.,12.,0))
	city._box(Vector3.ZERO,Vector3(23.,3.31,.83),CRIMSON)
	city._sign(Vector3(0,0,.45),"R U B Y    /    NIGHT   MARKET",1.45,IVORY,181.)
	# Amber and pearl luminaires on the broad garden promenade.
	city.frame = anchor
	for j in 4:
		for s in [-1,1]:
			var foot := Vector3(-101.-j*13.72,0,s*11.83)
			_post(foot,5.55,.23,BRASS)
			city._box(foot+Vector3(0,5.5,-1.92*s),Vector3(.36,.26,4.27),PEARL)
			_strip(foot+Vector3(0,5.36,-2.16*s),Vector3(.28,.067,3.47),GOLD)
			city._haze(foot+Vector3(0,5.23,-3.3*s),-1,GOLD)
	city._flush()

var pipe: ArrayMesh
func _conduit(x: int) -> void:
	if not pipe:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 32:
			for q in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				var v: float = (i+q.y)/32.
				st.set_uv(Vector2(q.x,v))
				st.add_vertex(Vector3(56.*(q.x-.5),1.46*cos(v*TAU),1.46*sin(v*TAU)))
		st.index()
		pipe = st.commit()
		var leds := ShaderMaterial.new()
		leds.shader = preload("res://shaders/meridian_transit.gdshader")
		pipe.surface_set_material(0,leds)
	var tube := MeshInstance3D.new()
	tube.mesh = pipe
	tube.position = Vector3(x,13.48,-80.)
	tube.layers = 8
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.streets.add_child(tube)
	var anchor: Transform3D = city.frame
	for j in 9:
		city.frame = anchor*Transform3D(Basis(Vector3.BACK,PI/2.),Vector3(j*7-28,13.48,0))
		city._drum(Vector3.ZERO,1.65,.58,STEEL,0)
		city._drum(Vector3.ZERO,1.67,.098,IVORY,LIGHT)
		city.frame = anchor
		city._box(Vector3(j*7-28,14.85,0),Vector3(.72,1.08,3.16),IRON)
		if j in [0,8]:
			city._box(Vector3(j*7-28,13.48,0),Vector3(.71,2.1,2.1),DARK)
