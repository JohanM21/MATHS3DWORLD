extends PanelContainer
## "Ask AI" chat panel of the answer box (math_panel.gd): talk with Claude
## (ai_client.gd) about the problem that is open. One conversation per
## problem: set_problem() starts a new one. Replies are plain text with
## Unicode maths (the system prompt asks for that: no LaTeX/Markdown).
##
##   ✦ MATHS GUIDE                         ×
##   guide: Stuck? Ask me…
##   you:   how do I start?
##   guide: …
##   [ ask about this problem…    ] [Send]

const AIClient := preload("res://scripts/ai/ai_client.gd")
const MathExpr := preload("res://scripts/math/math_expr.gd")

const COL_YOU := Color(0.75, 0.92, 1.0)
const COL_GUIDE := Color(0.96, 0.95, 1.0)
const COL_ERR := Color(1.0, 0.6, 0.65)
const COL_DIM := Color(0.78, 0.74, 0.95, 0.75)

## Optional: returns the answer box's current text, sent along with each
## question so the guide can say whether it is right.
var answer_provider := Callable()

var _ai: AIClient
var _system := ""
var _messages: Array = []   # API history, appended to only (never edited)
var _log: VBoxContainer
var _scroll: ScrollContainer
var _input: LineEdit
var _send: Button
var _status: Label
var _font: SystemFont
var _style: StyleBoxFlat


func _ready() -> void:
	_ai = AIClient.new()
	add_child(_ai)
	_ai.replied.connect(_on_replied)
	_ai.failed.connect(_on_failed)
	_build()


## New conversation about `problem` (a generator Dictionary); clears the log.
func set_problem(problem: Dictionary, color: Color) -> void:
	_ai.cancel()
	_messages.clear()
	_system = _system_prompt(problem)
	for c in _log.get_children():
		c.queue_free()
	_style.border_color = Color(color, 0.7)
	_set_waiting(false)
	_add_line("guide", "Stuck? Ask me anything about this problem — I'll give you hints and check your ideas rather than just hand you the answer.", COL_DIM)


func open_chat() -> void:
	visible = true
	_input.grab_focus()


func close_chat() -> void:
	visible = false
	_input.release_focus()


## Stops a pending request (the box is closing).
func cancel() -> void:
	_ai.cancel()
	_set_waiting(false)


func _system_prompt(p: Dictionary) -> String:
	# Equations (algebra region) keep the solution in `source` and the equation in
	# `prompt`: show the tutor the equation, not the solution, as "the problem".
	var src := String(p.get("prompt", p.get("source", "")))
	var lines := PackedStringArray([
		"You are a friendly maths tutor inside \"Maths Universe\", a 3D exploration game where the player walks through a dreamlike world and solves maths problems floating in the air. The player has one problem open and is chatting with you in a small panel beside its answer box.",
		"",
		"The problem: %s   %s" % [String(p.get("task", "Solve")),
			MathExpr.display_prompt(src) if p.has("prompt") else MathExpr.display(src)],
		"Machine form of the expression: %s" % src,
		"Reference answer: %s" % MathExpr.display(String(p.get("answer", ""))),
	])
	if String(p.get("form", "")) != "":
		lines.append("The answer must be given in this form: %s" % p.form)
	if String(p.get("hint", "")) != "":
		lines.append("Rule involved: %s" % p.hint)
	lines.append_array([
		"",
		"How to help:",
		"- Help the player get there themselves: give a hint, a guiding question or the next step, and check their reasoning. Give the full answer only if they explicitly ask for it, and then explain the steps.",
		"- Their message may end with what is currently in their answer box. When it does and they ask about it, say whether it is right, right in value but not yet in the required form, or wrong, and why.",
		"- Keep replies short (a few sentences, about 120 words at most): the panel is small.",
		"- The panel shows raw text: write maths in plain text with Unicode symbols (x², √8, 3/4, −, ×, ≤, π), with no LaTeX, Markdown or code blocks.",
		"- If they ask how to type something in the answer box: sqrt(8), root(3)(8), x^2, 3/4, (x − 3)(x + 3), pi.",
		"- If they ask about something unrelated, answer briefly and come back to the problem.",
	])
	return "\n".join(lines)


func _on_send(_text := "") -> void:
	var t := _input.text.strip_edges()
	if t == "" or _ai.busy:
		return
	_input.clear()
	_add_line("you", t, COL_YOU)
	var content := t
	if answer_provider.is_valid():
		var a: String = answer_provider.call()
		if a != "":
			content += "\n\n[My answer box currently contains: %s]" % a
	_messages.append({"role": "user", "content": content})
	_set_waiting(true)
	_ai.send(_system, _messages)


func _on_replied(content: Array, text: String, stop_reason: String) -> void:
	_set_waiting(false)
	if stop_reason == "refusal":
		# Nothing to keep: drop the question so the history stays user/assistant.
		_messages.pop_back()
		_add_line("guide", "I can't help with that one — try asking another way.", COL_ERR)
		return
	# Whole content (thinking/fallback blocks included), unchanged.
	_messages.append({"role": "assistant", "content": content})
	if stop_reason == "max_tokens":
		text += " …"
	_add_line("guide", text if text != "" else "(no answer)", COL_GUIDE)


func _on_failed(msg: String) -> void:
	_set_waiting(false)
	if not _messages.is_empty() and _messages[-1].role == "user":
		_messages.pop_back()
	_add_line("error", msg, COL_ERR)


func _set_waiting(on: bool) -> void:
	_status.text = "Claude is thinking…" if on else " "
	_send.disabled = on


# RichTextLabel with BBCode off: replies are shown as plain text (selectable).
func _add_line(who: String, text: String, color: Color) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = false
	l.fit_content = true
	l.selection_enabled = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("normal_font", _font)
	l.add_theme_font_size_override("normal_font_size", 16)
	l.add_theme_color_override("default_color", color)
	l.text = ("You:  " if who == "you" else "") + text
	_log.add_child(l)
	_scroll_to_end()


func _scroll_to_end() -> void:
	await get_tree().process_frame  # wait for the new line's layout
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _build() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI", "Cambria", "Segoe UI Symbol", "Arial", "sans-serif"])
	var bold := SystemFont.new()
	bold.font_names = _font.font_names
	bold.font_weight = 600

	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.035, 0.02, 0.09, 0.9)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(14)
	_style.content_margin_left = 18.0
	_style.content_margin_right = 18.0
	_style.content_margin_top = 14.0
	_style.content_margin_bottom = 14.0
	add_theme_stylebox_override("panel", _style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "✦  MATHS GUIDE"
	title.add_theme_font_override("font", bold)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", COL_GUIDE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var x := Button.new()
	x.text = "×"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.tooltip_text = "Hide the chat (Esc)"
	x.pressed.connect(close_chat)
	head.add_child(x)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)
	_log = VBoxContainer.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_theme_constant_override("separation", 10)
	_scroll.add_child(_log)

	_status = Label.new()
	_status.text = " "
	_status.add_theme_font_override("font", _font)
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", COL_DIM)
	vb.add_child(_status)

	var row := HBoxContainer.new()
	vb.add_child(row)
	_input = LineEdit.new()
	_input.placeholder_text = "ask about this problem…"
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.add_theme_font_override("font", _font)
	_input.add_theme_font_size_override("font_size", 16)
	_input.text_submitted.connect(_on_send)
	row.add_child(_input)
	_send = Button.new()
	_send.text = "Send"
	_send.focus_mode = Control.FOCUS_NONE
	_send.pressed.connect(_on_send)
	row.add_child(_send)
