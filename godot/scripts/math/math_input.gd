extends "res://scripts/math/math_view.gd"
## WYSIWYG maths answer box (MathQuill / AsciiMath style): what you type is
## turned into 2D maths as you go, and get_answer() turns it back into text
## for math_expr.gd.
##
## Typing:
##   sqrt(8) or √8      √ with 8 under it         x^2 or x²   power
##   root(3)(8)         ∛8 (index then radicand)  sqrt[3](8)  same
##   cbrt  ∛            x_1  subscript            |x|  or abs(x)
##   1/2, (x+1)/(x-1)   stacked fraction (takes the term before the "/")
##   frac(a)(b)         fraction                  binom(5,2)  binomial
##   sum_(k=1)^(10) k   Σ with its limits below/above      prod  ∏
##   int_0^1 x^2 dx     ∫ with bounds (end with dx)        lim_(x->0)
##   sin cos tan ln log exp arcsin…  upright functions     5!  factorial
##   pi π, inf ∞, Greek letters by name (theta θ, alpha α…), pm ±,
##   <= ≤, >= ≥, != ≠, -> →, => ⇒, ~= ≈, ** power, plus in ∈, RR ℝ…
## A name is converted once it can't grow into a longer one ("in" waits in
## case it becomes "int" or "inf"); the next key confirms it.
## Without brackets an exponent / subscript / radicand / denominator holds
## one term, exactly like math_expr.gd reads text (x^2y = x²·y, √2x = √2·x);
## + − = … always leave it. Brackets — swallowed when they open a box —
## keep everything inside: x^(n+1), sqrt(x+1). The body of Σ ∏ ∫ lim runs
## until → leaves it (shown in brackets when it has a + or −).
## Keys: ← → move (through boxes), ↑ ↓ between numerator/denominator or
## limits, Tab / Shift+Tab next/previous empty box, Home End, Backspace
## (at the start of a box: unwraps it), Delete, Ctrl+V paste, Enter submit.
## Mouse: click to place the caret. The palette calls run_command().

signal submitted
signal changed

const MathExpr := preload("res://scripts/math/math_expr.gd")

## Keyword -> "@template", "#function" or the symbol it becomes.
const KEYWORDS := {
	"sqrt": "@sqrt", "root": "@root", "cbrt": "@cbrt", "frac": "@frac", "abs": "@abs",
	"binom": "@binom", "sum": "@sum", "Sigma": "@sum", "prod": "@prod", "Pi": "@prod",
	"int": "@int", "lim": "@lim",
	"sin": "#sin", "cos": "#cos", "tan": "#tan", "arcsin": "#arcsin", "arccos": "#arccos",
	"arctan": "#arctan", "ln": "#ln", "log": "#log", "exp": "#exp",
	"pi": "π", "inf": "∞", "infty": "∞", "oo": "∞",
	"alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ε", "zeta": "ζ",
	"eta": "η", "theta": "θ", "kappa": "κ", "lambda": "λ", "mu": "μ", "nu": "ν",
	"rho": "ρ", "sigma": "σ", "tau": "τ", "phi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
	"Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
	"pm": "±", "times": "×", "cdot": "·", "div": "÷", "approx": "≈", "neq": "≠",
	"leq": "≤", "geq": "≥", "deg": "°", "partial": "∂", "nabla": "∇", "forall": "∀",
	"exists": "∃", "in": "∈", "notin": "∉", "cup": "∪", "cap": "∩", "subset": "⊂",
	"emptyset": "∅", "RR": "ℝ", "NN": "ℕ", "ZZ": "ℤ", "QQ": "ℚ", "CC": "ℂ",
}
## Two keys that merge into one sign (previous sign + typed key).
const COMBOS := {
	"<=": "≤", ">=": "≥", "!=": "≠", "−>": "→", "=>": "⇒", "≤>": "⇔", "+−": "±", "~=": "≈",
}
## Slots that, opened without a bracket, hold a single term.
const ONE_TERM := ["pow", "sub", "radicand", "den/"]
const TYPED := {"-": "−", "*": "×", ":": "÷", "'": "′"}

@export var editable := true
@export var placeholder_text := "type your answer…"
@export var caret_color := Color(0.6, 0.95, 1.0)

var _row = null      # row holding the caret
var _idx := 0        # caret index in that row
var _blink := 0.0
var _caret_on := true


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_IBEAM
	center = false
	show_placeholders = true
	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)
	set_process(false)  # caret blink only while focused
	clear()


# ================================================================ public API

func clear() -> void:
	root_row = MathBox.Row.new()
	_row = root_row
	_idx = 0
	_scroll = 0.0
	_edited()


func is_empty() -> bool:
	return root_row.items.is_empty()


## {text, err}: machine text for math_expr.gd; err says why it isn't finished
## (an empty box, an integral without dx…).
func get_answer() -> Dictionary:
	_finish_word()
	return MathBox.to_text(root_row)


## Types a whole string as if from the keyboard (paste, tests).
func type_text(s: String) -> void:
	for c in s:
		if c == "\n" or c == "\r":
			continue
		_type(c)
	_finish_word()
	_edited()


## Palette: a template kind (sqrt, root, frac, pow, sub, abs, paren, sum, prod,
## int, lim, binom) or a symbol. Templates from the palette are closed boxes
## (leave them with → / Tab), not one-term slots.
func run_command(cmd: String) -> void:
	if not editable:
		return
	_finish_word()
	if cmd == "frac":
		_slash()
	elif MathBox.SLOTS.has(cmd):
		_insert_template(cmd, false)
	else:
		_type(cmd)
	_edited()
	if is_inside_tree():
		grab_focus()


## One line of help about the box the caret is in ("" at top level).
func context_hint() -> String:
	var t = _owner(_row)
	match _role(_row):
		"pow":
			return "exponent  ·  → or space to leave"
		"sub":
			return "subscript  ·  → or space to leave"
		"index":
			return "which root (3 = cube root)  ·  → for the number under it"
		"radicand":
			return "under the root  ·  → to leave"
		"num":
			return "numerator  ·  ↓ for the denominator"
		"den", "den/":
			return "denominator  ·  → to leave"
		"lower":
			if t.kind == "lim":
				return "x → a  (type -> for →)  ·  → for the expression"
			if t.kind == "int":
				return "lower bound  ·  ^ for the upper bound"
			return "lower limit, e.g. k=1  ·  ^ for the upper limit"
		"upper":
			return "upper limit  ·  → for the expression"
		"body":
			if t.kind == "int":
				return "what to integrate — end with dx  ·  → at the end leaves the ∫"
			return "the expression  ·  → at the end leaves it"
		"n":
			return "top number  ·  , for the bottom one"
		"k":
			return "bottom number"
		"abs":
			return "inside |…|  ·  | or → to leave"
		"paren":
			return "inside the brackets  ·  ) to close"
	return ""


# =================================================================== input

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		_finish_word()
		_click(event.position)
		_edited()
		accept_event()
		return
	if not (event is InputEventKey and event.pressed) or not editable:
		return
	var k: InputEventKey = event
	# AltGr (AZERTY ^ [ | …) arrives as Ctrl+Alt: only plain Ctrl is a shortcut.
	var ctrl := (k.ctrl_pressed or k.meta_pressed) and not k.alt_pressed
	var handled := true
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_finish_word()
			submitted.emit()
		KEY_LEFT:
			_finish_word()
			_move(false)
		KEY_RIGHT:
			_finish_word()
			_move(true)
		KEY_UP, KEY_DOWN:
			_finish_word()
			_vertical(k.keycode == KEY_UP)
		KEY_HOME:
			_finish_word()
			_idx = 0
		KEY_END:
			_finish_word()
			_idx = _row.items.size()
		KEY_TAB:
			_finish_word()
			_tab(not k.shift_pressed)
		KEY_BACKSPACE:
			_backspace()
		KEY_DELETE:
			_delete()
		_:
			if ctrl and k.keycode == KEY_V:
				type_text(DisplayServer.clipboard_get())
			elif not ctrl and k.unicode >= 32:
				_type(char(k.unicode))
			else:
				handled = false
	if handled:
		accept_event()
		_edited()


func _type(c: String) -> void:
	if c == " ":
		_finish_word()
		_space()
		return
	if _is_letter(c):
		var it := MathBox.make_char(c, "var")
		_leave_one_term_slots(it)
		_insert(it)
		_check_word(false)
		return
	_finish_word()
	if _combine(c):
		return
	if MathExpr._FROM_SUPERSCRIPT.has(c):  # ² key: a finished power
		var d: String = MathExpr._FROM_SUPERSCRIPT[c]
		var p := MathBox.make_template("pow")
		p.slots[0].fresh = false
		p.slots[0].items.append(MathBox.make_char("−" if d == "-" else d, "op" if d == "-" else "num"))
		_insert(p)
		return
	match c:
		"(", "{":
			_open_paren()
		"[":
			_open_bracket()
		")", "]", "}":
			_close()
		"|":
			_bar()
		"/":
			_slash()
		"^":
			_hat()
		"_":
			_underscore()
		",", ";":
			if not _comma():
				_insert_symbol(c)
		"√":
			_insert_template("sqrt", true)
		"∛":
			_insert_root("3")
		"∜":
			_insert_root("4")
		"∑":
			_insert_template("sum", true)
		"∏":
			_insert_template("prod", true)
		"∫":
			_insert_template("int", true)
		_:
			_insert_symbol(c)


func _insert_symbol(c: String) -> void:
	c = TYPED.get(c, c)
	var style := MathBox.style_of(c)
	var it := MathBox.make_char(c, style)
	if style == "op" or style == "rel":
		_break_out()
	elif style != "post":
		_leave_one_term_slots(it)
	_insert(it)


# <=  ->  **  …: merge with the sign just before the caret.
func _combine(c: String) -> bool:
	if _idx == 0:
		return false
	var prev = _row.items[_idx - 1]
	if prev.kind != "char":
		return false
	if c == "*" and prev.text == "×":
		_row.items.remove_at(_idx - 1)
		_idx -= 1
		_hat()
		return true
	var key: String = prev.text + TYPED.get(c, c)
	if COMBOS.has(key):
		prev.text = COMBOS[key]
		prev.style = MathBox.style_of(prev.text)
		return true
	return false


# ----------------------------------------------------------------- keywords

func _is_letter(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")


# Letters typed one after another just before `idx`.
func _letter_run(row, idx: int) -> String:
	var s := ""
	var i := idx - 1
	while i >= 0:
		var it = row.items[i]
		if it.kind != "char" or it.style != "var" or not _is_letter(it.text):
			break
		s = it.text + s
		i -= 1
	return s


func _grows(s: String) -> bool:  # could s still become a longer keyword?
	for w in KEYWORDS:
		if w.length() > s.length() and w.begins_with(s):
			return true
	return false


func _starts_keyword(s: String) -> bool:
	for w in KEYWORDS:
		if w.begins_with(s):
			return true
	return false


# Converts the longest keyword ending at the caret. Not final: wait while
# it (or the letters before it) could still grow into a longer keyword.
func _check_word(final: bool) -> void:
	var run := _letter_run(_row, _idx)
	for start in run.length():
		var w := run.substr(start)
		if not KEYWORDS.has(w):
			continue
		if not final:
			for s2 in start + 1:
				if _grows(run.substr(s2)):
					return
		_apply_word(w)
		return


func _finish_word() -> void:
	if _row != null:
		_check_word(true)


func _apply_word(w: String) -> void:
	_idx -= w.length()
	for i in w.length():
		_row.items.remove_at(_idx)
	var action: String = KEYWORDS[w]
	if action.begins_with("@"):
		var kind := action.substr(1)
		if kind == "cbrt":
			_insert_root("3")
		else:
			_insert_template(kind, true)
	elif action.begins_with("#"):
		_insert(MathBox.make_char(action.substr(1), "func"))
	else:
		_insert(MathBox.make_char(action, MathBox.style_of(action)))


# ---------------------------------------------------------------- templates

# typed = from the keyboard: slots are "fresh" (a first "(" is swallowed and
# makes them bracketed) and Σ ∫ lim start in their body, with _ and ^ jumping
# to the limits. From the palette: closed boxes, caret in the first one.
func _insert_template(kind: String, typed: bool) -> void:
	var t := MathBox.make_template(kind)
	for r in t.slots:
		r.fresh = false
		r.delimited = not typed or kind == "paren"
	if kind == "int" and not typed:
		t.slots[2].items.append(MathBox.make_char("d", "func"))
		t.slots[2].items.append(MathBox.make_char("x", "var"))
	if kind != "pow" and kind != "sub":
		_leave_one_term_slots(t)
	_insert(t)
	var target := 0
	if typed and kind in ["sum", "prod", "int"]:
		target = 2
	elif typed and kind == "lim":
		target = 1
	_goto(t.slots[target], 0, typed)


func _insert_root(index: String) -> void:
	var t := MathBox.make_template("root")
	t.slots[0].fresh = false
	t.slots[0].items.append(MathBox.make_char(index, "num"))
	t.slots[1].fresh = false
	_leave_one_term_slots(t)
	_insert(t)
	_goto(t.slots[1], 0, true)


func _open_paren() -> void:
	# The first "(" of a fresh box is the box's own bracket: sqrt(8), x^(n+1).
	# Not in the body of Σ ∫ lim: it runs until → leaves it, so a "(" there is
	# a real bracket (lim_(x->inf) (1+1/x)^x).
	if _row != root_row and _row.fresh and _row.items.is_empty() and _role(_row) != "body":
		_row.delimited = true
		_row.fresh = false
		return
	var t := MathBox.make_template("paren")
	t.slots[0].fresh = false
	t.slots[0].delimited = true
	if not (_idx > 0 and _row.items[_idx - 1].kind == "char" and _row.items[_idx - 1].style == "func"):
		_leave_one_term_slots(t)  # sin( stays with its function
	_insert(t)
	_goto(t.slots[0], 0)


func _open_bracket() -> void:
	var t = _owner(_row)
	if t != null and t.kind == "sqrt" and _row.fresh and _row.items.is_empty():
		# sqrt[3](8): the bracket holds the root's index.
		var p := _parent(_row)
		var r := MathBox.make_template("root")
		r.slots[0].fresh = false
		r.slots[0].delimited = true
		p[0].items[p[1]] = r
		_row = r.slots[0]
		_idx = 0
		return
	var b := MathBox.make_template("paren")
	b.bracket = "["
	b.slots[0].fresh = false
	b.slots[0].delimited = true
	_leave_one_term_slots(b)
	_insert(b)
	_goto(b.slots[0], 0)


# ")" closes the innermost bracketed box (also leaving one-term scripts in
# it: (x^2) closes both) and moves on: root(3)( -> radicand, frac(1)( -> den.
func _close() -> void:
	var r = _climb(func(row): return row.delimited)
	if r == null:
		return  # nothing open: ignore
	_exit_to(r)
	_leave(true, true)


# "|" closes the |…| the caret is in, otherwise opens one.
func _bar() -> void:
	var r = _climb(func(row): return _role(row) == "abs")
	if r != null:
		_exit_to(r)
		_leave(true)
		return
	var t := MathBox.make_template("abs")
	t.slots[0].fresh = false
	t.slots[0].delimited = true
	_leave_one_term_slots(t)
	_insert(t)
	_goto(t.slots[0], 0)


# "," in binom(n, k) moves to k (keeping its bracket); otherwise a decimal comma.
func _comma() -> bool:
	var r = _climb(func(row): return _role(row) == "n")
	if r == null:
		return false
	_exit_to(r)
	var t = _owner(r)
	_goto(t.slots[1], 0, true)
	t.slots[1].delimited = r.delimited
	return true


# "/" makes a stacked fraction out of the term before the caret:
# 3/4, 2x/3, x^2/2, sin(x)/x; (x+1)/… loses its now useless brackets.
func _slash() -> void:
	_break_out()
	var j := _idx
	while j > 0:
		var it = _row.items[j - 1]
		if it.kind == "char" and (it.style == "op" or it.style == "rel"):
			break
		if it.kind in ["sum", "prod", "int", "lim"]:
			break
		j -= 1
	var taken: Array = _row.items.slice(j, _idx)
	for i in _idx - j:
		_row.items.remove_at(j)
	_idx = j
	if taken.size() == 1 and taken[0].kind == "paren":
		taken = taken[0].slots[0].items
	var f := MathBox.make_template("frac")
	f.origin = "slash"
	for r in f.slots:
		r.fresh = false
	f.slots[0].items = taken
	_insert(f)
	_goto(f.slots[0 if taken.is_empty() else 1], 0, true)


# "^": a power, or the upper limit of Σ ∏ ∫ (sum_(k=1)^(n), int_0^1).
func _hat() -> void:
	var t = _owner(_row)
	if t != null and t.kind in ["sum", "prod", "int"]:
		var role := _role(_row)
		var blank: bool = _row.fresh and _row.items.is_empty()
		if role == "upper" and blank:
			return  # the ^ of sum_(k=1)^(n), already in the upper slot
		if (role == "body" and blank) or (role == "lower" and not _row.delimited):
			_goto(t.slots[1], 0, true)
			return
	var p := MathBox.make_template("pow")
	p.slots[0].fresh = false
	_insert(p)
	_goto(p.slots[0], 0, true)


# "_": a subscript (x_1, log_2), or the lower limit of Σ ∏ ∫ lim.
func _underscore() -> void:
	var t = _owner(_row)
	if t != null and t.kind in ["sum", "prod", "int", "lim"]:
		var role := _role(_row)
		var blank: bool = _row.fresh and _row.items.is_empty()
		if role == "lower" and blank:
			return
		if (role == "body" and blank) or (role == "upper" and not _row.delimited):
			_goto(t.slots[0], 0, true)
			return
	var s := MathBox.make_template("sub")
	s.slots[0].fresh = false
	_insert(s)
	_goto(s.slots[0], 0, true)


# Space leaves an unbracketed script, root index or limit.
func _space() -> void:
	if _row.delimited:
		return
	if _role(_row) in ["pow", "sub", "radicand", "den/", "index", "lower", "upper"]:
		_leave(true, true)


# ------------------------------------------------------------ one-term slots

# + − = … and "/" end an unbracketed exponent, subscript, radicand or slash
# denominator (x^2+1 -> x² + 1, 1/2+x -> ½ + x).
func _break_out() -> void:
	while not _row.delimited and not _row.items.is_empty() and _idx == _row.items.size() \
			and _role(_row) in ONE_TERM:
		_exit_to(_parent(_row)[0])


# A new term leaves an unbracketed one-term slot unless it continues the term
# already there: digits of a number (x^10), a sign (x^-1), letters on their
# way to a keyword (x^pi), the argument of a function (x^sin…).
func _leave_one_term_slots(it) -> void:
	while not _row.delimited and not _row.items.is_empty() and _idx == _row.items.size() \
			and _role(_row) in ONE_TERM and not _continues_term(_row.items, it):
		_exit_to(_parent(_row)[0])


func _continues_term(items: Array, it) -> bool:
	var last = items[items.size() - 1]
	if last.kind != "char":
		return false
	if items.size() == 1 and (last.text == "−" or last.text == "+"):
		return true
	if last.style == "func":
		return true
	if it.kind != "char":
		return false
	if it.style == "num" and last.style == "num":
		return true
	if _is_letter(it.text) and last.style == "var" and _is_letter(last.text):
		return _starts_keyword(_letter_run(_row, _idx) + it.text)
	return false


# =============================================================== structure
# Parents are found by searching from the root (formulas are tiny).

## [parent row, item index, slot index] of a slot row; [] for the root.
func _parent(row) -> Array:
	return _search(root_row, row)


func _search(r, target) -> Array:
	for i in r.items.size():
		var slots: Array = r.items[i].slots
		for k in slots.size():
			if slots[k] == target:
				return [r, i, k]
			var f := _search(slots[k], target)
			if not f.is_empty():
				return f
	return []


func _owner(row):  # template owning a slot row, or null
	var p := _parent(row)
	return null if p.is_empty() else p[0].items[p[1]]


## What a slot row is for: top, pow, sub, radicand, index, num, den, den/
## (slash fraction), lower, upper, body, n, k, abs, paren.
func _role(row) -> String:
	var p := _parent(row)
	if p.is_empty():
		return "top"
	var t = p[0].items[p[1]]
	var k: int = p[2]
	match t.kind:
		"frac":
			return "num" if k == 0 else ("den/" if t.origin == "slash" else "den")
		"root":
			return "index" if k == 0 else "radicand"
		"sqrt":
			return "radicand"
		"sum", "prod", "int":
			return ["lower", "upper", "body"][k]
		"lim":
			return ["lower", "body"][k]
		"binom":
			return "n" if k == 0 else "k"
	return t.kind


# From the caret's row upwards through unbracketed one-term slots: the first
# row matching `test`, or null.
func _climb(test: Callable):
	var r = _row
	while true:
		if test.call(r):
			return r
		if r.delimited or not _role(r) in ONE_TERM:
			return null
		r = _parent(r)[0]
	return null


# Moves the caret out of every slot until it is in `row` (just after the
# template it came out of).
func _exit_to(row) -> void:
	while _row != row:
		var p := _parent(_row)
		if p.is_empty():
			return
		_goto(p[0], p[1] + 1)


func _goto(row, idx: int, fresh := false) -> void:
	if row != _row and _row != null:
		_row.fresh = false
	_row = row
	_idx = clampi(idx, 0, row.items.size())
	if fresh and row.items.is_empty():
		row.fresh = true


func _insert(it) -> void:
	_row.items.insert(_idx, it)
	_idx += 1
	_row.fresh = false


func _all_empty(it) -> bool:
	for s in it.slots:
		if not s.items.is_empty():
			return false
	return true


# Leaves the caret's slot: to the next/previous slot of the same template
# (fresh_next: a new slot may swallow its "("), else past the template.
func _leave(forward: bool, fresh_next := false) -> bool:
	var p := _parent(_row)
	if p.is_empty():
		return false
	var t = p[0].items[p[1]]
	var k: int = p[2]
	if forward and k + 1 < t.slots.size():
		_goto(t.slots[k + 1], 0, fresh_next)
	elif not forward and k > 0:
		var s = t.slots[k - 1]
		_goto(s, s.items.size())
	else:
		_goto(p[0], p[1] + (1 if forward else 0))
	return true


# ============================================================== navigation

func _move(forward: bool) -> void:
	if forward and _idx < _row.items.size():
		var it = _row.items[_idx]
		if it.kind == "char":
			_idx += 1
		else:
			_goto(it.slots[0], 0)  # into the template's first box
	elif not forward and _idx > 0:
		var it = _row.items[_idx - 1]
		if it.kind == "char":
			_idx -= 1
		else:
			var s = it.slots[it.slots.size() - 1]
			_goto(s, s.items.size())
	else:
		_leave(forward)


func _vertical(up: bool) -> void:
	var r = _row
	while true:
		var p := _parent(r)
		if p.is_empty():
			return
		var t = p[0].items[p[1]]
		var k: int = p[2]
		var target := -1
		match t.kind:
			"frac", "binom":
				if up and k == 1:
					target = 0
				elif not up and k == 0:
					target = 1
			"sum", "prod", "int":
				if up and k != 1:
					target = 1
				elif not up and k != 0:
					target = 0
			"lim":
				target = 1 if up and k == 0 else (0 if not up and k == 1 else -1)
			"root":
				if up and k == 1:
					target = 0
				elif not up and k == 0:
					target = 1
		if target >= 0:
			var s = t.slots[target]
			_goto(s, s.items.size())
			return
		r = p[0]


# Tab: next empty box in reading order, else out of the current box.
func _tab(forward: bool) -> void:
	var pos := []
	_positions(root_row, pos)
	var i := -1
	for j in pos.size():
		if pos[j][0] == _row and pos[j][1] == _idx:
			i = j
			break
	if i >= 0:
		var step := 1 if forward else -1
		var j := i + step
		while j >= 0 and j < pos.size():
			var r = pos[j][0]
			if r != _row and r.items.is_empty():
				_goto(r, 0)
				return
			j += step
	_leave(forward)


func _positions(row, out: Array) -> void:
	for i in row.items.size():
		out.append([row, i])
		for s in row.items[i].slots:
			_positions(s, out)
	out.append([row, row.items.size()])


func _click(p: Vector2) -> void:
	var best = null
	var best_d := INF
	for c in _carets:
		var row = c[0]
		var d := absf(c[2] - p.x) + absf(c[3] - row.size * 0.25 - p.y) * 1.5
		if d < best_d:
			best_d = d
			best = c
	if best != null and (best[0] == root_row or not _parent(best[0]).is_empty()):
		_goto(best[0], best[1])


func _backspace() -> void:
	if _idx > 0:
		var it = _row.items[_idx - 1]
		if it.kind == "char" or _all_empty(it):
			_row.items.remove_at(_idx - 1)
			_idx -= 1
		else:
			var s = it.slots[it.slots.size() - 1]
			_goto(s, s.items.size())  # step into the box first
		return
	var p := _parent(_row)
	if p.is_empty():
		return
	var t = p[0].items[p[1]]
	var k: int = p[2]
	var unwrap: Array = []
	if t.slots.size() == 1:
		unwrap = t.slots[0].items  # at the start of √(…), x^(…), |…|: remove the box, keep its content
	elif t.kind == "frac" and k == 1 and t.slots[1].items.is_empty():
		unwrap = t.slots[0].items  # empty denominator: undo the "/"
	elif _all_empty(t):
		unwrap = []
	elif k > 0:
		var s = t.slots[k - 1]
		_goto(s, s.items.size())
		return
	else:
		_goto(p[0], p[1])
		return
	p[0].items.remove_at(p[1])
	for i in unwrap.size():
		p[0].items.insert(p[1] + i, unwrap[i])
	_row = p[0]
	_idx = p[1] + (unwrap.size() if k == 1 else 0)


func _delete() -> void:
	if _idx >= _row.items.size():
		return
	var it = _row.items[_idx]
	if it.kind == "char" or _all_empty(it):
		_row.items.remove_at(_idx)
	else:
		_goto(it.slots[0], 0)


# =================================================================== draw

func _edited() -> void:
	_mark_differentials(root_row)
	relayout()
	_scroll_to_caret()
	_blink = 0.0
	_caret_on = true
	changed.emit()


# The d of a final "dx" in an integral is drawn upright (it isn't a letter d).
func _mark_differentials(row) -> void:
	for it in row.items:
		if it.kind == "int":
			var body: Array = it.slots[2].items
			for i in body.size():
				var c = body[i]
				if c.kind == "char" and c.text == "d":
					var is_dx: bool = i == body.size() - 2 and body[i + 1].kind == "char" and body[i + 1].style == "var"
					c.style = "func" if is_dx else "var"
		for s in it.slots:
			_mark_differentials(s)


# Horizontal scroll keeping the caret inside the box.
func _scroll_to_caret() -> void:
	if size.x <= 0.0:
		return
	var x := _caret_x()
	var right := size.x - padding.x * 2.0 - 6.0
	if x - _scroll > right:
		_scroll = x - right
	elif x - _scroll < 0.0:
		_scroll = maxf(0.0, x - 20.0)
	if root_row.w <= right:
		_scroll = 0.0


func _caret_x() -> float:  # caret x from the formula's start, from the layout
	var x: float = _row.carets[_idx] if _idx < _row.carets.size() else 0.0
	var r = _row
	while true:
		var p := _parent(r)
		if p.is_empty():
			break
		x += p[0].items[p[1]].x + r.ox
		r = p[0]
	return x


func _draw() -> void:
	super()
	var s := float(font_size)
	if root_row.items.is_empty():
		var base: float = root_row.origin.y
		draw_string(_font_it, Vector2(root_row.origin.x + s * 0.2, base), placeholder_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.75), Color(placeholder_color, 0.6))
	if not has_focus() or not editable:
		return
	# Faint frame around the box being typed in.
	if _row != root_row:
		draw_rect(Rect2(_row.origin.x - 2.0, _row.origin.y - _row.asc, _row.w + 4.0, _row.asc + _row.desc),
			Color(caret_color, 0.22), false, 1.0)
	if _caret_on:
		var rs: float = _row.size
		var x: float = _row.origin.x + (_row.carets[_idx] if _idx < _row.carets.size() else 0.0)
		if _row.items.is_empty() and _row != root_row:
			x += rs * 0.08
		draw_line(Vector2(x, _row.origin.y - rs * 0.78), Vector2(x, _row.origin.y + rs * 0.24),
			caret_color, maxf(1.5, rs * 0.06))


func _process(delta: float) -> void:
	_blink += delta
	if _blink >= 0.53:
		_blink = 0.0
		_caret_on = not _caret_on
		queue_redraw()


func _on_focus_changed() -> void:
	if not has_focus():
		_finish_word()
		relayout()
	set_process(has_focus())
	_caret_on = true
	_blink = 0.0
	queue_redraw()
