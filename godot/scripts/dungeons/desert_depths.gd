extends "res://scripts/dungeons/architecture.gd"

const RED := Color("ff3622")
const MINT := Color("28ffdd")
const LAPIS := Color("184364")
var player: CharacterBody3D
var return_y := 5.

func plan():
	marble = Color("e6ad74")
	dark = Color("965639")
	gem = RED
	width = 12.
	generator = preload("res://scripts/math/discrete_problems.gd")
	var glyph := ShaderMaterial.new()
	glyph.shader = preload("res://shaders/alien_glyphs.gdshader")
	glyph.set_shader_parameter("mode",3)
	glyph.set_shader_parameter("flaking",.14)
	meshes[GLYPHS].material = glyph
	# The cave's sealed sanctum is a fold in space. Its twin opens onto
	# a sunken canal, with two distinct paths around the flood chamber.
	room("Cartouche",0,0,120,36)
	room("Delta",0,-28,286,42)
	room("Embalmers",-172,-28,286,32)
	room("Salt",-172,-56,470,40)
	room("Scales",0,-56,470,30)
	room("Reeds",178,-28,286,36)
	room("Eclipse",178,-28,470,36)
	room("Barge",178,-56,640,34)
	room("Afterlife",0,-84,640,44)
	room("Zenith",0,-54,830,40)
	entry("Cartouche",10.)
	link("Cartouche","Delta",16.)
	link("Delta","Embalmers")
	link("Delta","Reeds")
	link("Embalmers","Salt")
	link("Salt","Scales")
	link("Reeds","Eclipse")
	link("Eclipse","Scales")
	link("Eclipse","Barge")
	link("Scales","Afterlife")
	link("Barge","Afterlife")
	link("Afterlife","Zenith",16.)
	begin("Sun door",Vector3.ZERO)
	box(UP*6,Vector3(10,12,.42),FIRE,LIGHT,true)
	halo(UP*4+Z*3,12.,FIRE)
	finish()

func _physics_process(_dt):
	if not player.controls_enabled: return
	var p := player.global_position
	if absf(p.x)>4.95: return
	# Carry approach direction through the threshold. Save the actual
	# height of the dune so the reverse crossing lands clear of the sand.
	if p.z>=455. and p.z<458.:
		return_y = p.y
		player.global_position = position+Vector3(p.x,.15,4.)
	elif p.z>=position.z and p.z<position.z+1.6:
		player.global_position = Vector3(p.x,return_y+1.6,453.)
	else:
		return
	player.reset_physics_interpolation()

func pylon(p: Vector3,h: float):
	block(p+UP*h*.5,Vector3(2.6,h,2.6))
	box(p+UP*.5,Vector3(3.35,1,3.35),LAPIS)
	piece(GLYPHS,p+UP*h*.5,Vector3(2.55,h,2.55),PEARL)
	for y in [1.,1.4,h*.58,h-.6,h-.23]:
		box(p+UP*y,Vector3(2.78,.22,2.78),GOLD,METAL)
	box(p+UP*(h*.58+.21),Vector3(2.68,.17,2.68),RED,LIGHT)
	piece(PYRAMID,p+UP*(h+1.55),Vector3(3.9,3.1,3.9),GOLD,METAL,Basis(UP,PI/4))

func passage(length: float,rise: float,span: float):
	var slope := Basis(X,-atan2(rise,length))
	var mid := Vector3(0,rise,length)*.5
	var size := mid.length()*2.
	var n := ceili(length/11.)
	for s: int in [-1,1]:
		var p := mid+X*s*(span*.5+.38)
		box(p+UP*7,Vector3(.8,15,size+5 if rise else size),dark,WALL,true,slope)
		for y in [2.,2.55,9.]:
			box(p+UP*y,Vector3(1,.17,size),GOLD,METAL,false,slope)
		for i in n:
			var at := p+mid*(2.*(i+.5)/n-1.)-X*s*.56
			piece(GLYPHS,at+UP*5.7,Vector3(.6,5.7,4.6),PEARL)
			if i%2 == 0:
				at -= X*s*.69
				drum(at,1.18,2.36,LAPIS)
				piece(ORB,at+UP*2.83,Vector3(.73,1.62,.73),FIRE,LIGHT)
				halo(at+UP*3,9.,FIRE)
	for i in n:
		var at := mid*(2.*(i+.5)/n)
		box(at+UP*11,Vector3(span+1,1.8,2),LAPIS)
		box(at+UP*10,Vector3(span,.18,2.25),GOLD,METAL)
		for s: int in [-1,1]:
			box(at+UP*9.3+X*s*(span*.5-1),Vector3(2,1.4,2),marble)
	box(mid+UP*13,Vector3(span+1,1.24,size+5 if rise else size),dark,WALL,false,slope)

func border(h: float,gap: float):
	railing(h,gap,33.)
	if gap:
		box(UP*23,Vector3(gap,20,.62),dark,WALL)
		box(UP*13.4,Vector3(gap+8,.86,3),GOLD,METAL)
		for s: int in [-1,1]:
			pylon(X*s*(gap*.5+2)-Z*2,16.)
		piece(ORB,UP*17-Z,Vector3(5,5,.8),FIRE,LIGHT)
		for s: int in [-1,1]:
			for i in 12:
				var p := X*s*(2.6+i*.67)+UP*(17+i*.26)-Z
				box(p,Vector3(.64,4-i*.19,.68),GOLD if i%3==0 else LAPIS,METAL,false,Basis(Z,-s*.25))
	for s: int in [-1,1]:
		for i in 4:
			var p := X*s*(gap*.5+5+i*(h-gap*.5-7)/4)-Z*.74
			piece(GLYPHS,p+UP*7,Vector3(3,14,1),PEARL)
			for y in [14.,19.,23.]:
				box(p+UP*y,Vector3(4,1,2),LAPIS)
			# Corbelled roof rises towards a narrow skylight.
		for i in 5:
			var w := h*.095*(i+1)
			box(X*s*h*.5+UP*(25+i*1.72)-Z*w*.5,Vector3(h,1.8,w),dark,WALL)

func crystal(p: Vector3):
	block(p+UP*2,Vector3(3,4,3))
	for i in 15:
		var a := i*2.4
		var b := Basis(UP,a)*Basis(X,i*.063)
		var h := rng.randf_range(3.,13.)
		var at := p+polar(a,1.)-UP
		var c := MINT if i%4==0 else LAPIS
		piece(DRUM,at+b.y*h*.5,Vector3(1.33,h,1.33),c,METAL,b)
		piece(TIP,at+b.y*(h+1.2),Vector3(1.33,2.4,1.33),MINT,LIGHT,b)

func boat(p: Vector3):
	# A funerary vessel with swept ends, paired oars and a solar canopy.
	for i in range(-9,10):
		var u := i/10.
		var at := p+Z*i*1.6+UP*(u*u*u*u*6.)
		var w := 8.*(1.-u*u)
		box(at,Vector3(w,1.8,1.72),LAPIS)
		box(at+UP*.91,Vector3(w+.46,.27,1.76),GOLD,METAL)
		for s: int in [-1,1]:
			if i%2==0 and abs(i)<7:
				rod(at+X*s*2+UP,at+X*s*9-UP*2,.24)
				piece(ORB,at+X*s*9-UP*2,Vector3(3,.25,.96),GOLD,METAL,Basis(Z,-.42*s))
	for s: int in [-1,1]:
		for j: int in [-1,1]:
			drum(p+Vector3(s*3,0,j*4),.47,7,GOLD,METAL)
	box(p+UP*7,Vector3(8,.74,10),LAPIS)
	piece(ORB,p+UP*4,Vector3.ONE*5,FIRE,PLANET)

func decorate(title: String,h: float):
	var cool := title in ["Salt","Reeds","Delta","Barge"]
	var tint := MINT if cool else FIRE
	for s: int in [-1,1]:
		halo(X*s*9+UP*6,24.,tint)
		for j: int in [-1,1]:
			var p := Vector3(s*h*.61,0,j*h*.61)
			if title == "Salt":
				crystal(p)
			else:
				pylon(p,22.)
			halo(p+UP*4-X*s*4,15.,tint)
			# Broken sandstone blocks collect at the bases.
			for i in 18:
				var at := p+polar(i*2.4,rng.randf_range(2.,6.))
				box(at,Vector3(2,rng.randf_range(.3,1.6),1.3),marble,STONE,false,Basis(UP,i)*Basis(Z,i*.4))
	dial(UP*.055,h*.4,tint)
	match title:
		"Cartouche","Eclipse","Zenith":
			var p := UP*16
			var b := Basis(X,PI/2)
			for i in 4:
				ring(p,9.+i*1.22,GOLD if i%2 else RED,b,METAL if i%2 else LIGHT)
			piece(ORB,p,Vector3.ONE*15,INK if title=="Eclipse" else FIRE,PLANET)
			for i in 48:
				var a := i*TAU/48
				var v := Vector3(cos(a),sin(a),0)
				rod(p+v*12.7,p+v*(15. if i%4==0 else 13.3),.15)
			if title=="Zenith":
				for i in 18:
					piece(PYRAMID,polar(i*TAU/18,18)+UP*12,Vector3(6,14,6),GOLD,METAL,Basis(X,PI))
			elif title=="Cartouche":
				for s: int in [-1,1]:
					for i in range(-2,3):
						pylon(Vector3(s*11,0,i*12),10.)
		"Delta","Reeds","Barge":
			for s: int in [-1,1]:
				box(X*s*13+UP*.018,Vector3(9,.034,h*2-4),MINT,WATER)
				for i in 28:
					var at := Vector3(s*rng.randf_range(11.,16.),0,rng.randf_range(6.,h-6.)*(-1 if i%2 else 1))
					var end := at+UP*rng.randf_range(1.,4.)
					rod(at,end,.11)
					piece(TIP,end,Vector3(.6,1.46,.6),FIRE,LIGHT)
			if title=="Barge":
				boat(UP*7)
			elif title=="Reeds":
				for i in 6:
					crystal(Vector3(0,0,12+i*3))
			else:
				for s: int in [-1,1]:
					boat(UP*9+X*s*16)
		"Embalmers","Afterlife":
			for s: int in [-1,1]:
				for i in [-2,-1,1,2]:
					var at := Vector3(s*11,0,i*11)
					box(at+UP*1.5,Vector3(5,3,8),INK,STONE,true)
					box(at+UP*3,Vector3(5.5,.4,8.5),GOLD,METAL)
					piece(ORB,at+UP*3.4,Vector3(3,2,6),LAPIS)
					piece(ORB,at+UP*4-Z*2,Vector3.ONE*2,GOLD,METAL)
			if title=="Afterlife":
				piece(PYRAMID,UP*20,Vector3(35,30,35),INK,METAL,Basis(X,PI))
				piece(PYRAMID,UP*7,Vector3(6,5,6),RED,LIGHT,Basis(X,PI))
		"Salt":
			for i in 10:
				crystal(polar(i*TAU/10,h-9))
		"Scales":
			rod(UP*21-X*17,UP*21+X*17,.47)
			for s: int in [-1,1]:
				var p := UP*(10+s*2)+X*s*15
				for i in 6:
					rod(p+polar(i*PI/3,4),UP*21+X*s*15,.12)
				drum(p,8,.53,GOLD,METAL)
				piece(ORB,p+UP*3,Vector3.ONE*5,RED if s>0 else MINT,LIGHT)
	cards(0,0,12,16 if title=="Reeds" else h*1.26,3)
