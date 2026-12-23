extends CanvasLayer
## Radial menu (autoload "MenuWheel" in project.godot): press M, point at a
## slice with the mouse (or ← → / 1-9), click or Enter to use it, M / Esc /
## a click in the centre to close. The world is paused while it is open.
##
## Slices are plain entries, so any system can add its own with add_entry().
## Built in: Grimoire (scripts/tutorial/grimoire.gd), Atlas (any node in group
## "world_map" with open_map(), e.g. vale_atlas.gd), Astra spaceport and the
## Sunvale return (Player/Spaceport, region/spaceport.gd), Controls (the
## Grimoire's "Rules of the Game"). Slices that can't be used here are dimmed,
## with the reason shown in the centre, so the ring layout never moves.

const GOLD := Color(1.0, 0.82, 0.45)
const TEXT := Color(0.96, 0.95, 1.0)
const DIM := Color(0.78, 0.74, 0.95, 0.72)
const VALE := "res://scenes/regions/Sunvale.tscn"

var is_open := false

# Entry: {glyph, title, desc, color, action: Callable, check: Callable -> "" or why unavailable}.
var _entries: Array[Dictionary] = []
var _hover := 0
var _open_t := 0.0                 # 0 → 1 opening animation
var _time := 0.0
var _was_paused := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _canvas: Control
var _ui: SystemFont
var _serif: SystemFont


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui = SystemFont.new()
	_ui.font_names = PackedStringArray(["Segoe UI", "Segoe UI Symbol", "Arial", "sans-serif"])
	_ui.font_weight = 600
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Segoe UI Symbol", "Cambria", "serif"])
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_paint)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.visible = false
	add_child(_canvas)

	add_entry("✦", "Grimoire", "Lessons, tricks and Trials of every realm  ·  H",
		Color(1.0, 0.82, 0.45), func(): _grimoire().open(), func(): return "" if _grimoire() else "Unavailable")
	add_entry("⌖", "Atlas", "Map, fast travel and landmark tracking",
		Color(0.45, 0.85, 1.0), func(): get_tree().get_first_node_in_group("world_map").open_map(),
		func(): return "" if get_tree().get_first_node_in_group("world_map") else "Only in Sunvale")
	add_entry("✈", "Astra", "Spaceport: gates to every realm  ·  T",
		Color(0.6, 0.7, 1.0), _toggle_astra, _astra_check)
	add_entry("☀", "Sunvale", "Fly back to the kingdom of Sunvale",
		Color(1.0, 0.62, 0.35), func(): _port()._travel(VALE), _vale_check)
	add_entry("☾", "Hour", "Turn the sky of Sunvale: morning, sunset or night",
		Color(0.72, 0.78, 1.0), func(): get_tree().get_first_node_in_group("sky_clock").turn_the_sky(),
		func(): return "" if get_tree().get_first_node_in_group("sky_clock") else "Only in Sunvale")
	add_entry("⌨", "Controls", "Keys, cards and how to answer",
		Color(0.85, 0.6, 1.0), func(): _grimoire().open("basics"), func(): return "" if _grimoire() else "Unavailable")


## Adds a slice. `action` runs after the wheel has closed and the world resumed;
## `check` returns "" when usable, else a short reason (slice dimmed).
func add_entry(glyph: String, title: String, desc: String, color: Color, action: Callable,
		check: Callable = Callable()) -> void:
	_entries.append({"glyph": glyph, "title": title, "desc": desc, "color": color,
		"action": action, "check": check})


func open() -> void:
	if is_open:
		return
	is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Start on the cursor's slice if it is already off-centre, else the first.
	_open_t = 0.0
	_canvas.visible = true
	Input.warp_mouse(_canvas.size * 0.5)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_canvas.visible = false
	get_tree().paused = _was_paused
	Input.mouse_mode = _prev_mouse


func _activate(i: int) -> void:
	if _why(i) != "":
		return
	close()
	# Deferred: the action may open another menu or change scene.
	_entries[i].action.call_deferred()


func _why(i: int) -> String:
	var check: Callable = _entries[i].check
	return check.call() if check.is_valid() else ""


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not is_open:
		if event.keycode == KEY_M and not event.is_command_or_control_pressed() and _can_open():
			open()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var n := _entries.size()
	match event.keycode:
		KEY_M, KEY_ESCAPE:
			close()
		KEY_LEFT, KEY_UP:
			_hover = posmod(_hover - 1, n)
		KEY_RIGHT, KEY_DOWN, KEY_TAB:
			_hover = posmod(_hover + 1, n)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_activate(_hover)
		_:
			var digit: int = event.keycode - KEY_1
			if digit >= 0 and digit < mini(n, 9):
				_hover = digit
				_activate(digit)


func _on_canvas_input(event: InputEvent) -> void:
	if not is_open or not event is InputEventMouse:
		return
	var c := _canvas.size * 0.5
	var v: Vector2 = event.position - c
	var inner := _radii().y
	# The slice under the cursor direction (dead zone in the middle).
	if v.length() > inner * 0.35:
		var step := TAU / _entries.size()
		_hover = posmod(int(floor(fposmod(v.angle() + PI * 0.5 + step * 0.5, TAU) / step)), _entries.size())
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if v.length() < inner * 0.35:
				close()
			else:
				_activate(_hover)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			close()


# Same rule as every other menu: a player in control, nothing typing, not paused.
func _can_open() -> bool:
	var p := _player()
	var port := _port()
	return p != null and p.get("controls_enabled") == true and not get_tree().paused \
		and get_viewport().gui_get_focus_owner() == null and not (port and port.travelling)


func _process(delta: float) -> void:
	if not is_open:
		return
	_time += delta
	_open_t = minf(_open_t + delta / 0.16, 1.0)
	_canvas.queue_redraw()


# ---------------------------------------------------------------- built-in slices

func _grimoire() -> Node:
	return get_node_or_null("/root/Grimoire")


func _player() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var p := scene.get_node_or_null("Player")
	return (p if p else scene.find_child("Player", true, false)) as Node3D


func _port() -> Node:
	var p := _player()
	return p.get_node_or_null("Spaceport") if p else null


func _toggle_astra() -> void:
	var port := _port()
	if port.hall:
		port._close()
	else:
		port._open()


func _astra_check() -> String:
	var port := _port()
	var p := _player()
	if port == null:
		return "No spaceport here"
	if p.get("flying"):
		return "Not while flying"
	return ""


func _vale_check() -> String:
	if _port() == null:
		return "No spaceport here"
	if get_tree().current_scene.scene_file_path == VALE:
		return "You are in Sunvale"
	return ""


# ---------------------------------------------------------------- drawing

# x = outer radius, y = inner radius of the ring.
func _radii() -> Vector2:
	var outer := clampf(minf(_canvas.size.x, _canvas.size.y) * 0.34, 170.0, 330.0)
	return Vector2(outer, outer * 0.6)


func _paint() -> void:
	var s := _canvas.size
	var c := s * 0.5
	var ease_t := 1.0 - pow(1.0 - _open_t, 3.0)
	var radii := _radii() * (0.86 + 0.14 * ease_t)
	var outer := radii.x
	var inner := radii.y
	var a := ease_t
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0.012, 0.006, 0.04, 0.5 * a))
	for k in 6:  # soft halo
		_canvas.draw_circle(c, outer + 46 - k * 9, Color(0.55, 0.35, 1.0, 0.022 * a))

	var n := _entries.size()
	var step := TAU / n
	var gap := 0.022
	for i in n:
		var e: Dictionary = _entries[i]
		var usable := _why(i) == ""
		var on := i == _hover
		var a0 := -PI * 0.5 - step * 0.5 + i * step + gap
		var a1 := a0 + step - 2.0 * gap
		var mid := (a0 + a1) * 0.5
		var push := Vector2.from_angle(mid) * (9.0 if on else 0.0)
		var pts := PackedVector2Array()
		for j in 25:
			pts.append(c + push + Vector2.from_angle(lerpf(a0, a1, j / 24.0)) * outer)
		for j in 25:
			pts.append(c + push + Vector2.from_angle(lerpf(a1, a0, j / 24.0)) * inner)
		var col: Color = e.color
		var fill := Color(0.05, 0.04, 0.14, 0.82)
		if on:
			fill = Color(col.darkened(0.55), 0.9) if usable else Color(0.12, 0.1, 0.18, 0.88)
		_canvas.draw_colored_polygon(pts, Color(fill, fill.a * a))
		var closed := pts.duplicate()
		closed.append(pts[0])
		_canvas.draw_polyline(closed, Color(GOLD, (0.55 if on else 0.22) * a), 1.2, true)
		if on:
			# Bright accent edge on the outside of the chosen slice.
			_canvas.draw_arc(c + push, outer + 6, a0, a1, 32, Color(col, a), 4.0, true)
		var icon_pos := c + push + Vector2.from_angle(mid) * (outer + inner) * 0.5
		var icol := (col.lightened(0.35) if on else col) if usable else Color(DIM, 0.35)
		_centered(icon_pos + Vector2(0, -2), e.glyph, 34 if on else 30, Color(icol, a), _serif)
		_centered(icon_pos + Vector2(0, 26), e.title, 13, Color(TEXT if usable else DIM, (1.0 if on else 0.75) * a * (1.0 if usable else 0.5)), _ui)

	# Centre: what the chosen slice does, plus a progress line.
	_canvas.draw_circle(c, inner - 12, Color(0.025, 0.015, 0.07, 0.72 * a))
	_canvas.draw_arc(c, inner - 12, 0, TAU, 96, Color(GOLD, 0.45 * a), 1.5, true)
	_canvas.draw_arc(c, inner - 20, _time * 0.5, _time * 0.5 + TAU * 0.92, 96, Color(GOLD, 0.15 * a), 1.0, true)
	var e: Dictionary = _entries[_hover]
	var why := _why(_hover)
	_centered(c + Vector2(0, -30), e.glyph, 30, Color(e.color, a), _serif)
	_centered(c + Vector2(0, 6), e.title.to_upper(), 20, Color(GOLD, a), _ui)
	_wrapped(c + Vector2(0, 26), why if why != "" else e.desc, inner * 1.4, 12, Color(DIM if why == "" else Color(1, 0.55, 0.6), a))
	_centered(c + Vector2(0, inner - 34), _progress_line(), 12, Color(TEXT, 0.7 * a), _ui)


func _progress_line() -> String:
	var field = get_tree().get_first_node_in_group("math_fields")
	if field == null:
		return "M / Esc  close"
	var xp = field.get("_xp")
	return "Lv. %d   ·   ✓ %d solved" % [xp.level if xp else 1, field.solved_count]


func _centered(p: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_canvas.draw_string(font, p + Vector2(-w * 0.5, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _wrapped(p: Vector2, text: String, width: float, size: int, color: Color) -> void:
	_canvas.draw_multiline_string(_ui, p + Vector2(-width * 0.5, size), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 3, color)
