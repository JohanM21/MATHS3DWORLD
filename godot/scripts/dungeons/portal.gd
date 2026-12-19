extends StaticBody3D
# The arch faces local +Z. All entrances share one vertex-painted stone mesh.
const INK := Color("222039")
const SLATE := Color("484873")
const EDGE := Color("a6a6d8")
const GILT := Color("eab373")
const GEM := Color("cf82ff")
var _tool := SurfaceTool.new()

func build(title: String, tint: Color, stone: Mesh) -> void:
	var frame := MeshInstance3D.new()
	frame.mesh = stone
	add_child(frame)
	for side in [-1,1]:
		var post := CollisionShape3D.new()
		post.shape = CylinderShape3D.new()
		post.shape.height = 4.2
		post.shape.radius = .34
		post.position = Vector3(1.69*side,1.32,0)
		add_child(post)

	var seal := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(4.6,5.6)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vale_portal.gdshader")
	mat.set_shader_parameter("tint",tint)
	disc.material = mat
	seal.mesh = disc
	seal.position.y = 1.94
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seal)
	var label := Label3D.new()
	label.text = title
	label.position.y = 6.52
	label.font_size = 56
	label.outline_size = 14
	label.pixel_size = .011
	label.modulate = tint.lightened(.7)
	label.outline_modulate = Color("1b1034")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 48
	add_child(label)

func contains(feet: Vector3) -> bool:
	var p := to_local(feet)
	return absf(p.x) < 1.3 and absf(p.z) < .45 and p.y > -.85 and p.y < 2.85

func make_frame() -> Mesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)
	for side in [-1,1]:
		var x: float = 1.69*side
		# Stepped basalt feet continue underground on sloping terrain.
		for band in [[-.94,.18,.48,INK],[.18,.27,.46,EDGE],[.27,.42,.41,SLATE],
				[.42,.48,.38,GILT],[.48,.61,.34,INK],[.61,2.88,.286,SLATE],
				[2.88,2.96,.34,GILT],[2.96,3.14,.37,INK],[3.14,3.22,.44,EDGE],
				[3.22,3.37,.46,SLATE]]:
			_pillar(x,band[0],band[1],band[2],band[3])
		for i in 12:
			var a := i*TAU/12
			_pillar(x+.285*cos(a),.61,2.88,.032,INK,.285*sin(a),6)
		# Each pointed rib follows a circular arc whose centre is across the opening.
		for i in 18:
			var a := 1.064*i/18
			var b := 1.064*(i+1)/18
			for rib in [[-.34,.34,.21,INK],[-.29,.29,.26,SLATE],[-.24,-.19,.3,EDGE],
					[.09,.22,.33,INK],[.12,.15,.35,GILT]]:
				_arch(side,a,b,rib[0],rib[1],rib[2],rib[3])
			if i%4 == 1:
				_jewel(_arc(side,a,.39),Vector3(.105,.32,.115),GEM,-side*(1.25-a))
		for face in [-1,1]:
			_jewel(Vector3(x,1.58,.31*face),Vector3(.138,.37,.09),GILT)
			_jewel(Vector3(x,1.58,.37*face),Vector3(.1,.26,.08),GEM)
			if side < 0:
				continue # One keystone per face, shared by both halves.
			_jewel(Vector3(0,4.87,.22*face),Vector3(.61,1.13,.25),INK)
			_jewel(Vector3(0,4.87,.31*face),Vector3(.49,.91,.23),EDGE)
			_jewel(Vector3(0,4.87,.42*face),Vector3(.42,.78,.18),INK)
			_jewel(Vector3(0,4.87,.5*face),Vector3(.31,.6,.21),GEM)
	_tool.generate_normals()
	_tool.index()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/portal_stone.gdshader")
	_tool.set_material(mat)
	return _tool.commit()

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color):
	_tool.set_color(col)
	for v in [a,b,c]:
		_tool.add_vertex(v)
	if d != a:
		for v in [a,c,d]:
			_tool.add_vertex(v)

func _pillar(x: float,low: float,high: float,r: float,col: Color,z := 0.,count := 12):
	var up := Vector3.UP*(high-low)
	var base := Vector3(x,low,z)
	for i in count:
		var a := base+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/count)*r
		var b := base+Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/count)*r
		_quad(a,a+up,b+up,b,col)
		_quad(base+up,b+up,a+up,base+up,col)
		_quad(base,a,b,base,col)

func _arc(side: int,a: float,extra: float) -> Vector3:
	var r := 3.28+extra
	return Vector3(side*(r*cos(a)-1.59),3.29+r*sin(a)*.75,0)

func _arch(side: int,a: float,b: float,lo: float,hi: float,depth: float,col: Color):
	var dz := Vector3.BACK*depth
	var p := _arc(side,a,lo)
	var q := _arc(side,b,lo)
	var r := _arc(side,b,hi)
	var s := _arc(side,a,hi)
	_quad(p+dz,q+dz,r+dz,s+dz,col)
	_quad(s-dz,r-dz,q-dz,p-dz,col)
	_quad(p-dz,q-dz,q+dz,p+dz,col)
	_quad(s+dz,r+dz,r-dz,s-dz,col)

func _jewel(center: Vector3,size: Vector3,col: Color,tilt := 0.):
	var axes := Basis(Vector3.BACK,tilt).scaled_local(size)
	for i in 4:
		var a := center+axes*Vector3.RIGHT.rotated(Vector3.UP,PI*.5*i)
		var b := center+axes*Vector3.RIGHT.rotated(Vector3.UP,PI*.5*(i+1))
		_quad(a,center+axes.y,b,center-axes.y,col)
