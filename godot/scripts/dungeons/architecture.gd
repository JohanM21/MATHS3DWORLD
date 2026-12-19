extends Node3D
# All plans use local +Z into the dungeon. One batch per primitive per
# architectural section keeps the detail cheap and allows frustum culling.
const Area := preload("res://scripts/math/math_area.gd")
const FloatProp := preload("res://scripts/region/floater.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("efad49")
const INK := Color("221b38")
const PEARL := Color("fff0d6")
const FIRE := Color("ff9c42")
enum {STONE, WALL, TILE, METAL, LIGHT, WATER, GLASS, PLANET, VELVET}
enum {BOX, DRUM, TIP, ORB, RING, PYRAMID, GLYPHS}
var marble := Color("b4a1bf")
var dark := Color("332e52")
var gem := Color("bd59ff")
var width := 10.
var rooms := {}
var field: Node
var generator: Script
var body: StaticBody3D
var frame := Transform3D.IDENTITY
var batches := {}
var meshes := []
var rng := RandomNumberGenerator.new()

func build(math_field: Node):
	field = math_field
	rng.seed = 7346
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/dungeon_inlay.gdshader")
	var ring := TorusMesh.new()
	ring.inner_radius = .96
	ring.outer_radius = 1.04
	ring.rings = 48
	ring.ring_segments = 6
	var orb := SphereMesh.new()
	orb.radial_segments = 16
	orb.rings = 8
	meshes = [BoxMesh.new(), CylinderMesh.new(), CylinderMesh.new(), orb, ring, CylinderMesh.new(), BoxMesh.new()]
	for m in meshes:
		m.material = mat
	for i in [DRUM,TIP,PYRAMID]:
		meshes[i].height = 1.
		meshes[i].radial_segments = 4 if i == PYRAMID else 16
		if i != DRUM:
			meshes[i].top_radius = 0.
	plan()
	for title in rooms:
		var r: Dictionary = rooms[title]
		begin(title,r.at)
		box(-UP,Vector3(2*r.h,2,2*r.h),marble,TILE,true)
		box(-UP*1.65,Vector3(2*r.h+.45,.22,2*r.h+.45),GOLD,METAL)
		for dir in [Z,X,-Z,-X]:
			frame = Transform3D(Basis(UP,atan2(dir.x,dir.z)),dir*r.h)
			border(r.h,r.exits.get(dir,0.))
			if dir in r.exits:
				# Inlaid chevrons point along the route from the entrance,
				# including at the far end of each bridge.
				var sign_z := -1. if dir in r.incoming else 1.
				for i in 3:
					for s: int in [-1,1]:
						var p := Vector3(s*.54,.073,-2.8+sign_z*(i-1)*.84)
						box(p,Vector3(1.34,.019,.13),GOLD if i!=1 else gem,METAL if i!=1 else LIGHT,false,Basis(UP,sign_z*s*.56))
		frame = Transform3D.IDENTITY
		decorate(title,r.h)
		finish()

func plan(): pass
func decorate(_title: String,_h: float): pass
func border(_h: float,_gap: float): pass
func passage(_length: float,_rise: float,_span: float): pass

func room(title: String,x: float,y: float,z: float,half_size: float):
	rooms[title] = {"at":Vector3(x,y,z),"h":half_size,"exits":{},"incoming":[]}

# Links cut both doors and lay the floor between them from the same endpoints.
func link(a: String,b: String,span := width):
	var ra: Dictionary = rooms[a]
	var rb: Dictionary = rooms[b]
	var delta: Vector3 = rb.at-ra.at
	assert((delta.x == 0) != (delta.z == 0))
	var dir := Vector3(delta.x,0,delta.z).normalized()
	ra.exits[dir] = span
	rb.exits[-dir] = span
	rb.incoming.append(-dir)
	bridge(a+" to "+b,ra.at+dir*ra.h,rb.at-dir*rb.h,span)

func entry(title: String,span: float):
	var r: Dictionary = rooms[title]
	r.exits[-Z] = span
	r.incoming.append(-Z)
	bridge("Approach",Vector3.ZERO,r.at-Z*r.h,span)

func bridge(title: String,a: Vector3,b: Vector3,span: float):
	var d := b-a
	var length := Vector2(d.x,d.z).length()
	begin(title,a,atan2(d.x,d.z))
	# Smooth collision follows the nosings. Keep the exposed sides guarded,
	# including the small wedges between consecutive treads.
	var slope := Basis(X,-atan2(d.y,length))
	var mid := Vector3(0,d.y,length)*.5
	if d.y == 0:
		box(mid-UP*.68,Vector3(span,1.36,length),marble,TILE,true)
	else:
		body.add_to_group("stairs")
		var n := roundi(absf(d.y)/.2)
		for i in n:
			var p := Vector3(0,d.y*(i+.5)/n,length*(i+.5)/n)
			box(p-UP*.68,Vector3(span,1.36,length/n+.005),marble,TILE)
			box(p+UP*.012,Vector3(span,.024,.065),GOLD,METAL)
		# Overlap both landings by a few centimetres so edge rays cannot
		# slip through a floating-point gap far from the origin.
		block(mid-slope.y*.5,Vector3(span,1,d.length()+.1),slope)
	for s: int in [-1,1]:
		var edge := mid+X*s*(span*.5-.18)
		block(edge+UP,Vector3(.38,2.6,d.length()+.04),slope)
		for band in [[.08,.46,dark],[1.12,.16,marble],[1.23,.055,GOLD],[-.83,.14,GOLD]]:
			box(edge+UP*band[0],Vector3(.49,band[1],d.length()),band[2],METAL if band[2]==GOLD else STONE,false,slope)
		var count := ceili(length/1.35)
		for i in count:
			var p := edge+mid*(2.*(i+.5)/count-1.)
			drum(p,.27,1.2,marble)
			drum(p+UP*.57,.32,.11,GOLD,METAL)
	passage(length,d.y,span)
	finish()

func begin(title: String,at: Vector3,yaw := 0.):
	body = StaticBody3D.new()
	body.name = title
	body.position = at
	body.rotation.y = yaw
	add_child(body)
	frame = Transform3D.IDENTITY

func finish():
	var center := transform*body.position
	for k in batches:
		var items: Array = batches[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[k]
		mm.instance_count = items.size()
		for i in items.size():
			var item: Array = items[i]
			mm.set_instance_transform(i,item[0])
			mm.set_instance_color(i,item[1])
			mm.set_instance_custom_data(i,Color(item[2],center.y,center.x,center.z))
		var group := MultiMeshInstance3D.new()
		group.multimesh = mm
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.visibility_range_end = 330.
		group.visibility_range_end_margin = 25.
		body.add_child(group)
	batches.clear()

func piece(k: int,p: Vector3,size: Vector3,c: Color,style := STONE,b := Basis.IDENTITY):
	if not batches.has(k):
		batches[k] = []
	batches[k].append([frame*Transform3D(b.scaled_local(size),p),c.srgb_to_linear(),style])

func block(p: Vector3,size: Vector3,b := Basis.IDENTITY):
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	col.transform = frame*Transform3D(b,p)
	body.add_child(col)

func box(p: Vector3,size: Vector3,c: Color,style := STONE,solid := false,b := Basis.IDENTITY):
	piece(BOX,p,size,c,style,b)
	if solid:
		block(p,size,b)

func drum(foot: Vector3,diameter: float,h: float,c: Color,style := STONE):
	piece(DRUM,foot+UP*h*.5,Vector3(diameter,h,diameter),c,style)

func ring(p: Vector3,r: float,c := GOLD,b := Basis.IDENTITY,style := METAL):
	# Flush floor mosaics, full round tubing overhead.
	piece(RING,p,Vector3(r,.45 if p.y>=0 and p.y<.1 else r,r),c,style,b)

func rod(a: Vector3,b: Vector3,w: float,c := GOLD,style := METAL):
	var v := b-a
	piece(DRUM,(a+b)*.5,Vector3(w,v.length(),w),c,style,Basis(Quaternion(UP,v.normalized())))

func halo(p: Vector3,r: float,c: Color):
	var lamp := OmniLight3D.new()
	lamp.light_color = c
	lamp.light_energy = 3.
	lamp.omni_range = r
	lamp.omni_attenuation = .78
	lamp.position = frame*p
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 48.
	lamp.distance_fade_length = 22.
	body.add_child(lamp)

func prop(asset: String,p: Vector3,scale_factor: float,yaw := 0.,spin := 0.) -> Node3D:
	var model: Node3D = load("res://assets/models/castle/"+asset+".glb").instantiate()
	model.transform = frame*Transform3D(Basis(UP,yaw).scaled(Vector3.ONE*scale_factor),p)
	if spin != 0.:
		model.set_script(FloatProp)
		model.spin_speed = spin
	body.add_child(model)
	return model

func cards(x: float,z: float,w: float,d: float,count := 2):
	# These markers are registered before MathField enters the tree.
	var area := Area.new()
	area.name = "Study"
	area.position = Vector3(x,0,z)
	area.size = Vector2(w,d)
	area.problem_count = count
	area.generator_script = generator
	body.add_child(area,true)
	field.extra_areas.append(NodePath("../"+String(name)+"/"+String(body.name)+"/"+String(area.name)))

# All borders face local +Z. Split them only where the route actually continues.
func railing(h: float,gap: float,height: float):
	for s: int in [-1,1]:
		var length := h-gap*.5
		var p := X*s*(h-length*.5)
		block(p+UP*maxf(1.25,height*.5),Vector3(length,maxf(2.5,height),.6))
		box(p+UP*height*.5,Vector3(length,height,.62),dark,WALL)
		for y in [.18,height-.08]:
			box(p+UP*y,Vector3(length,.16,.82),GOLD,METAL)
		if height < 2:
			var n := ceili(length/4.)
			for i in n:
				var at := p+X*((i+.5)/n-.5)*length
				box(at+UP*.7,Vector3(.75,1.4,.75),marble)
				box(at+UP*1.44,Vector3(.87,.1,.87),GOLD,METAL)

func polar(angle: float,r: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))*r

func dial(p: Vector3,r: float,c: Color):
	for radius in [.52,.83,1.]:
		ring(p,r*radius,c if radius == .83 else GOLD,Basis.IDENTITY,LIGHT if radius == .83 else METAL)
	for i in 48:
		var a := i*TAU/48
		box(p+polar(a,r*.92),Vector3(.085,.045,r*(.27 if i%4==0 else .09)),GOLD,METAL,false,Basis(UP,a))
