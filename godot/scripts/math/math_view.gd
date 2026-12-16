extends Control
## Draws a maths formula in 2D, textbook / LaTeX style: stacked fractions,
## radical signs with an index, superscripts and subscripts, Σ ∏ ∫ with their
## limits above/below (∫: at the right), lim with "x → a" underneath,
## auto-sized brackets, |x| and binomials.
##
## Read-only use: set_expression("sqrt(50) + 1/2") (machine syntax, see
## math_expr.gd) — e.g. the problem and the revealed answer in the answer box.
## math_input.gd extends this script with a caret and editing.
##
## Glyphs come from a system serif font (Cambria; letters in italic, numbers
## and function names upright). Radicals, big operators, fraction bars and
## brackets are vector lines, so they stretch to any content height.
## PERF: layout runs only when the formula changes; drawing is a few
## draw_string / draw_polyline calls, redrawn only on change (or caret blink).

const MathBox := preload("res://scripts/math/math_box.gd")

@export var font_size := 30
@export var color := Color(0.96, 0.95, 1.0)
## Centre the formula horizontally (read-only views); the editor is left-aligned.
@export var center := true
@export var padding := Vector2(8, 6)
## Height reserved even for a flat formula (the editor doesn't jump while typing).
@export var min_height := 0.0

var root_row = MathBox.Row.new()
## Editor: draw empty slots as small boxes so you can see where to type.
var show_placeholders := false
var placeholder_color := Color(0.7, 0.75, 1.0, 0.45)

var _font_up: SystemFont
var _font_it: SystemFont
# [row, caret index, absolute x, baseline y] of every caret position, gathered
# while drawing (the editor uses it for the caret and for mouse clicks).
var _carets: Array = []
var _scroll := 0.0


func _init() -> void:
	var names := PackedStringArray(["Cambria", "Cambria Math", "Times New Roman", "serif"])
	_font_up = SystemFont.new()
	_font_up.font_names = names
	_font_it = SystemFont.new()
	_font_it.font_names = names
	_font_it.font_italic = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Shows a formula given in machine syntax (falls back to plain text).
func set_expression(text: String) -> void:
	set_row(MathBox.from_text(text))


## A problem prompt that may be an equation / system (see MathBox.from_prompt).
func set_prompt(text: String) -> void:
	set_row(MathBox.from_prompt(text))


func set_row(r) -> void:
	root_row = r
	relayout()


func relayout() -> void:
	_layout_row(root_row, float(font_size))
	custom_minimum_size.y = maxf(min_height, ceilf(root_row.asc + root_row.desc + padding.y * 2.0))
	queue_redraw()


func _draw() -> void:
	_carets.clear()
	_draw_row(root_row, _formula_origin())


func _formula_origin() -> Vector2:
	var y: float = (size.y - (root_row.asc + root_row.desc)) * 0.5 + root_row.asc
	var x := padding.x
	if center:
		x = maxf(padding.x, (size.x - root_row.w) * 0.5)
	return Vector2(x - _scroll, y)


# ==================================================================== layout
# Every row/item gets a width and an ascent/descent around its baseline;
# slot rows get an offset (ox, oy) from their item's origin. y grows down.

func _script_size(s: float) -> float:
	return maxf(s * 0.7, 11.0)


func _axis(s: float) -> float:  # height of fraction bars / minus signs
	return s * 0.27


func _line_w(s: float) -> float:
	return maxf(1.2, s * 0.055)


func _font_for(it) -> Font:
	return _font_it if it.style == "var" else _font_up


func _layout_row(row, s: float) -> void:
	row.size = s
	row.carets = PackedFloat32Array()
	var asc := s * 0.72
	var desc := s * 0.22
	if row.items.is_empty():
		row.carets.append(0.0)
		row.w = s * 0.55 if show_placeholders and row != root_row else 0.0
		row.asc = asc
		row.desc = desc
		return
	var x := 0.0
	var prev = null
	for i in row.items.size():
		var it = row.items[i]
		row.carets.append(x)
		it.size = s
		_layout_item(it, s, prev, _is_binary(row, i))
		if it.kind == "pow" and prev != null and prev.kind == "sub":
			it.x = prev.x  # x₁²: the exponent stacks above the subscript
			x = prev.x + maxf(prev.w, it.w)
		else:
			it.x = x
			x += it.w
		asc = maxf(asc, it.asc)
		desc = maxf(desc, it.desc)
		prev = it
	row.carets.append(x)
	row.w = x
	row.asc = asc
	row.desc = desc


# + − etc. are spaced as binary operators unless they start a row or follow
# another operator (a sign: −3, x = −2).
func _is_binary(row, i: int) -> bool:
	if i == 0:
		return false
	var p = row.items[i - 1]
	return not (p.kind == "char" and p.style in ["op", "rel"])


func _layout_item(it, s: float, prev, binary: bool) -> void:
	it.auto_paren = false
	match it.kind:
		"char":
			var tw := _font_for(it).get_string_size(it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(roundf(s))).x
			var before := 0.0
			var after := 0.0
			if it.style == "op" and binary:
				before = s * 0.2
				after = before
			elif it.style == "rel":
				before = s * 0.28
				after = before
			elif it.style == "var":
				after = s * 0.04  # italic overhang
			elif it.style == "func":
				after = s * 0.1   # thin space after sin, log…
				if it.text == "d":
					before = s * 0.16  # x² dx: the differential stands apart
					after = s * 0.02
			it.pad = before
			it.w = tw + before + after
			it.asc = s * 0.72
			it.desc = s * 0.22
		"frac":
			var fs := maxf(s * 0.86, 12.0)
			var num = it.slots[0]
			var den = it.slots[1]
			_layout_row(num, fs)
			_layout_row(den, fs)
			var gap := s * 0.12
			var half_bar := _line_w(s) * 0.5
			it.w = maxf(num.w, den.w) + s * 0.2
			num.ox = (it.w - num.w) * 0.5
			num.oy = -(_axis(s) + half_bar + gap + num.desc)
			den.ox = (it.w - den.w) * 0.5
			den.oy = -_axis(s) + half_bar + gap + den.asc
			it.asc = -num.oy + num.asc
			it.desc = den.oy + den.desc
		"pow":
			var r = it.slots[0]
			var ss := _script_size(s)
			_layout_row(r, ss)
			var shift := s * 0.42
			if prev != null and prev.asc > s * 0.9:
				shift = prev.asc - ss * 0.45  # above a tall base: (a/b)², (x+1)²
			r.ox = s * 0.03
			r.oy = -shift
			it.w = r.w + s * 0.06
			it.asc = shift + r.asc
			it.desc = maxf(0.0, r.desc - shift)
		"sub":
			var r = it.slots[0]
			var ss := _script_size(s)
			_layout_row(r, ss)
			var shift := s * 0.22
			if prev != null and prev.desc > s * 0.4:
				shift = prev.desc - ss * 0.2
			r.ox = s * 0.02
			r.oy = shift
			it.w = r.w + s * 0.05
			it.asc = maxf(0.0, r.asc - shift)
			it.desc = shift + r.desc
		"sqrt", "root":
			var r = it.slots[it.slots.size() - 1]
			_layout_row(r, s)
			var sw := s * 0.6
			var sign_asc := maxf(r.asc, s * 0.72) + s * 0.12 + _line_w(s)
			var lead := 0.0
			it.asc = sign_asc
			if it.kind == "root":
				var idx = it.slots[0]
				_layout_row(idx, maxf(s * 0.5, 10.0))
				lead = maxf(0.0, idx.w - sw * 0.5)
				idx.ox = lead + sw * 0.5 - idx.w  # index tucked into the sign's elbow
				idx.oy = -sign_asc * 0.42 - idx.desc
				it.asc = maxf(sign_asc, -idx.oy + idx.asc)
			it.sx = lead
			r.ox = lead + sw + s * 0.06
			r.oy = 0.0
			it.w = r.ox + r.w + s * 0.08
			it.desc = maxf(r.desc, s * 0.2) + s * 0.04
		"abs", "paren":
			var r = it.slots[0]
			_layout_row(r, s)
			var a := maxf(r.asc, s * 0.7) + s * 0.04
			var d := maxf(r.desc, s * 0.2) + s * 0.04
			var bw := s * 0.18 if it.kind == "abs" else s * 0.28 + (a + d - s) * 0.06
			it.sx = bw
			r.ox = bw
			r.oy = 0.0
			it.w = r.w + bw * 2.0
			it.asc = a
			it.desc = d
		"binom":
			var top = it.slots[0]
			var bot = it.slots[1]
			var fs := maxf(s * 0.86, 12.0)
			_layout_row(top, fs)
			_layout_row(bot, fs)
			var inner := maxf(top.w, bot.w)
			var bw := s * 0.32
			it.sx = bw
			top.ox = bw + (inner - top.w) * 0.5
			top.oy = -_axis(s) - s * 0.1 - top.desc
			bot.ox = bw + (inner - bot.w) * 0.5
			bot.oy = -_axis(s) + s * 0.1 + bot.asc
			it.w = inner + bw * 2.0
			it.asc = -top.oy + top.asc + s * 0.04
			it.desc = bot.oy + bot.desc + s * 0.04
		"sum", "prod":
			var lo = it.slots[0]
			var hi = it.slots[1]
			var ss := _script_size(s)
			_layout_row(lo, ss)
			_layout_row(hi, ss)
			var hs := s * 1.3
			var sw := s * 0.95
			var top := -(_axis(s) + hs * 0.5)
			var bot := -_axis(s) + hs * 0.5
			var op_w := maxf(sw, maxf(lo.w, hi.w))
			it.sx = (op_w - sw) * 0.5
			hi.ox = (op_w - hi.w) * 0.5
			hi.oy = top - s * 0.08 - hi.desc
			lo.ox = (op_w - lo.w) * 0.5
			lo.oy = bot + s * 0.08 + lo.asc
			_layout_body(it, op_w + s * 0.15, s)
			it.asc = maxf(maxf(-hi.oy + hi.asc, -top), it.asc)
			it.desc = maxf(maxf(lo.oy + lo.desc, bot), it.desc)
		"int":
			var lo = it.slots[0]
			var hi = it.slots[1]
			var ss := _script_size(s)
			_layout_row(lo, ss)
			_layout_row(hi, ss)
			var hs := s * 1.75
			var sw := s * 0.5
			var top := -(_axis(s) + hs * 0.5)
			var bot := -_axis(s) + hs * 0.5
			it.sx = 0.0
			hi.ox = sw + s * 0.05
			hi.oy = top + hi.asc * 0.85
			lo.ox = sw - s * 0.1
			lo.oy = bot - s * 0.02
			_layout_body(it, maxf(sw, maxf(hi.ox + hi.w, lo.ox + lo.w)) + s * 0.12, s)
			it.asc = maxf(maxf(-top, -hi.oy + hi.asc), it.asc)
			it.desc = maxf(maxf(bot, lo.oy + lo.desc), it.desc)
		"lim":
			var sub = it.slots[0]
			_layout_row(sub, _script_size(s))
			var lw := _font_up.get_string_size("lim", HORIZONTAL_ALIGNMENT_LEFT, -1, int(roundf(s))).x
			var op_w := maxf(lw, sub.w)
			it.sx = (op_w - lw) * 0.5
			sub.ox = (op_w - sub.w) * 0.5
			sub.oy = s * 0.28 + sub.asc
			_layout_body(it, op_w + s * 0.2, s)
			it.desc = maxf(sub.oy + sub.desc, it.desc)


# Body of Σ ∏ ∫ lim (their last slot), placed at x0; drawn inside brackets when
# it has a top-level + or − so it's clear what the operator applies to.
func _layout_body(it, x0: float, s: float) -> void:
	var body = it.slots[it.slots.size() - 1]
	_layout_row(body, s)
	for i in range(1, body.items.size()):
		var c = body.items[i]
		if c.kind == "char" and c.style == "op" and c.text in ["+", "−"] and _is_binary(body, i):
			it.auto_paren = true
			break
	var pw := s * 0.3 if it.auto_paren else 0.0
	it.pad = pw
	body.ox = x0 + pw
	body.oy = 0.0
	it.w = body.ox + body.w + pw + s * 0.04
	it.asc = body.asc + (s * 0.06 if it.auto_paren else 0.0)
	it.desc = body.desc + (s * 0.06 if it.auto_paren else 0.0)


# ====================================================================== draw

func _draw_row(row, o: Vector2) -> void:
	row.origin = o
	for i in row.carets.size():
		_carets.append([row, i, o.x + row.carets[i], o.y])
	if row.items.is_empty():
		if row.w > 0.0:  # empty slot placeholder (editor only)
			var s: float = row.size
			var rect := Rect2(o.x + s * 0.05, o.y - s * 0.62, row.w - s * 0.1, s * 0.78)
			draw_rect(rect, Color(placeholder_color, placeholder_color.a * 0.3), true)
			draw_rect(rect, placeholder_color, false, 1.0)
		return
	for it in row.items:
		_draw_item(it, Vector2(o.x + it.x, o.y))


func _draw_item(it, o: Vector2) -> void:
	var s: float = it.size
	var lw := _line_w(s)
	match it.kind:
		"char":
			draw_string(_font_for(it), Vector2(o.x + it.pad, o.y), it.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(roundf(s)), color)
		"frac":
			var y := o.y - _axis(s)
			draw_line(Vector2(o.x + s * 0.05, y), Vector2(o.x + it.w - s * 0.05, y), color, lw, true)
		"sqrt", "root":
			var sw := s * 0.6
			var x0: float = o.x + it.sx
			var top: float = o.y - (maxf(it.slots[it.slots.size() - 1].asc, s * 0.72) + s * 0.12 + lw) + lw * 0.5
			var bottom: float = o.y + it.desc - s * 0.03
			draw_polyline(PackedVector2Array([
				Vector2(x0, o.y - s * 0.28),
				Vector2(x0 + sw * 0.2, o.y - s * 0.36),
				Vector2(x0 + sw * 0.5, bottom),
				Vector2(x0 + sw, top),
				Vector2(o.x + it.w - s * 0.02, top)]), color, lw, true)
		"abs":
			for bx in [o.x + it.sx * 0.5, o.x + it.w - it.sx * 0.5]:
				draw_line(Vector2(bx, o.y - it.asc), Vector2(bx, o.y + it.desc), color, lw, true)
		"paren":
			_draw_bracket(o.x, o.x + it.sx, o.y - it.asc, o.y + it.desc, it.bracket, lw)
			_draw_bracket(o.x + it.w, o.x + it.w - it.sx, o.y - it.asc, o.y + it.desc, it.bracket, lw)
		"binom":
			_draw_bracket(o.x, o.x + it.sx, o.y - it.asc, o.y + it.desc, "(", lw)
			_draw_bracket(o.x + it.w, o.x + it.w - it.sx, o.y - it.asc, o.y + it.desc, "(", lw)
		"sum":
			_draw_sigma(o, it, s, lw)
		"prod":
			_draw_product(o, it, s, lw)
		"int":
			_draw_integral(o, it, s, lw)
		"lim":
			draw_string(_font_up, Vector2(o.x + it.sx, o.y), "lim", HORIZONTAL_ALIGNMENT_LEFT, -1, int(roundf(s)), color)
	if it.auto_paren:
		var body = it.slots[it.slots.size() - 1]
		var top: float = o.y - body.asc - s * 0.06
		var bot: float = o.y + body.desc + s * 0.06
		_draw_bracket(o.x + body.ox - it.pad, o.x + body.ox, top, bot, "(", lw)
		_draw_bracket(o.x + body.ox + body.w + it.pad, o.x + body.ox + body.w, top, bot, "(", lw)
	for slot in it.slots:
		_draw_row(slot, o + Vector2(slot.ox, slot.oy))


# One bracket between x_outer (its back) and x_inner (towards the content).
func _draw_bracket(x_outer: float, x_inner: float, top: float, bot: float, kind: String, lw: float) -> void:
	var tip := lerpf(x_outer, x_inner, 0.85)
	var back := lerpf(x_outer, x_inner, 0.2)
	if kind == "[":
		draw_polyline(PackedVector2Array([Vector2(tip, top), Vector2(back, top),
			Vector2(back, bot), Vector2(tip, bot)]), color, lw, true)
		return
	var pts := PackedVector2Array()
	for k in 15:
		var t := k / 14.0
		pts.append(Vector2(lerpf(tip, back, 4.0 * t * (1.0 - t)), lerpf(top, bot, t)))
	draw_polyline(pts, color, lw, true)


func _draw_sigma(o: Vector2, it, s: float, lw: float) -> void:
	var hs := s * 1.3
	var sw := s * 0.95
	var x0: float = o.x + it.sx
	var x1 := x0 + sw
	var top := o.y - _axis(s) - hs * 0.5
	var bot := o.y - _axis(s) + hs * 0.5
	draw_polyline(PackedVector2Array([
		Vector2(x1, top + hs * 0.12), Vector2(x1 - sw * 0.05, top), Vector2(x0, top),
		Vector2(x0 + sw * 0.52, o.y - _axis(s)), Vector2(x0, bot),
		Vector2(x1 - sw * 0.05, bot), Vector2(x1, bot - hs * 0.12)]), color, lw * 1.2, true)


func _draw_product(o: Vector2, it, s: float, lw: float) -> void:
	var hs := s * 1.3
	var sw := s * 0.95
	var x0: float = o.x + it.sx
	var top := o.y - _axis(s) - hs * 0.5
	var bot := o.y - _axis(s) + hs * 0.5
	draw_line(Vector2(x0, top), Vector2(x0 + sw, top), color, lw * 1.2, true)
	for lx in [x0 + sw * 0.2, x0 + sw * 0.8]:
		draw_line(Vector2(lx, top), Vector2(lx, bot), color, lw * 1.4, true)
		draw_line(Vector2(lx - sw * 0.1, bot), Vector2(lx + sw * 0.1, bot), color, lw, true)


func _draw_integral(o: Vector2, it, s: float, lw: float) -> void:
	var hs := s * 1.75
	var sw := s * 0.5
	var x0: float = o.x + it.sx
	var top := o.y - _axis(s) - hs * 0.5
	var bot := o.y - _axis(s) + hs * 0.5
	var p0 := Vector2(x0 + sw * 0.95, top + hs * 0.1)
	var p1 := Vector2(x0 + sw * 0.45, top - hs * 0.2)
	var p2 := Vector2(x0 + sw * 0.55, bot + hs * 0.2)
	var p3 := Vector2(x0 + sw * 0.05, bot - hs * 0.1)
	var pts := PackedVector2Array()
	for k in 25:
		pts.append(p0.bezier_interpolate(p1, p2, p3, k / 24.0))
	draw_polyline(pts, color, lw * 1.3, true)
	draw_circle(p0, lw * 1.1, color)
	draw_circle(p3, lw * 1.1, color)
