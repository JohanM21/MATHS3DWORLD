extends "res://scripts/dungeons/architecture.gd"

const RUBY := Color("bd2447")
const BLUE := Color("528cff")
const OAK := Color("65353b")
const VERTICAL := Basis(Vector3.RIGHT,PI/2)

func plan():
	# A broken axis. The clock is visible above the far wall, but the
	# player has to take either the lower archive or the high choir.
	width = 8.
	room("Gambit",0,0,85,27)
	room("Archive",-112,0,85,22)
	room("Scriptorium",-112,-20,204,19)
	room("Orrery",-112,0,325,26)
	room("Choir",115,20,85,23)
	room("Belfry",115,20,325,25)
	room("Procession",115,20,204,16)
	room("Midnight",0,0,325,32)
	room("Crown",0,24,459,24)
	entry("Gambit",6.)
	link("Gambit","Archive")
	link("Archive","Scriptorium")
	link("Scriptorium","Orrery")
	link("Orrery","Midnight")
	link("Gambit","Choir")
	link("Choir","Procession")
	link("Procession","Belfry")
	link("Belfry","Midnight")
	link("Midnight","Crown",12.)

func arch(span: float):
	# Two intersecting arcs meet at a cusp. The gilt ribs continue down
	# the clustered piers and frame the next view along the bridge.
	var w := span*.5
	for s: int in [-1,1]:
		var p := X*s*(w-.38)
		drum(p,1.08,.42,dark)
		drum(p,.69,5.6,marble)
		block(p+UP*2.8,Vector3(.78,5.6,.78))
		for y in [.45,.74,5.15,5.56]:
			drum(p+UP*y,.88,.14,GOLD,METAL)
		for a: int in [-1,1]:
			drum(p+Z*a*.34,.13,5.5,GOLD,METAL)
		for i in 10:
			var a := PI*i/30
			var b := PI*(i+1)/30
			var l := (X*s*(2*cos(a)-1)+UP*2*sin(a))*(w-.38)+UP*5.6
			var r := (X*s*(2*cos(b)-1)+UP*2*sin(b))*(w-.38)+UP*5.6
			rod(l,r,.65,dark,STONE)
			rod(l+Z*.29,r+Z*.29,.14)
			rod(l-Z*.29,r-Z*.29,.14)
		piece(ORB,p+UP*4.48-Z*.46,Vector3(.42,.91,.42),FIRE,LIGHT)

func passage(length: float,rise: float,span: float):
	var n := ceili(length/12.)
	for i in n:
		var t := (i+.5)/n
		frame.origin = Vector3(0,rise,length)*t
		arch(span)
		if i%2 == 0:
			var p := UP*(4.6+span*.65)
			rod(p,p-UP*1.65,.06)
			piece(ORB,p-UP*1.85,Vector3(.56,1.25,.56),gem,LIGHT)
			ring(p-UP*1.85,.72,GOLD,VERTICAL)
			halo(UP*4,9.,gem)
	# Straight galleries are enclosed in alternating bays of stained glass.
	frame.origin = Vector3.ZERO
	if rise == 0 and span > 6:
		for s: int in [-1,1]:
			var p := X*s*(span*.5+.32)+Z*length*.5
			box(p+UP*7,Vector3(.5,14,length),dark,WALL,true)
			for i in n:
				var at := p-X*s*.3+Z*length*((i+.5)/n-.5)
				box(at+UP*6,Vector3(.15,8,4),BLUE if i%2 else RUBY,GLASS)
				for k: int in [-1,0,1]:
					rod(at+Z*k*2+UP*2,at+Z*k*2+UP*10,.12)
		box(UP*14+Z*length*.5,Vector3(span+2,.5,length),INK)
		box(UP*.022+Z*length*.5,Vector3(3,.042,length),RUBY,VELVET)

func border(h: float,gap: float):
	var indoor := body.name in ["Archive","Scriptorium","Choir","Crown","Procession"]
	railing(h,gap,21. if indoor else 1.1)
	if gap:
		arch(gap)
		if indoor:
			box(UP*18,Vector3(gap,6,.63),dark,WALL)
	for s: int in [-1,1]:
		var n := maxi(1,roundi((h-gap*.5)/6))
		for i in n:
			var p := X*s*(gap*.5+(h-gap*.5)*(i+.5)/n)-Z*.47
			if indoor:
				box(p+UP*11,Vector3(3.9,13,.22),RUBY if body.name=="Crown" else BLUE,GLASS)
				for j: int in [-1,1]:
					rod(p+X*j*2+UP*2,p+X*j*2+UP*19,.24)
			elif i%2 == 0:
				drum(p,1.2,6,INK)
				drum(p+UP*5.6,1.45,.3,GOLD,METAL)
				piece(TIP,p+UP*8,Vector3(1.7,4,1.7),dark)
				piece(ORB,p+UP*10,Vector3.ONE*.45,gem,LIGHT)
				block(p+UP*3,Vector3(1.1,6,1.1))

func shelves(p: Vector3):
	# Rows of individual bindings with contrasting foil bands.
	box(p+UP*4,Vector3(1.2,8,12),OAK,STONE,true)
	for j in 9:
		box(p+UP*(j+.03),Vector3(1.76,.14,12.4),GOLD,METAL)
		if j == 8: break
		for i in 32:
			var at := p+Z*(i-15.5)*.37+UP*(j+.11)
			var h := rng.randf_range(.52,.84)
			var c: Color = [RUBY,dark,Color("277777"),OAK,Color("844788")][rng.randi_range(0,4)]
			box(at+UP*h*.5,Vector3(1.59,h,.345),c)
			box(at+UP*h*.7,Vector3(1.61,.045,.346),GOLD,METAL)

func bell(p: Vector3):
	# Flared lip, sound bow, clapper and suspension above the crossing.
	drum(p,7,.38,GOLD,METAL)
	for i in 12:
		drum(p+UP*(.38+i*.48),4.4+2.*exp(-i*.43),.5,GOLD,METAL)
	for y in [.49,1.12,4.96]:
		drum(p+UP*y,4.61+2.*exp(-y),.13,INK)
	piece(ORB,p+UP*6,Vector3(4.4,2.7,4.4),GOLD,METAL)
	rod(p,p-UP*1.6,.24)
	piece(ORB,p-UP*1.6,Vector3.ONE*1.34,FIRE,LIGHT)
	ring(p+UP*8,1.32,GOLD,VERTICAL)

func decorate(title: String,h: float):
	var light := FIRE if title in ["Archive","Crown","Midnight"] else BLUE
	for s: int in [-1,1]:
		halo(X*s*7+UP*5,16.,light)
		if title in ["Archive","Scriptorium","Choir","Crown","Procession"]:
			box(X*s*2+UP*.044,Vector3(.1,.04,h*2),GOLD,METAL)
			box(X*s*h*.5+UP*21,Vector3(h,.56,h*2),INK)
			for i in 8:
				rod(X*s*h+UP*18+Z*h*(i-4)*.25,UP*20.8,.29)
	box(UP*.018,Vector3(3.9,.034,h*2),RUBY,VELVET)
	match title:
		"Gambit":
			# A game abandoned halfway through a move.
			for i in 8:
				for j in 8:
					box(Vector3(i-3.5,.049,j-3.5)*Vector3(4,1,4),Vector3(3.98,.03,3.98),PEARL if (i+j)%2 else INK,TILE)
			for s: int in [-1,1]:
				for i in 5:
					var p := Vector3((i-2)*6,0,s*(14 if i%2 else 10))
					if i == 2: continue
					prop("chess_"+("rook" if i%2 else "bishop")+("_white" if s>0 else "_black"),p,3.)
					block(p+UP*3,Vector3(2.9,6,2.9))
			prop("chess_queen_white",UP*6,4.,0,8.)
			cards(0,0,25,6,3)
		"Archive":
			for s: int in [-1,1]:
				for k: int in [-1,1]:
					shelves(Vector3(s*10,0,k*10))
				prop("table",X*s*5,1.5)
			for i in 22:
				var a := i*.74
				prop("open_book" if i%3 else "book",polar(a,4.4)+UP*(3.+i*.65),2.6,a,12.)
			cards(0,0,6,24)
		"Scriptorium":
			# Readers' desks and suspended manuscripts round a giant folio.
			for s: int in [-1,1]:
				shelves(X*s*16)
				for i in 5:
					var p := Vector3(s*9,0,(i-2)*5.5)
					prop("table",p,1.4)
					prop("chair",p-X*s*2.7,1.2,-s*PI/2)
					block(p+UP*.6,Vector3(3.7,1.2,1.6))
					prop("open_book",p+UP*1.62,1.86,s*PI/2,4.)
			dial(UP*.06,5.,BLUE)
			prop("open_book",UP*5.,15.,0,6.)
			cards(0,0,7,23)
		"Choir","Procession":
			for s: int in [-1,1]:
				for i in 15:
					var p := X*s*(h-3)+Z*(i-7)*1.48
					var top := 7.+9.*pow(cos(i*.45),2.)
					drum(p,1.18,top,GOLD,METAL)
					drum(p+UP*(top-.58),1.27,.34,INK)
					drum(p+UP*2.4,1.23,.15,FIRE,LIGHT)
				block(X*s*(h-3)+UP*3,Vector3(1.2,6,22))
				for i: int in [-2,-1,1,2]:
					box(Vector3(s*8,.56,i*5),Vector3(6,1.1,.95),OAK,STONE,true)
					box(Vector3(s*8,1.18,i*5),Vector3(6.1,.15,1),RUBY)
			prop("chandelier",UP*12,1.7,0,3.)
			cards(0,0,6,22)
		"Belfry":
			for i in 6:
				var p := polar(i*PI/3,14.)
				bell(p+UP*(7+i))
				rod(p+UP*(15+i),UP*25,.23)
			dial(UP*.052,16.,BLUE)
			bell(UP*12)
			cards(0,0,22,18)
		"Midnight","Orrery":
			dial(UP*.065,13.,light)
			var p := UP*13
			for i in 4:
				ring(p,8.+i,GOLD,Basis(UP,i*.82)*VERTICAL)
			if title == "Orrery":
				piece(ORB,p,Vector3.ONE*6,FIRE,PLANET)
				for i in 8:
					piece(ORB,p+polar(i*2.4,9)+UP*(i-4),Vector3.ONE*2,BLUE if i%2 else RUBY,LIGHT)
			else:
				prop("clock",p,7.,PI,4.)
				for s: int in [-1,1]:
					prop("chess_king_black",X*s*18,4.)
					block(X*s*18+UP*5,Vector3(4,10,4))
			cards(0,0,20,16,3)
		"Crown":
			dial(UP*.06,9.,FIRE)
			for i in 12:
				var p := polar(i*TAU/12,5.)+UP*7
				piece(TIP,p,Vector3(2,5 if i%2 else 8,2),GOLD,METAL)
				piece(ORB,p+UP*(2.5 if i%2 else 4.),Vector3.ONE*.8,RUBY,LIGHT)
			ring(UP*5,5)
			prop("chair",Z*12,5.,PI)
			block(Z*12+UP*3,Vector3(4,6,4))
			prop("open_book",UP*2.3,5.,PI,7.)
			cards(0,-6,16,7,3)
