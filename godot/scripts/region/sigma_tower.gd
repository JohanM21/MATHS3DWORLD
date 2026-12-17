extends StaticBody3D

# The tunnel exits at local +50. Each bay is built facing inward from -Z.
const DARK := Color(.075,.085,.16)
const STEEL := Color(.23,.27,.42)
const ICE := Color(.25,1.45,2)
const ROSE := Color(2,.15,.85)
const GOLD := Color(2,1.1,.28)
const WIDTH := 41.42136
var frame := Transform3D.IDENTITY
var batches := {}
var rotors: Array[Node3D] = []
var lift_alignment := 0.
var emblem: Label3D

func _ready() -> void:
	var deck := BoxMesh.new()
	deck.size = Vector3(100,.5,100)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/sigma_arena.gdshader")
	deck.material = surface
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = deck
	floor_mesh.position.y = -.25
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	_solid(floor_mesh.position,deck.size)
	for i in 8:
		frame = Transform3D(Basis(Vector3.UP,i*PI/4.),Vector3.ZERO)
		_bay(i)
	frame = Transform3D.IDENTITY
	# A stepped crown above the enclosed arena gives the tower its distant silhouette.
	for j in 4:
		var drum := CylinderMesh.new()
		drum.radial_segments = 16
		drum.top_radius = 49-j*12
		drum.bottom_radius = 56 if j==0 else 51-j*12
		drum.height = 52
		# Leave the interior open where the lift crosses the shell joint.
		drum.cap_top = j != 0
		drum.cap_bottom = j != 1
		drum.material = _material(DARK)
		var shell := MeshInstance3D.new()
		shell.mesh = drum
		shell.position.y = 89+j*52
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shell)
	_flush(self)
	_reactor()
	# Keep fabrication hardware and moving projections separate from the shell.
	add_child(preload("res://scripts/region/sigma_fab.gd").new())

func _bay(i: int) -> void:
	var tint := ICE if i%2 == 0 else ROSE
	if i == 4:
		# Follow the barrel vault in narrow strips, leaving the full walkway clear.
		for j in 36:
			var x := j-17.5
			var h := 4.+sqrt(324.-x*x)
			_box(Vector3(x,(64+h)/2,-50.5),Vector3(1,64-h,1),DARK)
			_box(Vector3(x,h,-49.9),Vector3(1,.32,.4),ICE)
		for side in [-1,1]:
			var post := Vector3(side*19.36,32,-50.5)
			_box(post,Vector3(2.72,64,1),DARK)
			_solid(post,Vector3(2.72,64,1))
		_text("RETURN   //   Σ",26, .03,ICE)
	else:
		_box(Vector3(0,32,-50.5),Vector3(WIDTH+1,64,1),DARK)
		_solid(Vector3(0,32,-50.5),Vector3(WIDTH+1,64,1))
		# Armoured split shutters and recessed scoreboards.
		for side in [-1,1]:
			_box(Vector3(side*4.1,5,-49.85),Vector3(8,10,.3),STEEL)
			_box(Vector3(side*.14,5,-49.65),Vector3(.12,10,.08),tint)
			for k in 6:
				_box(Vector3(side*6,1+k*.47,-49.64),Vector3(2,.18,.1),DARK,.35*side)
		_box(Vector3(0,18,-49.5),Vector3(17,15,.8),Color(.035,.045,.1))
		_text("00" if i==0 else "ΣπΔ∞Ωφλ∫"[i],18,.074,GOLD if i==0 else tint)
		_text("SIGMA   /   TOWER" if i==0 else "TRIAL   //   %02d" % (i if i<4 else i-1),24,.016,tint)
		_text("FLOOR   0" if i==0 else "◆   ◆   ◆",12,.019,GOLD)
		for side in [-1,1]:
			var pillar := Vector3(side*14,31,-47)
			_box(pillar,Vector3(6,62,6),STEEL)
			_solid(pillar,Vector3(6,62,6))
			_box(pillar+Vector3(0,0,3),Vector3(4,61,.2),DARK)
			for k in 14:
				_box(Vector3(side*14,2+k*4.4,-43.8),Vector3(3.2,3.8,.4),Color(.13,.15,.26))
				_box(Vector3(side*14,2+k*4.4,-43.55),Vector3(.36,3.4,.15),tint)
			_box(Vector3(side*9,29,-47),Vector3(1,11,1),STEEL,side*.71)
	# Stacked service gantries, roof spokes and external power conduits.
	for level in [32,44,56]:
		_box(Vector3(0,level,-47),Vector3(39,2,7),STEEL)
		_box(Vector3(0,level,-43.45),Vector3(36,.18,.2),tint)
		for k in 19:
			_box(Vector3(k*2-18,level+3,-49),Vector3(1.35,1.1,.2),GOLD if (k+level+i)%5==0 else DARK)
	# Leave the shaft clear for the platform and trailing camera.
	_box(Vector3(0,62,-30),Vector3(4,3,40),STEEL)
	_box(Vector3(0,60.45,-30),Vector3(.6,.15,40),ICE)
	for j in 4:
		var z := -50.+12*j
		for k in 5:
			_box(Vector3((k-2)*(7-j*2),90+j*52,z),Vector3(1.6,55,3),STEEL)
			_box(Vector3((k-2)*(7-j*2),90+j*52,z-1.6),Vector3(.45,49,.3),tint)

func _reactor() -> void:
	# Three independent gimbals stay above the player's jump and camera.
	for j in 3:
		var rotor := Node3D.new()
		rotor.position.y = 21
		add_child(rotor)
		rotors.append(rotor)
		var radius := 14.-j*2.7
		var tint: Color = [ICE,ROSE,GOLD][j]
		_track(rotor,radius,.35,tint,j)
		_track(rotor,radius+.71,.105,tint,j)
		# Offset the three sets of magnetic clamps so their openings rarely align.
		for k in 12:
			frame = Transform3D(Basis(Vector3.FORWARD,TAU*(k+j*.3)/12.),Vector3.ZERO)
			_box(Vector3(0,radius+.27,0),Vector3(1.02,1.42,1.1),DARK)
			for side: int in [-1,1]:
				_box(Vector3(0,radius+.27,.56*side),Vector3(.73,1.28,.19),STEEL)
				_box(Vector3(0,radius+.27,.67*side),Vector3(.18,.87,.07),tint)
				_box(Vector3(side*.65,radius+.25,0),Vector3(.17,1.14,.91),STEEL)
			if (k+j)%3==0:
				for fin in 5:
					_box(Vector3((fin-2)*.22,radius+1.06,0),Vector3(.13,.5-.08*absf(fin-2),.74),STEEL)
				_box(Vector3(0,radius-.5,0),Vector3(.8,.17,.9),tint)
		_flush(rotor)
	frame = Transform3D.IDENTITY
	_text("Σ",21,.105,ICE,0)
	emblem = get_child(-1)
	# Suspended induction coils descend from the ceiling.
	for k in 48:
		frame = Transform3D(Basis(Vector3.UP,TAU*k/48.),Vector3.ZERO)
		for j in 5:
			var r := 11.+j*4
			_box(Vector3(0,39+j*5,-r),Vector3(r*.133,2,3),STEEL)
			_box(Vector3(0,37.95+j*5,-r),Vector3(r*.121,.15,.65),ROSE if j%2 else ICE)
		_box(Vector3(0,50,-9),Vector3(.42,26,.42),ICE if k%4==0 else DARK)
	_flush(self)

func _track(rotor: Node3D,radius: float,width: float,tint: Color,index: int) -> void:
	var rail := TorusMesh.new()
	rail.outer_radius = radius+width
	rail.inner_radius = radius-width
	rail.rings = 144
	rail.ring_segments = 12
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sigma_rotor.gdshader")
	mat.set_shader_parameter("signal_color",Vector3(tint.r,tint.g,tint.b))
	mat.set_shader_parameter("speed",(.57+.14*index)*(-1 if width<.2 else 1))
	rail.material = mat
	var track := MeshInstance3D.new()
	track.mesh = rail
	track.rotation.x = PI/2.
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotor.add_child(track)

func _process(delta: float) -> void:
	for j in rotors.size():
		var rotor := rotors[j]
		rotor.rotation.y += delta*(.21+j*.09)*(-1 if j==1 else 1)
		rotor.rotation.x = lerpf(.27+j*.46,-PI/2.,lift_alignment)
		rotor.rotation.z = lerp_angle(rotor.rotation.z+delta*.18,0.,lift_alignment)
	emblem.scale = Vector3.ONE * maxf(.001,1.-lift_alignment)

func _text(value: String,y: float,scale_px: float,color: Color,z := -48.9) -> void:
	var label := Label3D.new()
	label.transform = frame.translated_local(Vector3(0,y,z))
	label.text = value
	label.font_size = 128
	label.pixel_size = scale_px
	label.modulate = color
	label.outline_size = 0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED if z==0 else BaseMaterial3D.BILLBOARD_DISABLED
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)

func _solid(pos: Vector3,size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = frame.translated_local(pos)
	add_child(collider)

func _box(pos: Vector3,size: Vector3,color: Color,angle := 0.) -> void:
	if not batches.has(color):
		batches[color] = []
	batches[color].append(frame*Transform3D(Basis(Vector3.BACK,angle).scaled_local(size),pos))

func _material(color: Color) -> Material:
	if color == STEEL:
		var armour := ShaderMaterial.new()
		armour.shader = preload("res://shaders/sigma_armour.gdshader")
		return armour
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.albedo_color = color
	return mat

# Batch repeated armour and light strips by material for integrated graphics.
func _flush(parent: Node3D) -> void:
	for color in batches:
		var cube := BoxMesh.new()
		cube.material = _material(color)
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = cube
		mesh.instance_count = batches[color].size()
		for i in mesh.instance_count:
			mesh.set_instance_transform(i,batches[color][i])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = mesh
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(visual)
	batches.clear()
