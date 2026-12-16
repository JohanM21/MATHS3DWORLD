extends RefCounted
## Data model of a 2D maths formula (what math_view.gd draws and
## math_input.gd edits), plus conversions:
##   from_text(machine_text) -> Row   (problem sources, revealed answers)
##   to_text(row) -> {text, err}       (what math_expr.gd parses and checks)
##
## A Row is a horizontal list of Items. An Item is either a single symbol
## ("char": digit, letter, operator, function name, π…) or a template with
## child rows ("slots") drawn around it:
##   frac   [numerator, denominator]        pow [exponent]    sub [subscript]
##   sqrt   [radicand]                      root [index, radicand]
##   abs    [content]  |x|                  paren [content]  (auto-sized brackets)
##   sum / prod / int  [lower, upper, body] limits below/above (∫: at the right)
##   lim    [x → a, body]                   binom [n, k]
## Parents are found by searching from the root (math_input.gd), so there
## are no child<->parent references (no RefCounted cycles / leaks).

const MathExpr := preload("res://scripts/math/math_expr.gd")

## Number of slots of each template kind.
const SLOTS := {
	"frac": 2, "pow": 1, "sub": 1, "sqrt": 1, "root": 2, "abs": 1, "paren": 1,
	"sum": 3, "prod": 3, "int": 3, "lim": 2, "binom": 2,
}
## Char text -> machine text, when they differ.
const MACHINE := {
	"−": "-", "·": "*", "×": "*", "π": "pi", "∞": "inf",
}


class Row:
	var items: Array = []        # of Item
	var delimited := false       # opened by a swallowed "(" -> ")" leaves it
	var fresh := false           # new and untouched: "(" / "_" / "^" may be swallowed
	# layout (math_view.gd)
	var w := 0.0
	var asc := 0.0
	var desc := 0.0
	var size := 0.0
	var ox := 0.0                # origin relative to the owning item's origin
	var oy := 0.0
	var origin := Vector2.ZERO   # absolute baseline-left, set while drawing
	var carets := PackedFloat32Array()  # x of each caret index (relative)


class Item:
	var kind := "char"
	var text := ""               # char: shown glyph(s)
	var style := ""              # char: var | num | op | rel | func | sym | post | punct
	var machine := ""            # char: text for the parser ("" = same as text)
	var slots: Array = []        # of Row
	var origin := ""             # frac: "slash" = made by typing "/"; pow: "supchar"
	var bracket := "("           # paren: "(" or "["
	# layout (math_view.gd), relative to the owning row's origin / baseline
	var x := 0.0
	var w := 0.0
	var asc := 0.0
	var desc := 0.0
	var size := 0.0
	var pad := 0.0               # char: space drawn before the glyph
	var sx := 0.0                # template: x of its drawn symbol
	var auto_paren := false      # Σ / lim body shown in brackets (top-level + or −)


static func make_char(text: String, style: String, machine := "") -> Item:
	var it := Item.new()
	it.text = text
	it.style = style
	it.machine = machine
	return it


static func make_template(kind: String) -> Item:
	var it := Item.new()
	it.kind = kind
	for i in SLOTS.get(kind, 1):
		var r := Row.new()
		r.fresh = kind != "paren" and kind != "abs"  # "((" must nest, not be swallowed
		it.slots.append(r)
	return it


## Style of a typed character.
static func style_of(c: String) -> String:
	if c >= "0" and c <= "9" or c == "." or c == ",":
		return "num"
	if c in ["+", "−", "±", "∓", "·", "×", "÷", "∪", "∩"]:
		return "op"
	if c in ["=", "<", ">", "≤", "≥", "≠", "≈", "→", "⇒", "⇔", "∈", "∉", "⊂"]:
		return "rel"
	if c == "!" or c == "°":
		return "post"
	if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or MathExpr._GREEK.contains(c):
		return "var"
	return "sym"


# ------------------------------------------------------------ text -> Row

## Machine text -> Row (falls back to plain characters if it doesn't parse).
static func from_text(text: String) -> Row:
	var row := Row.new()
	var r := MathExpr.parse(text)
	if r.err != "":
		for c in text:
			if c != " ":
				row.items.append(make_char(c, style_of(c)))
		return row
	_emit(r.node, row.items)
	return row


## Like from_text, for a problem `prompt` that is an equation or a system
## ("2x + 3 = 7", "x + y = 5, x - y = 1"): the parser reads one expression at
## a time, so each side between "=" / "," is built separately (proper −,
## stacked fractions...) and joined with "=" and a wide ";" separator.
static func from_prompt(text: String) -> Row:
	var row := Row.new()
	var eqs := text.split(",")
	for ei in eqs.size():
		if ei > 0:
			row.items.append(make_char(";", "sym"))
			row.items.append(make_char("  ", "sym"))  # em spaces: gap between equations
		var sides := eqs[ei].split("=")
		for si in sides.size():
			if si > 0:
				row.items.append(make_char("=", "rel"))
			row.items.append_array(from_text(sides[si].strip_edges()).items)
	return row


static func _emit(n: Dictionary, out: Array) -> void:
	match n.t:
		"num":
			for c in n.s:
				out.append(make_char(c, "num"))
		"var":
			if n.n.contains("_"):
				var parts: PackedStringArray = n.n.split("_", true, 1)
				out.append(make_char(parts[0], "var"))
				var sub := make_template("sub")
				for c in parts[1]:
					sub.slots[0].items.append(make_char(c, style_of(c)))
				out.append(sub)
			else:
				out.append(make_char(n.n, "var"))
		"const":
			out.append(make_char("π" if n.n == "pi" else "∞", "sym"))
		"neg":
			out.append(make_char("−", "op"))
			_emit_wrapped(n.a, out, n.a.t in ["add", "sub", "neg"])
		"add", "sub":
			_emit(n.a, out)
			out.append(make_char("+" if n.t == "add" else "−", "op"))
			_emit_wrapped(n.b, out, n.b.t in ["neg", "add", "sub"])
		"mul":
			var wrap_l: bool = n.a.t in ["add", "sub"] or (n.a.t == "neg" and n.a.get("p", false))
			var wrap_r: bool = n.b.t in ["add", "sub", "neg", "mul"] or (n.b.t == "div" and n.b.get("obelus", false))
			_emit_wrapped(n.a, out, wrap_l)
			# _mul_sep looks at how the right factor starts: give it with its brackets.
			var rs := MathExpr.pretty(n.b)
			if wrap_r:
				rs = "(" + rs + ")"
			var sep := MathExpr._mul_sep(n, rs).strip_edges()
			if sep != "":
				out.append(make_char(sep, "op"))
			_emit_wrapped(n.b, out, wrap_r)
		"div":
			if n.get("obelus", false):
				_emit_wrapped(n.a, out, n.a.t in ["add", "sub"])
				out.append(make_char("÷", "op"))
				_emit_wrapped(n.b, out, not n.b.t in ["num", "var", "const", "fn", "root", "pow", "div"])
			else:
				var f := make_template("frac")  # a/b is drawn stacked: no brackets needed
				_emit(n.a, f.slots[0].items)
				_emit(n.b, f.slots[1].items)
				out.append(f)
		"pow":
			# (√2)² and (2/3)² need brackets; x², π², |x|², sin(x)² don't.
			_emit_wrapped(n.a, out, not n.a.t in ["num", "var", "const", "fn"] or
				(n.a.t == "fn" and n.a.n in ["sqrt", "cbrt"]))
			var p := make_template("pow")
			_emit(n.b, p.slots[0].items)
			out.append(p)
		"fn":
			match n.n:
				"sqrt", "abs":
					var t := make_template(n.n)
					_emit(n.a, t.slots[0].items)
					out.append(t)
				"cbrt":
					var t := make_template("root")
					t.slots[0].items.append(make_char("3", "num"))
					_emit(n.a, t.slots[1].items)
					out.append(t)
				_:
					out.append(make_char(n.n, "func"))
					if n.has("base"):
						var sub := make_template("sub")
						_emit(n.base, sub.slots[0].items)
						out.append(sub)
					_emit_wrapped(n.a, out, true)
		"root":
			var t := make_template("root")
			_emit(n.a, t.slots[0].items)
			_emit(n.b, t.slots[1].items)
			out.append(t)
		"fact":
			_emit_wrapped(n.a, out, not n.a.t in ["num", "var", "const"])
			out.append(make_char("!", "post"))
		"binom":
			var t := make_template("binom")
			_emit(n.a, t.slots[0].items)
			_emit(n.b, t.slots[1].items)
			out.append(t)
		"sum", "prod":
			var t := make_template(n.t)
			t.slots[0].items.append(make_char(n.v, "var"))
			t.slots[0].items.append(make_char("=", "rel"))
			_emit(n.lo, t.slots[0].items)
			_emit(n.hi, t.slots[1].items)
			_emit(n.a, t.slots[2].items)
			out.append(t)
		"int":
			var t := make_template("int")
			if n.has("lo"):
				_emit(n.lo, t.slots[0].items)
			if n.has("hi"):
				_emit(n.hi, t.slots[1].items)
			_emit(n.a, t.slots[2].items)
			t.slots[2].items.append(make_char("d", "func"))
			t.slots[2].items.append(make_char(n.v, "var"))
			out.append(t)
		"lim":
			var t := make_template("lim")
			t.slots[0].items.append(make_char(n.v, "var"))
			t.slots[0].items.append(make_char("→", "rel"))
			_emit(n.to, t.slots[0].items)
			_emit(n.a, t.slots[1].items)
			out.append(t)


static func _emit_wrapped(n: Dictionary, out: Array, wrap: bool) -> void:
	if not wrap:
		_emit(n, out)
		return
	var p := make_template("paren")
	_emit(n, p.slots[0].items)
	out.append(p)


# ------------------------------------------------------------ Row -> text

## Row -> machine text for math_expr.gd. err = "" or why it can't be read yet.
static func to_text(row: Row) -> Dictionary:
	var st := {"err": ""}
	var t := _row_text(row, st)
	return {"text": t, "err": st.err}


static func _row_text(row: Row, st: Dictionary) -> String:
	var s := ""
	for it in row.items:
		s += _item_text(it, st)
	return s


# Required slot: an empty box means the formula isn't finished.
static func _req(row: Row, st: Dictionary) -> String:
	if row.items.is_empty():
		if st.err == "":
			st.err = "fill in the empty box"
		return "0"
	return _row_text(row, st)


static func _item_text(it: Item, st: Dictionary) -> String:
	match it.kind:
		"char":
			var m: String = it.machine if it.machine != "" else MACHINE.get(it.text, it.text)
			# Spaces keep letters apart: a·b·s must not be read back as abs.
			return m + " " if it.style in ["var", "func", "sym"] else m
		"frac":
			return "((%s)/(%s))" % [_req(it.slots[0], st), _req(it.slots[1], st)]
		"pow":
			return "^(%s)" % _req(it.slots[0], st)
		"sub":
			return "_(%s)" % _req(it.slots[0], st)
		"sqrt":
			return "sqrt(%s)" % _req(it.slots[0], st)
		"root":
			return "root(%s)(%s)" % [_req(it.slots[0], st), _req(it.slots[1], st)]
		"abs":
			return "abs(%s)" % _req(it.slots[0], st)
		"paren":
			return "(%s)" % _req(it.slots[0], st)
		"binom":
			return "binom(%s)(%s)" % [_req(it.slots[0], st), _req(it.slots[1], st)]
		"sum", "prod":
			return "%s_(%s)^(%s)(%s)" % [it.kind, _req(it.slots[0], st), _req(it.slots[1], st), _req(it.slots[2], st)]
		"lim":
			return "lim_(%s)(%s)" % [_req(it.slots[0], st), _req(it.slots[1], st)]
		"int":
			var body: Array = it.slots[2].items
			var n := body.size()
			# The body must end with d + letter (dx); it becomes the variable.
			if n < 2 or body[n - 2].kind != "char" or body[n - 2].text != "d" \
					or body[n - 1].kind != "char" or body[n - 1].style != "var":
				if st.err == "":
					st.err = "an integral ends with dx (d + the variable)"
				return "0"
			var inner := Row.new()
			inner.items = body.slice(0, n - 2)
			var lo: Row = it.slots[0]
			var hi: Row = it.slots[1]
			var s := "int"
			if not (lo.items.is_empty() and hi.items.is_empty()):
				s += "_(%s)^(%s)" % [_req(lo, st), _req(hi, st)]
			return s + "(%s)d %s " % [_req(inner, st), body[n - 1].text]
	return ""
