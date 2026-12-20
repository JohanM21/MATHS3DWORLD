extends CanvasLayer
## The atlas uses the baked terrain coordinates, including the player's heading.
const MAP := preload("res://assets/models/vale/vale_atlas.png")
const SIGHTS := ["Lake capital","Caravan market","Alpine village",
	"Volcanic foundry","Harbour metropolis","Garden kingdom","Marsh and crystal caves"]
const GOLD := Color("f6ce85")
const WHITE := Color("fff7e2")
const INK := Color("101e2b")
@onready var vale = get_parent()
@onready var player = vale.player
@onready var port = player.get_node("Spaceport")
@onready var field = vale.get_node("MathField")
var canvas := Control.new()
var opened := false
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var region := -1
var selected := 0
var rows: Array[Rect2] = []
var pins: Array[Vector2] = []
var sights: Array[Vector2] = []
var tracking := -1
var hover := -1

func _ready():
	layer = 11
	# The M wheel (scripts/ui/menu_wheel.gd) opens the map through this group.
	add_to_group("world_map")
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_paint)

func _process(_delta):
	canvas.visible = not port.hall and not port.travelling and (opened or player.controls_enabled)
	var current: int = vale.region_at(player.global_position)
	if current != region or opened or tracking>=0:
		region = current
		canvas.queue_redraw()

func _toggle():
	opened = not opened
	# Stop auto-focus while the cursor is choosing a destination.
	field.set_process(not opened)
	player.controls_enabled = not opened
	if opened:
		selected = vale.region_at(player.global_position)
		hover = -1
		previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if opened else previous_mouse
	canvas.queue_redraw()

## Opens the map (the Atlas slice of the M wheel).
func open_map():
	if not opened:
		_toggle()

func _input(event):
	if port.hall or port.travelling or (not opened and not player.controls_enabled):
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	# M now opens the menu wheel; it still closes the open map, like Esc.
	if key and opened and (event.keycode==KEY_M or event.keycode==KEY_ESCAPE):
		_toggle()
	elif not opened:
		return
	elif event is InputEventMouse:
		hover = -1
		for i in sights.size():
			if sights[i].distance_to(event.position)<10:
				hover = i
				if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
					tracking = i if tracking!=i else -1
					_toggle()
				get_viewport().set_input_as_handled()
				return
		var hit := -1
		for i in rows.size():
			if rows[i].has_point(event.position) or pins[i].distance_to(event.position)<18:
				hit = i
		if hit>=0:
			selected = hit
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				vale.arrive(selected)
				_toggle()
	elif key:
		match event.keycode:
			KEY_UP: selected = posmod(selected-1,7)
			KEY_DOWN: selected = posmod(selected+1,7)
			KEY_ENTER, KEY_KP_ENTER:
				vale.arrive(selected)
				_toggle()
	get_viewport().set_input_as_handled()

func _text(at: Vector2, value: String, size: int, color: Color):
	canvas.draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _paint():
	var entries: Array = vale.WORLD.data.realms
	if not opened:
		var row: Array = entries[maxi(region,0)]
		canvas.draw_rect(Rect2(24,22,227,58),Color(.035,.076,.121,.79))
		canvas.draw_rect(Rect2(24,22,3,58),GOLD)
		_text(Vector2(40,46),row[0],17,WHITE)
		_text(Vector2(40,67),row[1],13,GOLD)
		_text(Vector2(192,67),"M  Menu",12,WHITE)
		if tracking>=0:
			# Directions are relative to the camera, including free look.
			var sight: Array = vale.WORLD.data.sights[tracking]
			var p: Vector3 = player.global_position
			var target := Vector2(sight[1]-p.x,sight[2]-p.z).rotated(player.spring_arm.rotation.y)
			var heading := target.angle()+PI*.5
			var origin := Vector2(41,102)
			canvas.draw_rect(Rect2(24,84,227,36),INK)
			var points := PackedVector2Array()
			for point in [Vector2(0,-11),Vector2(7,8),Vector2(0,5),Vector2(-7,8)]:
				points.append(origin+point.rotated(heading))
			canvas.draw_colored_polygon(points,GOLD)
			_text(Vector2(57,107),"%s   %d m" % [sight[0],roundi(target.length())],13,WHITE)
			if target.length()<23.:
				tracking = -1
				canvas.queue_redraw.call_deferred()
		return
	var size := canvas.size
	var side := minf(size.y-64,(size.x-52)*.63)
	var scale := clampf(side/560.,.72,1.35)
	var w := minf(size.x-side-52,331*scale)
	var origin := (size-Vector2(side+w,side))*.5
	var map_rect := Rect2(origin,Vector2.ONE*side)
	var panel := origin+Vector2.RIGHT*side
	var spacing := (side-92*scale)/7.
	canvas.draw_rect(Rect2(Vector2.ZERO,size),Color(.018,.04,.065,.91))
	canvas.draw_texture_rect(MAP,map_rect,false)
	canvas.draw_rect(Rect2(panel,Vector2(w,side)),INK)
	canvas.draw_rect(Rect2(origin,Vector2(side+w,side)),GOLD,false,1.5)
	_text(panel+Vector2(18,34)*scale,"S U N V A L E",int(22*scale),GOLD)
	_text(panel+Vector2(18,54)*scale,"Select a destination to travel",int(14*scale),WHITE)
	rows.clear()
	pins.clear()
	sights.clear()
	var unit: float = side/(2.*vale.EXTENT)
	for camp in vale.WORLD.data.camps:
		var spot := map_rect.get_center()+unit*Vector2(camp[0],camp[1])
		canvas.draw_circle(spot,3.,INK)
		canvas.draw_circle(spot,1.8,GOLD)
	for i in entries.size():
		var entry: Array = entries[i]
		var pin := map_rect.get_center()+unit*Vector2(entry[5],entry[6])
		pins.append(pin)
		var r := Rect2(panel+Vector2(1,63*scale+i*spacing),Vector2(w-2,spacing-1))
		rows.append(r)
		var accent := GOLD if i==selected else WHITE
		if i==selected:
			canvas.draw_rect(r,Color("284454"))
		canvas.draw_circle(pin,13*scale,INK)
		canvas.draw_arc(pin,13*scale,0,TAU,32,accent,2.,true)
		_text(pin+Vector2(-4,5)*scale,str(i+1),int(14*scale),accent)
		var start := r.position+Vector2(16*scale,spacing*.42)
		_text(start,"%d   %s" % [i+1,entry[0]],int(17*scale),accent)
		_text(start+Vector2(22*scale,spacing*.36),entry[1],int(14*scale),GOLD)
	_text(panel+Vector2(18*scale,side-10*scale),"M / Esc   Close",int(13*scale),WHITE)
	for spot in vale.WORLD.data.sights:
		var point := map_rect.get_center()+unit*Vector2(spot[1],spot[2])
		var marked := sights.size()==tracking or sights.size()==hover
		sights.append(point)
		var diamond := PackedVector2Array()
		for offset in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			diamond.append(point+offset*8.)
		canvas.draw_colored_polygon(diamond,INK)
		canvas.draw_circle(point,4.,Color.CYAN if marked else GOLD)
	var caption: String = SIGHTS[selected]+"   /   Click a diamond to track a landmark"
	if hover>=0:
		caption = vale.WORLD.data.sights[hover][0]+("   /   Clear marker" if tracking==hover else "   /   Track on foot")
	_text(origin+Vector2(0,-10),caption,13,WHITE)
	var p: Vector3 = player.global_position
	var here := map_rect.get_center()+unit*Vector2(p.x,p.z)
	var forward := Vector2.UP.rotated(-player.spring_arm.rotation.y)
	canvas.draw_arc(here,15*scale,0,TAU,32,Color.CYAN,2.,true)
	canvas.draw_line(here+forward*13*scale,here+forward*22*scale,Color.CYAN,3.,true)
