extends RefCounted
## Tiny maths-expression toolkit shared by every region's problem system.
##
## - parse(text)          -> {"node": AST, "err": ""}  (what the player types)
## - pretty(node)         -> Unicode display string (x², √2, −, ×)
## - display(text)        -> parse + pretty in one call (cards, previews, reveals)
## - check_answer(text, problem) -> {"ok", "msg", "attempt"}
##
## Answers are judged in two steps:
##   1. VALUE: the answer and the problem's `source` are evaluated at several
##      non-integer sample points; they must agree everywhere (so any correct
##      way of writing the result is accepted, in any order).
##   2. FORM: the problem's `form` says what "finished" looks like, so typing
##      the question back (or a half-done step) is refused with a useful hint:
##        "number"   a single integer / decimal / reduced fraction
##        "expanded" sum of simplified monomials, like terms collected
##        "monomial" one simplified term (powers of each letter combined)
##        "factored" product whose factors are constants, letters or
##                   primitive degree-1 brackets (nothing left to factor out)
##        "radical"  a·√n terms with n square-free, roots collected, no root
##                   in a denominator
##        "any"      value only
##
## Input syntax is forgiving: implicit multiplication (2x(x+1)), ^ or ** or
## typed superscripts (x²), sqrt( ), √, ∛, ×, ·, ÷, ":" for division, a decimal
## comma (0,5), [ ] { } as brackets, and a missing final ")" is auto-closed.
## Implicit multiplication has the same priority as "*" (so 1/2x = x/2,
## like most calculators); the live preview shows how input was read.
##
## AST nodes are plain Dictionaries ("t" = type):
##   num {v: float, s: literal text}   var {n}   neg {a}   fn {n: sqrt|cbrt, a}
##   add / sub / mul / div / pow {a, b}
##   mul.imp = written implicitly, div.obelus = written with ÷ or ":",
##   p = node was wrapped in brackets by the user (only used for display).

const _SUPERSCRIPT := {
	"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
	"5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻",
}
const _FROM_SUPERSCRIPT := {
	"⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4",
	"⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9", "⁻": "-",
}
# Longest names first so "sqrt" is not read as s·q·r·t.
const _FUNCTIONS := ["sqrt", "cbrt", "root"]
# Non-integer sample values: integer samples could hide sign/exponent mistakes.
const _SAMPLES := [0.731, -1.374, 2.219, -0.583, 1.613, -2.407, 0.377, 3.071]
const _PRAISE := ["Correct!", "Perfect!", "Well done!", "Exactly!", "Brilliant!", "Flawless."]

enum Verdict { SAME, OPPOSITE, CLOSE, DIFFERENT, INVALID }


# ---------------------------------------------------------------- public API

## Parses player/generator text. Returns {"node": Dictionary, "err": String}.
static func parse(text: String) -> Dictionary:
	var tk := _tokenize(text)
	if tk.err != "":
		return {"node": {}, "err": tk.err}
	if tk.toks.is_empty():
		return {"node": {}, "err": "empty"}
	var p := _Parser.new(tk.toks)
	var node := p.expr()
	if p.err == "" and p.pos < tk.toks.size():
		var t: Dictionary = tk.toks[p.pos]
		p.err = "unexpected '%s'" % (")" if t.k == ")" else str(t.v))
	return {"node": node, "err": p.err}


## Machine text -> pretty Unicode. Falls back to the raw text if unparsable.
static func display(text: String) -> String:
	var r := parse(text)
	return text if r.err != "" else pretty(r.node)


## Live preview for the answer box: pretty form, or "" while empty.
static func preview(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {"text": "", "ok": true}
	var r := parse(text)
	if r.err != "":
		return {"text": r.err, "ok": false}
	return {"text": pretty(r.node), "ok": true}


## Judges a typed answer against a problem Dictionary (see arithmetic_problems.gd).
## "attempt" = whether this try should count towards the reveal limit
## (unreadable input or an unknown letter doesn't); "near" = right value but
## unfinished form, or a rounded decimal (shown in amber, not red).
static func check_answer(text: String, problem: Dictionary) -> Dictionary:
	if text.strip_edges() == "":
		return _res(false, "Type an answer first.", false)
	var ans := parse(text)
	if ans.err != "":
		return _res(false, "I can't read that yet: %s." % ans.err, false)

	var vars: Array = problem.get("vars", [])
	var used := {}
	_collect_vars(ans.node, used)
	for v in used:
		if not vars.has(v):
			if vars.is_empty():
				return _res(false, "No letters here — the answer is a number.", false)
			return _res(false, "Unknown letter '%s' — this problem only uses %s." % [v, ", ".join(vars)], false)

	var src := parse(problem.get("source", ""))
	if src.err != "":
		return _res(false, "(Broken problem source: %s)" % src.err, false)

	match compare(ans.node, src.node, vars):
		Verdict.SAME:
			var form_msg := _check_form(ans.node, problem.get("form", "any"))
			if form_msg == "":
				return _res(true, _PRAISE[randi() % _PRAISE.size()], true)
			return _res(false, form_msg, true, true)
		Verdict.OPPOSITE:
			return _res(false, "Almost! A sign is wrong somewhere.", true)
		Verdict.CLOSE:
			return _res(false, "Very close — give the exact value (a fraction, not a rounded decimal).", false, true)
		Verdict.INVALID:
			return _res(false, "That can't be evaluated (division by zero?).", false)
	return _res(false, "Not equal to the expression — try again.", true)


## Compares two ASTs numerically over the given variables.
static func compare(a: Dictionary, b: Dictionary, vars: Array) -> Verdict:
	var same := true
	var opposite := true
	var close := true
	var valid := 0
	for k in 6:
		var env := {}
		for vi in vars.size():
			env[vars[vi]] = _SAMPLES[(k + 3 * vi) % _SAMPLES.size()]
		var x := evaluate(a, env)
		var y := evaluate(b, env)
		if not (is_finite(x) and is_finite(y)):
			continue  # outside the domain at this sample (e.g. x/x at 0): skip it
		valid += 1
		var tol := 1e-7 * maxf(1.0, maxf(absf(x), absf(y)))
		if absf(x - y) > tol:
			same = false
		if absf(x + y) > tol or absf(y) < 1e-9:
			opposite = false
		if absf(x - y) > 5e-3 * maxf(1.0, absf(y)):
			close = false
	if valid < 2:
		return Verdict.INVALID
	if same:
		return Verdict.SAME
	if opposite:
		return Verdict.OPPOSITE
	if close and vars.is_empty():
		return Verdict.CLOSE
	return Verdict.DIFFERENT


## Numeric value of an AST; NAN when undefined (√ of a negative, ÷0...).
static func evaluate(n: Dictionary, env: Dictionary) -> float:
	match n.t:
		"num":
			return n.v
		"var":
			return env.get(n.n, NAN)
		"neg":
			return -evaluate(n.a, env)
		"add":
			return evaluate(n.a, env) + evaluate(n.b, env)
		"sub":
			return evaluate(n.a, env) - evaluate(n.b, env)
		"mul":
			return evaluate(n.a, env) * evaluate(n.b, env)
		"div":
			var d := evaluate(n.b, env)
			return NAN if absf(d) < 1e-300 else evaluate(n.a, env) / d
		"pow":
			return pow(evaluate(n.a, env), evaluate(n.b, env))
		"fn":
			var x := evaluate(n.a, env)
			if n.n == "sqrt":
				return sqrt(x) if x >= 0.0 else NAN
			return signf(x) * pow(absf(x), 1.0 / 3.0)  # cube root keeps the sign
	return NAN


## AST -> display string with real maths symbols.
static func pretty(n: Dictionary) -> String:
	match n.t:
		"num":
			return n.s
		"var":
			return n.n
		"neg":
			var inner := pretty(n.a)
			if n.a.t in ["add", "sub", "neg"]:
				inner = "(" + inner + ")"
			return "−" + inner
		"add", "sub":
			var r := pretty(n.b)
			# Brackets kept around a negative right operand ("5 − (−3)") and
			# around a right-nested sum (only exists if the user typed it).
			if n.b.t in ["neg", "add", "sub"]:
				r = "(" + r + ")"
			return pretty(n.a) + (" + " if n.t == "add" else " − ") + r
		"mul":
			var l := pretty(n.a)
			var r := pretty(n.b)
			if n.a.t in ["add", "sub"] or (n.a.t == "neg" and n.a.get("p", false)) \
					or (n.a.t == "div" and not n.a.get("obelus", false)):
				l = "(" + l + ")"
			if n.b.t in ["add", "sub", "neg", "div", "mul"]:
				r = "(" + r + ")"
			return l + _mul_sep(n, r) + r
		"div":
			var l := pretty(n.a)
			var r := pretty(n.b)
			if n.a.t in ["add", "sub"] or (n.a.t == "neg" and n.a.get("p", false)) \
					or (n.a.t == "div" and not n.a.get("obelus", false)):
				l = "(" + l + ")"
			if not n.b.t in ["num", "var", "fn", "pow"]:
				r = "(" + r + ")"
			return l + (" ÷ " if n.get("obelus", false) else "/") + r
		"pow":
			var base := pretty(n.a)
			if not n.a.t in ["num", "var"]:
				base = "(" + base + ")"
			var e = _int_literal(n.b)
			if e != null:
				return base + _superscript(str(e))
			var es := pretty(n.b)
			if not n.b.t in ["num", "var"]:
				es = "(" + es + ")"
			return base + "^" + es
		"fn":
			var sym := "√" if n.n == "sqrt" else "∛"
			if n.a.t in ["num", "var"]:
				return sym + pretty(n.a)
			return sym + "(" + pretty(n.a) + ")"
	return "?"


# ------------------------------------------------------------------- parsing

static func _tokenize(text: String) -> Dictionary:
	var toks: Array = []
	var i := 0
	var n := text.length()
	while i < n:
		var ch := text[i]
		if ch == " " or ch == "\t":
			i += 1
			continue
		# Number (a decimal comma is accepted: 0,5 == 0.5).
		if _is_digit(ch) or ((ch == "." or ch == ",") and i + 1 < n and _is_digit(text[i + 1])):
			var j := i
			var seen_dot := false
			while j < n:
				var c := text[j]
				if _is_digit(c):
					j += 1
				elif (c == "." or c == ",") and not seen_dot and j + 1 < n and _is_digit(text[j + 1]):
					seen_dot = true
					j += 1
				else:
					break
			var s := text.substr(i, j - i).replace(",", ".")
			if s.begins_with("."):
				s = "0" + s
			toks.append({"k": "num", "v": s.to_float(), "s": s})
			i = j
			continue
		# Letters: function names, otherwise one variable per letter (xy = x·y).
		if _is_letter(ch):
			var j := i
			while j < n and _is_letter(text[j]):
				j += 1
			var word := text.substr(i, j - i).to_lower()
			var w := 0
			while w < word.length():
				var matched := false
				for f in _FUNCTIONS:
					if word.substr(w, f.length()) == f:
						toks.append({"k": "fn", "v": "cbrt" if f == "cbrt" else "sqrt"})
						w += f.length()
						matched = true
						break
				if not matched:
					toks.append({"k": "var", "v": word[w]})
					w += 1
			i = j
			continue
		# Typed superscripts (x², AZERTY has a ² key): become ^(digits).
		if _FROM_SUPERSCRIPT.has(ch):
			var s := ""
			while i < n and _FROM_SUPERSCRIPT.has(text[i]):
				s += _FROM_SUPERSCRIPT[text[i]]
				i += 1
			var neg := s.begins_with("-")
			if neg:
				s = s.substr(1)
			if s == "" or s.contains("-"):
				return {"toks": [], "err": "odd superscript"}
			toks.append({"k": "op", "v": "^"})
			toks.append({"k": "(", "v": "("})
			if neg:
				toks.append({"k": "op", "v": "-"})
			toks.append({"k": "num", "v": s.to_float(), "s": s})
			toks.append({"k": ")", "v": ")"})
			continue
		match ch:
			"+":
				toks.append({"k": "op", "v": "+"})
			"-", "−", "–":
				toks.append({"k": "op", "v": "-"})
			"*", "×", "·", "∙", "⋅":
				if ch == "*" and i + 1 < n and text[i + 1] == "*":
					toks.append({"k": "op", "v": "^"})  # ** = power
					i += 1
				else:
					toks.append({"k": "op", "v": "*"})
			"/":
				toks.append({"k": "op", "v": "/"})
			"÷", ":":
				toks.append({"k": "op", "v": "/", "obelus": true})
			"^":
				toks.append({"k": "op", "v": "^"})
			"(", "[", "{":
				toks.append({"k": "(", "v": "("})
			")", "]", "}":
				toks.append({"k": ")", "v": ")"})
			"√":
				toks.append({"k": "fn", "v": "sqrt"})
			"∛":
				toks.append({"k": "fn", "v": "cbrt"})
			_:
				return {"toks": [], "err": "unknown symbol '%s'" % ch}
		i += 1
	return {"toks": toks, "err": ""}


static func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"


static func _is_letter(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")


# Recursive-descent parser. Precedence (low -> high):
#   expr  := term (('+'|'-') term)*
#   term  := unary (('*'|'/') unary | implicit power)*
#   unary := ('-'|'+') unary | power          (so −3² = −(3²) = −9)
#   power := primary ('^' unary)?             (right-assoc, allows x^-2)
#   primary := num | var | fn (paren | power) | '(' expr ')'
class _Parser:
	var toks: Array
	var pos := 0
	var err := ""

	func _init(t: Array) -> void:
		toks = t

	func peek() -> Dictionary:
		return toks[pos] if pos < toks.size() else {"k": "end", "v": ""}

	func is_op(t: Dictionary, v: String) -> bool:
		return t.k == "op" and t.v == v

	func fail(msg: String) -> Dictionary:
		if err == "":
			err = msg
		return {"t": "num", "v": 0.0, "s": "0"}

	func expr() -> Dictionary:
		var node := term()
		while err == "":
			var t := peek()
			if is_op(t, "+") or is_op(t, "-"):
				pos += 1
				node = {"t": "add" if t.v == "+" else "sub", "a": node, "b": term()}
			else:
				break
		return node

	func term() -> Dictionary:
		var node := unary()
		while err == "":
			var t := peek()
			if is_op(t, "*"):
				pos += 1
				node = {"t": "mul", "a": node, "b": unary(), "imp": false}
			elif is_op(t, "/"):
				pos += 1
				node = {"t": "div", "a": node, "b": unary(), "obelus": t.get("obelus", false)}
			elif t.k in ["num", "var", "fn", "("]:
				node = {"t": "mul", "a": node, "b": power(), "imp": true}
			else:
				break
		return node

	func unary() -> Dictionary:
		var t := peek()
		if is_op(t, "-"):
			pos += 1
			return {"t": "neg", "a": unary()}
		if is_op(t, "+"):
			pos += 1
			return unary()
		return power()

	func power() -> Dictionary:
		var base := primary()
		if err == "" and is_op(peek(), "^"):
			pos += 1
			return {"t": "pow", "a": base, "b": unary()}
		return base

	func primary() -> Dictionary:
		var t := peek()
		pos += 1
		match t.k:
			"num":
				return {"t": "num", "v": t.v, "s": t.s}
			"var":
				return {"t": "var", "n": t.v}
			"fn":
				# √(…) takes the bracket; √2x = √2 · x; √x^2 = √(x²).
				var arg := primary() if peek().k == "(" else power()
				return {"t": "fn", "n": t.v, "a": arg}
			"(":
				var inner := expr()
				if err != "":
					return inner
				if peek().k == ")":
					pos += 1
				elif peek().k != "end":
					return fail("missing ')'")
				# (a missing final ")" at the very end is forgiven)
				inner["p"] = true
				return inner
			"end":
				return fail("it ends too early")
			")":
				return fail("unexpected ')'")
		return fail("unexpected '%s'" % str(t.v))


# ------------------------------------------------------------ pretty helpers

static func _superscript(s: String) -> String:
	var out := ""
	for c in s:
		out += _SUPERSCRIPT.get(c, c)
	return out


# Separator between two printed factors.
static func _mul_sep(n: Dictionary, right_str: String) -> String:
	if not n.get("imp", false):
		# Explicit "*": × between pure numbers (sign drills), · in algebra.
		return " × " if not (_has_var(n.a) or _has_var(n.b)) else " · "
	var first := right_str[0] if right_str.length() > 0 else ""
	if _is_digit(first):
		return " · "  # "x·2", never "x2"
	if _rightmost(n.a).t == "fn":
		return "·"  # "√3·x", never the ambiguous "√3x"
	return ""  # juxtapose: 2x, 3(x + 1), (x − 1)(x + 1), 5√2


static func _rightmost(n: Dictionary) -> Dictionary:
	while n.t == "mul":
		n = n.b
	return n


static func _has_var(n: Dictionary) -> bool:
	match n.t:
		"var":
			return true
		"num":
			return false
		"neg", "fn":
			return _has_var(n.a)
	return _has_var(n.a) or _has_var(n.b)


# ------------------------------------------------------------- form checking

static func _check_form(root: Dictionary, form: String) -> String:
	match form:
		"number":
			return _check_number(root)
		"expanded":
			return _check_expanded(root)
		"monomial":
			return _check_monomial(root)
		"factored":
			return _check_factored(root)
		"radical":
			return _check_radical(root)
	return ""


static func _check_number(root: Dictionary) -> String:
	var n := _strip_neg(root)
	if n.t == "num":
		return ""
	if n.t == "div":
		var a := _strip_neg(n.a)
		var b := _strip_neg(n.b)
		if a.t == "num" and b.t == "num" and _is_int(a.v) and _is_int(b.v):
			if absf(b.v) == 1.0:
				return "Right value — now write it as a whole number."
			if _gcd(int(a.v), int(b.v)) != 1:
				return "Right value — now reduce the fraction."
			return ""
	return "Right value — now write it as a single number or fraction."


static func _check_expanded(root: Dictionary) -> String:
	var terms: Array = []
	_terms(root, terms)
	var seen := {}
	for t in terms:
		var sig = _monomial_sig(t)
		if sig == null:
			return "Right value — but not fully expanded/simplified (no brackets or repeated factors left)."
		if seen.has(sig):
			return "Right value — now collect the like terms."
		seen[sig] = true
	return ""


static func _check_monomial(root: Dictionary) -> String:
	var terms: Array = []
	_terms(root, terms)
	if terms.size() != 1 or _monomial_sig(terms[0]) == null:
		return "Right value — now simplify it into a single term (one number, each letter once)."
	return ""


static func _check_factored(root: Dictionary) -> String:
	var n := _strip_neg(root)
	if not n.t in ["mul", "pow", "div"]:
		return "Right value — but write it as a product of factors."
	var num: Array = []
	var den: Array = []
	_factors(n, num, den)
	for f in den:
		if f.t != "num":
			return "Right value — but write it as a product of factors."
	var non_constant := 0
	for f in num:
		if f.t == "num":
			continue
		var g: Dictionary = f
		if g.t == "pow":
			var e = _int_literal(g.b)
			if e == null or e < 1:
				return "Right value — but write it as a product of simple factors."
			g = g.a
		g = _strip_neg(g)
		if g.t == "var":
			non_constant += 1
			continue
		var poly = _to_poly(g)
		if poly == null:
			return "Right value — but write it as a product of simple factors."
		var deg := _poly_degree(poly)
		if deg == 0:
			return "Right value — now simplify the number factors."
		if deg > 1:
			return "Right value — but a factor can still be factorized."
		if _poly_content(poly) > 1:
			return "Right value — but a common factor is still hidden inside a bracket."
		non_constant += 1
	if non_constant == 0:
		return "Right value — but write it as a product of factors."
	return ""


static func _check_radical(root: Dictionary) -> String:
	var terms: Array = []
	_terms(root, terms)
	var seen := {}
	for t in terms:
		var num: Array = []
		var den: Array = []
		_factors(t, num, den)
		var lits := [0, 0]
		var vals := [1.0, 1.0]
		var radicand := 1
		for side in 2:
			for f in (num if side == 0 else den):
				if f.t == "num":
					lits[side] += 1
					vals[side] = f.v
				elif f.t == "fn" and f.n == "sqrt":
					if side == 1:
						return "Right value — now remove the root from the denominator."
					if radicand != 1:
						return "Right value — now combine the roots into one."
					if f.a.t != "num" or not _is_int(f.a.v):
						return "Right value — now simplify inside the root."
					radicand = int(f.a.v)
					if radicand < 2 or not _is_square_free(radicand):
						return "Right value — take the perfect squares out of the root."
				else:
					return "Right value — now simplify it fully."
		if lits[0] > 1 or lits[1] > 1:
			return "Right value — combine the numbers into a single coefficient."
		if lits[1] == 1:
			if not (_is_int(vals[0]) and _is_int(vals[1])) or vals[1] <= 1.0 \
					or _gcd(int(vals[0]), int(vals[1])) != 1:
				return "Right value — now reduce the fraction."
		if seen.has(radicand):
			return "Right value — now collect the like terms."
		seen[radicand] = true
	return ""


# Signature of a simplified monomial ("x2", "a1,b3", "" for a constant), or
# null if the term is not one (contains a bracket sum, a root, a letter twice,
# several numbers, or an unreduced numeric fraction).
static func _monomial_sig(term: Dictionary):
	var num: Array = []
	var den: Array = []
	_factors(term, num, den)
	var exps := {}
	var lits := [0, 0]
	var vals := [1.0, 1.0]
	for side in 2:
		for f in (num if side == 0 else den):
			if f.t == "num":
				lits[side] += 1
				vals[side] = f.v
				continue
			var v := ""
			var e := 1
			if f.t == "var":
				v = f.n
			elif f.t == "pow" and f.a.t == "var" and _int_literal(f.b) != null:
				v = f.a.n
				e = _int_literal(f.b)
			else:
				return null
			if exps.has(v):
				return null
			exps[v] = e if side == 0 else -e
	if lits[0] > 1 or lits[1] > 1:
		return null
	if lits[1] == 1:
		if not (_is_int(vals[0]) and _is_int(vals[1])) or vals[1] <= 1.0 \
				or _gcd(int(vals[0]), int(vals[1])) != 1:
			return null
	var keys := exps.keys()
	keys.sort()
	var parts := PackedStringArray()
	for k in keys:
		if exps[k] != 0:
			parts.append("%s%d" % [k, exps[k]])
	return ",".join(parts)


# Top-level summands (a minus in front of a bracket keeps the bracket whole,
# so "−(x + 1)" is one unexpanded term, not two).
static func _terms(n: Dictionary, out: Array) -> void:
	if n.t == "add" or n.t == "sub":
		_terms(n.a, out)
		_terms(n.b, out)
	else:
		out.append(n)


# Splits a product/quotient into numerator and denominator factors (signs dropped).
static func _factors(n: Dictionary, num: Array, den: Array, inverted := false) -> void:
	match n.t:
		"mul":
			_factors(n.a, num, den, inverted)
			_factors(n.b, num, den, inverted)
		"div":
			_factors(n.a, num, den, inverted)
			_factors(n.b, num, den, not inverted)
		"neg":
			_factors(n.a, num, den, inverted)
		_:
			(den if inverted else num).append(n)


static func _strip_neg(n: Dictionary) -> Dictionary:
	while n.t == "neg":
		n = n.a
	return n


# Integer value of an integer literal (or −literal), else null.
static func _int_literal(n: Dictionary):
	var sign := 1
	if n.t == "neg":
		sign = -1
		n = n.a
	if n.t == "num" and _is_int(n.v) and not n.s.contains("."):
		return sign * int(n.v)
	return null


static func _collect_vars(n: Dictionary, out: Dictionary) -> void:
	match n.t:
		"var":
			out[n.n] = true
		"num":
			pass
		"neg", "fn":
			_collect_vars(n.a, out)
		_:
			_collect_vars(n.a, out)
			_collect_vars(n.b, out)


# --------------------------------------------- multivariate polynomial helper
# Polynomial = Dictionary { monomial key ("" or "a1,b2") : [coef, {var: exp}] }

static func _to_poly(n: Dictionary):
	match n.t:
		"num":
			return {"": [n.v, {}]}
		"var":
			return {n.n + "1": [1.0, {n.n: 1}]}
		"neg":
			var p = _to_poly(n.a)
			return null if p == null else _poly_scale(p, -1.0)
		"add", "sub":
			var p = _to_poly(n.a)
			var q = _to_poly(n.b)
			if p == null or q == null:
				return null
			return _poly_add(p, q if n.t == "add" else _poly_scale(q, -1.0))
		"mul":
			var p = _to_poly(n.a)
			var q = _to_poly(n.b)
			if p == null or q == null:
				return null
			return _poly_mul(p, q)
		"div":
			var p = _to_poly(n.a)
			var q = _to_poly(n.b)
			if p == null or q == null or _poly_degree(q) != 0 or not q.has(""):
				return null
			var c: float = q[""][0]
			return null if absf(c) < 1e-12 else _poly_scale(p, 1.0 / c)
		"pow":
			var e = _int_literal(n.b)
			var p = _to_poly(n.a)
			if p == null or e == null or e < 0 or e > 12:
				return null
			var r := {"": [1.0, {}]}
			for i in e:
				r = _poly_mul(r, p)
			return r
	return null


static func _poly_key(exps: Dictionary) -> String:
	var keys := exps.keys()
	keys.sort()
	var parts := PackedStringArray()
	for k in keys:
		parts.append("%s%d" % [k, exps[k]])
	return ",".join(parts)


static func _poly_add(p: Dictionary, q: Dictionary) -> Dictionary:
	var r := {}
	for src in [p, q]:
		for k in src:
			if r.has(k):
				r[k] = [r[k][0] + src[k][0], r[k][1]]
			else:
				r[k] = [src[k][0], src[k][1]]
	for k in r.keys():
		if absf(r[k][0]) < 1e-12:
			r.erase(k)
	return r


static func _poly_scale(p: Dictionary, s: float) -> Dictionary:
	var r := {}
	for k in p:
		r[k] = [p[k][0] * s, p[k][1]]
	return r


static func _poly_mul(p: Dictionary, q: Dictionary) -> Dictionary:
	var r := {}
	for ka in p:
		for kb in q:
			var exps: Dictionary = p[ka][1].duplicate()
			for v in q[kb][1]:
				exps[v] = exps.get(v, 0) + q[kb][1][v]
			var key := _poly_key(exps)
			var c: float = p[ka][0] * q[kb][0]
			r[key] = [r[key][0] + c, exps] if r.has(key) else [c, exps]
	return _poly_add(r, {})


static func _poly_degree(p: Dictionary) -> int:
	var d := 0
	for k in p:
		var s := 0
		for v in p[k][1]:
			s += p[k][1][v]
		d = maxi(d, s)
	return d


# GCD of the (integer) coefficients; 1 when any coefficient isn't an integer.
static func _poly_content(p: Dictionary) -> int:
	var g := 0
	for k in p:
		var c: float = p[k][0]
		if not _is_int(c):
			return 1
		g = _gcd(g, int(c))
	return maxi(g, 1)


# --------------------------------------------------------------- arithmetic

static func _is_int(x: float) -> bool:
	return is_finite(x) and absf(x - roundf(x)) < 1e-9 and absf(x) < 1e15


static func _gcd(a: int, b: int) -> int:
	a = absi(a)
	b = absi(b)
	while b != 0:
		var t := a % b
		a = b
		b = t
	return a


static func _is_square_free(n: int) -> bool:
	var f := 2
	while f * f <= n:
		if n % (f * f) == 0:
			return false
		f += 1
	return true


static func _res(ok: bool, msg: String, attempt: bool, near := false) -> Dictionary:
	return {"ok": ok, "msg": msg, "attempt": attempt, "near": near}
