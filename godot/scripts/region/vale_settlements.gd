extends RefCounted
## Each district has a local origin. Mesh batches are flushed at district
## boundaries so even the largest port can cull whole neighbourhoods.
var vale
var land
var c := Vector3.ZERO
var style := 0
var rng := RandomNumberGenerator.new()

func build(realms):
	land = realms
	vale = land.vale
	rng.seed = 49442
	vale.buildings["Wagon"] = land.rocks.Wagon
	vale.meshes["Wagon"] = land.rocks.Wagon
	_valley()
	for i in range(1,7):
		var row: Array = vale.WORLD.data.realms[i]
		c = Vector3(row[2],row[4],row[3])
		style = i+2
		match i:
			1: _caravan()
			2: _mountain()
			3: _foundry()
			4: _port()
			5: _court()
			6: _marsh()
		_flush()
	for i in vale.WORLD.data.camps.size():
		var row: Array = vale.WORLD.data.camps[i]
		c = Vector3(row[0],row[2],row[1])
		style = vale.region_at(c)+2
		_outpost(i)
		_flush()

func _flush():
	vale._draw_batches()
	land._flush(land)

func _at(x: float,z: float) -> Vector3:
	return c+Vector3(x,0,z)

func _place(kind: String,p: Vector3,s := 1.,yaw := 0.):
	vale._put(kind,p,s,yaw,style)

func _solid(kind: String,p: Vector3,size: Vector3,yaw := 0.,s := 1.):
	_place(kind,p,s,yaw)
	vale._box(p+Vector3.UP*size.y*s*.5,size*s,yaw)

func _cart(p: Vector3,yaw := 0.):
	_solid("Wagon",p,Vector3(2.1,1.81,3.1),yaw)

func _stores(p: Vector3,yaw := 0.):
	_solid("Stores",p,Vector3(3.92,2.4,1.27),yaw)

func _tree(kind: String,p: Vector3,s := 1.):
	if kind=="Palm":
		land._formation(kind,p,s,rng.randf()*TAU)
	else:
		vale._put(kind,p,s,rng.randf()*TAU,0,Vector2i(floori(p.x/120),floori(p.z/120)))
	vale._post(p,.41*s,5*s)

func _stall(p: Vector3,yaw := 0.):
	_place("Market",p,1.,yaw)
	vale._box(p+Vector3.UP*.59,Vector3(5.96,1.18,1.5),yaw)

func _tent(p: Vector3,yaw: float,i: int):
	_place("Canvas"+str(i%3),p,1.,yaw)
	var b := Basis(Vector3.UP,yaw)
	# Only the rear stock, side screens and poles are solid. Visitors can walk in.
	vale._box(p-b.z*2.35+Vector3.UP*1.32,Vector3(9,2.64,2.05),yaw)
	for s in [-1,1]:
		vale._box(p+b.x*s*4.44+Vector3.UP*1.26,Vector3(.32,2.52,6.45),yaw)
	vale._post(p+b.z*3.1,.12,5.5)

func _valley():
	# The original capital still holds court. Leave the two alternate
	# dungeon landing sites on each satellite town's central road unobstructed.
	c = vale.CAPITALS[1]
	style = 1
	# A clock court opposite the wagon yard.
	_solid("Clock",_at(24,-28),Vector3(6.5,22,6.5),-.38,1.24)
	_gallery(_at(-26,-29),PI*.5)
	for s in [-1,1]:
		for z in [-51,-22,35]:
			vale._house("Hall",_at(s*56,z),.98,-s*PI*.5,style)
		for x in [15,39,63]:
			vale._turret("Guard",_at(s*x,-69),1.93,style)
		for x in [12,26,40]:
			_cart(_at(s*x,14),s*.32)
		for j in 17:
			if abs(j-8)>1:
				_place("Wall",_at(s*78,8*j-64),1.,PI*.5)
		for z in [-40,40]:
			vale._box(_at(s*78,z)+Vector3.UP*4,Vector3(3.6,8,56))
		for z in [-68,68]:
			vale._turret("Guard",_at(s*78,z),1.31,style)
	vale._turret("Guard",_at(0,-47),3.48,style)
	_flush()
	c = vale.CAPITALS[2]
	style = 2
	_observatory(_at(-23,9),.84)
	_solid("Library",_at(0,-38),Vector3(58,22,40),0.,.77)
	_columns(_at(0,-38),.77)
	for s in [-1,1]:
		vale._turret("Luna",_at(s*57,-41),1.89,style)
		for z in [24,55]:
			vale._house("Villa",_at(s*45,z),1.18,-s*PI*.5,style)
			_gallery(_at(s*24,z),PI*.5)
	_flush()

func _observatory(p: Vector3,s: float):
	_place("Orrery",p,s)
	vale._post(p,3.8*s,1.38*s)
	vale._post(p,1.6*s,5*s)

func _caravan():
	# An open-sided textile exchange at the back of the market.
	for x in [-21,0,21]:
		var centre := _at(x,-41)
		_place("Shade",centre)
		for s in [-1,1]:
			for t in [-1,1]:
				vale._post(centre+Vector3(s*8,0,t*6),.2,11+3*s*t)
		_stall(centre+Vector3(-4,0,-3),.4)
		_stores(centre+Vector3(5,0,-3))
	for side in [-1,1]:
		_solid("Block1",_at(side*44,-48),Vector3(17.5,12,17.5),-side*1.12)
	# Two competing groups of merchants, with a well and an open packing yard.
	for i in 4:
		_tent(_at(-16-i*1.7,51-13*i),1.29+.12*i,i)
		_tent(_at(17+i*3,45-14*i),-1.82+.19*i,i+1)
	for i in 3:
		_stall(_at(-9,42-12*i),PI*.5)
		_stall(_at(10,38-11*i),-PI*.5)
	_cart(_at(11,54),.31)
	_cart(_at(-12,10),1.34)
	_cart(_at(28,16),-.47)
	_stores(_at(13,49),.42)
	_stores(_at(-21,58),-.32)
	_stores(_at(25,33),1.37)
	_place("Well",_at(-6,24))
	vale._post(_at(-6,24),1.6,1.3)
	for i in 5:
		var p := _at(-42+i*14,-21-7*sin(i))
		_tent(p,.32-i*.11,i)
	for v in [Vector2(-24,57),Vector2(-29,50),Vector2(12,21),Vector2(-12,24),
			Vector2(33,-18),Vector2(39,-21),Vector2(40,26),Vector2(-43,-9)]:
		_tree("Palm",_at(v.x,v.y),rng.randf_range(.9,1.51))
	for i in 7:
		var p := _at(43,-43+i*7)
		land._formation("Pillar",p,.38,i)
		vale._post(p,.73,3.4)

func _mountain():
	# Staggered farmsteads face the main track or one of its two lanes.
	for v in [Vector3(-19,78,1.23),Vector3(26,64,-1.7),Vector3(-34,55,.7),
			Vector3(58,52,-.62),Vector3(19,15,-.24),Vector3(-24,14,.32),
			Vector3(-66,11,1.3),Vector3(-71,-20,1.4),Vector3(43,-23,-1.22),
			Vector3(17,-55,-.15),Vector3(-28,-61,.71),Vector3(61,-58,-.8)]:
		_solid("Inn" if v.x in [-34.,43.,17.] else "Chalet",_at(v.x,v.y),Vector3(8.15,7.,8.15),v.z,rng.randf_range(.87,1.33))
	_solid("Inn",_at(-24,-26),Vector3(8,7,8),.16,1.72)
	_solid("Clock",_at(-13,-29),Vector3(6.5,22,6.5),.16)
	# A second cluster around the spring, facing the inn across the road.
	_solid("Chalet",_at(40,47),Vector3(8.15,7,8.15),-1.94)
	_stall(_at(25,42),-.37)
	_cart(_at(33,53),1.2)
	# Windbreaks separate the lanes and frame the view of the belfry.
	for site in [Vector2(-35,-17),Vector2(-39,-21),Vector2(-35,9),Vector2(-17,5),
			Vector2(33,11),Vector2(36,8),Vector2(46,27),Vector2(-10,-36)]:
		_tree("Pine",_at(site.x,site.y),1.32+.51*sin(site.x))
	_cart(_at(-13,48),.49)
	for f in [Vector3(-19,89,.06),Vector3(-28,89,-.06),Vector3(-33,84,1.53),
			Vector3(13,79,.09),Vector3(22,78,.13),Vector3(39,70,1.57),
			Vector3(-16,25,.1),Vector3(-25,26,.1),Vector3(34,24,-.05)]:
		_solid("Fence",_at(f.x,f.y),Vector3(9.2,1.37,.37),f.z)
	_stores(_at(-12,81),.14)
	_stores(_at(31,72),-.38)
	_place("Well",_at(14,43))
	vale._post(_at(14,43),1.6,1.3)
	for i in 57:
		var p := _at(rng.randf_range(-89,89),rng.randf_range(-98,95))
		if absf(p.x)>73 or (p.z>c.z+79 and absf(p.x)>36) or (p.z<c.z-80 and absf(p.x)>13):
			_tree("Pine",p,rng.randf_range(.91,2.14))
	for p in [Vector2(-33,74),Vector2(-35,80),Vector2(14,68),Vector2(44,17),Vector2(50,13),Vector2(-10,-52)]:
		_tree("Pine",_at(p.x,p.y),1.37)

func _foundry():
	# Long overhead steam mains cross the haul road above head height.
	for z in [25,-26]:
		_place("Conduit",_at(0,z))
		for x in [-18,18]:
			vale._box(_at(x*7./6.,z)+Vector3.UP*6,Vector3(2,12,3.8))
			for dz in [-2,2]:
				vale._box(_at(x,z+dz)+Vector3.UP*.8,Vector3(1.42,1.6,1.42))
				vale._box(_at(x,z+dz)+Vector3.UP*6,Vector3(.51,12,.51))
	# Ore comes down off the rim to the eastern hoists. The opposite bank
	# of the haul road holds smelters with plumes drifting off the stacks.
	for site in [Vector3(-36,1.34,25),Vector3(-63,.88,33),Vector3(-85,1.08,-26),Vector3(35,.72,-51)]:
		var p := _at(site.x,site.z)
		_place("Furnace",p,site.y)
		vale._post(p,6.53*site.y,36*site.y)
		var smoke := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(26.,49.)*site.y
		smoke.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/vale_plume.gdshader")
		mat.set_shader_parameter("pigment",vale.GRAIN)
		smoke.material_override = mat
		smoke.position = p+Vector3.UP*61.2*site.y
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.visibility_range_end = 1070.
		smoke.layers = 2
		land.add_child(smoke)
	for z in [91,23,-25]:
		_solid("Derrick",_at(34,z),Vector3(5.6,14,4.6),-PI*.5)
		_cart(_at(23,z+4),-PI*.5)
		_stores(_at(28,z-5),.03)
		_stores(_at(29,z-7),-.06)
	for i in 4:
		vale._house("Gable",_at(-79+i*18,84),.92,PI,style)
	for z in [-68,-32,21,76]:
		_solid("Warehouse",_at(86,z),Vector3(17,8,13),-PI*.5)
	for s in [-1,1]:
		for i in 7:
			var p := _at(s*11,13+i*14)
			_place("Lamp",p,1.28)
			vale._post(p,.37,4.7)
	for i in 16:
		var pile := _at(rng.randf_range(68,102),rng.randf_range(93,118))
		land._formation("Basalt",pile,rng.randf_range(.63,1.72),i)
		vale._post(pile,1.52,2.8)

func _columns(p: Vector3,s: float):
	for side in [-1,1]:
		for j in 11:
			vale._post(p+Vector3(-35+7*j,0,28*side)*s,1.21*s,22*s)
		for j in 7:
			vale._post(p+Vector3(35*side,0,-21+7*j)*s,1.21*s,22*s)
	vale._box(p+Vector3.UP*23*s,Vector3(77,2,63)*s)

func _gallery(p: Vector3,yaw := 0.):
	_place("Portico",p,1.,yaw)
	var b := Basis(Vector3.UP,yaw)
	for x in [-9,-3,3,9]:
		for z in [-3,3]:
			vale._post(p+b*Vector3(x,0,z),.52,8.)
	vale._box(p+Vector3.UP*8.6,Vector3(24,1.4,8.7),yaw)

func _pier(p: Vector3,count: int,yaw := 0.):
	var b := Basis(Vector3.UP,yaw)
	for i in count:
		var foot := p+b.z*(5+i*10)
		_place("Deck",foot,1.,yaw)
		var deck: CollisionShape3D = vale._box(foot-Vector3.UP*.16,Vector3(4,.32,10),yaw)
		deck.add_to_group(&"sunvale_trail")
		for s in [-1,1]:
			for z in [-4.9,0.]:
				vale._post(foot+b*Vector3(1.93*s,-2,z),.16,3.31)

func _port():
	# Five long cross-streets lead to the great library. Four homes to
	# each block, with alleys, market courts and breaks in the skyline.
	var library := _at(0,-84)
	_solid("Library",library,Vector3(58,22,40),0.,1.37)
	_columns(library,1.37)
	for side in [-1,1]:
		for ix in 6:
			for iz in 5:
				var x: float = side*(25+50*ix)
				var z := 26.-52*iz
				if ix==0 and iz<4:
					continue
				if ix==1 and iz in [1,2]:
					continue
				# Replace whole blocks with shaded public water courts.
				if (ix==2 and iz==(1 if side>0 else 2)) or (ix==5 and iz==3):
					_place("Basin",_at(x,z))
					vale._post(_at(x,z),6.2,1.)
					vale._post(_at(x,z),.79,7.8)
					_gallery(_at(x,z-16))
					for s in [-1,1]:
						_tree("Palm",_at(x+15*s,z+11),1.35)
						_solid("Bench",_at(x+10*s,z+4),Vector3(2.7,.96,.89),PI*.5)
					continue
				if (ix==3 and iz==0) or (ix==4 and iz==3):
					for j in 4:
						_stall(_at(x-15+10*j,z-9))
						_tree("Palm",_at(x-15+10*j,z+11))
					continue
				for dx in [-10.5,10.5]:
					for dz in [-11,11]:
						var p := _at(x+dx,z+dz)
						var tier := rng.randi_range(0,4)
						var yaw: float = (0. if dz>0 else PI) if rng.randf()<.64 else signf(dx)*PI*.5
						if dx<0 and dz>0 and (ix*3+iz+side)%5==0:
							_solid("TradingHouse",p,Vector3(17.5,32,17.5),yaw)
						else:
							_solid("Block"+str(tier),p,Vector3(17.5,8+4*tier,17.5),yaw)
			_flush()
		for i in 4:
			_gallery(_at(side*21,48-i*24),PI*.5)
		for i in 11:
			_tree("Palm",_at(side*12,-37+i*10),1.34)
		for j in 3:
			_gallery(_at(side*76,-26-24*j),PI*.5)
		for j in 6:
			var p := _at(side*(48+48*j),59)
			_tree("Palm",p,1.44)
			_stall(p+Vector3.RIGHT*10)
			_cart(p-Vector3.RIGHT*8,PI*.5)
		# Warehouses and stacked cargo leave room to unload along the quay.
		for i in 4:
			var x: float = side*(91+i*59)
			_solid("Warehouse",_at(x,95)-Vector3.UP*5,Vector3(17,8,13))
			_stores(_at(x-6,104)-Vector3.UP*5)
			_stores(_at(x+5,104)-Vector3.UP*5,.18)
		for j in 8:
			var p: Vector3 = land._floor_at(c.x+side*7.7,c.z+99+26*j)
			_place("Lamp",p,1.61)
			vale._post(p,.42,5.)
		for i in 5:
			var x: float = side*(66+i*59)
			var dock := _at(x,104)-Vector3.UP*5
			_pier(dock,4)
			if i%2==0:
				_solid("Derrick",dock+Vector3(10,0,-2),Vector3(5.6,14,4.5),0.,.86)
			for j in 2:
				var hull := Vector3(c.x+x-10-j*13,0,c.z+136+j*27)
				if vale.ground_height(hull)<-1.:
					vale._boat(hull,j*.43,rng.randf_range(1.05,1.52),style)
		_flush()
	var island := _at(-140,192)-Vector3.UP*5
	_place("Beacon",island)
	vale._box(island+Vector3.UP*23,Vector3(20,46,20))
	_pier(_at(-140,104)-Vector3.UP*5,7)
	for i in 4:
		_tree("Palm",island+Vector3(16,0,-12+8*i),1.23)

func _court():
	_observatory(_at(-42,39),1.7)
	# A royal residence with two wings looking into walled parterres.
	# The gate-to-gate cross street runs between palace and gardens.
	vale._ramparts(style,c)
	land._flags(c,style,5)
	vale._house("Hall",_at(0,-38),2.26,0.,style)
	_place("Rosette",_at(0,-10.51))
	vale._turret("Crown",_at(0,-54),2.88,style)
	for s in [-1,1]:
		vale._turret("Luna",_at(s*28,-31),2.24,style)
		vale._house("Hall",_at(s*54,-44),1.64,0.,style)
		vale._turret("Spear",_at(s*72,-29),1.94,style)
		for i in 3:
			_gallery(_at(s*76,16+i*24),PI*.5)
		for x in [29,56]:
			for z in [22,56]:
				var centre := _at(s*x,z)
				_tree("Bloom",centre,1.05)
				for i in 20:
					var p := centre+Basis(Vector3.UP,i*TAU/20.).x*8.4
					vale._put("Thicket",p,1.19,i)
					land._formation("Flowers",p+Vector3.UP*.44,.96,i)
				var bench := centre+Vector3.BACK*11
				_solid("Bench",bench,Vector3(2.7,.96,.89))
		for x in [26,54,78]:
			for z in [102,141,160]:
				_tree("Bloom",_at(x*s,z),1.23)
		for j in 9:
			_tree("Bloom",_at(11*s,95+j*8),.87)
		for j in 4:
			_gallery(_at(117*s,20+j*24),PI*.5)
		for i in 21:
			var p := _at(s*(27+2.55*i),111)
			vale._put("Thicket",p,1.26,i)
			land._formation("Flowers",p+Vector3.UP*.47,.86,i)

func _marsh():
	var pool := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(304,270)
	pool.mesh = mesh
	pool.position = c-Vector3.UP*.45
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_spring.gdshader")
	mat.set_shader_parameter("pigment",vale.GRAIN)
	mat.set_shader_parameter("marsh",true)
	pool.material_override = mat
	pool.layers = 2
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(pool)
	# Two raised wharves branch off the causeway, each with a different extent.
	for s in [-1,1]:
		var z: float = 43 if s==1 else 77
		_pier(_at(5*s,z)+Vector3.UP*.045,8 if s==1 else 7,PI*.5*s)
		for j in 4:
			var x: float = s*(19+j*16)
			for side in [-1,1]:
				if (j+side+s)%5==0:
					continue
				_hut(_at(x,z+7.61*side),PI if side>0 else 0.)
			_place("Net",_at(x+s*8,z+4.4))
		for j in 3:
			_hut(_at(s*(21+23*j),-12.4),0.)
		_flush()
	# Two lantern piers, one on the old island and one beyond the fish market.
	for p in [_at(-32,-53),_at(88,43)]:
		_place("TideLight",p)
		vale._post(p,3.54,5.3)
	_pier(_at(-32,-5)+Vector3.UP*.045,4,PI)
	for i in 470:
		var p := _at(rng.randf_range(-139,139),rng.randf_range(-117,117))
		# Keep reeds clear of the decking, porches and fishing nets.
		var offset := p-c
		if absf(offset.x)<89 and (absf(offset.z-43)<14 or absf(offset.z-77)<14 or absf(offset.z+12)<9):
			continue
		if absf(offset.x+32)<4 and offset.z<0:
			continue
		if vale.ground_height(p)<63.34:
			if i%4==0:
				land._formation("Lily",p-Vector3.UP*.415,rng.randf_range(.64,1.5),i)
			else:
				_place("Reeds",p-Vector3.UP*.49,rng.randf_range(.47,1.22),rng.randf()*TAU)
	for group in [Vector2(29,91),Vector2(-55,35),Vector2(91,16),Vector2(-93,-30),Vector2(42,-58)]:
		for j in 5:
			var p := _at(group.x+12*sin(2.4*j),group.y+13*cos(2.4*j))
			_tree("Elm",land._floor_at(p.x,p.z),rng.randf_range(.81,1.52))
	for i in 23:
		var p := _at(rng.randf_range(-130,130),rng.randf_range(-105,-80))
		_tree("Elm",land._floor_at(p.x,p.z),rng.randf_range(1.13,1.92))

func _hut(p: Vector3,yaw: float):
	_solid("Smokehouse" if rng.randf()<.31 else "ReedHouse",p,Vector3(8.1,6.,8.1),yaw)
	vale._box(p+Basis(Vector3.UP,yaw).z*4.83-Vector3.UP*.1,Vector3(8.66,.44,1.8),yaw)

func _outpost(index: int):
	# Small roadside stops only occupy dry patches outside the painted road.
	# Their size and goods depend on the branch of the trade route.
	var sites := [Vector2(-24,-22),Vector2(-29,2),Vector2(23,18),Vector2(31,-13),Vector2(-17,27),Vector2(9,-30)]
	var region: int = vale.region_at(c)
	var limit: int = [2,3,1,4,2,5][index%6]
	var built := 0
	for offset in sites:
		var p := _at(offset.x,offset.y)
		if not land._clear(p,12) or p.distance_to(Vector3(140,320,-3559))<20:
			continue
		var yaw := atan2(-offset.x,-offset.y)
		if region==1 or (index%4==0 and built==0):
			_tent(p,yaw,index+built)
		elif region==2:
			_solid("Chalet",p,Vector3(8.2,7.,8.2),yaw)
		elif region==3 and built==0:
			_solid("Derrick",p,Vector3(5.6,14.,4.6),yaw)
		elif index%3==2:
			_stall(p,yaw)
		elif index%3==0 and built==1:
			vale._mill(p,yaw,style)
		else:
			vale._house("Villa" if built==2 else "Gable",p,.88,yaw,style)
		built+=1
		if built>=limit:
			break
	if land._clear(_at(13,1),5):
		_cart(_at(13,1),.31)
