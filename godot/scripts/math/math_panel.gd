extends CanvasLayer
## Answer box for the floating maths problems, created by math_field.gd.
## Built in code so the whole maths system is drop-in (one node in a scene).
##
## Layout (bottom-centre, neon card style, border = tier colour):
##   ♘  FACTORIZE                               try 1/3
##                 x² − 9                     <- the problem
##   [ your answer…                         ]  <- LineEdit
##   reads as  (x − 3)(x + 3)                  <- live preview of the parse
##   feedback / hint / revealed answer
##   key help line
## plus a small "solved" counter in the top-right corner (always visible).
##
## Keys: Enter = submit, Esc = leave (handled here before the LineEdit or the
## player see it). The LineEdit only takes keyboard focus once every key is
## released, so a W held while walking up doesn't type "wwww".

signal submitted(text: String)
signal closed

const MathExpr := preload("res://scripts/math/math_expr.gd")

const COL_OK := Color(0.5, 1.0, 0.72)
const COL_BAD := Color(1.0, 0.5, 0.6)
const COL_WARN := Color(1.0, 0.84, 0.45)
const COL_DIM := Color(0.78, 0.74, 0.95, 0.75)
const COL_TEXT := Color(0.96, 0.95, 1.0)

var is_open := false

var _box: PanelContainer
var _style: StyleBoxFlat
var _input_style: StyleBoxFlat
var _task_label: Label
var _tries_label: Label
var _expr_label: Label
var _answer: LineEdit
var _preview_label: Label
var _feedback_label: Label
var _hint_label: Label
var _score_label: Label
var _math_font: SystemFont
var _ui_font: SystemFont
var _waiting_for_keys := false
var _locked := false
var _prev_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _tween: Tween


func _ready() -> void:
	layer = 10
	_build()
	_box.visible = false
	set_process(false)  # only runs while waiting to grab keyboard focus


## Shows the box for `problem` (tier colour + glyph from the field).
func open(problem: Dictionary, color: Color, glyph: String, max_tries: int) -> void:
	is_open = true
	_locked = false
	_style.border_color = color
	_style.shadow_color = Color(color, 0.32)
	_input_style.border_color = Color(color, 0.85)
	_task_label.text = "%s   %s" % [glyph, String(problem.get("task", "Solve")).to_upper()]
	_task_label.add_theme_color_override("font_color", color.lightened(0.2))
	_expr_label.text = problem.get("prompt", MathExpr.display(problem.get("source", "")))
	_answer.text = ""
	_answer.editable = true
	_preview_label.text = " "
	_feedback_label.text = ""
	_hint_label.text = ""
	set_tries(0, max_tries)

	# Fade in only (no slide: the bottom-anchored box re-lays itself out as
	# its text changes, a position tween would fight that).
	_box.visible = true
	_box.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_box, "modulate:a", 1.0, 0.2)

	# Free the cursor so the box can be clicked; restored on close.
	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_waiting_for_keys = true
	set_process(true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_waiting_for_keys = false
	set_process(false)
	_answer.release_focus()
	_box.visible = false
	Input.mouse_mode = _prev_mouse_mode
	closed.emit()


func set_tries(used: int, max_tries: int) -> void:
	_tries_label.text = "try %d/%d" % [mini(used + 1, max_tries), max_tries]


## kind: "ok" | "bad" | "warn"
func show_feedback(msg: String, kind: String, hint := "") -> void:
	_feedback_label.text = msg
	_feedback_label.add_theme_color_override("font_color",
		COL_OK if kind == "ok" else (COL_WARN if kind == "warn" else COL_BAD))
	_hint_label.text = ("Hint: " + hint) if hint != "" else ""
	if kind == "bad":
		_shake()


## Correct answer: lock the box (the field closes it after a short delay).
func show_solved(msg: String) -> void:
	_locked = true
	_answer.editable = false
	show_feedback(msg, "ok")


## Too many tries: show the answer + rule; Esc continues.
func reveal(answer_text: String, hint: String) -> void:
	_locked = true
	_answer.editable = false
	show_feedback("Answer:  " + answer_text + "      (Esc to continue)", "warn", hint)


func set_score(solved: int) -> void:
	_score_label.text = "♟  %d solved" % solved


func _process(_delta: float) -> void:
	# Wait until the movement keys are released before typing goes to the box.
	if _waiting_for_keys and not Input.is_anything_pressed():
		_waiting_for_keys = false
		set_process(false)
		_focus_input()


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_text_changed(text: String) -> void:
	var p := MathExpr.preview(text)
	if p.text == "":
		_preview_label.text = " "
	elif p.ok:
		_preview_label.text = "reads as   " + p.text
	else:
		_preview_label.text = "…  " + p.text


func _on_text_submitted(text: String) -> void:
	if not _locked:
		submitted.emit(text)
	if not _locked:
		_focus_input.call_deferred()  # keep typing after a wrong try


func _focus_input() -> void:
	if not is_open or _locked:
		return
	_answer.grab_focus()
	if _answer.has_method("edit") and not _answer.is_editing():
		_answer.edit()  # Godot 4.4+: focus alone doesn't start editing


func _shake() -> void:
	var x := _box.position.x
	var t := create_tween()
	for i in 4:
		t.tween_property(_box, "position:x", x + (8.0 if i % 2 == 0 else -8.0), 0.04)
	t.tween_property(_box, "position:x", x, 0.04)


# ------------------------------------------------------------------- layout

func _build() -> void:
	_math_font = SystemFont.new()
	_math_font.font_names = PackedStringArray(["Cambria", "Segoe UI Symbol", "Times New Roman", "serif"])
	_ui_font = SystemFont.new()
	_ui_font.font_names = PackedStringArray(["Segoe UI", "Segoe UI Symbol", "Arial", "sans-serif"])
	_ui_font.font_weight = 600

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Solved counter, top-right.
	_score_label = _make_label(_ui_font, 20, Color(0.88, 0.9, 1.0, 0.9))
	_score_label.anchor_left = 1.0
	_score_label.anchor_right = 1.0
	_score_label.offset_left = -300.0
	_score_label.offset_right = -28.0
	_score_label.offset_top = 20.0
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.9))
	_score_label.add_theme_constant_override("outline_size", 6)
	root.add_child(_score_label)
	set_score(0)

	# The answer card, anchored bottom-centre and growing upwards.
	_box = PanelContainer.new()
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -410.0
	_box.offset_right = 410.0
	_box.offset_top = -40.0
	_box.offset_bottom = -40.0
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.035, 0.02, 0.09, 0.88)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(14)
	_style.shadow_size = 18
	_style.content_margin_left = 30.0
	_style.content_margin_right = 30.0
	_style.content_margin_top = 18.0
	_style.content_margin_bottom = 16.0
	_box.add_theme_stylebox_override("panel", _style)
	root.add_child(_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_box.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	_task_label = _make_label(_ui_font, 18, COL_TEXT)
	head.add_child(_task_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_tries_label = _make_label(_ui_font, 15, COL_DIM)
	head.add_child(_tries_label)

	_expr_label = _make_label(_math_font, 42, COL_TEXT)
	_expr_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_expr_label)

	_answer = LineEdit.new()
	_answer.placeholder_text = "your answer…   e.g.  (x − 3)(x + 3)"
	_answer.max_length = 120
	_answer.add_theme_font_override("font", _math_font)
	_answer.add_theme_font_size_override("font_size", 28)
	_answer.add_theme_color_override("font_color", COL_TEXT)
	_answer.add_theme_color_override("font_placeholder_color", Color(0.7, 0.68, 0.9, 0.4))
	_answer.add_theme_color_override("caret_color", Color(0.6, 0.95, 1.0))
	_input_style = StyleBoxFlat.new()
	_input_style.bg_color = Color(0.0, 0.0, 0.0, 0.38)
	_input_style.border_width_bottom = 2
	_input_style.set_corner_radius_all(6)
	_input_style.content_margin_left = 14.0
	_input_style.content_margin_right = 14.0
	_input_style.content_margin_top = 6.0
	_input_style.content_margin_bottom = 6.0
	_answer.add_theme_stylebox_override("normal", _input_style)
	_answer.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_answer.add_theme_stylebox_override("read_only", _input_style)
	if "keep_editing_on_text_submit" in _answer:
		_answer.set("keep_editing_on_text_submit", true)  # Godot 4.4+: stay in the box after Enter
	_answer.text_changed.connect(_on_text_changed)
	_answer.text_submitted.connect(_on_text_submitted)
	vb.add_child(_answer)

	_preview_label = _make_label(_math_font, 20, COL_DIM)
	vb.add_child(_preview_label)

	_feedback_label = _make_label(_ui_font, 19, COL_OK)
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_feedback_label)

	_hint_label = _make_label(_math_font, 18, Color(0.85, 0.8, 1.0, 0.85))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_hint_label)

	var help := _make_label(_ui_font, 13, Color(0.7, 0.68, 0.9, 0.55))
	help.text = "Enter  submit    ·    Esc  leave    ·    x^2 or x²  power    ·    sqrt(8) or √8  root    ·    2x(x+1)  implicit ×    ·    3/4  fraction"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(help)


func _make_label(font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
