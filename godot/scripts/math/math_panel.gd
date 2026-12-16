extends CanvasLayer
## Answer box for the floating maths problems, created by math_field.gd.
## Built in code so the whole maths system is drop-in (one node in a scene).
##
## Layout (bottom-centre, neon card style, border = tier colour):
##   ♘  FACTORIZE                       [Ask AI]  try 1/3
##                 x² − 9                     <- the problem, drawn in 2D (math_view.gd)
##   [ your answer…                         ]  <- 2D maths editor (math_input.gd)
##   √  ⁿ√  a/b  xⁿ  …  Σ  ∫  lim  π  ≤ …       <- clickable symbol palette
##   hint about the box being typed in (exponent, lower limit…)
##   feedback / hint / revealed answer (2D)
##   key help line
## plus a level/XP bar and "solved" counter in the top-right corner, and a
## brief "LEVEL UP" banner, all always visible (not just while a box is open).
## "Ask AI" opens math_chat.gd (chat with Claude about the problem) in a
## column on the right; the answer box slides left to make room.
##
## Keys: Enter = submit, Esc = hide the chat if open, else leave (handled here before the editor or the
## player see it). The editor only takes keyboard focus once every key is
## released, so a W held while walking up doesn't type "wwww".

signal submitted(text: String)
signal closed

const MathExpr := preload("res://scripts/math/math_expr.gd")
const MathView := preload("res://scripts/math/math_view.gd")
const MathInput := preload("res://scripts/math/math_input.gd")
const MathChat := preload("res://scripts/math/math_chat.gd")

## Palette: [button, command for MathInput.run_command, tooltip (how to type it)].
const PALETTE := [
	["√", "sqrt", "Square root  —  type sqrt(…) or √"],
	["ⁿ√", "root", "n-th root  —  type root(3)(8) or sqrt[3](8)"],
	["a⁄b", "frac", "Fraction  —  type /  (takes the term before it)"],
	["xⁿ", "pow", "Power  —  type ^ (x^2, x^(n+1)) or ²"],
	["xₙ", "sub", "Subscript  —  type _ (u_n, x_1)"],
	["|x|", "abs", "Absolute value  —  type | or abs(…)"],
	["( )", "paren", "Brackets  —  type ("],
	["Σ", "sum", "Sum  —  type sum_(k=1)^(n) …"],
	["∏", "prod", "Product  —  type prod_(k=1)^(n) …"],
	["∫", "int", "Integral  —  type int_0^1 … dx"],
	["lim", "lim", "Limit  —  type lim_(x->0) …"],
	["(ⁿₖ)", "binom", "Binomial coefficient  —  type binom(n, k)"],
	["π", "π", "Pi  —  type pi"],
	["∞", "∞", "Infinity  —  type inf"],
	["±", "±", "Plus-minus  —  type +-"],
	["≤", "≤", "type <="],
	["≥", "≥", "type >="],
	["≠", "≠", "type !="],
	["→", "→", "type ->"],
	["θ", "θ", "Greek letters  —  type their name: theta, alpha, lambda…"],
]

const COL_OK := Color(0.5, 1.0, 0.72)
const COL_BAD := Color(1.0, 0.5, 0.6)
const COL_WARN := Color(1.0, 0.84, 0.45)
const COL_DIM := Color(0.78, 0.74, 0.95, 0.75)
const COL_TEXT := Color(0.96, 0.95, 1.0)
const BOX_HALF_W := 410.0
const CHAT_GAP := 24.0

var is_open := false

var _box: PanelContainer
var _style: StyleBoxFlat
var _input_style: StyleBoxFlat
var _task_label: Label
var _tries_label: Label
var _expr_view: MathView
var _answer: MathInput
var _reveal_view: MathView
var _preview_label: Label        # context hint of the editor
var _feedback_label: Label
var _hint_label: Label
var _score_label: Label
var _level_label: Label
var _xp_bar: ProgressBar
var _levelup_label: Label
var _chat: MathChat
var _math_font: SystemFont
var _ui_font: SystemFont
var _waiting_for_keys := false
var _locked := false
var _prev_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _tween: Tween
var _levelup_tween: Tween


func _ready() -> void:
	layer = 10
	_build()
	_box.visible = false
	get_viewport().size_changed.connect(_layout_chat)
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
	# Equations (algebra) live in `prompt`, laid out side by side by set_prompt.
	if problem.has("prompt"):
		_expr_view.set_prompt(problem.prompt)
	else:
		_expr_view.set_expression(problem.get("source", ""))
	_answer.clear()
	_answer.editable = true
	_preview_label.text = " "
	_feedback_label.text = ""
	_hint_label.text = ""
	_reveal_view.visible = false
	set_tries(0, max_tries)
	_chat.set_problem(problem, color)  # new conversation for each problem
	_hide_chat()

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
	_chat.cancel()
	_hide_chat()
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


## Too many tries: show the answer (machine text, drawn in 2D) + rule; Esc continues.
func reveal(answer_text: String, hint: String) -> void:
	_locked = true
	_answer.editable = false
	show_feedback("The answer was      (Esc to continue)", "warn", hint)
	_reveal_view.set_expression(answer_text)
	_reveal_view.visible = true


func set_score(solved: int) -> void:
	_score_label.text = "♟  %d solved" % solved


## Updates the level label + XP bar (xp_system.gd's xp_changed signal).
func set_xp(xp: int, xp_to_next: int, level: int) -> void:
	_level_label.text = "Lv. %d   (%d / %d XP)" % [level, xp, xp_to_next]
	_xp_bar.max_value = float(xp_to_next)
	_xp_bar.value = float(xp)


## Brief centre-top banner when xp_system.gd's leveled_up signal fires.
func show_level_up(level: int) -> void:
	_levelup_label.text = "⬆  LEVEL %d" % level
	_levelup_label.visible = true
	_levelup_label.modulate.a = 0.0
	if _levelup_tween:
		_levelup_tween.kill()
	_levelup_tween = create_tween()
	_levelup_tween.tween_property(_levelup_label, "modulate:a", 1.0, 0.25)
	_levelup_tween.tween_interval(1.4)
	_levelup_tween.tween_property(_levelup_label, "modulate:a", 0.0, 0.6)
	_levelup_tween.tween_callback(func(): _levelup_label.visible = false)


func _process(_delta: float) -> void:
	# Wait until the movement keys are released before typing goes to the box.
	if _waiting_for_keys and not Input.is_anything_pressed():
		_waiting_for_keys = false
		set_process(false)
		_focus_input()


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _chat.visible:
			_hide_chat()
			_focus_input()
		else:
			close()


func _toggle_chat() -> void:
	if _chat.visible:
		_hide_chat()
		_focus_input()
	else:
		_chat.open_chat()
		_layout_chat()


func _hide_chat() -> void:
	_chat.close_chat()
	_layout_chat()


# Chat open: it takes a right-hand column (260-460 px, whatever fits beside the
# 820 px box) and the box shifts left by half of it, so the two never overlap.
func _layout_chat() -> void:
	var w := 0.0
	if _chat.visible:
		var vp := get_viewport().get_visible_rect().size.x
		w = clampf(vp - 2.0 * BOX_HALF_W - 3.0 * CHAT_GAP, 260.0, 460.0)
		_chat.offset_left = -(w + CHAT_GAP)
	var shift := (w + CHAT_GAP) * 0.5 if w > 0.0 else 0.0
	_box.offset_left = -BOX_HALF_W - shift
	_box.offset_right = BOX_HALF_W - shift


# What the chat sends along with a question: the answer box, readable.
func _answer_for_chat() -> String:
	if _answer.is_empty():
		return ""
	var r: Dictionary = _answer.get_answer()
	return MathExpr.display(r.text) if r.err == "" else "%s (unfinished: %s)" % [r.text, r.err]


# The editor is WYSIWYG, so instead of a "reads as" preview this line says
# what the box being typed in is for (exponent, lower limit, …).
func _on_answer_changed() -> void:
	if _preview_label == null:
		return  # the editor's first clear() runs before the rest of the box is built
	var h := _answer.context_hint()
	_preview_label.text = h if h != "" else " "


# Enter in the editor: unfinished formulas (an empty box, ∫ without dx) are
# reported here and don't count as a try; otherwise the machine text goes
# to the field, which checks it with math_expr.gd.
func _on_answer_submitted() -> void:
	if _locked:
		return
	var r: Dictionary = _answer.get_answer()
	if not _answer.is_empty() and r.err != "":
		show_feedback("Not finished yet — %s." % r.err, "warn")
		return
	submitted.emit(r.text if not _answer.is_empty() else "")


func _focus_input() -> void:
	if not is_open or _locked:
		return
	_answer.grab_focus()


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

	# Level / XP bar / solved counter, stacked top-right.
	var hud := VBoxContainer.new()
	hud.anchor_left = 1.0
	hud.anchor_right = 1.0
	hud.offset_left = -300.0
	hud.offset_right = -28.0
	hud.offset_top = 20.0
	hud.add_theme_constant_override("separation", 4)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)

	_level_label = _make_label(_ui_font, 18, Color(0.88, 0.9, 1.0, 0.95))
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.9))
	_level_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(_level_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 8)
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(1.0, 1.0, 1.0, 0.1)
	xp_bg.set_corner_radius_all(4)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.55, 0.85, 1.0, 0.95)
	xp_fill.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	hud.add_child(_xp_bar)

	_score_label = _make_label(_ui_font, 20, Color(0.88, 0.9, 1.0, 0.9))
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.9))
	_score_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(_score_label)
	set_score(0)

	# "LEVEL UP" banner, centre-top, hidden until show_level_up().
	_levelup_label = _make_label(_ui_font, 30, Color(0.65, 0.95, 1.0, 1.0))
	_levelup_label.anchor_left = 0.5
	_levelup_label.anchor_right = 0.5
	_levelup_label.offset_left = -200.0
	_levelup_label.offset_right = 200.0
	_levelup_label.offset_top = 60.0
	_levelup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levelup_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.95))
	_levelup_label.add_theme_constant_override("outline_size", 8)
	_levelup_label.visible = false
	root.add_child(_levelup_label)

	# The answer card, anchored bottom-centre and growing upwards.
	_box = PanelContainer.new()
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -BOX_HALF_W
	_box.offset_right = BOX_HALF_W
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
	# Chat button: never takes focus, so typing stays in the editor.
	var ask := Button.new()
	ask.text = "✦ Ask AI"
	ask.tooltip_text = "Chat with Claude about this problem (hints, explanations)"
	ask.focus_mode = Control.FOCUS_NONE
	ask.add_theme_font_override("font", _ui_font)
	ask.add_theme_font_size_override("font_size", 14)
	ask.add_theme_color_override("font_color", Color(0.85, 0.85, 1.0, 0.9))
	var ask_style := StyleBoxFlat.new()
	ask_style.bg_color = Color(1.0, 1.0, 1.0, 0.07)
	ask_style.set_corner_radius_all(6)
	ask_style.content_margin_left = 10.0
	ask_style.content_margin_right = 10.0
	var ask_hover := ask_style.duplicate()
	ask_hover.bg_color = Color(0.6, 0.9, 1.0, 0.2)
	ask.add_theme_stylebox_override("normal", ask_style)
	ask.add_theme_stylebox_override("hover", ask_hover)
	ask.add_theme_stylebox_override("pressed", ask_hover)
	ask.pressed.connect(_toggle_chat)
	head.add_child(ask)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	head.add_child(gap)
	_tries_label = _make_label(_ui_font, 15, COL_DIM)
	head.add_child(_tries_label)

	# The problem, drawn as 2D maths.
	_expr_view = MathView.new()
	_expr_view.font_size = 40
	_expr_view.color = COL_TEXT
	_expr_view.min_height = 56.0
	vb.add_child(_expr_view)

	# The answer editor, in a dark frame (border = tier colour).
	_input_style = StyleBoxFlat.new()
	_input_style.bg_color = Color(0.0, 0.0, 0.0, 0.38)
	_input_style.border_width_bottom = 2
	_input_style.set_corner_radius_all(6)
	_input_style.content_margin_left = 14.0
	_input_style.content_margin_right = 14.0
	_input_style.content_margin_top = 6.0
	_input_style.content_margin_bottom = 6.0
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _input_style)
	vb.add_child(frame)
	_answer = MathInput.new()
	_answer.font_size = 30
	_answer.min_height = 62.0
	_answer.color = COL_TEXT
	_answer.placeholder_text = "your answer…    e.g.  sqrt(8),  x^2 − 9,  (x − 3)(x + 3)"
	_answer.changed.connect(_on_answer_changed)
	_answer.submitted.connect(_on_answer_submitted)
	frame.add_child(_answer)

	# Symbol palette: buttons never take focus, so typing continues in the editor.
	var pal := HBoxContainer.new()
	pal.alignment = BoxContainer.ALIGNMENT_CENTER
	pal.add_theme_constant_override("separation", 4)
	vb.add_child(pal)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1.0, 1.0, 1.0, 0.06)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 6.0
	normal.content_margin_right = 6.0
	var hover := normal.duplicate()
	hover.bg_color = Color(0.6, 0.9, 1.0, 0.18)
	for entry in PALETTE:
		var b := Button.new()
		b.text = entry[0]
		b.tooltip_text = entry[2]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(32, 30)
		b.add_theme_font_override("font", _math_font)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color(0.85, 0.85, 1.0, 0.85))
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.pressed.connect(_answer.run_command.bind(entry[1]))
		pal.add_child(b)

	_preview_label = _make_label(_math_font, 20, COL_DIM)
	vb.add_child(_preview_label)

	_feedback_label = _make_label(_ui_font, 19, COL_OK)
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_feedback_label)

	_reveal_view = MathView.new()  # the answer after too many tries
	_reveal_view.font_size = 32
	_reveal_view.color = COL_WARN
	_reveal_view.visible = false
	vb.add_child(_reveal_view)

	_hint_label = _make_label(_math_font, 18, Color(0.85, 0.8, 1.0, 0.85))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_hint_label)

	var help := _make_label(_ui_font, 13, Color(0.7, 0.68, 0.9, 0.55))
	help.text = "Enter submit  ·  Esc leave  ·  sqrt(8)  ·  root(3)(8)  ·  x^2  ·  3/4  ·  sum_(k=1)^(n)  ·  int_0^1 … dx  ·  lim_(x->0)  ·  pi  theta  ·  Tab next box"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(help)

	# Chat column on the right, below the level/XP HUD; hidden until "Ask AI".
	_chat = MathChat.new()
	_chat.anchor_left = 1.0
	_chat.anchor_right = 1.0
	_chat.anchor_bottom = 1.0
	_chat.offset_right = -CHAT_GAP
	_chat.offset_top = 120.0
	_chat.offset_bottom = -40.0
	_chat.visible = false
	_chat.answer_provider = _answer_for_chat
	root.add_child(_chat)


func _make_label(font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
