extends RefCounted

# Single-line display alphabet. Each pair is an (x,y) point on a 6 × 8 grid,
# read from the lower left. Spaces split strokes, including the stencil cuts.
const PATHS := {
	"0":"011050616758180701 1157",
	"1":"163830 0050", "2":"071858676544020060", "4":"180363 5750",
	"a":"15556461501001021363", "b":"08005061645505", "c":"651504011060",
	"d":"68601001041565", "e":"036364551504011060", "f":"20273868 0555",
	"i":"3035 3738", "k":"0800 0365 2350", "n":"0005556460",
	"o":"011050616455150401", "s":"6515041353625100", "x":"0560 0065",
	"π":"0666 1610 565061", "θ":"011050616758180701 0464",
	"∫":"6828272100", "Σ":"6808340060", "√":"0313205868",
	"∇":"08683008", "×":"1561 1165", "−":"0363", "+":"0363 3036",
	"=":"0565 0262", "≈":"0515455566 0212425263", "/":"0068", "3":"085867615000 2464",
	"(":"48060140", ")":"28666120", ".":"3031",
}
const SCRIPTS := {"ⁱ":"i","²":"2","ⁿ":"n","¹":"1","₀":"0","ₖ":"k","₌":"=","₁":"1"}

static func build(value: String) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cursor := 0.
	for ch in value:
		if ch == " ":
			cursor += .32
			continue
		var small := SCRIPTS.has(ch)
		var unit := .072 if small else .14
		var baseline := 0.
		if small:
			baseline = -.31 if ch in "₀ₖ₌₁" else .76
		var letter: String = SCRIPTS.get(ch,ch)
		for path in PATHS[letter].split(" "):
			var last := Vector2.ZERO
			for j in range(0,path.length(),2):
				var y := float(path[j+1])
				var point := Vector2(cursor,baseline) + unit*Vector2(float(path[j])+.12*y,y)
				if j > 0:
					_stroke(surface,last,point,unit*.39)
				last = point
		cursor += unit*8.6
	return surface.commit()

static func _stroke(surface: SurfaceTool, a: Vector2, b: Vector2, width: float) -> void:
	var along := a.direction_to(b)*width
	var across := along.orthogonal()
	a -= along*.45
	b += along*.45
	for p in [a-across,a+across,b+across,a-across,b+across,b-across]:
		surface.add_vertex(Vector3(p.x,p.y,0))
