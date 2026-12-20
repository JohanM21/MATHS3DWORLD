extends StaticBody3D
## Meridian's streets are centred on multiples of 80 m. The outer avenues
## end flush with the gallery stairs and Sigma's sliding doors.
const DARK := Color(.022,.028,.034)
const STEEL := Color(.13,.16,.17)
const ICE := Color(.045,1.25,1.65)
const ROSE := Color(2.5,.036,.012)
const AMBER := Color(2.6,.72,.045)
const MINT := Color(.026,1.46,.82)
const WHITE := Color(1.8,1.73,1.52)
const PALETTE := [ICE, ROSE, AMBER, Color(.14,.66,.82), Color(1.4,.29,.034)]
# The first six room types in meridian_interiors.gd are retail bays.
const SHOPS := ["KAI   /   NIGHT RAMEN","KAZE    IMPLANTS","RELAY   /   REPAIRS","24 H    MART","VANTA    AGI","FORGE   /   3D PRINT"]
const ALLOY := 0
const GLASS := 1
const LIGHT := 3
const FAN := 4
var rng := RandomNumberGenerator.new()
var cube := BoxMesh.new()
var media := ShaderMaterial.new()
var wide_index := 0
var tall_index := 0
var transforms: Array[Transform3D] = []
var finishes: Array[Color] = []
var frame := Transform3D.IDENTITY
var streets := Node3D.new()
var mirror := preload("res://scripts/glass_reflection.gd").new()
var train: Node3D
var taxis: Array[Node3D] = []
var scouts: Array[Node3D] = []
var scans: Array[MeshInstance3D] = []
var orbits: Array[Node3D] = []
var crowd: Array[Node3D] = []
var routes: Array[Vector3] = []
var walkers := {}
var ferry: Node3D
var pad := MeshInstance3D.new()
var foot_shadow: MeshInstance3D
var spill: Array[OmniLight3D] = []
var time := 0.
var street_night: Environment
var districts := preload("res://scripts/region/meridian_districts.gd").new()
var interiors := preload("res://scripts/region/meridian_interiors.gd").new()
@onready var player = $Player

func _ready() -> void:
	rng.seed = 8021
	player.camera.far = 920.
	player.spring_arm.rotation.x = .085
	# Keep the atmospheric pass on the street camera. Other destinations
	# share the WorldEnvironment and retain their original lighting.
	street_night = $WorldEnvironment.environment.duplicate()
	street_night.sky = Sky.new()
	street_night.sky.radiance_size = Sky.RADIANCE_SIZE_64
	var skyline := ShaderMaterial.new()
	skyline.shader = preload("res://shaders/meridian_sky.gdshader")
	street_night.sky.sky_material = skyline
	street_night.fog_light_color = Color("315060")
	street_night.fog_density = .0067
	street_night.glow_intensity = 1.34
	street_night.glow_hdr_threshold = .75
	player.avatar.rotation.y = PI
	streets.name = "Streets"
	add_child(streets)
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://shaders/meridian_facade.gdshader")
	cube.material = facade
	media.shader = preload("res://shaders/meridian_media.gdshader")
	media.set_shader_parameter("city",preload("res://assets/meridian_ads.png"))
	media.set_shader_parameter("industry",preload("res://assets/sigma_ads.png"))
	media.set_shader_parameter("life",preload("res://assets/sigma_ads_life.png"))
	media.set_shader_parameter("tech",preload("res://assets/sigma_ads_tech.png"))
	media.set_shader_parameter("posters",preload("res://assets/meridian_tall.png"))
	media.set_shader_parameter("brands",preload("res://assets/meridian_brands.png"))
	# Resume the broadcast clock on each visit without changing the layout seed.
	var slot := int(Time.get_unix_time_from_system()/12.)
	wide_index = slot%16
	tall_index = slot%11
	_pavement()
	districts.city = self
	for x in 4:
		for z in 4:
			var center := Vector3(x*80-120,0,z*80-120)
			var id := x*4+z
			if x in [1,2] and z>0:
				_block(center,id)
			else:
				districts.build(center,id)
	for side in 4:
		_checkpoint(side)
	districts.boulevards()
	_skyline()
	_terminals()
	_pier()
	_transit()
	_arcade_line()
	_projections()
	_sidewalks()
	_traffic()

func _pavement() -> void:
	var road := MeshInstance3D.new()
	var slab := PlaneMesh.new()
	slab.size = Vector2(320,320)
	road.mesh = slab
	road.name = "Boulevard"
	streets.add_child(road)
	_solid(Vector3(0,-.3,0),Vector3(320,.6,320))
	# Only street architecture and luminous advertising need a second pass.
	mirror.ground_path = ^"../Boulevard"
	mirror.glass_material = ShaderMaterial.new()
	mirror.glass_material.shader = preload("res://shaders/meridian_road.gdshader")
	mirror.resolution_scale = .29
	mirror.copy_fog = true
	mirror.camera_y_max = 18.
	streets.add_child(mirror)
	mirror._mirror_cam.cull_mask = 8

func _box(p: Vector3, size: Vector3, color: Color, kind := ALLOY, tilt := 0.) -> void:
	transforms.append(frame * Transform3D(Basis(Vector3.BACK,tilt)*Basis.from_scale(size),p))
	finishes.append(Color(color,kind))

func _solid(p: Vector3, size: Vector3, occlude := false) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = frame * Transform3D(Basis.IDENTITY,p)
	add_child(col)
	if occlude:
		_occlude(p,size)

func _occlude(p: Vector3,size: Vector3) -> void:
	var blocker := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size-Vector3.ONE*.2
	blocker.occluder = box
	blocker.transform = frame*Transform3D(Basis.IDENTITY,p)
	streets.add_child(blocker)

# One draw per block. Occluders in the podiums hide entire adjacent streets.
func _flush() -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.mesh = cube
	group.instance_count = transforms.size()
	for i in transforms.size():
		group.set_instance_transform(i,transforms[i])
		group.set_instance_custom_data(i,finishes[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = group
	batch.layers = 8
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streets.add_child(batch)
	transforms.clear()
	finishes.clear()
	frame = Transform3D.IDENTITY

func _sign(p: Vector3, words: String, height: float, color: Color, distance := 110.) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 64
	label.outline_size = 2
	label.pixel_size = height/64.
	label.modulate = color
	label.transform = frame * Transform3D(Basis.IDENTITY,p)
	label.visibility_range_end = distance
	label.layers = 8
	streets.add_child(label)

func _screen(p: Vector3, w: float, h: float) -> void:
	_box(p-Vector3.BACK*.18,Vector3(w+.46,h+.46,.34),DARK)
	var quad := QuadMesh.new()
	quad.size = Vector2(w,h)
	_broadcast(quad,p,w,h)

func _broadcast(surface: Mesh, p: Vector3, w: float, h: float) -> void:
	var face := MeshInstance3D.new()
	face.mesh = surface
	face.material_override = media
	face.transform = frame * Transform3D(Basis.IDENTITY,p)
	# Different strides distribute adjacent ads across the full rotation.
	if h>w:
		face.set_instance_shader_parameter("phase",16.+(tall_index*7)%11+fmod(tall_index*.381,1.))
		tall_index += 1
	else:
		face.set_instance_shader_parameter("phase",float((wide_index*5)%16)+fmod(wide_index*.618,1.))
		wide_index += 1
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.layers = 8
	face.visibility_range_end = 260. if w > 6 else 82.
	streets.add_child(face)

func _block(center: Vector3, id: int) -> void:
	var hue: Color = districts.core_color(id)
	frame.origin = center
	# Leave 4.5 m behind the glazing. The collision still stops at the
	# glass but the occluder stops at the service core behind the shops.
	_box(Vector3(0,2.2,0),Vector3(42.8,4.4,42.8),DARK)
	_box(Vector3(0,7.2,0),Vector3(52.1,5.6,52.1),DARK)
	_box(Vector3(0,15,0),Vector3(51.9,10,51.9),hue,GLASS)
	_solid(Vector3(0,10,0),Vector3(52,20,52))
	_occlude(Vector3(0,10,0),Vector3(42.8,20,42.8))
	# Setbacks, twin spires and service cores break up the roofline.
	var height := rng.randf_range(68.,168.)
	if id in [5,7,10,11]:
		districts.landmark(id,hue)
	else:
		_tower(Vector3(-10,20,0),19,40,height,hue)
		_tower(Vector3(11,20,0),18,34,height*.72,AMBER)
	for side in 4:
		frame = Transform3D(Basis(Vector3.UP,side*PI/2),center)
		var k := id*4+side
		_box(Vector3(0,4.28,23.5),Vector3(52,.24,5),DARK)
		_box(Vector3(23.,2.1,23.),Vector3(6.,4.2,6.),DARK)
		for s in [-1,1]:
			_box(Vector3(20.75*s,2.1,23.5),Vector3(1.97,4.2,5.03),STEEL)
		_podium(k,hue)
		_shopfront(k,hue)
		# Blade signs and projection screens cantilever from service frames.
		var level := 13.8+float(k%3)*1.6
		if _wraps_left(k):
			_screen(Vector3(-3.92,level,26.78),9.78,6.12)
		elif k%5 != 0:
			_screen(Vector3(-8,level,26.78),18.,11.6)
		if _round_corner(k):
			_corner_spire(k,hue)
		elif side!=1 or k%3==1:
			var width := 9.+float(k%4)*1.5
			_screen(Vector3(15,8.5+width,26.83),width,width*2.)
			for s in [-1,1]:
				var x: float = 15.+s*(width*.5+.35)
				_box(Vector3(x,9+width,25.9),Vector3(.46,2.*width+2.,1.6),STEEL)
				_box(Vector3(x,9+width,26.74),Vector3(.072,2.*width,.1),hue,LIGHT)
		_service_deck(k,hue)
	_flush()

func _round_corner(k: int) -> bool:
	return k in [23,24,29,37,41]

func _wraps_left(k: int) -> bool:
	# The previous facade's right corner also occupies this facade's left bay.
	return _round_corner((k/4)*4+(k+3)%4)

# The streets are framed by cylindrical glazed corner towers.
# The outboard quarter of each drum carries a single continuous video wall.
func _corner_spire(k: int, hue: Color) -> void:
	# The radius must clear the square podium corner on the diagonal.
	var base := Vector3(18.5,0,18.5)
	var h := 58.+float((k*17)%47)
	var band := 14.+float(k%3)*1.6
	var radius := 11.14
	_drum(base+Vector3.UP*(h+8.)*.5,radius,h-8.,hue,GLASS)
	for level in [8.,band-5.8,band+5.8,band+9.4,h-4.,h]:
		_drum(base+Vector3.UP*level,radius+.43,.83,DARK,ALLOY)
		_drum(base+Vector3.UP*(level-.31),radius+.53,.095,WHITE*.54,LIGHT)
	_wrap_screen(base+Vector3.UP*band,radius+.32,11.02)
	for j in range(ceili((h-band-14.)/3.44)):
		var y := band+12.84+j*3.44
		_drum(base+Vector3.UP*y,radius+.24,.29,STEEL,ALLOY)
		if j%5==1:
			_drum(base+Vector3.UP*(y-.23),radius+.28,.135,hue,LIGHT)
	var crown := base+Vector3.UP*h
	_drum(crown+Vector3.UP*3.9,9.7,7.8,WHITE,GLASS)
	_drum(crown+Vector3.UP*8.,9.95,.64,STEEL,ALLOY)
	_drum(crown+Vector3.UP*10.4,8.24,4.6,DARK,ALLOY)
	var anchor := frame
	for i in range(-1,7):
		frame = anchor*Transform3D(Basis(Vector3.UP,i*PI/10.),base)
		var top := h+8.+(3.2 if i%2 else 0.)
		_box(Vector3(0,top*.5+3.,9.5),Vector3(.34,top-6.,.32),STEEL)
		_box(Vector3(0,top,9.5),Vector3(.25,.36,.25),ROSE,LIGHT)
		if i in [-1,6]:
			_box(Vector3(0,h*.5+4.,11.48),Vector3(1.37,h-8.,1.26),DARK)
			_box(Vector3(0,h*.5+4.,12.14),Vector3(.23,h-9.,.12),hue,LIGHT)
	frame = anchor

func _wrap_screen(p: Vector3, radius: float, height: float) -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		for v in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var u: float = (i+v.x)/32.
			var a := lerpf(-.115,PI*.5+.115,u)
			strip.set_uv(Vector2(u,v.y))
			strip.add_vertex(Vector3(sin(a)*radius,(.5-v.y)*height,cos(a)*radius))
	strip.index()
	_broadcast(strip.commit(),p,radius*1.8,height)

func _podium(k: int, hue: Color) -> void:
	# Keep the cantilevers above the shops and inside the traffic lanes.
	# The concrete cores carry the rails and suspended signs down to street level.
	var stone := Color(.205,.194,.176) if k%3==0 else Color(.096,.117,.138)
	var pier := Vector3(-24.6,0,26.35)
	_solid(pier+Vector3.UP*2.,Vector3(1.86,4.,1.62))
	var pier_h := 7.8 if _wraps_left(k) else 22.8
	_box(pier+Vector3.UP*pier_h*.5,Vector3(1.86,pier_h,1.48),stone)
	_box(pier+Vector3.UP*pier_h*.5,Vector3(.88,pier_h,1.61),DARK)
	for s in [-1,1]:
		_box(pier+Vector3(.58*s,pier_h*.5,.78),Vector3(.13,pier_h,.29),STEEL)
	for y in [1.1,4.5,9.,13.5,18.]:
		if y>pier_h:
			break
		_box(pier+Vector3.UP*y,Vector3(2.07,.23,1.96),STEEL)
	_box(Vector3(0,4.63,27.02),Vector3(51.9,.26,2.4),DARK)
	for j in 5:
		var beam := Vector3(-20+j*10,4.82,28.18)
		_box(beam,Vector3(9.86,.57,.21),stone)
		_box(beam+Vector3(0,-.21,.12),Vector3(8.9,.041,.045),WHITE*.53,LIGHT)
	# Occupied projecting floors sit behind the maintenance walkways.
	var stories := 2+(k*7)%5
	var top := 20.+stories*3.44
	var wing := Vector3(-10.,20.,20.8)
	_box(wing+Vector3.UP*(top-20.)*.5,Vector3(28.,top-20.,10.3),hue,GLASS)
	for j in range(stories+1):
		var slab := wing+Vector3(0,j*3.44,0)
		_box(slab,Vector3(28.6,.41,10.94),stone)
		_box(slab+Vector3(0,-.28,5.26),Vector3(28.,.16,.52),DARK)
		if (k+j)%4==0:
			_box(slab+Vector3(0,-.25,5.54),Vector3(12.,.062,.07),hue,LIGHT)
	for j in range(0,13,1+k%3):
		_box(Vector3(-23.6+j*2.24,(top+20.)*.5,26.18),Vector3(.23,top-20.,.76),STEEL)
	# Chillers, roof intake grilles and a recessed service plenum.
	for j in range(1,3+k%3):
		var unit := Vector3(-26.+j*5.,top+1.53,23.)
		_box(unit,Vector3(4.68,2.72,4.24),stone)
		_box(unit+Vector3(0,0,2.14),Vector3(4.12,2.24,.12),DARK)
		for row in 5:
			_box(unit+Vector3(0,row*.38-.78,2.29),Vector3(4.1,.105,.28),STEEL)

func _shopfront(k: int, hue: Color) -> void:
	var accent: Color = hue if k%3!=0 else PALETTE[(k+2)%5]
	if k in [28,30,31,44,45,47]:
		districts.terminal_front(k,hue)
		return
	# Give each open bay its own interior with a frame in front of the glass.
	for i in 4:
		var x := i*10-15
		var shop := (k*5+i+(k/4)*3)%6
		var depth := 1.65+.46*((i+k)%3)
		_box(Vector3(x,4.36,26.+depth*.5),Vector3(9.92,.36,depth),STEEL)
		_box(Vector3(x,4.17,25.87+depth),Vector3(6.7,.06,.12),WHITE if i%2 else hue,LIGHT)
		_box(Vector3(x+4.9,2.12,26.02),Vector3(.51,4.24,.64),DARK)
		_box(Vector3(x,.16,26.08),Vector3(10,.32,.2),DARK)
		if (k+i)%7==0:
			_box(Vector3(x,2.11,26.09),Vector3(9.55,4.22,.14),STEEL)
			for j in 17:
				_box(Vector3(x,.3+j*.222,26.2),Vector3(9.6,.05,.1),DARK)
		else:
			interiors.place(self,Vector3(x,0,26.06),shop)
			for s in [-1,1]:
				_box(Vector3(x+s*2.39,2.2,26.17),Vector3(.094,4.,.15),DARK)
			# Deep door frames, a kick plate and twin door pulls catch the light.
			for s in [-1,1]:
				_box(Vector3(x+s*1.03,1.66,26.21),Vector3(.074,3.3,.14),STEEL)
				_box(Vector3(x+s*.18,1.26,26.31),Vector3(.037,.82,.078),STEEL)
				for y in [.91,1.61]:
					_box(Vector3(x+s*.18,y,26.17),Vector3(.043,.037,.24),STEEL)
			_box(Vector3(x+1.16,1.32,26.2),Vector3(.185,.39,.21),DARK)
			_box(Vector3(x+1.16,1.44,26.31),Vector3(.126,.032,.02),MINT,LIGHT)
			_box(Vector3(x+1.64,1.72,26.086),Vector3(.92,.39,.049),DARK)
			_box(Vector3(x+1.228,1.72,26.118),Vector3(.044,.312,.019),accent,LIGHT)
			_sign(Vector3(x+1.67,1.72,26.122),"M  /  %02d.%d\n%s"%[k,i+1,"24 H" if shop==3 else "06 – 02"],.106,WHITE*.81,19.)
			_box(Vector3(x,3.32,26.22),Vector3(2.2,.15,.22),DARK)
			_box(Vector3(x,.142,26.21),Vector3(9.68,.22,.21),STEEL)
			_box(Vector3(x,5.55,27.87),Vector3(9.68,1.13,.53),DARK)
			_box(Vector3(x,6.1,28.16),Vector3(8.87,.046,.09),accent,LIGHT)
			_sign(Vector3(x,5.54,28.16),SHOPS[shop],.71,accent if i%2 else WHITE,88.)
		for j in 4:
			_box(Vector3(x,6.65+.19*j,26.14),Vector3(9.4,.09,.28),STEEL)
	if k%4==1:
		_printer(Vector3(-6.48,0,31.43),k)
	elif k%4==3 or k%8==2:
		_charging_bay(k)
	if k%3!=0:
		_exhaust(k,hue)
	_marquees(k,accent)
	# Light poles sit on the pavement, clear of the marked crossings.
	var pole := Vector3(-21,0,31)
	_box(pole+Vector3.UP*3.65,Vector3(.16,7.3,.16),STEEL)
	_box(pole+Vector3.UP*.6,Vector3(.45,1.2,.45),DARK)
	_solid(pole+Vector3.UP*3.65,Vector3(.42,7.3,.42))
	_box(pole+Vector3(0,7.34,1.32),Vector3(.34,.2,3.1),STEEL)
	_box(pole+Vector3(0,7.22,1.88),Vector3(.29,.06,1.7),WHITE,LIGHT)
	_haze(pole+Vector3(0,7.16,1.88),-1,AMBER if k%2 else ICE)
	_box(pole+Vector3(0,4,.1),Vector3(.08,4,.06),accent,LIGHT)
	# Lamps, track cameras and forked overhead supply lines.
	_box(pole+Vector3(.28,5.91,0),Vector3(.7,.13,.25),STEEL)
	_box(pole+Vector3(.55,5.73,0),Vector3(.54,.31,.41),DARK)
	_box(pole+Vector3(.55,5.72,.23),Vector3(.28,.11,.08),ROSE,LIGHT)
	for j in 2:
		_cable(pole+Vector3(0,6.51+j*.22,0),Vector3(-5,7.36,26.35),1.52+.37*j,.043)
	var atm := Vector3(21.86,1.28,26.65)
	_box(atm,Vector3(2.,2.56,1.3),DARK)
	_solid(atm,Vector3(2.,2.56,1.3))
	_screen(atm+Vector3(0,.27,.99),1.42,.88)
	_box(atm+Vector3(0,-.51,.7),Vector3(1.48,.09,.27),accent,LIGHT)
	_box(atm+Vector3(0,-.78,.67),Vector3(.67,.14,.12),STEEL)
	# Passenger shelters alternate with freight lockers along the curb.
	var bay := Vector3(13.6,0,31.9)
	if k%3 == 1:
		_solid(bay+Vector3.UP*1.14,Vector3(4.4,2.28,1.14))
		_box(bay+Vector3.UP*1.14,Vector3(4.4,2.28,1.14),DARK)
		_screen(bay+Vector3(0,1.14,.91),3.12,1.9)
		for i in 6:
			for j in 4:
				var cell := bay+Vector3(i*.7-1.75,j*.51+.33,-.59)
				_box(cell,Vector3(.65,.46,.08),STEEL)
				_box(cell+Vector3(.21,.12,-.05),Vector3(.08,.035,.02),MINT if (i+j)%3 else ROSE,LIGHT)
	else:
		_solid(bay+Vector3.UP*.48,Vector3(4.8,.96,.8))
		for s in [-1,1]:
			var post := bay+Vector3(s*2.52,1.55,-.49)
			_solid(post,Vector3(.19,3.1,.19))
			_box(post,Vector3(.19,3.1,.19),STEEL)
			_box(post+Vector3(0,.35,.1),Vector3(.085,2.22,.04),accent,LIGHT)
		_box(bay+Vector3(0,3.14,0),Vector3(5.55,.18,2.43),STEEL)
		_box(bay+Vector3(0,3.03,1),Vector3(5.3,.07,.07),WHITE,LIGHT)
		_box(bay+Vector3(0,2.64,-.42),Vector3(4.9,.65,.16),DARK)
		_sign(bay+Vector3(0,2.64,-.31),"M  %02d    /    MERIDIAN    •    %02d min"%[k+1,2+k%9],.29,accent,58.)
		for i in 6:
			var seat := bay+Vector3(i*.8-2,0,0)
			_box(seat+Vector3(0,.47,0),Vector3(.76,.14,.71),STEEL)
			_box(seat+Vector3(0,.84,-.32),Vector3(.76,.61,.09),DARK)
			_box(seat+Vector3(0,.24,0),Vector3(.2,.48,.52),DARK)
	# Illuminated bollards and shop blades give each corner a distinct profile.
	for j in 4:
		var stop := Vector3(-16+2*j,0,32.4)
		_box(stop+Vector3.UP*.44,Vector3(.21,.88,.21),STEEL)
		_box(stop+Vector3.UP*.76,Vector3(.22,.085,.22),AMBER,LIGHT)
		_solid(stop+Vector3.UP*.44,Vector3(.21,.88,.21))
	if k%2 == 0 and not _wraps_left(k):
		_box(Vector3(-22,8,27.75),Vector3(.58,6.6,3.8),DARK)
		var shop := frame
		for s in [-1,1]:
			frame = shop*Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(-22,8,27.75))
			_screen(Vector3(0,0,.65),3.12,6.24)
		frame = shop

# Draw the eye along the pavement with two-sided, staggered shop signs.
# Even the low brackets sit above the pedestrians and the charging stations.
func _marquees(k: int, hue: Color) -> void:
	var anchor := frame
	for j in 2:
		# Preserve the line of sight to the eastbound sign from Gate 06.
		if k==47 and j==0:
			continue
		var x := -4.74 if j==0 else 20.48
		var h := 6.54+(k*7+j*3)%4*.51
		var p := Vector3(x,h,30.05)
		var w := 3.46+float((k+j)%3)*.51
		var color := WHITE if (k+j)%3==0 else hue
		for dy in [-1.22,1.22]:
			_box(Vector3(x,h+dy,28.98),Vector3(.2,.14,6.01),STEEL)
		_box(p,Vector3(.36,2.38,w),DARK)
		_box(p+Vector3(0,0,w*.5),Vector3(.4,2.34,.102),color,LIGHT)
		for side in [-1,1]:
			frame = anchor*Transform3D(Basis(Vector3.UP,side*PI/2),p)
			if (k+j)%3==0:
				_screen(Vector3(0,0,.54),w-.12,2.14)
			else:
				var brand: String = ["KAI","KAZE","RELAY","24 H","VANTA","FORGE"][(k*5+2+j*2+(k/4)*3)%6]
				_sign(Vector3(0,.14,.208),brand,.925,color,82.)
				_box(Vector3(0,-.62,.21),Vector3(w*.81,.067,.067),color,LIGHT)
			frame = anchor
		# Cables connect the awnings to the building and frame the open pavement.
		_cable(Vector3(x,h+1.23,31.9),Vector3(x+1.1,h+3.46,26.15),.41,.039)

# Cantilevered maintenance walks, duct banks and exposed coolant lines.
func _service_deck(k: int, hue: Color) -> void:
	var y := 20.8+float(k%3)*2.1
	_box(Vector3(-9,y,25),Vector3(29,.51,5.6),DARK)
	_box(Vector3(-9,y+.94,27.67),Vector3(29,.085,.09),STEEL)
	for j in 10:
		var x := -22.5+j*3.
		_box(Vector3(x,y+.51,27.67),Vector3(.09,.96,.09),STEEL)
		_box(Vector3(x,y-.46,27),Vector3(.37,.45,1.3),STEEL)
		if j%3==0:
			_box(Vector3(x,y-.36,27.84),Vector3(1.7,.1,.065),AMBER,LIGHT)
	for j in 3:
		var pipe := Vector3(2.4+j*.61,15,26.55)
		_box(pipe,Vector3(.38,15,1.1),STEEL if j!=1 else Color(.45,.115,.023))
		for q in 6:
			_box(pipe+Vector3.UP*(q*2.7-6.82),Vector3(.54,.18,1.29),DARK)
	for j in (0 if _wraps_left(k) else 4):
		var mount := Vector3(-19.6,9.3+2.32*j,26.67)
		_box(mount,Vector3(3.38,2.13,1.44),STEEL)
		_box(mount+Vector3(-.66,0,.76),Vector3(1.86,1.86,.13),STEEL,FAN)
		for q in 7:
			_box(mount+Vector3(.96,q*.22-.7,.76),Vector3(1.06,.137,.16),DARK)
		_box(mount+Vector3(1.16,.89,.75),Vector3(.32,.058,.05),hue,LIGHT)
	# Massive square service shafts carry the signage back to the tower.
	if k%3!=0 and not _round_corner(k):
		_box(Vector3(15,26,22),Vector3(13.3,25,8),DARK)
		for s in [-1,1]:
			_box(Vector3(15+s*6.66,26,22),Vector3(.51,26,8.52),STEEL)
			for j in 5:
				_box(Vector3(15+s*6.66,22+j*3,26.3),Vector3(.5,.53,.26),hue,LIGHT)
		_box(Vector3(15,38.52,22),Vector3(15,.56,10),STEEL)
		_sign(Vector3(15,36.3,26.22),"M  /  %02d"%k,2.13,WHITE,185.)
	# Project a tall double-sided campaign into the sightline of the avenue.
	if k%4==1 or k%4==2:
		var anchor := frame
		var blade := Vector3(-9,27+(k%3)*4,29.4)
		_box(blade,Vector3(.86,15.2,7.63),DARK)
		for s in [-1,1]:
			_box(blade+Vector3(0,s*7.61,-4),Vector3(1.24,.39,15.8),STEEL)
			_box(blade+Vector3(0,s*7.66,3.98),Vector3(.92,.24,.14),ROSE,LIGHT)
		for s in [-1,1]:
			frame = anchor*Transform3D(Basis(Vector3.UP,s*PI/2),blade)
			_screen(Vector3(0,0,.8),7.1,14.4)
		frame = anchor
	districts.upper_street(k,hue,y)

# The static housing stays batched. One shared animated mesh contains the
# XY carriage, laser nozzle, feed rollers and the part being printed.
var forge_mesh: ArrayMesh
func _printer(p: Vector3, k: int) -> void:
	_solid(p+Vector3.UP*1.72,Vector3(3.48,3.44,2.04))
	_box(p+Vector3.UP*.43,Vector3(3.48,.86,2.04),DARK)
	_box(p+Vector3.UP*.89,Vector3(3.36,.1,1.97),STEEL)
	_box(p+Vector3.UP*3.23,Vector3(3.55,.61,2.11),DARK)
	_box(p+Vector3.UP*2.915,Vector3(3.2,.049,1.83),ICE,LIGHT)
	for s in [-1,1]:
		for t in [-1,1]:
			var post := p+Vector3(s*1.51,1.86,t*.87)
			_box(post,Vector3(.32,2.31,.29),STEEL)
			_box(post+Vector3(0,0,t*.16),Vector3(.13,1.89,.054),Color(.77,.23,.016))
			_box(post+Vector3(-s*.205,0,0),Vector3(.066,2.31,.082),WHITE,LIGHT)
		_box(p+Vector3(0,.69,s*1.036),Vector3(3.38,.043,.046),AMBER,LIGHT)
		for i in 12:
			_box(p+Vector3(i*.22-1.22,.39,s*1.036),Vector3(.11,.35,.052),STEEL,ALLOY,-.36)
	_sign(p+Vector3(0,3.23,1.075),"FORGE   /   3D PRINT",.293,AMBER,46.)
	if not forge_mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shell := CylinderMesh.new()
		shell.radial_segments = 48
		shell.rings = 46
		shell.height = 1.48
		shell.top_radius = 1.
		shell.bottom_radius = 1.
		shell.cap_top = false
		_forge_piece(st,shell,Vector3.UP*.74,0.)
		var nozzle := CylinderMesh.new()
		nozzle.bottom_radius = .023
		nozzle.top_radius = .103
		nozzle.height = .14
		_forge_piece(st,nozzle,Vector3.UP*.072,.31)
		var motor := BoxMesh.new()
		motor.size = Vector3(.35,.25,.32)
		_forge_piece(st,motor,Vector3.UP*.261,.51)
		motor.size = Vector3(.1,.082,1.69)
		_forge_piece(st,motor,Vector3.UP*.389,.86)
		for side in [-1,1]:
			motor.size = Vector3(2.92,.1,.12)
			_forge_piece(st,motor,Vector3(0,.39,side*.8),1.)
		forge_mesh = st.commit()
		var alloy := ShaderMaterial.new()
		alloy.shader = preload("res://shaders/meridian_forge.gdshader")
		forge_mesh.surface_set_material(0,alloy)
	var machine := MeshInstance3D.new()
	machine.mesh = forge_mesh
	machine.transform = frame*Transform3D(Basis.IDENTITY,p+Vector3.UP*.95)
	machine.set_instance_shader_parameter("phase",k*.133+.51)
	machine.extra_cull_margin = 2.
	machine.visibility_range_end = 72.
	machine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streets.add_child(machine)

func _forge_piece(st: SurfaceTool, mesh: PrimitiveMesh, offset: Vector3, code: float) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(Color(code,0.,0.))
		st.set_normal(normals[index])
		st.add_vertex(vertices[index]+offset)

func _drum(center: Vector3, radius: float, height: float, ink: Color, kind: int) -> void:
	# Opposite facets of the drum share a single solid chord in the block batch.
	var anchor := frame
	for i in 10:
		frame = anchor*Transform3D(Basis(Vector3.UP,PI*i/10.),center)
		_box(Vector3.ZERO,Vector3(2.*radius*tan(PI/20.),height,2.*radius),ink,kind)
	frame = anchor

func _rotunda(base: Vector3, w: float, d: float, h: float, ink: Color) -> void:
	var radius := minf(w,d)*.465
	var core := base+Vector3(0,0,-radius*.82)
	_box(core+Vector3.UP*h*.55,Vector3(radius*.84,h*1.1,radius*.48),STEEL)
	for side in [-1,1]:
		_box(core+Vector3(radius*.32*side,h*.55,-radius*.25),Vector3(.24,h*1.1,.2),ink,LIGHT)
	# Smaller upper storeys create deep terrace shadows below the penthouse.
	for j in 4:
		var deck := base+Vector3.UP*(h*.25*j)
		var r := radius*(1.-.085*j)
		_drum(deck+Vector3.UP*h*.125,r,h*.25,ink,GLASS)
		_drum(deck+Vector3.UP*(h*.25-1.6),r+.65,3.2,DARK,ALLOY)
		_drum(deck+Vector3.UP*(h*.25-.48),r+.78,.16,ink,LIGHT)
	_drum(base+Vector3.UP*(h+2.),radius*.52,4.,STEEL,ALLOY)
	_box(core+Vector3.UP*h*1.1,Vector3(.6,1.2,.6),ROSE,LIGHT)

func _tower(base: Vector3, w: float, d: float, h: float, ink: Color) -> void:
	# Consume the same single seeded mast draw for every skyline parcel.
	if base.y<0. and h>86. and int(h*11.)%4!=0:
		_distant_tower(base,w,d,h,ink,rng.randf_range(6.,33.))
		return
	if base.y>0. and w>=18. and int(h*7.)%3==1:
		_rotunda(base,w,d,h,ink)
		rng.randf_range(6.,33.) # Preserve the mast draw for the next block.
		return
	_box(base+Vector3.UP*h*.5,Vector3(w,h,d),ink,GLASS)
	for s in [-1,1]:
		_box(base+Vector3(s*w*.49,h*.51,0),Vector3(1.,h*1.02,d*.23),STEEL)
		_box(base+Vector3(s*w*.51,h*.6,d*.48),Vector3(.32,h*.8,.52),ink,LIGHT)
	# Vary the roofline without changing the seeded layout of the streets.
	var style := int(h*7.)%4
	var levels := 1+style
	var rise := 2.4 if style!=1 else 6.
	for j in levels:
		var roof := base+Vector3(w*.047*j,h+j*rise,0)
		var span := Vector3(w*(1.-j*.18),rise,d*(1.-j*.14))
		_box(roof+Vector3.UP*rise*.5,span,ink if style==1 else DARK,GLASS if style==1 else ALLOY)
		_box(roof,Vector3(span.x+.48,.24,span.z+.48),ink,LIGHT)
	# Recessed mechanical floors and external braces on the playable blocks.
	if base.y>0.:
		for floor_index in range(1,ceili(h/38.)):
			var belt := base+Vector3.UP*(h*floor_index/ceili(h/38.))
			_box(belt,Vector3(w+.6,3.8,d+.6),DARK)
			for j in 5:
				_box(belt+Vector3.UP*(j*.65-1.3),Vector3(w+1.1,.18,d+1.1),STEEL)
			_box(belt+Vector3.UP*1.82,Vector3(w+.83,.12,d+.83),ink,LIGHT)
		for side in [-1,1]:
			for sign_x in [-1,1]:
				var edge := base+Vector3(sign_x*w*.43,h*.5,side*d*.5)
				_box(edge,Vector3(1.3,h,1.8),STEEL)
				_box(edge+Vector3(0,0,side*.92),Vector3(.19,h*.93,.12),ink,LIGHT)
			if style%2==0:
				for j in 4:
					var rib := Vector3(0,h*(j+.5)/4.,side*(d*.5+.37))
					var run := w*.86
					_box(base+rib,Vector3(.82,Vector2(run,h*.25).length(),.78),STEEL,ALLOY,atan2(run,h*.25)*(-1 if j%2 else 1))
	var mast := base+Vector3(w*.18,h+levels*rise,d*.18)
	var tip := rng.randf_range(6.,33.)
	_box(mast+Vector3.UP*tip*.5,Vector3(.47,tip,.47),STEEL)
	_box(mast+Vector3.UP*tip,Vector3(.68,1.1,.68),ROSE,LIGHT)

# Simple large shapes still read through the haze. All three profiles stay
# inside the existing skyline footprints and use the same district batches.
func _distant_tower(base: Vector3,w: float,d: float,h: float,ink: Color,tip: float) -> void:
	var style := int(h*11.)%4
	var top := base+Vector3.UP*h
	if style==1:
		# Asymmetric sail, with an exposed concrete spine on the tall side.
		for i in 5:
			var wing := h*(.63+i*.0925)
			var foot := base+Vector3(w*(i-2)*.198,0,0)
			_box(foot+Vector3.UP*wing*.5,Vector3(w*.201,wing,d*(1.-i*.11)),ink,GLASS)
			_box(foot+Vector3.UP*wing,Vector3(w*.209,.58,d*(1.-i*.11)),WHITE*.55,LIGHT)
		top.x+=w*.396
		_box(top+Vector3(w*.09,-h*.5,0),Vector3(1.6,h,d*.62),STEEL)
	elif style==2:
		# Split residential stacks with a sky lobby and a suspended crown.
		for s in [-1,1]:
			var foot := base+Vector3(s*w*.318,0,0)
			_box(foot+Vector3.UP*h*.5,Vector3(w*.36,h,d*.78),ink,GLASS)
			_box(foot+Vector3(w*.179*s,h*.5,0),Vector3(.78,h,d*.8),STEEL)
			_box(foot+Vector3(0,h*.5,d*.39),Vector3(.54,h,.6),ink,LIGHT)
		for level in [.46,.73,.975]:
			var deck: Vector3 = base+Vector3.UP*h*level
			_box(deck,Vector3(w,h*.062,d*.88),DARK)
			_box(deck,Vector3(w+.46,h*.025,d*.89),WHITE,GLASS)
	else:
		# Four nested setbacks ending in a narrow illuminated lantern.
		for j in 4:
			var p := base+Vector3.UP*h*j*.25
			var span := Vector3(w*(1.-.172*j),h*.25,d*(1.-.18*j))
			_box(p+Vector3.UP*h*.125,span,ink,GLASS)
			_box(p,Vector3(span.x+1.6,2.4,span.z+1.6),STEEL)
			_box(p+Vector3.UP*1.3,Vector3(span.x+1.7,.32,span.z+1.7),ink,LIGHT)
		_box(top,Vector3(w*.39,tip*.77,d*.35),WHITE,GLASS)
	_box(top+Vector3.UP*tip*.5,Vector3(.66,tip,.66),STEEL)
	_box(top+Vector3.UP*tip,Vector3(.9,1.26,.9),ROSE,LIGHT)

# Bundled lines sag between their attachment points instead of cutting through
# sign panels. The segments share the steel batch with the support trusses.
func _cable(a: Vector3, b: Vector3, sag: float, gauge: float) -> void:
	var start := a
	var mount := frame
	for j in range(1,13):
		var u := j/12.
		var end := a.lerp(b,u)-Vector3.UP*(4.*sag*u*(1.-u))
		var span := end-start
		frame = mount*Transform3D(Basis.looking_at(span),(start+end)*.5)
		_box(Vector3.ZERO,Vector3(gauge,gauge,span.length()+.018),DARK)
		start = end
	frame = mount

func _checkpoint(side: int) -> void:
	# Leave the flight lanes above the centre clear. The reader heads face
	# approaching foot traffic beneath a pair of steel lattice girders.
	frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
	# The gap between the last shelter post and lamp is 17–20 m from mid-block.
	var z := 59.25
	for s in [-1,1]:
		var origin := Vector3(s*8.01,0,z)
		_solid(origin+Vector3.UP*5.,Vector3(.85,10.,1.4))
		_box(origin+Vector3.UP*4.85,Vector3(.85,9.7,1.4),DARK)
		_box(origin+Vector3.UP*1.1,Vector3(1.13,2.2,1.61),STEEL)
		for f in [-1,1]:
			_box(origin+Vector3(0,5.23,f*.735),Vector3(.45,4.76,.11),STEEL)
			_box(origin+Vector3(0,5.23,f*.81),Vector3(.16,4.6,.049),AMBER,LIGHT)
			for j in 4:
				_box(origin+Vector3(0,.39+j*.38,f*.832),Vector3(.67,.14,.065),DARK,ALLOY,.29*s)
		_box(origin+Vector3(-s*1.1,6.91,0),Vector3(3.43,.68,.9),STEEL,ALLOY,s*.72)
		_box(origin+Vector3(s*2.7,9.,0),Vector3(6.,1.48,2.16),DARK)
		_box(origin+Vector3(s*2.7,9.,1.1),Vector3(5.8,.11,.08),ICE,LIGHT)
		for j in 3:
			_box(origin+Vector3(.54*s,3.8+j*.68,0),Vector3(.41,.44,1.37),STEEL)
		for j in 3:
			_cable(Vector3(s*13.9,14.+j*.38,z-10.),origin+Vector3(0,9.8,.34*j),2.6-j*.35,.063+j*.017)
	for y in [7.85,9.56]:
		_box(Vector3(0,y,z),Vector3(16.9,.26,1.78),STEEL)
		_box(Vector3(0,y-.16,z),Vector3(16.85,.13,1.96),DARK)
	for j in 14:
		_box(Vector3(j*1.13-7.35,8.7,z),Vector3(.19,2.03,1.25),STEEL,ALLOY,.59 if j%2 else -.59)
	for s in [-1,1]:
		var x: float = 3.46*s
		_box(Vector3(x,7.24,z),Vector3(2.4,.91,1.),DARK)
		for j in 3:
			_box(Vector3(x-.71+.71*j,7.22,z),Vector3(.41,.38,1.07),ROSE if j==0 else Color(.062,.04,.025),LIGHT)
		_box(Vector3(x,7.94,z),Vector3(2.7,.11,2.12),WHITE,LIGHT)
		_box(Vector3(x,6.71,z),Vector3(.56,.19,.68),STEEL)
		_box(Vector3(x,6.69,z),Vector3(.21,.084,.73),ICE,LIGHT)
	_box(Vector3(0,8.66,z),Vector3(7.5,1.34,2.08),DARK)
	var zones := ["ASTRA  /  BORDER  04","EAST  /  SIGMA  01","PIER  /  CARGO  03","WEST  /  PRISM  02"]
	_sign(Vector3(0,8.66,z+1.052),zones[side],.56,AMBER,105.)
	for j in 4:
		_cable(Vector3(-14.,13.+j*.6,z+9.),Vector3(14.,11.5+j*.48,z+3.),2.9+j*.21,.074)
	_flush()

var vapor_mesh: QuadMesh
func _haze(p: Vector3, k: int, hue: Color, stack := false) -> void:
	if not vapor_mesh:
		vapor_mesh = QuadMesh.new()
		vapor_mesh.size = Vector2(4.5,3.7)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/meridian_mist.gdshader")
		vapor_mesh.material = mat
	var light := k<0
	var plume := MeshInstance3D.new()
	plume.mesh = vapor_mesh
	plume.position = frame*p
	plume.set_instance_shader_parameter("tint",WHITE*.23+hue*.2)
	plume.set_instance_shader_parameter("phase",float(k))
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stack:
		plume.set_instance_shader_parameter("stack",true)
	plume.visibility_range_end = 255. if stack else (92. if light else 65.)
	plume.extra_cull_margin = 18. if stack else 2.
	streets.add_child(plume)

func _exhaust(k: int, hue: Color) -> void:
	var vent := Vector3(-17.96,0,32.72)
	_box(vent+Vector3.UP*.021,Vector3(1.63,.042,1.12),DARK)
	for j in 11:
		_box(vent+Vector3(j*.141-.7,.056,0),Vector3(.073,.035,1.08),STEEL)
	_haze(vent+Vector3.UP*1.85,k,hue)

var coupe: ArrayMesh
var parking_lights: PlaneMesh
func _charging_bay(k: int) -> void:
	# One shared mesh for parked vehicles. The charging lead stays off the footpath.
	var dock := Vector3(-4.,0.,32.12)
	_box(dock+Vector3.UP*1.36,Vector3(.68,2.72,.76),DARK)
	_solid(dock+Vector3.UP*1.36,Vector3(.68,2.72,.76))
	_box(dock+Vector3.UP*2.57,Vector3(.71,.13,.8),MINT,LIGHT)
	for j in 5:
		_box(dock+Vector3(0,1.4+.12*j,.4),Vector3(.38,.063,.05),ICE if j<4 else STEEL,LIGHT)
	if not coupe:
		coupe = preload("res://scripts/region/meridian_car.gd").new().build()
		parking_lights = PlaneMesh.new()
		parking_lights.size = Vector2(16.,5.)
		var wash := ShaderMaterial.new()
		wash.shader = preload("res://shaders/meridian_parking.gdshader")
		parking_lights.material = wash
	var car := MeshInstance3D.new()
	car.mesh = coupe
	car.visibility_range_end = 96.
	var park := Vector3(-1.,0.,34.82)
	car.transform = frame*Transform3D(Basis(Vector3.UP,PI if k%2==0 else 0.),park)
	var paint: Color = [Color("c89d51"),Color("aa3221"),Color("d4d7da"),Color("456e82")][(k/4)%4]
	car.set_instance_shader_parameter("enamel",paint)
	car.layers = 8
	car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streets.add_child(car)
	_solid(park+Vector3.UP*.69,Vector3(5.18,1.38,2.18))
	# Place the plug on the pavement side for either parking direction.
	var socket := park+Vector3(-1.03,.636,-1.074)
	_box(socket,Vector3(.32,.23,.19),DARK)
	_box(socket-Vector3.BACK*.105,Vector3(.24,.065,.044),MINT,LIGHT)
	_cable(dock+Vector3(0,2.03,.43),socket-Vector3.BACK*.12,.72,.083)
	var shadow := MeshInstance3D.new()
	shadow.mesh = parking_lights
	shadow.transform = car.transform.translated(Vector3.UP*.009)
	shadow.visibility_range_end = 57.
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streets.add_child(shadow)
	var anchor := frame
	frame = car.transform*Transform3D(Basis(Vector3.UP,PI/2.),Vector3(2.54,.487,0))
	_sign(Vector3.ZERO,"MD  •  %04d"%(2103+k*53),.086,WHITE,19.)
	frame = anchor
	for j in [-1,1]:
		_box(park+Vector3(0,.012,j*1.33),Vector3(6.6,.023,.064),STEEL)
		for end in [-1,1]:
			_box(park+Vector3(end*2.99,.026,j*1.33),Vector3(.61,.019,.036),AMBER,LIGHT)

func _skyline() -> void:
	# Mid-rise terraces below the lift and on either side of the tunnel.
	for s in [-1,1]:
		for i in 7:
			for j in range(-3,4):
				if j==0 or (i<2 and j in [-1,-2]) or (s>0 and i in [3,4,5] and absi(j)==1):
					continue
				var h := rng.randf_range(24.,117.)
				if s<0:
					h = rng.randf_range(16.,44.)
				_tower(Vector3(s*(194+i*52),-35,j*54),39,36,h,PALETTE[(i+absi(j))%5])
	_flush()
	for i in 4:
		_tower(Vector3(-264-44*i,-56,0),35,43,72.,ICE)
	_flush()
	# Leave clear flight corridors at the rail line and both playable extensions.
	for x in range(-9,10):
		for z in range(-9,10):
			if absi(z)<4 or (z == 4 and absi(x)<2):
				continue
			var h := rng.randf_range(60.,285.)
			_tower(Vector3(x*57+rng.randf_range(-6.,6.),-45,z*57),rng.randf_range(22,44),38,h,PALETTE[rng.randi_range(0,4)])
		_flush()
	# Railings frame the view down to the lower levels of the city.
	for side in 4:
		frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
		var gap: float = [32.,18.,0.,2.8][side]
		for s in [-1,1]:
			var rail := Vector3(s*(160+gap)*.5,0,159.78)
			_solid(rail+Vector3.UP*1.55,Vector3(160-gap,3.1,.42))
			_box(rail-Vector3.UP*7,Vector3(160-gap,15,.43),DARK)
			_box(rail+Vector3.UP*1.26,Vector3(160-gap,.13,.29),STEEL)
			_box(rail+Vector3.UP*1.17,Vector3(160-gap,.045,.24),ICE,LIGHT)
			for i in range(int(gap)+1,160,3):
				_box(Vector3(s*i,.81,159.78),Vector3(.13,.88,.17),STEEL)
	_flush()

func _terminals() -> void:
	# South terminal. E at the airlock boards the existing Astra concourse.
	frame = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,160))
	_box(Vector3(0,6,-14),Vector3(64,12,28),ICE,GLASS)
	_solid(Vector3(0,6,-14),Vector3(64,12,28),true)
	_box(Vector3(0,12,-10),Vector3(68,1.4,32),STEEL)
	_box(Vector3(0,11.4,6),Vector3(68,.24,.21),ICE,LIGHT)
	_box(Vector3(0,4.2,.22),Vector3(14,8.4,.46),DARK)
	_sign(Vector3(0,9.52,.62),"A S T R A    /    SPACEPORT",1.58,WHITE,220.)
	_sign(Vector3(0,5.84,.63),"[ E ]    •    DEPARTURES",.75,ICE)
	for s in [-1,1]:
		_box(Vector3(s*1.3,2,.56),Vector3(2.57,4,.3),STEEL)
		_box(Vector3(s*.14,2,.75),Vector3(.06,3.9,.13),ICE,LIGHT)
		_screen(Vector3(s*18,5.46,.46),13.,7.94)
		_box(Vector3(19*s,22,-16),Vector3(14,22,18),AMBER,GLASS)
		var radar := preload("res://assets/models/astra/radar.glb").instantiate() as Node3D
		streets.add_child(radar)
		radar.position = frame * Vector3(19*s,35,-16)
		orbits.append(radar)
	for side in [-1,1]:
		frame = Transform3D(Basis(Vector3.UP,-side*PI/2),Vector3(side*160,0,0))
		var ink := ICE if side==1 else ROSE
		var h := 23. if side==1 else 8.
		_box(Vector3(0,h,1),Vector3(31,2.7,.73),DARK)
		_sign(Vector3(0,h,1.42),"Σ    CELESTIAL TOWER" if side==1 else "PRISM   /   GEOMETRY LIFT",1.56,ink,260.)
		for s in [-1,1]:
			_box(Vector3(s*14.8,h*.5,1),Vector3(1.,h,.73),STEEL)
			_box(Vector3(s*14.8,h*.5,1.42),Vector3(.22,h,.12),ink,LIGHT)
			_solid(Vector3(s*14.8,h*.5,1),Vector3(1.,h,.73))
	# Direction boards can be read on foot from either approach.
	for side in 4:
		frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
		var words: String = ["←   PRISM LIFT         •         Σ TOWER   →","←   ASTRA         •         NORTH PIER   →","←   Σ TOWER         •         PRISM LIFT   →","←   NORTH PIER         •         ASTRA   →"][side]
		_box(Vector3(0,6.45,12),Vector3(19,1.62,.35),DARK)
		_sign(Vector3(0,6.45,12.21),words,.75,WHITE,145.)
		for s in [-1,1]:
			_box(Vector3(s*9.24,3.19,12),Vector3(.27,6.38,.36),STEEL)
			_solid(Vector3(s*9.24,3.19,12),Vector3(.27,6.38,.36))
			_box(Vector3(s*9.24,4,12.2),Vector3(.14,5.8,.04),AMBER,LIGHT)
	frame = Transform3D.IDENTITY
	# Split the arrival board so the player can see up the full avenue.
	for s in [-1,1]:
		_box(Vector3(s*10.4,8.39,112),Vector3(7.46,2.38,1.1),DARK)
		_box(Vector3(s*10.4,9.59,112.56),Vector3(7.46,.061,.08),ICE,LIGHT)
		_box(Vector3(s*10.4,7.2,112.56),Vector3(7.46,.047,.08),AMBER,LIGHT)
		_box(Vector3(s*7.,8.42,112.6),Vector3(.09,1.92,.1),WHITE,LIGHT)
	_sign(Vector3(-9.57,8.72,112.64),"W E S T",.78,ROSE)
	_sign(Vector3(-9.57,7.62,112.64),"PRISM LIFT",.7,WHITE)
	_sign(Vector3(9.57,8.72,112.64),"E A S T",.78,AMBER)
	_sign(Vector3(9.57,7.62,112.64),"Σ TOWER",.7,WHITE)
	_sign(Vector3(-9.1,14.95,133.12),"M E R I D I A N",.78,WHITE,105.)
	_sign(Vector3(-9.1,14.06,133.12),"↑   CENTRAL CROSSING   /   132 m",.41,ICE,105.)
	_box(Vector3(-9.1,14.61,132.89),Vector3(7.26,1.94,.39),DARK)
	# A kinetic longitude globe hangs above the central intersection.
	for i in 5:
		var loop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.outer_radius = 6.+i*.72
		ring.inner_radius = ring.outer_radius-.16
		ring.rings = 80
		ring.ring_segments = 8
		loop.mesh = ring
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = STEEL
		glow.emission_enabled = true
		glow.emission = AMBER if i==2 else ICE*.16
		loop.material_override = glow
		loop.position.y = 21
		loop.layers = 8
		loop.rotation.z = .47*i
		streets.add_child(loop)
		orbits.append(loop)
	_flush()

func _pier() -> void:
	# The north overlook faces a cargo pad below street level. Its pilot
	# lights switch from green to red as the shuttle takes off.
	_box(Vector3(0,-5,-182),Vector3(37,3,36),STEEL)
	_box(Vector3(0,-19,-182),Vector3(25,27,26),ICE,GLASS)
	for s in [-1,1]:
		_box(Vector3(s*18,-3.42,-182),Vector3(.32,.13,35),AMBER,LIGHT)
		_box(Vector3(s*10,3,-159),Vector3(.56,6,.56),STEEL)
		_solid(Vector3(s*10,3,-159),Vector3(.56,6,.56))
		_box(Vector3(s*10,3,-158.69),Vector3(.18,5,.06),AMBER,LIGHT)
	_box(Vector3(0,6,-159),Vector3(21,1.63,.65),DARK)
	_sign(Vector3(0,6,-158.6),"NORTH PIER    /    AX  143    •    CARGO",.78,AMBER,150.)
	var disc := PlaneMesh.new()
	disc.size = Vector2(32,32)
	pad.mesh = disc
	var landing := ShaderMaterial.new()
	landing.shader = preload("res://shaders/astra_pad.gdshader")
	pad.material_override = landing
	pad.position = Vector3(0,-3.46,-182)
	streets.add_child(pad)
	ferry = preload("res://assets/models/astra/orbiter0.glb").instantiate()
	streets.add_child(ferry)
	ferry.rotation.y = .61
	player.get_node("Spaceport")._finish(ferry,true)
	_flush()

func _transit() -> void:
	# The elevated express runs east-west over North Pier Avenue.
	_box(Vector3(0,16,-80),Vector3(400,1.65,5),STEEL)
	for s in [-1,1]:
		_box(Vector3(0,15.8,-80+s*2.54),Vector3(400,.14,.12),AMBER,LIGHT)
		# Offset the east support from the through route at x=120.
		for x in [-120,-40,40,125]:
			var foot := Vector3(x,0,-80+s*8)
			_box(foot+Vector3.UP*6,Vector3(1.6,12,1.5),STEEL)
			_solid(foot+Vector3.UP*6,Vector3(1.6,12,1.5))
			_box(foot+Vector3(0,13.4,-s*3.1),Vector3(1.55,4.,7.8),DARK)
			_box(foot+Vector3(0,6,.76),Vector3(.21,10,.06),AMBER,LIGHT)
	train = preload("res://assets/models/astra/express.glb").instantiate()
	streets.add_child(train)
	train.position = Vector3(0,16.86,-80)
	for s in [-1,1]:
		_tower(Vector3(s*218,-42,-80),36.,42.,149.,AMBER)

# Twin elevated passenger galleries curve around the corner buildings.
# The centre lanes and the express at z=-80 stay clear underneath and beside them.
func _arcade_line() -> void:
	for side in [0,1]:
		var anchor := Transform3D(Basis(Vector3.UP,PI*side),Vector3.ZERO)
		var path := PackedVector3Array()
		for i in 12:
			path.append(Vector3(-7.,16.9,164.-i*4.))
		for i in 29:
			var a := PI*.5*i/28.
			path.append(Vector3(-36.+29.*cos(a),16.9,116.-29.*sin(a)))
		for i in range(1,32):
			path.append(Vector3(-36.-i*4.,16.9,87.))
		for i in path.size()-1:
			var a := path[i]
			var b := path[i+1]
			var span := a.distance_to(b)
			frame = anchor*Transform3D(Basis.looking_at(b-a),(a+b)*.5)
			_box(Vector3.ZERO,Vector3(5.36,2.51,span+.16),WHITE,GLASS)
			_box(Vector3(0,-1.06,0),Vector3(5.69,.99,span+.17),STEEL)
			_box(Vector3(0,1.23,0),Vector3(5.58,.29,span+.16),DARK)
			_box(Vector3(0,-1.57,0),Vector3(4.42,.13,span+.14),DARK)
			for s in [-1,1]:
				_box(Vector3(2.87*s,-.79,0),Vector3(.071,.081,span+.16),WHITE*.61,LIGHT)
				_box(Vector3(2.67*s,.33,0),Vector3(.16,1.92,.13),STEEL)
				_box(Vector3(1.94*s,-1.66,0),Vector3(.073,.064,span*.7),AMBER if i%6==0 else WHITE,LIGHT)
			if i%6==2 and (i<13 or i>38) and i!=50:
				_box(Vector3(-4.2,-1.74,0),Vector3(6.75,.47,1.2),STEEL)
				# The gallery crosses open loading aprons and the hotel lawn.
				# Carry the free ends on raked piers outside the traffic lanes.
				if i>50 or (side==1 and i<13):
					var foot := Vector3(-5.3,-16.9,0)
					districts.gallery_pier(foot,side)
		# Cap both runs in enclosed station housings.
		for end in [path[0],path[-1]]:
			frame = anchor*Transform3D(Basis.IDENTITY,end)
			_box(Vector3.ZERO,Vector3(7.81,4.14,8.),DARK)
			_box(Vector3.UP*1.1,Vector3(8.06,.163,8.17),ICE,LIGHT)
		_flush()

func _projections() -> void:
	# Edge-lit glass adverts face both directions along the avenues.
	var panel := QuadMesh.new()
	panel.size = Vector2(6.76,4.23)
	var projection := ShaderMaterial.new()
	projection.shader = preload("res://shaders/meridian_projection.gdshader")
	projection.set_shader_parameter("displays",preload("res://assets/meridian_ads.png"))
	panel.material = projection
	for side in 4:
		frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
		for i in 3:
			# The open garden and cargo yards have no walls to mount to.
			if side in [2,3] and i<2:
				continue
			var p := Vector3(9.71,12.71+3.6*(i%2),[135.,92.,37.][i])
			if side%2==1 and i==1:
				p.y=19.
			var ad := MeshInstance3D.new()
			ad.mesh = panel
			ad.transform = frame*Transform3D(Basis.IDENTITY,p)
			ad.set_instance_shader_parameter("channel",float((i+side+1)%4))
			ad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ad.visibility_range_end = 140.
			streets.add_child(ad)
			_box(p+Vector3(.88,-2.27,0),Vector3(8.76,.29,.45),DARK)
			_box(p+Vector3(0,-2.12,0),Vector3(6.77,.062,.28),ICE,LIGHT)
			for j in 3:
				_box(p+Vector3(j*.26-3.,-2.27,0),Vector3(.13,.078,.49),WHITE,LIGHT)
	_flush()

func _sidewalks() -> void:
	var port = player.get_node("Spaceport")
	foot_shadow = port._contact(streets,Vector3.ZERO,Vector2(1.7,1.2))
	for side in [-1,1]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ff9264") if side<0 else Color("63ccff")
		lamp.omni_range = 12.
		lamp.light_energy = 9.2
		lamp.omni_attenuation = .63
		streets.add_child(lamp)
		spill.append(lamp)
	# Only animate the nearest walkers. Position is a function of city time,
	# so distant pedestrians can continue their circuit without a skeleton.
	for i in 12:
		var walker: Node3D = port.passenger(streets,Vector3(i*1.4,0,i),0,false,true)
		crowd.append(walker)
	for x in 4:
		for z in 4:
			for i in 12:
				routes.append(Vector3(x*80-120,i*19.5+rng.randf_range(0.,13.),z*80-120))

func _pedestrians(p: Vector3) -> void:
	foot_shadow.position = Vector3(p.x,.012,p.z)
	foot_shadow.visible = p.y < .28
	for i in 2:
		spill[i].position = p+Vector3(5*i-2.5,2.8,2.-i*4.)
		spill[i].visible = absf(p.x)<160. and p.y<3.
	# Keep each costume assigned to the same route until it leaves the area.
	var nearby := {}
	districts.promenade_walkers(nearby,p,time)
	# Loop across all four zebra crossings. Reuse the same twelve walkers
	# so a busy junction doesn't require any more animated skeletons.
	for x in [-80,0,80]:
		for z in [-80,0,80]:
			var centre := Vector3(x,0,z)
			if centre.distance_squared_to(p)>2401.:
				continue
			for j in 6:
				var dir := 1. if j%2 else -1.
				var edge := 8.5+dir*.39
				var t := fposmod(time*1.34*dir+j*11.83+x*.22-z*.13,edge*8.)
				var yaw := floorf(t/(2.*edge))*PI/2.
				var pos := centre+Basis(Vector3.UP,yaw)*Vector3(fmod(t,edge*2.)-edge,0,edge)
				if pos.distance_squared_to(p)<1296.:
					nearby[Vector3(x,j,z)] = Transform3D(Basis(Vector3.UP,yaw+dir*PI/2.),pos)
	for route in routes:
		if absf(route.x-p.x)>81. or absf(route.z-p.z)>81.:
			continue
		var direction := 1. if int(route.y/19.5)%2 else -1.
		var edge := 29.5+direction*.52
		var t := fposmod(time*1.38*direction+route.y,edge*8.)
		var yaw := floorf(t/(2.*edge))*PI/2.
		var pos := Vector3(route.x,0,route.z)+Basis(Vector3.UP,yaw)*Vector3(fmod(t,edge*2.)-edge,0,edge)
		if pos.distance_squared_to(p)>1296.:
			continue
		nearby[route] = Transform3D(Basis(Vector3.UP,yaw+direction*PI/2.),pos)
	for route in walkers.keys():
		if not nearby.has(route):
			crowd.append(walkers[route])
			walkers.erase(route)
	for route in nearby:
		if not walkers.has(route):
			if crowd.is_empty():
				continue
			walkers[route] = crowd.pop_back()
		var walker: Node3D = walkers[route]
		walker.visible = true
		walker.transform = nearby[route].scaled_local(walker.scale)
	for walker in crowd:
		walker.visible = false

# Build one flared scanning volume and its projected footprint. Scaling only
# its height keeps the sweep on the pavement while the aircraft banks.
func _scanner() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ONE)
	for i in 24:
		for q in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
			var u: float = (i+q.x)/24.
			var r := lerpf(.046,1.04,q.y)
			st.set_uv(Vector2(u,q.y))
			st.add_vertex(Vector3(r*cos(u*TAU),1.-q.y,r*sin(u*TAU)))
	st.set_uv2(Vector2.ZERO)
	for q in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
		st.set_uv(q)
		st.add_vertex(Vector3(q.x-.5,0,q.y-.5)*2.7)
	var surface := st.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/meridian_scan.gdshader")
	surface.surface_set_material(0,material)
	return surface

func _traffic() -> void:
	# Two shared airframes, with fleet liveries selected per vehicle.
	var airframe := preload("res://scripts/region/meridian_car.gd").new().build(true)
	var shuttle := preload("res://scripts/region/meridian_car.gd").new().build(true,true)
	for i in 36:
		var car := MeshInstance3D.new()
		car.mesh = shuttle if (i/6+i)%3==0 else airframe
		car.visibility_range_end = 165.
		car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.layers = 8 if (i%6)/2!=1 else 1
		car.set_instance_shader_parameter("enamel",[Color("c38b44"),Color("315569"),Color("c9cdd5"),Color("882529"),Color("524960")][i%5])
		streets.add_child(car)
		taxis.append(car)
		var heading := PI if i%2 else 0.
		car.rotation.y = heading + (PI/2 if i>=18 else 0.)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/scout.gdshader")
	paint.set_shader_parameter("street_patrol",true)
	var scan_mesh := _scanner()
	for i in 12:
		var drone := preload("res://assets/models/sigma_scout.glb").instantiate() as Node3D
		drone.get_node("Scout").material_override = paint
		drone.get_node("Scout").layers = 8
		drone.get_node("Scout").visibility_range_end = 80.
		drone.scale *= 1.24 if i%2 else 1.46
		streets.add_child(drone)
		scouts.append(drone)
		var beam := MeshInstance3D.new()
		beam.mesh = scan_mesh
		beam.visibility_range_end = 48.
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.set_instance_shader_parameter("hue",ICE if i%2==0 else AMBER)
		beam.set_instance_shader_parameter("phase",float(i))
		streets.add_child(beam)
		scans.append(beam)
	_process(0.)

func _process(delta: float) -> void:
	var p: Vector3 = player.global_position
	var cam: Camera3D = player.camera
	if absf(p.x)<160. and absf(p.z)<=160. and not cam.environment:
		cam.environment = street_night
	elif (absf(p.x)>=160. or absf(p.z)>160.) and cam.environment==street_night:
		cam.environment = null
	# The tower and spaceport enclose the player. Keep their render passes small.
	streets.visible = p.x < 350.
	mirror.set_process(streets.visible and absf(p.x) < 161.)
	if not streets.visible:
		return
	if cam.environment == street_night:
		districts.light_street(p,street_night,spill)
	time += delta
	_pedestrians(p)
	var phase := fmod(.32+time/42.,1.)
	var climb := smoothstep(.12,.5,absf(phase-.5))
	ferry.position = Vector3(0,-3.5+climb*126.,-182.)
	pad.set_instance_shader_parameter("altitude",climb*126.)
	pad.set_instance_shader_parameter("departure",1. if phase>.5 else 0.)
	for i in orbits.size():
		orbits[i].rotate_y(delta*(.24+i*.085))
	train.position.x = fmod(time*21.+180.,432.)-216.
	for i in taxis.size():
		var s := 1. if i%2 else -1.
		var lane := (i%6)/2-1
		var distance := s*(fmod(time*(17.+lane*2)+i*93.,364.)-182.)
		# Pull the descending taxis inside the curved gallery's inner edge.
		var offset := lane*80+s*(2.18 if i>=18 and lane==0 else 3.4)
		# Separate crossing lanes vertically and trim the nose as lift changes.
		var bob := time*1.24+i*2.41
		var h := (8.5+s*.48 if lane!=0 else 41.+s*.48)+.14*sin(bob)
		# Approach the central plaza above the kinetic rings, then descend
		# between the billboards beyond the junction.
		if i>=18 and lane==0:
			h -= 31.*smoothstep(24.,116.,absf(distance))
		taxis[i].rotation.z = -.012*cos(bob)
		taxis[i].position = Vector3(distance,h,offset) if i<18 else Vector3(offset,h+3.1,-distance)
	for i in scouts.size():
		var t := time*.38+i*2.39
		var home := Vector3((i%3-1)*80,4.6,(i/3)*80-120)
		scouts[i].position = home+Vector3(5.1*cos(t),sin(t*1.73)*.62,13.*sin(t))
		# Bank more sharply at the narrow ends of the elliptical patrol.
		var bank := .07+.32*sin(t)*sin(t)
		scouts[i].rotation = Vector3(.1*cos(t*1.73)-.09,atan2(5.1*sin(t),-13.*cos(t)),bank)
		var lens := scouts[i].transform*Vector3(0,-.183,-.343)
		scans[i].position = Vector3(lens.x,.017,lens.z)
		scans[i].scale.y = lens.y-.017
