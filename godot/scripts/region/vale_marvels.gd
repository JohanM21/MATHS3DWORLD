extends Node3D
## One colossal sight per outer realm, so every horizon has its own legend.
## Meshes: generate_vale_marvels.py. Each builder below is independent: comment out
## its line in _ready to remove that sight. Captions live in vale_wonders.gd SIGHTS.

const LIBRARY := preload("res://assets/models/vale/marvels.glb")
const ASTROLABE := Vector2(-2075,-2270)
const GATE := Vector2(0,-3075)
const PENROSE := Vector2(-2420,1655)
# Spine of the dragon, head to tail: x, z, height of the bones above the slope.
# The first point is where the chin rests on the ground.
const SPINE := [Vector3(2566,-1930,0),Vector3(2588,-2070,48),Vector3(2636,-2136,50),
	Vector3(2715,-2182,50),Vector3(2796,-2250,46),Vector3(2842,-2340,30),
	Vector3(2838,-2438,18),Vector3(2806,-2520,12),Vector3(2801,-2610,8),
	Vector3(2752,-2694,6),Vector3(2672,-2734,4)]
# The petals sweep over the arrival road, twice round the spire, then away.
const PETALS := [Vector3(620,330,3420),Vector3(330,190,3170),Vector3(120,112,2985),
	Vector3(-55,104,2860),Vector3(-158,140,2735),Vector3(-70,182,2600),Vector3(98,206,2632),
	Vector3(112,232,2765),Vector3(-34,262,2806),Vector3(-118,302,2690),Vector3(10,352,2585),
	Vector3(210,420,2440),Vector3(520,520,2210),Vector3(900,610,1930)]

@onready var vale = get_parent()
var meshes := {}
var rng := RandomNumberGenerator.new()
var emblem: Node3D
var emblem_y := 0.

func _ready():
	rng.seed = 5150
	var library := LIBRARY.instantiate()
	for node in library.find_children("*","MeshInstance3D",true,false):
		meshes[String(node.name)] = node.mesh
	library.free()
	_astrolabe()
	_gate()
	_dragon()
	_lotuses()
	_petal_river()
	_penrose()

## Extra wild plants for vale_realms.gd (call before the first cells are planned).
func groves() -> Dictionary:
	var skin := finish(.09,0.,1.)
	for kind in ["Shroom","Shroom2"]:
		meshes[kind].surface_set_material(0,skin)
	return {"Shroom":meshes.Shroom,"Shroom2":meshes.Shroom2}

func finish(grain := .03, snow := 0., glow := 1.) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_marvel.gdshader")
	mat.set_shader_parameter("granite",preload("res://assets/models/vale/gneiss.png"))
	mat.set_shader_parameter("pigment",vale.GRAIN)
	mat.set_shader_parameter("grain_size",grain)
	mat.set_shader_parameter("snow",snow)
	mat.set_shader_parameter("glow",glow)
	return mat

func _show(mesh: Mesh, mat: Material, at: Transform3D, reach := 3600.) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.transform = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = 2 # PERF: skipped by the lake mirror
	node.visibility_range_end = reach
	add_child(node)
	return node

func _ground(xz: Vector2) -> Vector3:
	return Vector3(xz.x,vale.ground_height(Vector3(xz.x,0,xz.y)),xz.y)

# Exact walls for the pieces the player walks through.
func _solid(mesh: Mesh, at: Transform3D):
	var wall := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	wall.shape = shape
	wall.transform = at
	vale.ground.add_child(wall)

func _astrolabe():
	var at := Transform3D(Basis(Vector3.UP,.35),_ground(ASTROLABE))
	_show(meshes.Astrolabe,finish(.035),at)
	_solid(meshes.Astrolabe,at)

func _gate():
	var p := _ground(GATE)
	var at := Transform3D(Basis.IDENTITY,p)
	_show(meshes.Gate,finish(.022,1.),at)
	_solid(meshes.Gate,at)
	var film := QuadMesh.new()
	film.size = Vector2.ONE*222
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_veil.gdshader")
	mat.set_shader_parameter("pigment",vale.GRAIN)
	_show(film,mat,Transform3D(Basis.IDENTITY,p+Vector3.UP*208))

func _spline(points: Array, count: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	for i in points.size():
		var a: Vector3 = points[maxi(i-1,0)]
		var b: Vector3 = points[mini(i+1,points.size()-1)]
		curve.add_point(points[i],(a-b)/6.,(b-a)/6.)
	var out := PackedVector3Array()
	for i in count:
		out.append(curve.sample_baked(curve.get_baked_length()*i/(count-1.),true))
	return out

func _dragon():
	var bone := finish(.045,0.,.55)
	bone.set_shader_parameter("tint",Color("c9a58c"))
	# The skull rests on the lower slope and stares down the main street. The neck
	# starts at the back of the skull, so the two always meet.
	# Laid along the slope: from the ground under the jaw hinge to under the snout.
	var here := Vector2(SPINE[0].x,SPINE[0].y)
	var hinge := _ground(here+Vector2(9,-26))
	var snout := _ground(here+Vector2(-25,72))
	var look := Basis.looking_at(snout-hinge)
	var chin := hinge.lerp(snout,.26)-Vector3.UP*7.
	_show(meshes.Skull,bone,Transform3D(look.scaled(Vector3.ONE*1.7),chin))
	vale._box(chin+look*Vector3(0,34,-18),Vector3(50,62,120),look.get_euler().y)
	var spine := [chin+look*Vector3(0,47,34),chin+look*Vector3(0,56,70)]
	for s: Vector3 in SPINE.slice(1):
		spine.append(_ground(Vector2(s.x,s.y))+Vector3.UP*s.z)
	var path := _spline(spine,260)
	var back := []
	var ribs := []
	var walked := 0.
	var next := 0.
	var total := 0.
	for i in range(1,path.size()):
		total += path[i].distance_to(path[i-1])
	for i in range(1,path.size()):
		walked += path[i].distance_to(path[i-1])
		if walked < next:
			continue
		var t := walked/total
		# Slim neck, deep chest, then a tail that thins to nothing.
		var size := lerpf(11.,16.,smoothstep(.06,.28,t))*lerpf(1.,.13,smoothstep(.38,1.,t))
		next = walked+size*1.5
		var ahead := (path[maxi(i-3,0)]-path[mini(i+3,path.size()-1)]).normalized()
		var b := Basis.looking_at(ahead)
		back.append(Transform3D(b.scaled(Vector3.ONE*size),path[i]))
		if t > .20 and t < .56:
			# Ribs swell over the chest and shorten toward the hips.
			var swell := size*lerpf(.45,1.,sin(PI*(t-.20)/.36))
			ribs.append(Transform3D(b.scaled(Vector3.ONE*swell),path[i]))
	vale.spread(meshes.Vertebra,back,0.,0.,self,bone)
	vale.spread(meshes.Ribs,ribs,0.,0.,self,bone)
	var hip := path[int(path.size()*.27)]
	var side := Basis.looking_at((path[60]-path[80]).normalized())
	# One wing still reaches for the sky, the other has slid down the mountain.
	_show(meshes.Wing,bone,Transform3D((side*Basis(Vector3.BACK,.30)).scaled(Vector3.ONE*1.45),hip))
	_show(meshes.Wing,bone,Transform3D((side*Basis(Vector3.BACK,.10)).scaled_local(Vector3(-1.35,1.35,1.35)),hip))

func _afloat(p: Vector2, r: float) -> bool:
	if vale.Aqueduct.reserved(p,r):
		return false
	for i in 8:
		var q := p+Vector2.from_angle(TAU*i/8.)*r
		if vale.ground_height(Vector3(q.x,0,q.y)) > -.9:
			return false
	return true

func _lotuses():
	var flowers := []
	var pads := []
	# Centre, spread, sizes, attempts. The last row floats round the world tree.
	for row in [[Vector2(2520,2230),Vector2(330,190),Vector2(9,27),130],
			[Vector2(1900,3300),Vector2(280,280),Vector2(8,24),60],
			[Vector2(-330,60),Vector2(260,130),Vector2(4,8),70]]:
		var taken := []
		for i in row[3]:
			var p: Vector2 = row[0]+Vector2(rng.randf_range(-1,1)*row[1].x,rng.randf_range(-1,1)*row[1].y)
			var size := rng.randf_range(row[2].x,row[2].y)
			var free := _afloat(p,size*1.25) and absf(p.x-2440) > size+17 and p.distance_to(Vector2(-372,24)) > 75
			# Bridges and beacons keep their own water.
			free = free and absf(p.y-2320) > size+14
			for q in taken:
				free = free and p.distance_to(Vector2(q.x,q.y)) > (size+q.z)*1.12
			if not free:
				continue
			taken.append(Vector3(p.x,p.y,size))
			var at := Vector3(p.x,.06,p.y)
			var turn := Basis(Vector3.UP,rng.randf()*TAU)
			if i%3==0:
				flowers.append(Transform3D(turn.scaled(Vector3.ONE*size*.86),at))
				vale._post(at,size*.34,size*.5)
			else:
				pads.append(Transform3D(turn.scaled(Vector3.ONE*size*.8),at))
				# The great leaves carry a traveller.
				vale._post(at-Vector3.UP*.35,size*.76,.8)
	for node in vale.spread(meshes.Lotus,flowers,0.,1700.,self,finish(.12)):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node in vale.spread(meshes.Pad,pads,0.,1300.,self,finish(.12)):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _petal_river():
	var path := _spline(PETALS,190)
	for strand in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var along := 0.
		var length := 0.
		for i in range(1,path.size()):
			length += path[i].distance_to(path[i-1])
		for i in path.size():
			if i:
				along += path[i].distance_to(path[i-1])
			var ahead := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
			var flat := ahead.cross(Vector3.UP).normalized()
			# A slow roll turns the ribbon, so it is never edge-on for long.
			var side := flat.rotated(ahead,.75*sin(along*.0075+strand*1.9)+.35)
			var half := (15.+8.*sin(along*.006+strand))*(1.-.35*strand)
			var middle := path[i]+Vector3.UP*strand*9.+flat*strand*7.
			for s in 5:
				var u := s/4.
				tool.set_color(Color(length/4000.,0,0))
				tool.set_normal(side.cross(ahead).normalized())
				tool.set_uv(Vector2(u,along))
				tool.add_vertex(middle+side*half*(u*2.-1.))
		for i in path.size()-1:
			for s in 4:
				var a := i*5+s
				for k in [a,a+1,a+6,a,a+6,a+5]:
					tool.add_index(k)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/vale_veil.gdshader")
		mat.set_shader_parameter("mode",1)
		mat.set_shader_parameter("pigment",vale.GRAIN)
		mat.set_shader_parameter("shift",strand*.37)
		_show(tool.commit(),mat,Transform3D.IDENTITY)

func _penrose():
	var p := _ground(PENROSE)
	emblem_y = p.y+118.
	emblem = _show(meshes.Penrose,finish(.02,0.,1.25),Transform3D(Basis.IDENTITY,Vector3(p.x,emblem_y,p.z)))
	# Great mushrooms gather below it and along both sides of the marsh.
	var tall := {"Shroom":[],"Shroom2":[]}
	for i in 90:
		var a := rng.randf()*TAU
		var spot := _ground(Vector2(-2420+rng.randf_range(175,330)*cos(a),1940+rng.randf_range(170,300)*sin(a)))
		if spot.y < 63. or absf(spot.x+2420) < 26 or absf(spot.z-1940) < 24 or not vale.realms_clear(spot):
			continue
		var kind := "Shroom" if i%2 else "Shroom2"
		var size := rng.randf_range(1.6,4.6)
		tall[kind].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),spot))
		vale._post(spot,.9*size,9.*size)
	for kind in tall:
		if not tall[kind].is_empty():
			for node in vale.spread(meshes[kind],tall[kind],0.,1700.,self,finish(.09)):
				# One hood would leave the whole arrival road in the dark.
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(_delta):
	var t := Time.get_ticks_msec()*.001
	emblem.position.y = emblem_y+5.*sin(t*.31)
	emblem.rotation.y = .16*sin(t*.17)

## Keeps random trees, boulders and crystals out of the sights (vale_realms.gd).
static func occupied(p: Vector3) -> bool:
	var q := Vector2(p.x,p.z)
	if q.distance_squared_to(ASTROLABE) < 185.*185.:
		return true
	if absf(q.x-GATE.x) < 135. and absf(q.y-GATE.y) < 42.:
		return true
	for s: Vector3 in SPINE:
		if q.distance_squared_to(Vector2(s.x,s.y)) < 62.*62.:
			return true
	return false
