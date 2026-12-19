extends StaticBody3D

# Local -Z leads away from the temple. The two leaves slide inside the jambs.
const LENGTH := 200.0
const RADIUS := 18.0
const BASE := 4.0
var panels: Array[ShaderMaterial] = []
# Sunvale dungeon visits omit the tunnel before it enters the tree.
@onready var ring := Node3D.new()
var charge := 0.0
var formulas: Array[ArrayMesh] = []
var spill: Array[OmniLight3D] = []
var displays: Array[MeshInstance3D] = []
var elapsed := 0.0
const FORMULAS := ["eⁱπ + 1 = 0", "sin² θ + cos² θ = 1", "∫₀¹ x² dx = 1/3", "a² + b² = c²", "Σₖ₌₁ⁿ k = n(n+1)/2", "√2 ≈ 1.41421", "∇ × ∇f = 0", "cos π = −1"]
var leaves: Array[AnimatableBody3D] = []
var progress := 0.0
var opening := false
@onready var player := get_node("../../Player") as Node3D

func _ready() -> void:
	var steel := StandardMaterial3D.new()
	steel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steel.albedo_color = Color("090c17")
	steel.disable_fog = true
	var neon := steel.duplicate() as StandardMaterial3D
	neon.albedo_color = Color(.14, 1.3, 1.8)
	for side in [-1, 1]:
		var leaf := AnimatableBody3D.new()
		leaf.position = Vector3(side * 2.5, 4.5, -0.65)
		add_child(leaf)
		leaves.append(leaf)
		var gate := ShaderMaterial.new()
		gate.shader = preload("res://shaders/sigma_gate.gdshader")
		gate.set_shader_parameter("side", float(side))
		_box(leaf, Vector3.ZERO, Vector3(5,9,.34), gate)
		# Separate front and rear casings leave room for the sliding panels.
		for z in [-.21, -1.09]:
			_box(self, Vector3(side*11.5,4.5,z), Vector3(13,9,.42), steel)
			_box(self, Vector3(side*5.25,4.5,z), Vector3(.13,9,.47), steel, false)
		_box(self, Vector3(side*18.15,2,-LENGTH/2), Vector3(.3,BASE,LENGTH), steel)
	_box(self, Vector3(0,9.5,-.65), Vector3(20,1,1.3), steel)
	_box(self, Vector3(0,9.24,-.65), Vector3(10.6,.12,1.36), steel, false)
	_portal(steel,neon)
	_arch(steel)
	_screen(steel)
	# Suppress daylight only between the two thresholds.
	var zone := preload("res://scripts/region/region_zone.gd").new()
	zone.position = Vector3(0,10,-LENGTH*.5)
	zone.size = Vector3(LENGTH,24,36)
	zone.target_path = "../../../Player"
	zone.hide_inside.append(NodePath("../../../Lights/CoolFill"))
	zone.apply_environment = true
	zone.ambient_energy = 0.
	zone.fog_density = 0.
	zone.blend_time = .65
	add_child(zone)
	# Three shadowless lights approximate the nearest strip of each display.
	for side in [-1,0,1]:
		var light := OmniLight3D.new()
		light.position = Vector3(side*16,6 if side else -.65,0)
		light.light_color = Color("ff439b") if side < 0 else Color("42cdff")
		light.omni_range = 26. if side else 6.
		light.omni_attenuation = .65 if side else 1.4
		light.light_energy = 1.6 if side else .48
		add_child(light)
		spill.append(light)

func _portal(steel: Material, neon: Material) -> void:
	for mode in 3:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/sigma_portal.gdshader")
		mat.set_shader_parameter("mode",mode)
		panels.append(mat)
	# Keep the entire front skin in a single coordinate system for continuous traces.
	var face := ImmediateMesh.new()
	face.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for v in [Vector2(5,0),Vector2(18,0),Vector2(18,9),Vector2(5,0),Vector2(18,9),Vector2(5,9)]:
			face.surface_add_vertex(Vector3(side*v.x,v.y,0))
		# Projecting armour around the sliding mechanism.
		for i in 3:
			var pos := Vector3(side*(7.35+i*.71),1.6+i*.18,.24)
			_box(self,pos,Vector3(.58,3.2+i*.36,.54),steel,false)
			_box(self,pos+Vector3(0,1.18,.28),Vector3(.36,.09,.04),neon,false)
		_box(self,Vector3(side*5.23,4.5,.19),Vector3(.42,9,.42),steel,false)
		_box(self,Vector3(side*5.23,4.5,.41),Vector3(.09,8.75,.04),neon,false)
	face.surface_end()
	_visual(self,face,panels[0],Vector3(0,0,.025))
	ring.position = Vector3(0,15.4,.48)
	add_child(ring)
	var halo := QuadMesh.new()
	halo.size = Vector2(10,10)
	_visual(self,halo,panels[1],ring.position-Vector3(0,0,.1))
	_label("∞",ring.position,.017,Color(.55,1.6,2.))
	for i in 12:
		var angle := TAU*i/12.
		var mark := _label("π∫Δλθ∇Σφ√Ω∂μ"[i],Vector3.ZERO,.006,Color(.46,1.45,2.))
		mark.reparent(ring,false)
		mark.position = Vector3(sin(angle),cos(angle),0)*3.68
		mark.rotation.z = -angle
	var path := PlaneMesh.new()
	path.size = Vector2(8.4,12)
	path.center_offset = Vector3(0,0,6)
	_visual(self,path,panels[2],Vector3(0,.035,0))

func _physics_process(delta: float) -> void:
	# Hysteresis keeps the door open while crossing from either direction.
	var p := to_local(player.global_position)
	var distance := Vector2(maxf(absf(p.x)-5.,0.),p.z+.65).length()
	opening = absf(p.y) < 8. and distance < (9.5 if opening else 7.)
	# Charge from a distance, then fill the lock before the leaves retract.
	var proximity := 1.-smoothstep(6.,17.,maxf(distance,absf(p.y)))
	if charge == proximity and progress == (1. if opening else 0.):
		return
	charge = move_toward(charge,proximity,delta*3.)
	progress = move_toward(progress, 1. if opening else 0., delta / 1.25)
	for mat in panels:
		mat.set_shader_parameter("charge",charge)
		mat.set_shader_parameter("unlock",smoothstep(0.,.24,progress))
	var offset := 2.5 + 5.1 * smoothstep(.16,1.,progress)
	leaves[0].position.x = -offset
	leaves[1].position.x = offset

func _box(body: PhysicsBody3D, pos: Vector3, size: Vector3, mat: Material, solid := true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_visual(body, mesh, mat, pos)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = pos
		body.add_child(collider)

func _visual(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _arch(steel: Material) -> void:
	# One continuous barrel vault, with solid end panels above the doorway.
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for corner in [0,1,2,2,1,3]:
			var angle: float = (i + corner % 2 - 24) * PI / 48.
			var depth := LENGTH if corner >= 2 else 0.
			shell.set_uv(Vector2(angle*RADIUS,depth))
			shell.add_vertex(Vector3(RADIUS*sin(angle),BASE+RADIUS*cos(angle),-depth))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sigma_shell.gdshader")
	# Shuffle once per tunnel. Each screen starts at a different point in the shared deck.
	var playlist := range(12)
	playlist.shuffle()
	mat.set_shader_parameter("playlist", PackedInt32Array(playlist))
	mat.set_shader_parameter("ads", preload("res://assets/sigma_ads.png"))
	mat.set_shader_parameter("tech", preload("res://assets/sigma_ads_tech.png"))
	mat.set_shader_parameter("life", preload("res://assets/sigma_ads_life.png"))
	mat.set_shader_parameter("length_m", LENGTH)
	_visual(self,shell.commit(),mat,Vector3.ZERO)
	# Leave the tower end open.
	var points := PackedVector3Array()
	var limit := acos((9.-BASE)/RADIUS)
	for i in 49:
		var a := lerpf(-limit,limit,i/48.)
		points.append(Vector3(RADIUS*sin(a),BASE+RADIUS*cos(a),0.))
	var cap := ImmediateMesh.new()
	cap.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,48):
		cap.surface_add_vertex(points[0])
		cap.surface_add_vertex(points[i])
		cap.surface_add_vertex(points[i+1])
	cap.surface_end()
	_visual(self,cap,panels[0],Vector3(0,0,.025))

func _screen(steel: Material) -> void:
	_box(self,Vector3(0,-.25,-LENGTH/2),Vector3(36,.5,LENGTH),steel)
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	var screen := ShaderMaterial.new()
	screen.shader = preload("res://shaders/sigma_screen.gdshader")
	screen.set_shader_parameter("clouds",noise)
	var plane := PlaneMesh.new()
	plane.size = Vector2(36,LENGTH)
	_visual(self,plane,screen,Vector3(0,.008,-LENGTH/2))
	# Reuse eight extruded glyphs and a single rainbow material.
	var spectrum := ShaderMaterial.new()
	spectrum.shader = preload("res://shaders/sigma_symbol.gdshader")
	var glyphs: Array[TextMesh] = []
	for symbol in "∑π∫∞√Δ∂λ":
		var glyph := TextMesh.new()
		glyph.text = symbol
		glyph.font_size = 100
		glyph.pixel_size = .017
		glyph.depth = .075
		glyph.material = spectrum
		glyphs.append(glyph)
	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink_mat.disable_fog = true
	ink_mat.albedo_color = Color(.22,.91,1.3)
	# Bake each formula once. Only the mesh reference changes during playback.
	for formula in FORMULAS:
		formulas.append(preload("res://scripts/region/sigma_type.gd").build(formula))
	var rng := RandomNumberGenerator.new()
	rng.seed = 314159
	for i in 33:
		var ink := MeshInstance3D.new()
		ink.material_override = ink_mat
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ink)
		ink.rotation = Vector3(-PI/2.,rng.randf_range(-.32,.32),0.)
		displays.append(ink)
		var sign := MeshInstance3D.new()
		sign.mesh = glyphs[i%8]
		sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sign)
		displays.append(sign)
	_process(0.)

func _process(delta: float) -> void:
	elapsed += delta
	var local := to_local(player.global_position)
	for light in spill:
		light.visible = absf(local.x)<18. and local.y > -2. and local.y < 22. and local.z<0. and local.z>-LENGTH
		light.position.z = local.z
	ring.rotation.z -= delta*(.13+.32*charge)
	# Stagger the cycles and reset positions only while fully transparent.
	for j in displays.size():
		var node := displays[j]
		var i := j >> 1
		var side := 1. if i%2 else -1.
		var cycle := elapsed / (9. + j%6) + fmod(j*.381966+.41,1.)
		var phase := fmod(cycle,1.)
		var travel := phase*2.-1.
		var z := -4.5-5.95*i
		node.transparency = 1.-smoothstep(.02,.23,phase)*(1.-smoothstep(.72,.98,phase))
		if j%2 == 0:
			node.mesh = formulas[(i+int(cycle)*3)%FORMULAS.size()]
			node.position = Vector3(side*(6.4+travel*2.35),.035,z+side*travel*1.6) - node.basis*node.mesh.get_aabb().get_center()
		else:
			node.position = Vector3(-side*(6.+travel*4.2),6.+sin(i*1.7)*2.6+travel*1.45,z-travel*2.5)
			node.rotation = Vector3(0.,side*travel*.85,.24*sin(elapsed*.7+i))

func _label(value: String, pos: Vector3, scale_px: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position = pos
	label.font_size = 128
	label.pixel_size = scale_px
	label.modulate = tint
	label.outline_size = 0
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)
	return label
