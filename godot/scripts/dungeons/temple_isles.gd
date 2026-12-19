extends "res://scripts/dungeons/architecture.gd"

const JADE := Color("21cdcf")
const LILAC := Color("b873ff")
const ROSE := Color("ff82bc")

func plan():
	marble = Color("ffe9c9")
	dark = Color("797394")
	gem = JADE
	width = 12.
	begin("Terrace",Vector3.ZERO)
	railing(23.8,width,1.12)
	finish()
	# Two raised sanctuaries overlook the lower baths and the split road.
	room("Tides",0,0,96,34)
	room("Lyre",-145,24,96,32)
	room("Laurel",-145,24,256,26)
	room("Echo",0,0,256,26)
	room("Springs",146,-24,256,35)
	room("Moons",146,0,415,26)
	room("Solstice",-145,0,415,21)
	room("Atlas",0,24,415,34)
	room("Pythia",0,48,564,26)
	entry("Tides",12.)
	link("Tides","Lyre")
	link("Lyre","Laurel")
	link("Laurel","Echo")
	link("Tides","Echo",16.)
	link("Echo","Springs")
	link("Springs","Moons")
	link("Moons","Atlas")
	link("Laurel","Solstice")
	link("Solstice","Atlas")
	link("Atlas","Pythia")

func column(p: Vector3,h: float):
	# Fluted limestone drums, stepped abacus and gold necking.
	block(p+UP*h*.5,Vector3(1.72,h,1.72))
	box(p+UP*.23,Vector3(2.42,.46,2.42),marble)
	drum(p,1.7,h,marble)
	for i in 12:
		drum(p+polar(i*TAU/12,.82),.19,h,PEARL)
	for y in [.49,.86,h-.67,h-.44]:
		drum(p+UP*y,1.97,.13,GOLD,METAL)
	box(p+UP*(h-.15),Vector3(2.45,.42,2.45),marble)

func passage(length: float,rise: float,span: float):
	var n := ceili(length/10.)
	for i in n:
		var mid := Vector3(0,rise,length)*((i+.5)/n)
		for s: int in [-1,1]:
			var p := mid+X*s*(span*.5-.55)
			if i%3 == 0:
				column(p,9.)
				piece(TIP,p+UP*10,Vector3(1.5,2,1.5),GOLD,METAL)
			else:
				drum(p,1.3,1.52,marble)
				piece(ORB,p+UP*2,Vector3.ONE*.84,JADE if rise<=0 else LILAC,LIGHT)
				ring(p+UP*2,.68,GOLD,Basis(X,PI/2))
		if i%3 == 0:
			box(mid+UP*9.68,Vector3(span+2,1.3,2.45),marble,WALL)
			box(mid+UP*10.4,Vector3(span+2.6,.24,2.8),GOLD,METAL)
			for k in range(-4,5):
				box(mid+UP*9.63+X*k*1.22,Vector3(.28,.92,2.56),dark)
	if rise == 0:
		for s: int in [-1,1]:
			var mid := X*s*(span*.5-2)+Z*length*.5
			box(mid+UP*.02,Vector3(.85,.035,length),JADE,WATER)
			for j: int in [-1,1]:
				box(mid+X*j*.5+UP*.03,Vector3(.08,.06,length),GOLD,METAL)

func border(h: float,gap: float):
	railing(h,gap,1.12)
	if gap:
		for s: int in [-1,1]:
			column(X*s*(gap*.5+1.25)-Z*1.2,12.)
		box(UP*12.7-Z*1.2,Vector3(gap+5.5,1.38,2.44),marble)
		for y in [12.13,13.43]:
			box(UP*y-Z*1.2,Vector3(gap+6,.19,2.75),GOLD,METAL)
		# Triangular pediment with an illuminated central eye.
		for s: int in [-1,1]:
			rod(X*s*(gap*.5+3)+UP*13.53-Z*1.2,UP*17-Z*1.2,.46)
		ring(UP*15-Z*1.2,1.36,GOLD,Basis(X,PI/2))
		piece(ORB,UP*15-Z*1.2,Vector3.ONE*1.5,LILAC,LIGHT)
	else:
		for i in 7:
			var p := X*(i-3)*(h-3)/3-Z*2.7
			column(p,11. if i<4 else rng.randf_range(2.,8.))
		box(X*(3-h)*.5+UP*11.75-Z*2.7,Vector3(h,1.45,2.65),marble,WALL)
		box(X*(3-h)*.5+UP*12.5-Z*2.7,Vector3(h+.3,.2,2.8),GOLD,METAL)

func pool(p: Vector3,r: float):
	drum(p,r*2,.065,JADE,WATER)
	ring(p+UP*.046,r,GOLD)
	ring(p+UP*.045,r*.77,PEARL)
	for i in 12:
		var a := i*TAU/12.
		var at := p+polar(a,.92*r)
		for s: int in [-1,1]:
			piece(ORB,at+UP*.15,Vector3(.33,.31,1.52),PEARL,STONE,Basis(UP,a+.55*s))
		piece(ORB,at+UP*.4,Vector3.ONE*.4,ROSE,LIGHT)

func bough(p: Vector3,v: Vector3,depth: int):
	# Fan the gilded branches out in three dimensions. Luminous fruit
	# hangs vertically even on the wind-swept tips.
	var tip := p+v
	rod(p,tip,.11*pow(1.7,depth))
	if depth == 0:
		var drop := rng.randf_range(.4,2.7)
		rod(tip,tip-UP*drop,.038)
		piece(ORB,tip-UP*drop,Vector3(.4,.83,.4),ROSE if drop>1.3 else FIRE,LIGHT)
		for j in 4:
			var a := rng.randf_range(0,TAU)
			piece(ORB,tip+polar(a,.64),Vector3(.56,.14,1.84),GOLD,METAL,Basis(UP,a)*Basis(X,-.47))
		return
	for i in 3:
		var angle := rng.randf_range(-.7,.7)+i*TAU/3.
		bough(tip,v*.51+polar(angle,.83*depth)+UP*.53,depth-1)

func decorate(title: String,h: float):
	for s: int in [-1,1]:
		halo(X*s*9+UP*5,18.,ROSE if title=="Laurel" else JADE)
		# Torn undersides and gold seams give the islands a silhouette
		# from below when looking up from the thermal springs.
		for i in 10:
			var at := Vector3(s*(h-5),-2,(i-4.5)*(h-5)*.2)
			var depth := rng.randf_range(7.,23.)
			piece(TIP,at-UP*(depth*.5-.4),Vector3(11,depth,11),dark,WALL,Basis(X,PI))
			ring(at-UP*depth*.45,3.,GOLD)
	match title:
		"Tides","Springs":
			for s: int in [-1,1]:
				for j: int in [-1,1]:
					var p := Vector3(s*16,0,j*16)
					pool(p,10.)
					column(p,4.)
					for i in 8:
						var at := p+polar(i*PI/4,3.8)
						rod(at+UP*.18,at+UP*(4.4 if i%2 else 7.),.19,JADE,WATER)
					piece(ORB,p+UP*6,Vector3.ONE*3,JADE,PLANET)
					ring(p+UP*6,2.15,GOLD,Basis(X,.74))
			if title == "Springs":
				pool(Vector3.ZERO,10.)
				prop("icosahedron",UP*6,2.,0,9.)
			cards(0,0,10,37,4)
		"Laurel","Pythia":
			pool(Vector3.ZERO,12.)
			drum(Vector3.ZERO,5,.9,marble)
			block(UP*2,Vector3(4,4,4))
			if title == "Pythia":
				# The oracle hovers above three concentric tripods.
				for i in 3:
					var a := i*TAU/3
					rod(polar(a,1.8),polar(a+PI,6)+UP*10,.68)
					ring(UP*(9+i*.6),6.-i*.5,GOLD)
				for i in 18:
					var a := i*TAU/18
					rod(polar(a,5)+UP*10,polar(a,9)+UP*16,.25)
					piece(ORB,polar(a,9)+UP*16,Vector3.ONE*.76,ROSE,LIGHT)
				prop("icosahedron",UP*17,2.,0,12.)
			else:
				bough(UP*.85,UP*5,4)
			cards(0,-15,22,6,3)
		"Lyre":
			# Curved orchestra seating opens towards the eastern entrance.
			for row in 8:
				var r := 13.+row*1.85
				for i in 26:
					var a := -PI/2+(i-12.5)*.099
					var p := polar(a,r)
					var y := 1.+row*.86
					box(p+UP*y*.5,Vector3(r*.101,y,1.88),marble,WALL,false,Basis(UP,a))
					box(p+UP*y,Vector3(r*.101,.11,1.9),GOLD,METAL,false,Basis(UP,a))
					if row == 0 or row == 7 or i in [0,25]:
						block(p+UP*y*.5,Vector3(r*.102,y,1.9),Basis(UP,a))
			dial(UP*.06,9.,LILAC)
			for i in 17:
				var x := (i-8)*.72
				rod(Vector3(x,4,0),Vector3(x,10+x*x*.26,0),.15,FIRE,LIGHT)
			cards(6,0,7,23)
		"Moons":
			# A long crescent of moons with their dark sides towards the baths.
			for i in 9:
				var a := .4*(i-4)
				var p := polar(a,16)+UP*(9.+cos(a)*5.)
				piece(ORB,p,Vector3.ONE*5,PEARL,PLANET)
				piece(ORB,p+Vector3((i-4)*.52,.1,-.38),Vector3.ONE*4.92,INK)
				ring(p,3.,GOLD,Basis(X,PI/2))
			pool(Vector3.ZERO,13.)
			cards(0,0,20,12)
		"Solstice":
			dial(UP*.055,14.,FIRE)
			for i in 24:
				var a := i*TAU/24
				var at := polar(a,12.)
				rod(at+UP*6,at+UP*(7.+4.*cos(a)),.3,FIRE,LIGHT)
			rod(UP*.4,Z*6+UP*17,.55)
			drum(Vector3.ZERO,3,.8,GOLD,METAL)
			block(UP*1.6,Vector3(2.6,3.2,2.6))
			piece(ORB,Z*6+UP*17,Vector3.ONE*8,FIRE,PLANET)
			cards(0,-7,22,7)
		"Echo","Atlas":
			dial(UP*.046,h*.57,LILAC)
			var p := UP*(18 if title=="Atlas" else 12)
			var r := 12. if title=="Atlas" else 7.
			piece(ORB,p,Vector3.ONE*r,PEARL if title=="Atlas" else JADE,PLANET)
			for i in 3:
				ring(p,r*(.8+.17*i),GOLD,Basis(UP,i*1.1)*Basis(X,.55+i*.3))
			for i in 12:
				var q := p+polar(i*PI/6,r*1.48)
				piece(ORB,q,Vector3.ONE*(1.+i*.16),dark if i%2 else LILAC,METAL)
				ring(q,1.85,GOLD,Basis(X,.9))
			cards(0,0,22,14,3)
