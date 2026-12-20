extends CanvasLayer
## The Grimoire: the in-game tutorial book (autoload "Grimoire" in project.godot).
## Open with H, or with the Grimoire slice of the M wheel (scripts/ui/menu_wheel.gd).
##
## One chapter per maths branch + "Rules of the Game" (content: grimoire_lessons.gd).
## A chapter is a short deck of lesson cards (rule · examples drawn as real maths
## by math_view.gd · trap · horizon) shown as a constellation: reading a card
## lights its star. The last node is the Trial: 3 tier-1 problems from the realm's
## own generator, typed in math_input.gd and judged by math_expr.gd. Passing it
## the first time stamps the chapter's Seal and gives XP (MathField.award_xp).
## It opens on the chapter of the problems nearest the player, and a toast
## announces a chapter the first time its realm is entered.
## The world is paused while the book is open (this layer runs PROCESS_MODE_ALWAYS).
## Progress (stars, seals, seen chapters) is saved to user://grimoire.cfg.

const Lessons := preload("res://scripts/tutorial/grimoire_lessons.gd")
const MathExpr := preload("res://scripts/math/math_expr.gd")
const MathView := preload("res://scripts/math/math_view.gd")
const MathInput := preload("res://scripts/math/math_input.gd")

const SAVE_PATH := "user://grimoire.cfg"
const GOLD := Color(1.0, 0.82, 0.45)
const TEXT := Color(0.96, 0.95, 1.0)
const DIM := Color(0.78, 0.74, 0.95, 0.72)
const OK := Color(0.5, 1.0, 0.72)
const BAD := Color(1.0, 0.5, 0.6)
const WARN := Color(1.0, 0.84, 0.45)
const TRAP := Color(1.0, 0.45, 0.55)
const FAR := Color(0.7, 0.6, 1.0)
const RUNES := "∑∫∂π∞√≡∀∃∈ℵφλΩ∇⊕≈∮ℝℤℚℂ♛♞♜♝"
const TRIAL_LENGTH := 3
const TRIAL_XP := 10      # per correct Trial answer, until the Seal is won
const SEAL_XP := 40       # bonus for the first Seal of a chapter
const MISSES_BEFORE_REVEAL := 2

var is_open := false

var _chapters: Array = Lessons.CHAPTERS
var _chapter := 0
var _card := 0
var _in_trial := false
var _here := -1                     # chapter of the realm the player stands in
var _save := ConfigFile.new()
var _was_paused := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _time := 0.0
var _scan := 0.0                    # seconds until the next "new chapter" check
var _scene_id := 0
var _player: Node3D
var _hidden: Array[CanvasLayer] = []  # HUD layers hidden while the book is open

# Trial state.
var _rng := RandomNumberGenerator.new()
var _trial_gen: Object
var _trial_problem: Dictionary
var _trial_done := 0
var _trial_misses := 0
var _trial_pick := 0
var _trial_locked := false

# Nodes.
var _root: Control
var _ui: SystemFont
var _serif: SystemFont
var _rows: Array[PanelContainer] = []
var _row_styles: Array[StyleBoxFlat] = []
var _row_info: Array[Label] = []
var _sky: Control
var _card_panel: PanelContainer
var _card_style: StyleBoxFlat
var _body: VBoxContainer
var _scroll: ScrollContainer
var _prev_btn: Button
var _next_btn: Button
var _progress_label: Label
var _toast: Label
var _toast_tween: Tween
var _flip_tween: Tween
var _stamp: Label
var _trial_input: MathInput
var _trial_view: MathView
var _trial_task: Label
var _trial_feedback: Label
var _trial_hint: Label
var _trial_reveal: MathView
var _trial_pips: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_save.load(SAVE_PATH)  # missing file = fresh progress
	_build()
	_root.visible = false


# ================================================================ public API

## Opens the book, on chapter `id` ("" = the realm the player is standing in).
func open(id := "") -> void:
	if is_open:
		return
	_player = _find_player()
	_here = _chapter_here()
	var target := _index_of(id) if id != "" else (_here if _here >= 0 else 0)
	is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_toast.visible = false
	# Hide the HUDs drawn below the book (XP bar, atlas label…): its header shows the level.
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l != self and l.visible and l.layer < layer:
			l.visible = false
			_hidden.append(l)
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	_select_chapter(target, true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	if _trial_input:
		_trial_input.release_focus()
	_root.visible = false
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	get_tree().paused = _was_paused
	Input.mouse_mode = _prev_mouse


## True when the book may open now (a player in control, nothing being typed).
func can_open() -> bool:
	var p := _find_player()
	return p != null and p.get("controls_enabled") == true and not get_tree().paused \
		and get_viewport().gui_get_focus_owner() == null


# ================================================================ input

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not is_open:
		if event.keycode == KEY_H and not event.is_command_or_control_pressed() and can_open():
			open()
			get_viewport().set_input_as_handled()
		return
	# Typing in the Trial box: only Esc is ours, every other key (H, arrows,
	# Enter → submitted) goes on to the answer editor as usual.
	var typing := _in_trial and _trial_input != null and _trial_input.has_focus()
	if typing and event.keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_ESCAPE, KEY_H:
			close()
		KEY_LEFT:
			_turn(-1)
		KEY_RIGHT:
			_turn(1)
		KEY_UP:
			_select_chapter(posmod(_chapter - 1, _chapters.size()))
		KEY_DOWN:
			_select_chapter(posmod(_chapter + 1, _chapters.size()))
		KEY_ENTER, KEY_KP_ENTER:
			if _in_trial:
				_trial_submit()
			else:
				_turn(1)


func _process(delta: float) -> void:
	_time += delta
	if is_open:
		_root.queue_redraw()
		_sky.queue_redraw()
		return
	# Once a second: has the player walked into a realm whose chapter is new?
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 1.0
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.get_instance_id() != _scene_id:
		_scene_id = scene.get_instance_id()
		_player = null
	if not _save.get_value("seen", "basics", false):
		_mark_seen(0)
		_scan = 8.0  # let the welcome toast finish before announcing the realm
		_show_toast("✦  New here?  Press  H  to open the Grimoire   ·   M  for the menu")
		return
	var here := _chapter_here()
	if here >= 0 and not _save.get_value("seen", _chapters[here].id, false):
		_mark_seen(here)
		_show_toast("✦  New Grimoire chapter:  %s   —   press  H" % _chapters[here].name)


# ================================================================ chapters & cards

func _select_chapter(i: int, instant := false) -> void:
	_chapter = i
	_in_trial = false
	var read := _read_cards(i)
	# Open on the first unread card, so coming back continues where you stopped.
	_card = 0
	for k in _chapters[i].cards.size():
		if not read.has(k):
			_card = k
			break
	_refresh_rows()
	_show(_build_card, instant)


# Next/previous card; after the last card comes the Trial.
func _turn(step: int) -> void:
	var n: int = _chapters[_chapter].cards.size()
	if _in_trial:
		if step < 0:
			_in_trial = false
			_card = n - 1
			_show(_build_card)
		return
	if _card + step >= n:
		_start_trial()
	elif _card + step >= 0:
		_card += step
		_show(_build_card)


# Card flip: squash to 0 width, rebuild the content, spring back.
func _show(builder: Callable, instant := false) -> void:
	if _flip_tween:
		_flip_tween.kill()
	if instant:
		builder.call()
		_card_panel.scale = Vector2.ONE
		return
	_card_panel.pivot_offset = _card_panel.size * 0.5
	_flip_tween = create_tween()
	_flip_tween.tween_property(_card_panel, "scale:x", 0.0, 0.09).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(builder)
	_flip_tween.tween_callback(func(): _card_panel.pivot_offset = _card_panel.size * 0.5)
	_flip_tween.tween_property(_card_panel, "scale:x", 1.0, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_card() -> void:
	_clear_body()
	var ch: Dictionary = _chapters[_chapter]
	var card: Dictionary = ch.cards[_card]
	var color: Color = ch.color
	_card_style.border_color = color
	_card_style.shadow_color = Color(color, 0.28)
	_body.add_child(_head_row("%s   %s" % [ch.glyph, ch.name.to_upper()],
		"CARD %d / %d" % [_card + 1, ch.cards.size()], color))
	var title := _label(card.t, 26, color.lightened(0.35), _serif)
	_body.add_child(title)
	var rule := _label(card.rule, 17, TEXT)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(rule)
	if card.has("ex"):
		_body.add_child(_examples(card.ex, color))
	if card.has("keys"):
		_body.add_child(_keys(card.keys, color))
	if card.has("trap"):
		_body.add_child(_callout("⚠  TRAP", card.trap, TRAP))
	if card.has("far"):
		_body.add_child(_callout("✧  HORIZON", card.far, FAR))
	if card.has("tip"):
		_body.add_child(_callout("♞  TIP", card.tip, GOLD))
	_scroll.scroll_vertical = 0
	_mark_read(_chapter, _card)
	_update_footer()


# Example rows: a short caption on the left, real maths on the right.
func _examples(rows: Array, color: Color) -> Control:
	var panel := _inner_panel(Color(color, 0.06), Color(color, 0.25))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	panel.add_child(grid)
	for row in rows:
		var cap := _label(row[0], 15, DIM)
		cap.custom_minimum_size.x = 250
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.size_flags_vertical = Control.SIZE_FILL
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(cap)
		var view := MathView.new()
		view.font_size = 24
		view.padding = Vector2(4, 1)
		view.center = false
		view.color = TEXT
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view.set_prompt(row[1])
		grid.add_child(view)
	return panel


# Key / symbol chips: [chip, meaning].
func _keys(rows: Array, color: Color) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	for row in rows:
		var chip := _label(row[0], 15, color.lightened(0.4))
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.custom_minimum_size.x = 96
		var st := StyleBoxFlat.new()
		st.bg_color = Color(color, 0.12)
		st.border_color = Color(color, 0.6)
		st.set_border_width_all(1)
		st.border_width_bottom = 3  # keycap
		st.set_corner_radius_all(6)
		st.content_margin_left = 8
		st.content_margin_right = 8
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		chip.add_theme_stylebox_override("normal", st)
		grid.add_child(chip)
		var what := _label(row[1], 16, TEXT)
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(what)
	return grid


func _callout(tag: String, text: String, color: Color) -> Control:
	var panel := _inner_panel(Color(color, 0.08), Color(color, 0.0))
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_width_left = 3
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(color, 0.85)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)
	var t := _label(tag, 13, color)
	t.custom_minimum_size.x = 92
	hb.add_child(t)
	var body := _label(text, 16, TEXT.lerp(color, 0.15))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(body)
	return panel


# ================================================================ trial

func _start_trial() -> void:
	_in_trial = true
	_trial_done = 0
	_trial_pick = 0
	var path: String = _chapters[_chapter].trial
	_trial_gen = load(path).new() if path != "" else null
	_show(_build_trial)


func _build_trial() -> void:
	_clear_body()
	var ch: Dictionary = _chapters[_chapter]
	var color: Color = ch.color
	_card_style.border_color = GOLD
	_card_style.shadow_color = Color(GOLD, 0.3)
	var sealed := _has_seal(_chapter)
	_body.add_child(_head_row("♛   TRIAL OF %s" % ch.name.to_upper(),
		"SEAL WON" if sealed else "+%d XP SEAL" % (SEAL_XP + TRIAL_LENGTH * TRIAL_XP), GOLD))
	_trial_pips = _label("", 26, GOLD, _serif)
	_body.add_child(_trial_pips)
	var intro := _label("Answer %d pawn problems of this realm. Same answer box as the cards. Enter to check." \
		% TRIAL_LENGTH, 15, DIM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(intro)
	_trial_task = _label("", 19, color.lightened(0.35))
	_trial_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_trial_task)
	_trial_view = MathView.new()
	_trial_view.font_size = 36
	_trial_view.color = TEXT
	_trial_view.min_height = 52.0
	_body.add_child(_trial_view)
	var frame := _inner_panel(Color(0, 0, 0, 0.35), Color(color, 0.8))
	_body.add_child(frame)
	_trial_input = MathInput.new()
	_trial_input.font_size = 28
	_trial_input.min_height = 56.0
	_trial_input.color = TEXT
	_trial_input.placeholder_text = "your answer…"
	_trial_input.submitted.connect(_trial_submit)
	frame.add_child(_trial_input)
	_trial_feedback = _label("", 17, OK)
	_body.add_child(_trial_feedback)
	_trial_hint = _label("", 15, WARN)
	_trial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_trial_hint)
	_trial_reveal = MathView.new()
	_trial_reveal.font_size = 28
	_trial_reveal.color = WARN
	_trial_reveal.visible = false
	_body.add_child(_trial_reveal)
	_next_question()
	_update_footer()


func _next_question() -> void:
	_trial_misses = 0
	_trial_locked = false
	if _trial_gen:
		_trial_problem = _trial_gen.generate(_rng, 1)
	else:
		var list: Array = _chapters[_chapter].trial_list
		_trial_problem = list[_trial_pick % list.size()]
		_trial_pick += 1
	_trial_task.text = String(_trial_problem.get("task", "Solve"))
	if _trial_problem.has("prompt"):
		_trial_view.set_prompt(_trial_problem.prompt)
	else:
		_trial_view.set_expression(_trial_problem.get("source", ""))
	_trial_input.clear()
	_trial_input.editable = true
	_trial_feedback.text = ""
	_trial_hint.text = ""
	_trial_reveal.visible = false
	_trial_pips.text = _pips()
	_trial_input.grab_focus.call_deferred()


func _trial_submit() -> void:
	if not _in_trial or _trial_locked:
		return
	var r: Dictionary = _trial_input.get_answer()
	if not _trial_input.is_empty() and r.err != "":
		_feedback("Not finished yet — %s." % r.err, WARN)
		return
	var res := MathExpr.check_answer(r.text if not _trial_input.is_empty() else "", _trial_problem)
	if res.ok:
		_trial_locked = true
		_trial_done += 1
		var sealed := _has_seal(_chapter)
		if not sealed:
			_award(TRIAL_XP)
		_feedback("%s%s" % [res.msg, "" if sealed else "   +%d XP" % TRIAL_XP], OK)
		_trial_pips.text = _pips()
		get_tree().create_timer(0.9).timeout.connect(_after_correct.bind(_chapter))
		return
	if res.attempt:
		_trial_misses += 1
	_feedback(res.msg, WARN if res.near or not res.attempt else BAD)
	if _trial_misses > 0:
		_trial_hint.text = "Hint: " + String(_trial_problem.get("hint", ""))
	if _trial_misses >= MISSES_BEFORE_REVEAL:
		# Show the answer, then a fresh question of the same kind (no progress lost).
		_trial_locked = true
		_trial_reveal.set_expression(_trial_problem.get("answer", ""))
		_trial_reveal.visible = true
		_feedback("The answer was this — study it, a new one is coming.", WARN)
		get_tree().create_timer(2.6).timeout.connect(_after_reveal.bind(_chapter))


# ◆ ◆ ◇ : Trial answers found so far.
func _pips() -> String:
	var parts := PackedStringArray()
	for k in TRIAL_LENGTH:
		parts.append("◆" if k < _trial_done else "◇")
	return "  ".join(parts)


func _after_correct(chapter: int) -> void:
	if not is_open or not _in_trial or chapter != _chapter:
		return
	if _trial_done < TRIAL_LENGTH:
		_next_question()
		return
	var first := not _has_seal(chapter)
	if first:
		_save.set_value("seal", _chapters[chapter].id, true)
		_save.save(SAVE_PATH)
		_award(SEAL_XP)
	_stamp_seal(first)
	_refresh_rows()
	_in_trial = false
	_show(_build_card)


func _after_reveal(chapter: int) -> void:
	if is_open and _in_trial and chapter == _chapter:
		_next_question()


func _feedback(msg: String, color: Color) -> void:
	_trial_feedback.text = msg
	_trial_feedback.add_theme_color_override("font_color", color)


# Big seal stamped over the book: scale-in, hold, fade.
func _stamp_seal(first: bool) -> void:
	var ch: Dictionary = _chapters[_chapter]
	_stamp.text = "♛\nSEAL OF %s\n%s" % [ch.name.to_upper(), ("+%d XP" % SEAL_XP) if first else "Trial passed again"]
	_stamp.add_theme_color_override("font_color", ch.color.lerp(GOLD, 0.5))
	_stamp.visible = true
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.scale = Vector2.ONE * 2.2
	_stamp.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_stamp, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_stamp, "modulate:a", 1.0, 0.2)
	t.tween_interval(1.6)
	t.tween_property(_stamp, "modulate:a", 0.0, 0.5)
	t.tween_callback(func(): _stamp.visible = false)


func _award(xp: int) -> void:
	var field := _find_field()
	if field and field.has_method("award_xp"):
		field.award_xp(xp)


# ================================================================ progress

func _read_cards(i: int) -> Array:
	return _save.get_value("read", _chapters[i].id, [])


func _mark_read(i: int, card: int) -> void:
	var read := _read_cards(i)
	if read.has(card):
		return
	read.append(card)
	_save.set_value("read", _chapters[i].id, read)
	_save.save(SAVE_PATH)
	_refresh_rows()


func _has_seal(i: int) -> bool:
	return _save.get_value("seal", _chapters[i].id, false)


func _mark_seen(i: int) -> void:
	_save.set_value("seen", _chapters[i].id, true)
	_save.save(SAVE_PATH)


func _index_of(id: String) -> int:
	for i in _chapters.size():
		if _chapters[i].id == id:
			return i
	return 0


# Chapter of the problems nearest the player (MathField.generator_near).
func _chapter_here() -> int:
	var p := _find_player()
	if p == null:
		return -1
	var best := -1
	var best_d := INF
	for f in get_tree().get_nodes_in_group("math_fields"):
		if not f.has_method("generator_near"):
			continue
		var near: Array = f.generator_near(p.global_position)
		var i := Lessons.chapter_of(near[0])
		if i >= 0 and near[1] < best_d:
			best = i
			best_d = near[1]
	return best


func _find_player() -> Node3D:
	if is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var p := scene.get_node_or_null("Player")
	if p == null:
		p = scene.find_child("Player", true, false)
	_player = p as Node3D
	return _player


func _find_field() -> Node:
	var fields := get_tree().get_nodes_in_group("math_fields")
	return fields[0] if fields.size() > 0 else null


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 0.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.4)
	_toast_tween.tween_interval(5.5)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)
	_toast_tween.tween_callback(func(): _toast.visible = false)


# ================================================================ layout

func _build() -> void:
	_ui = SystemFont.new()
	_ui.font_names = PackedStringArray(["Segoe UI", "Segoe UI Symbol", "Arial", "sans-serif"])
	_ui.font_weight = 600
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Cambria", "Segoe UI Symbol", "Times New Roman", "serif"])
	_serif.font_weight = 700

	# Toast lives outside the book so it shows while walking.
	_toast = _label("", 18, GOLD)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -360
	_toast.offset_right = 360
	_toast.offset_top = 112
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.95))
	_toast.add_theme_constant_override("outline_size", 7)
	# Dark pill so the toast stays readable over Sunvale's bright daytime sky.
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.035, 0.02, 0.09, 0.78)
	pill.border_color = Color(GOLD, 0.6)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(18)
	pill.content_margin_top = 6
	pill.content_margin_bottom = 6
	_toast.add_theme_stylebox_override("normal", pill)
	_toast.visible = false
	add_child(_toast)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.draw.connect(_paint_backdrop)
	add_child(_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 38)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	# Header: title, motto, progress, close hint.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	page.add_child(head)
	var title := _label("✦  THE GRIMOIRE  ✦", 28, GOLD, _serif)
	title.add_theme_color_override("font_outline_color", Color(GOLD, 0.18))
	title.add_theme_constant_override("outline_size", 8)
	head.add_child(title)
	var motto := _label("learn  ·  try  ·  miss  ·  learn again", 14, DIM)
	motto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(motto)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_progress_label = _label("", 16, GOLD)
	_progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_progress_label)
	var close_btn := _button("✕  H / Esc", close)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(close_btn)

	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 22)
	page.add_child(main)

	# Chapter list.
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size.x = 262
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(side_scroll)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	side_scroll.add_child(side)
	for i in _chapters.size():
		side.add_child(_chapter_row(i))

	# Constellation + card + footer.
	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.add_theme_constant_override("separation", 8)
	main.add_child(centre)
	_sky = Control.new()
	_sky.custom_minimum_size.y = 44
	_sky.mouse_filter = Control.MOUSE_FILTER_STOP
	_sky.draw.connect(_paint_sky)
	_sky.gui_input.connect(_on_sky_input)
	centre.add_child(_sky)

	_card_panel = PanelContainer.new()
	_card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color(0.035, 0.02, 0.09, 0.9)
	_card_style.set_border_width_all(2)
	_card_style.set_corner_radius_all(16)
	_card_style.shadow_size = 22
	_card_style.content_margin_left = 30
	_card_style.content_margin_right = 30
	_card_style.content_margin_top = 14
	_card_style.content_margin_bottom = 14
	_card_panel.add_theme_stylebox_override("panel", _card_style)
	centre.add_child(_card_panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card_panel.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 7)
	_scroll.add_child(_body)

	var foot := HBoxContainer.new()
	centre.add_child(foot)
	_prev_btn = _button("◀  Back", _turn.bind(-1))
	foot.add_child(_prev_btn)
	var keys := _label("← →  turn   ·   ↑ ↓  chapter   ·   Enter  next", 13, DIM)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(keys)
	_next_btn = _button("Next  ▶", _turn.bind(1))
	foot.add_child(_next_btn)

	# Seal stamp, centred over everything, hidden until a Trial is passed.
	_stamp = _label("", 34, GOLD, _serif)
	_stamp.set_anchors_preset(Control.PRESET_CENTER)
	_stamp.offset_left = -300
	_stamp.offset_right = 300
	_stamp.offset_top = -110
	_stamp.offset_bottom = 110
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.95))
	_stamp.add_theme_constant_override("outline_size", 12)
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.visible = false
	_root.add_child(_stamp)


func _chapter_row(i: int) -> Control:
	var ch: Dictionary = _chapters[i]
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := StyleBoxFlat.new()
	st.set_corner_radius_all(10)
	st.set_border_width_all(1)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", st)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var glyph := _label(ch.glyph, 22, ch.color, _serif)
	glyph.custom_minimum_size = Vector2(34, 34)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(ch.color, 0.12)
	gs.border_color = Color(ch.color, 0.7)
	gs.set_border_width_all(1)
	gs.set_corner_radius_all(17)
	glyph.add_theme_stylebox_override("normal", gs)
	hb.add_child(glyph)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	vb.add_child(_label(ch.name, 15, TEXT))
	var info := _label("", 12, DIM)
	vb.add_child(info)
	row.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_select_chapter(i))
	_rows.append(row)
	_row_styles.append(st)
	_row_info.append(info)
	return row


# Sidebar stars / seals / "you are here", and the header totals.
func _refresh_rows() -> void:
	var seals := 0
	var stars := 0
	var total := 0
	for i in _chapters.size():
		var ch: Dictionary = _chapters[i]
		var n: int = ch.cards.size()
		var read := _read_cards(i).size()
		var sealed := _has_seal(i)
		seals += int(sealed)
		stars += read
		total += n
		var text := "★".repeat(read) + "☆".repeat(maxi(n - read, 0))
		text += "   ♛" if sealed else "   ♔"
		if i == _here:
			text += "   ◉ here"
		_row_info[i].text = text
		_row_info[i].add_theme_color_override("font_color", ch.color.lerp(DIM, 0.35))
		var st := _row_styles[i]
		var on := i == _chapter
		st.bg_color = Color(ch.color, 0.16) if on else Color(0.04, 0.02, 0.1, 0.7)
		st.border_color = Color(ch.color, 0.9) if on else Color(ch.color, 0.18)
		st.border_width_left = 4 if on else 1
	var field := _find_field()
	var xp = field.get("_xp") if field else null
	_progress_label.text = ("Lv. %d     " % xp.level if xp else "") \
		+ "♛ %d / %d Seals     ★ %d / %d" % [seals, _chapters.size(), stars, total]


func _update_footer() -> void:
	var n: int = _chapters[_chapter].cards.size()
	_prev_btn.disabled = not _in_trial and _card == 0
	_prev_btn.text = "◀  Cards" if _in_trial else "◀  Back"
	_next_btn.visible = not _in_trial
	_next_btn.text = "Trial  ♛" if _card == n - 1 else "Next  ▶"


# ---------------------------------------------------------------- drawing

# Dark veil over the paused world, drifting dust, a slow ring of runes and
# gold corner filigree: the No Game No Life "game board" mood.
func _paint_backdrop() -> void:
	var s := _root.size
	var col: Color = _chapters[_chapter].color
	_root.draw_rect(Rect2(Vector2.ZERO, s), Color(0.012, 0.006, 0.04, 0.88))
	# Soft coloured glow behind the card.
	var c := Vector2(s.x * 0.6, s.y * 0.55)
	for k in 5:
		_root.draw_circle(c, s.y * (0.62 - k * 0.09), Color(col, 0.018))
	# Rune ring, turning once every 4 minutes.
	var r := s.y * 0.58
	_root.draw_arc(c, r, 0, TAU, 128, Color(GOLD, 0.08), 1.0, true)
	_root.draw_arc(c, r - 26, 0, TAU, 128, Color(GOLD, 0.05), 1.0, true)
	var n := RUNES.length()
	for k in n:
		var a := _time * TAU / 240.0 + k * TAU / n
		_root.draw_set_transform(c + Vector2.from_angle(a) * (r - 13), a + PI * 0.5)
		_root.draw_string(_serif, Vector2(-7, 7), RUNES[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(GOLD, 0.16))
	_root.draw_set_transform(Vector2.ZERO)
	# Dust: 70 twinkling motes rising slowly (positions from a fixed hash).
	for k in 70:
		var h := Vector2(fposmod(sin(k * 12.9898) * 43758.5453, 1.0), fposmod(sin(k * 78.233) * 12543.123, 1.0))
		var p := Vector2(h.x * s.x, fposmod(h.y * s.y - _time * (6.0 + 10.0 * h.x), s.y))
		var tw := 0.35 + 0.65 * absf(sin(_time * (0.6 + h.y) + k))
		_root.draw_circle(p, 1.0 + 1.4 * h.y, Color(col.lerp(Color.WHITE, 0.6), 0.35 * tw))
	# Corner filigree.
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var o := Vector2(lerpf(14, s.x - 14, corner.x), lerpf(10, s.y - 10, corner.y))
		var dx := 1.0 if corner.x == 0 else -1.0
		var dy := 1.0 if corner.y == 0 else -1.0
		_root.draw_polyline(PackedVector2Array([o + Vector2(0, 70 * dy), o, o + Vector2(70 * dx, 0)]), Color(GOLD, 0.5), 1.5, true)
		var d := o + Vector2(10 * dx, 10 * dy)
		_root.draw_colored_polygon(PackedVector2Array([d + Vector2(0, -4), d + Vector2(4, 0), d + Vector2(0, 4), d + Vector2(-4, 0)]), Color(GOLD, 0.7))


# The chapter's constellation: one star per card, linked, then the Trial crown.
func _sky_points() -> PackedVector2Array:
	var n: int = _chapters[_chapter].cards.size() + 1
	var pts := PackedVector2Array()
	var w := _sky.size.x
	for k in n:
		var x := lerpf(30, w - 30, float(k) / float(maxi(n - 1, 1)))
		pts.append(Vector2(x, 22 + 10 * sin(k * 1.7 + _chapter)))
	return pts


func _paint_sky() -> void:
	var ch: Dictionary = _chapters[_chapter]
	var read := _read_cards(_chapter)
	var pts := _sky_points()
	var col: Color = ch.color
	for k in pts.size() - 1:
		var lit := read.has(k) and (k + 1 == pts.size() - 1 or read.has(k + 1))
		_sky.draw_line(pts[k], pts[k + 1], Color(col, 0.55 if lit else 0.14), 1.5 if lit else 1.0, true)
	for k in pts.size():
		var p := pts[k]
		var current := (k == _card and not _in_trial) or (k == pts.size() - 1 and _in_trial)
		if current:
			var pulse := 0.5 + 0.5 * sin(_time * 4.0)
			_sky.draw_arc(p, 13 + 3 * pulse, 0, TAU, 32, Color(col, 0.5 + 0.4 * pulse), 1.5, true)
		if k == pts.size() - 1:
			var sealed := _has_seal(_chapter)
			_sky.draw_string(_serif, p + Vector2(-10, 9), "♛", HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
				GOLD if sealed else Color(GOLD, 0.4))
			continue
		var on := read.has(k)
		var r := 7.0 if on else 4.0
		var star := PackedVector2Array()
		for j in 8:  # four-point sparkle
			var a := j * TAU / 8.0 + _time * (0.4 if on else 0.0)
			star.append(p + Vector2.from_angle(a) * (r if j % 2 == 0 else r * 0.38))
		_sky.draw_colored_polygon(star, col.lightened(0.3) if on else Color(col, 0.35))
		if on:
			_sky.draw_circle(p, r * 1.6, Color(col, 0.12))


func _on_sky_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var pts := _sky_points()
	for k in pts.size():
		if pts[k].distance_to(e.position) < 18:
			if k == pts.size() - 1:
				_start_trial()
			else:
				_in_trial = false
				_card = k
				_show(_build_card)
			return


# ---------------------------------------------------------------- helpers

func _clear_body() -> void:
	for child in _body.get_children():
		child.queue_free()
		_body.remove_child(child)


func _head_row(left: String, right: String, color: Color) -> Control:
	var hb := HBoxContainer.new()
	var a := _label(left, 13, Color(color, 0.9))
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(a)
	hb.add_child(_label(right, 13, DIM))
	return hb


func _inner_panel(bg: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1 if border.a > 0.0 else 0)
	st.set_corner_radius_all(10)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", st)
	return panel


func _label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else _ui)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # never steals the Trial answer box's focus
	b.add_theme_font_override("font", _ui)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", GOLD)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.06)
	st.border_color = Color(GOLD, 0.35)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	var hover := st.duplicate()
	hover.bg_color = Color(GOLD, 0.16)
	hover.border_color = Color(GOLD, 0.8)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", st)
	b.pressed.connect(action)
	return b
