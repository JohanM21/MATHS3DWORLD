extends RefCounted
## Problem generator for the first region, "Arithmetic Fields": the basics of
## algebraic manipulation — signs, priorities, powers, roots, fractions,
## simplifying, expanding and factorizing.
##
## Interface expected by math_field.gd (every region's generator provides it,
## so a new region only needs a new generator script):
##     func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary
## The returned problem Dictionary:
##     task    verb shown on the card ("Factorize", "Expand"...)
##     source  the expression, machine syntax (math_expr.gd parses it)
##     prompt  optional display text (default: pretty-printed source)
##     answer  reference answer, machine syntax (shown after too many tries)
##     form    what a finished answer looks like (see math_expr.gd)
##     vars    letters used, e.g. ["x"] (empty = numeric problem)
##     hint    short reminder of the rule, shown after a wrong try
##     tier    1..3 (filled in here)
## Every random template is exact integer maths, and its answer is verified
## against its own source + form by math_expr.check_answer.

# tier -> template methods. Tier 1 = first steps, 3 = hardest of the region.
const TEMPLATES := {
	1: ["_signs_add", "_signs_mul_div", "_like_terms", "_distribute", "_common_factor", "_powers_numeric"],
	2: ["_expand_binomials", "_identities", "_diff_squares", "_x_common_factor",
		"_powers_var", "_sqrt_simplify", "_fractions", "_negative_powers"],
	3: ["_trinomial", "_perfect_square", "_expand_simplify", "_radicals", "_powers_multi", "_sign_power_mix"],
}
const SQUARE_FREE := [2, 3, 5, 6, 7, 10, 11]

var _last := ""  # last template used, avoided next time for variety


func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary:
	tier = clampi(tier, 1, 3)
	var list: Array = TEMPLATES[tier]
	var method: String = list[rng.randi() % list.size()]
	if method == _last:
		method = list[(list.find(method) + 1 + rng.randi() % (list.size() - 1)) % list.size()]
	_last = method
	var p: Dictionary = call(method, rng)
	p["tier"] = tier
	return p


# =================================================================== TIER 1

func _signs_add(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(3, 4)
	var forced := rng.randi_range(1, n - 1)  # at least one bracketed negative
	var src := ""
	var total := 0
	for i in n:
		var v := _nz(rng, -12, 12)
		if i == forced and v > 0:
			v = -v
		if i == 0:
			src = str(v)
			total = v
		else:
			var plus := rng.randf() < 0.5
			src += (" + " if plus else " - ") + _paren(v)
			total += v if plus else -v
	return _make("Compute", src, str(total), "number", [],
		"Subtracting a negative adds: a − (−b) = a + b.  Adding a negative subtracts: a + (−b) = a − b.")


func _signs_mul_div(rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() < 0.5:
		var a := _nz(rng, -9, 9)
		var b := _nz(rng, -9, 9)
		if a > 0 and b > 0:
			a = -a
		var c := _nz(rng, -20, 20)
		var src := "%s * %s + %s" % [_paren(a), _paren(b), _paren(c)]
		return _make("Compute", src, str(a * b + c), "number", [],
			"Rule of signs: (−)×(−) = (+), (−)×(+) = (−). Multiply before adding.")
	# Left-to-right ÷ then × (classic priority trap).
	var q := _nz(rng, -9, 9)
	var d := rng.randi_range(2, 6) * (1 if rng.randf() < 0.5 else -1)
	var m := _nz(rng, -5, 5)
	var src2 := "%d ÷ %s * %s" % [q * d, _paren(d), _paren(m)]
	return _make("Compute", src2, str(q * m), "number", [],
		"× and ÷ have the same priority: work from left to right. Same signs give +, different signs give −.")


func _like_terms(rng: RandomNumberGenerator) -> Dictionary:
	var a1 := _nz(rng, -9, 9)
	var a2 := _nz(rng, -9, 9)
	while a1 + a2 == 0:
		a2 = _nz(rng, -9, 9)
	var b1 := _nz(rng, -12, 12)
	var b2 := _nz(rng, -12, 12)
	var terms := [[a1, 1], [b1, 0], [a2, 1], [b2, 0]]
	_shuffle(rng, terms)
	return _make("Simplify", _join_terms(terms), _lin(a1 + a2, b1 + b2), "expanded", ["x"],
		"Group the x-terms together and the plain numbers together, keeping each sign with its term.")


func _distribute(rng: RandomNumberGenerator) -> Dictionary:
	var k := rng.randi_range(2, 7) * (1 if rng.randf() < 0.5 else -1)
	var a := _nz(rng, -6, 6)
	var b := _nz(rng, -9, 9)
	var src := "%d(%s)" % [k, _lin(a, b)]
	return _make("Expand", src, _lin(k * a, k * b), "expanded", ["x"],
		"Multiply every term in the bracket: k(a + b) = ka + kb. A negative k flips every sign.")


func _common_factor(rng: RandomNumberGenerator) -> Dictionary:
	var k := rng.randi_range(2, 9)
	var a := rng.randi_range(1, 9)
	var b := _nz(rng, -9, 9)
	while _gcd(a, b) != 1 or (a == 1 and absi(b) == 1):
		a = rng.randi_range(1, 9)
		b = _nz(rng, -9, 9)
	if rng.randf() < 0.25:
		k = -k  # e.g. −6x − 9 = −3(2x + 3)
	return _make("Factorize", _lin(k * a, k * b), "%d(%s)" % [k, _lin(a, b)], "factored", ["x"],
		"Find the largest number dividing every term, and write it in front of a bracket: ka + kb = k(a + b).")


func _powers_numeric(rng: RandomNumberGenerator) -> Dictionary:
	match rng.randi_range(0, 3):
		0:
			var base := rng.randi_range(2, 3)
			var top := 8 if base == 2 else 5
			var m := rng.randi_range(2, top - 1)
			var n := rng.randi_range(1, top - m)
			return _make("Compute", "%d^%d * %d^%d" % [base, m, base, n], str(_ipow(base, m + n)), "number", [],
				"Same base: a^m × a^n = a^(m+n).")
		1:
			var a := rng.randi_range(2, 6)
			var b := rng.randi_range(2, 5)
			return _make("Compute", "-%d^2 + (-%d)^2" % [a, b], str(b * b - a * a), "number", [],
				"−a² means −(a²): the power only touches a. But (−a)² = (−a)×(−a) = a².")
		2:
			var a := rng.randi_range(2, 4)
			var n := rng.randi_range(2, 3)
			var m := rng.randi_range(5, 11)
			return _make("Compute", "(-%d)^%d * (-1)^%d" % [a, n, m], str(_ipow(-a, n) * _ipow(-1, m)), "number", [],
				"A negative number to an even power is positive; to an odd power it stays negative.")
	var x := rng.randi_range(2, 9)
	var y := rng.randi_range(2, 9)
	var z := rng.randi_range(2, 5)
	return _make("Compute", "%d^0 + %d^1 - %d^2" % [x, y, z], str(1 + y - z * z), "number", [],
		"a⁰ = 1 (for a ≠ 0) and a¹ = a. Powers come before + and −.")


# =================================================================== TIER 2

func _expand_binomials(rng: RandomNumberGenerator) -> Dictionary:
	var a := rng.randi_range(1, 3)
	var b := _nz(rng, -7, 7)
	var c := rng.randi_range(1, 3)
	var d := _nz(rng, -7, 7)
	if rng.randf() < 0.2:
		a = -a
	var src := "(%s)(%s)" % [_lin(a, b), _lin(c, d)]
	return _make("Expand", src, _poly_str(_pmul([b, a], [d, c])), "expanded", ["x"],
		"Multiply each term of the first bracket by each term of the second, then collect like terms.")


func _identities(rng: RandomNumberGenerator) -> Dictionary:
	var a := rng.randi_range(1, 3)
	var b := _nz(rng, -8, 8)
	if rng.randf() < 0.55:
		return _make("Expand", "(%s)^2" % _lin(a, b), _poly_str(_pmul([b, a], [b, a])), "expanded", ["x"],
			"(a + b)² = a² + 2ab + b²  and  (a − b)² = a² − 2ab + b². Don't forget the middle term!")
	b = absi(b)
	var src := "(%s)(%s)" % [_lin(a, b), _lin(a, -b)]
	return _make("Expand", src, _poly_str([-b * b, 0, a * a]), "expanded", ["x"],
		"(a + b)(a − b) = a² − b²: the middle terms cancel.")


func _diff_squares(rng: RandomNumberGenerator) -> Dictionary:
	var k := rng.randi_range(1, 4)
	var a := rng.randi_range(1, 9)
	while _gcd(k, a) != 1:
		a = rng.randi_range(1, 9)
	var hint := "Difference of two squares: a² − b² = (a − b)(a + b)."
	if rng.randf() < 0.7:
		return _make("Factorize", _poly_str([-a * a, 0, k * k]),
			"(%s)(%s)" % [_lin(k, -a), _lin(k, a)], "factored", ["x"], hint)
	# Reversed order, e.g. 25 − 4x² = (5 − 2x)(5 + 2x).
	var kx := ("" if k == 1 else str(k)) + "x"
	return _make("Factorize", "%d - %s" % [a * a, _poly_str([0, 0, k * k])],
		"(%d - %s)(%d + %s)" % [a, kx, a, kx], "factored", ["x"], hint)


func _x_common_factor(rng: RandomNumberGenerator) -> Dictionary:
	var g := rng.randi_range(1, 5)
	var a := rng.randi_range(1, 6)
	var b := _nz(rng, -9, 9)
	while _gcd(a, b) != 1:
		b = _nz(rng, -9, 9)
	var gx := ("" if g == 1 else str(g)) + "x"
	return _make("Factorize", _poly_str([0, g * b, g * a]), "%s(%s)" % [gx, _lin(a, b)], "factored", ["x"],
		"Every term contains x: take out x AND the largest common number, e.g. 4x² + 6x = 2x(2x + 3).")


func _powers_var(rng: RandomNumberGenerator) -> Dictionary:
	var hint := "x^m · x^n = x^(m+n),  x^m ÷ x^n = x^(m−n),  (x^m)^n = x^(m·n),  (kx)^n = kⁿ·xⁿ."
	match rng.randi_range(0, 2):
		0:
			var a := rng.randi_range(2, 7)
			var b := rng.randi_range(2, 6)
			var c := rng.randi_range(1, a + b - 2)
			return _make("Simplify", "x^%d * x^%d ÷ x^%d" % [a, b, c], "x^%d" % (a + b - c), "monomial", ["x"], hint)
		1:
			var a := rng.randi_range(2, 5)
			var b := rng.randi_range(2, 4)
			return _make("Simplify", "(x^%d)^%d" % [a, b], "x^%d" % (a * b), "monomial", ["x"], hint)
	var k := rng.randi_range(2, 3)
	var e := rng.randi_range(2, 4)
	var p := rng.randi_range(2, 3)
	return _make("Simplify", "(%dx^%d)^%d" % [k, e, p], "%dx^%d" % [_ipow(k, p), e * p], "monomial", ["x"], hint)


func _sqrt_simplify(rng: RandomNumberGenerator) -> Dictionary:
	var m: int = SQUARE_FREE[rng.randi() % 5]  # 2, 3, 5, 6, 7
	var k := rng.randi_range(2, 6)
	return _make("Simplify", "sqrt(%d)" % (k * k * m), "%dsqrt(%d)" % [k, m], "radical", [],
		"Split out the largest perfect square: √(a²·b) = a√b, e.g. √12 = √(4·3) = 2√3.")


func _fractions(rng: RandomNumberGenerator) -> Dictionary:
	while true:
		var a := _nz(rng, -9, 9)
		var b := rng.randi_range(2, 9)
		var c := rng.randi_range(1, 9)
		var d := rng.randi_range(2, 9)
		var kind := rng.randi_range(0, 3)
		var num := 0
		var den := 1
		var src := ""
		var hint := ""
		match kind:
			0:
				num = a * d + c * b
				den = b * d
				src = "%d/%d + %d/%d" % [a, b, c, d]
				hint = "Put both fractions over a common denominator, add the numerators, then reduce."
			1:
				num = a * d - c * b
				den = b * d
				src = "%d/%d - %d/%d" % [a, b, c, d]
				hint = "Put both fractions over a common denominator, subtract the numerators, then reduce."
			2:
				num = a * c
				den = b * d
				src = "(%d/%d) * (%d/%d)" % [a, b, c, d]
				hint = "Multiply tops together and bottoms together, then reduce."
			_:
				num = a * d
				den = b * c
				src = "(%d/%d) ÷ (%d/%d)" % [a, b, c, d]
				hint = "Dividing by a fraction = multiplying by its reciprocal: (a/b) ÷ (c/d) = (a/b) × (d/c)."
		if num != 0:  # re-roll a zero result (too easy / looks like a bug)
			return _make("Compute", src, _frac(num, den), "number", [], hint)
	return {}


func _negative_powers(rng: RandomNumberGenerator) -> Dictionary:
	var hint := "A negative exponent means reciprocal: a⁻ⁿ = 1/aⁿ, and (a/b)⁻ⁿ = (b/a)ⁿ."
	if rng.randf() < 0.5:
		var a := rng.randi_range(2, 5)
		var n := rng.randi_range(1, 3 if a <= 3 else 2)
		return _make("Compute", "%d^-%d" % [a, n], _frac(1, _ipow(a, n)), "number", [], hint)
	var p := rng.randi_range(1, 4)
	var q := rng.randi_range(2, 5)
	while _gcd(p, q) != 1 or p == q:
		p = rng.randi_range(1, 4)
		q = rng.randi_range(2, 5)
	var e := rng.randi_range(1, 2)
	return _make("Compute", "(%d/%d)^-%d" % [p, q, e], _frac(_ipow(q, e), _ipow(p, e)), "number", [], hint)


# =================================================================== TIER 3

func _trinomial(rng: RandomNumberGenerator) -> Dictionary:
	var p := _nz(rng, -7, 7)
	var a := 1
	if rng.randf() < 0.35:
		a = rng.randi_range(2, 3)  # (ax + p)(x + q), gcd(a, p) = 1 keeps it primitive
		while _gcd(a, p) != 1:
			p = _nz(rng, -7, 7)
	var q := _nz(rng, -7, 7)
	while q == p or q == -p:  # not a perfect square / difference of squares
		q = _nz(rng, -7, 7)
	var hint := "Find two numbers whose product is the constant term and whose sum is the x-coefficient: x² + (p+q)x + pq = (x + p)(x + q)."
	if a > 1:
		hint = "Try the shape (ax + p)(x + q): a·q + p must give the middle coefficient and p·q the constant."
	return _make("Factorize", _poly_str(_pmul([p, a], [q, 1])), "(%s)(%s)" % [_lin(a, p), _lin(1, q)],
		"factored", ["x"], hint)


func _perfect_square(rng: RandomNumberGenerator) -> Dictionary:
	var k := rng.randi_range(1, 3)
	var a := _nz(rng, -7, 7)
	while _gcd(k, a) != 1:
		a = _nz(rng, -7, 7)
	return _make("Factorize", _poly_str([a * a, 2 * k * a, k * k]), "(%s)^2" % _lin(k, a), "factored", ["x"],
		"Spot the identity a² ± 2ab + b² = (a ± b)²: are the first and last terms perfect squares?")


func _expand_simplify(rng: RandomNumberGenerator) -> Dictionary:
	var hint := "Expand each product first. A minus in front of a bracket changes the sign of EVERY term inside."
	while true:
		var src := ""
		var coefs: Array = []
		match rng.randi_range(0, 2):
			0:
				var a := _nz(rng, -6, 6)
				var b := rng.randi_range(1, 6)
				src = "(%s)^2 - (%s)(%s)" % [_lin(1, a), _lin(1, b), _lin(1, -b)]
				coefs = _padd(_pmul([a, 1], [a, 1]), _pscale(_pmul([b, 1], [-b, 1]), -1))
			1:
				var a := _nz(rng, -6, 6)
				var b := _nz(rng, -6, 6)
				var c := _nz(rng, -6, 6)
				src = "(%s)(%s) - x(%s)" % [_lin(1, a), _lin(1, b), _lin(1, c)]
				coefs = _padd(_pmul([a, 1], [b, 1]), _pscale(_pmul([0, 1], [c, 1]), -1))
			_:
				var k := rng.randi_range(2, 4)
				var a := _nz(rng, -5, 5)
				var b := _nz(rng, -5, 5)
				src = "%dx(%s) - (%s)^2" % [k, _lin(1, a), _lin(1, b)]
				coefs = _padd(_pmul([0, k], [a, 1]), _pscale(_pmul([b, 1], [b, 1]), -1))
		var ans := _poly_str(coefs)
		if ans != "0" and coefs.size() > 1 and _poly_degree(coefs) >= 1:
			return _make("Expand & simplify", src, ans, "expanded", ["x"], hint)
	return {}


func _radicals(rng: RandomNumberGenerator) -> Dictionary:
	var m: int = SQUARE_FREE[rng.randi() % 5]
	match rng.randi_range(0, 2):
		0:
			var a := rng.randi_range(1, 5)
			var b := rng.randi_range(1, 5)
			while b == a:
				b = rng.randi_range(1, 5)
			var plus := rng.randf() < 0.6
			var src := "sqrt(%d) %s sqrt(%d)" % [a * a * m, "+" if plus else "-", b * b * m]
			return _make("Simplify", src, _coef_sqrt(a + b if plus else a - b, m), "radical", [],
				"Simplify each root first (√(a²b) = a√b), then add like roots: 2√3 + 3√3 = 5√3.")
		1:
			var s1 := rng.randi_range(1, 3)
			var s2 := rng.randi_range(s1 + 1, 4)
			return _make("Compute", "sqrt(%d) * sqrt(%d)" % [m * s1 * s1, m * s2 * s2], str(m * s1 * s2), "radical", [],
				"√a × √b = √(a·b). Then look for a perfect square.")
	var a := rng.randi_range(1, 12)
	var g := _gcd(a, m)
	var num := a / g
	var den := m / g
	var ans := ""
	if den == 1:
		ans = _coef_sqrt(num, m)
	else:
		ans = "%s/%d" % [_coef_sqrt(num, m), den]
	return _make("Rationalize", "%d/sqrt(%d)" % [a, m], ans, "radical", [],
		"Multiply top and bottom by the root: a/√b = a√b / b. Then reduce the fraction.")


func _powers_multi(rng: RandomNumberGenerator) -> Dictionary:
	var hint := "Work letter by letter: add exponents when multiplying, subtract when dividing, multiply them for a power of a power."
	match rng.randi_range(0, 2):
		0:
			var k := rng.randi_range(2, 3)
			var m := rng.randi_range(1, 3)
			var n := rng.randi_range(1, 3)
			var p := rng.randi_range(2, 3)
			return _make("Simplify", "(%s)^%d" % [_mono(k, m, n), p], _mono(_ipow(k, p), m * p, n * p),
				"monomial", ["a", "b"], hint)
		1:
			var m := rng.randi_range(2, 4)
			var n := rng.randi_range(1, 3)
			var p := rng.randi_range(2, 3)
			var r := rng.randi_range(1, m * p - 1)
			var s := rng.randi_range(1, maxi(1, n * p - 1))
			return _make("Simplify", "(%s)^%d ÷ (%s)" % [_mono(1, m, n), p, _mono(1, r, s)],
				_mono(1, m * p - r, n * p - s), "monomial", ["a", "b"], hint)
	var a := rng.randi_range(2, 5)
	var b := rng.randi_range(a + 2, a + 6)
	return _make("Simplify", "x^-%d * x^%d" % [a, b], "x^%d" % (b - a), "monomial", ["x"],
		"x^m · x^n = x^(m+n) works with negative exponents too: x⁻³ · x⁵ = x².")


func _sign_power_mix(rng: RandomNumberGenerator) -> Dictionary:
	var src := ""
	var total := 0
	for i in 3:
		var part := ""
		var val := 0
		match rng.randi_range(0, 4):
			0:
				var a := rng.randi_range(1, 3)
				part = "(-%d)^3" % a
				val = -a * a * a
			1:
				var a := rng.randi_range(2, 5)
				part = "-%d^2" % a
				val = -a * a
			2:
				var a := rng.randi_range(2, 5)
				part = "(-%d)^2" % a
				val = a * a
			3:
				var a := rng.randi_range(1, 3)
				part = "-(-%d)^3" % a
				val = a * a * a
			_:
				var n := rng.randi_range(2, 9)
				part = "(-1)^%d" % n
				val = _ipow(-1, n)
		if i == 0:
			src = part
			total = val
		else:
			var plus := rng.randf() < 0.5
			# A part starting with "−" gets brackets after an operator: "5 − (−2²)".
			src += (" + " if plus else " - ") + ("(%s)" % part if part.begins_with("-") else part)
			total += val if plus else -val
	return _make("Compute", src, str(total), "number", [],
		"Powers before signs: (−a)ⁿ is positive for even n and negative for odd n, while −aⁿ = −(aⁿ).")


# ================================================================== helpers

func _make(task: String, source: String, answer: String, form: String, vars: Array, hint: String) -> Dictionary:
	return {"task": task, "source": source, "answer": answer, "form": form, "vars": vars, "hint": hint}


static func _nz(rng: RandomNumberGenerator, a: int, b: int) -> int:
	var v := 0
	while v == 0:
		v = rng.randi_range(a, b)
	return v


static func _gcd(a: int, b: int) -> int:
	a = absi(a)
	b = absi(b)
	while b != 0:
		var t := a % b
		a = b
		b = t
	return a


static func _ipow(b: int, e: int) -> int:
	var r := 1
	for i in e:
		r *= b
	return r


static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


# Negative numbers in brackets after an operator: "5 − (−3)".
static func _paren(v: int) -> String:
	return "(%d)" % v if v < 0 else str(v)


# Reduced fraction text, sign on the numerator ("-3/4", or "5" if whole).
static func _frac(n: int, d: int) -> String:
	if d < 0:
		n = -n
		d = -d
	var g := _gcd(n, d)
	if g > 1:
		n /= g
		d /= g
	return str(n) if d == 1 else "%d/%d" % [n, d]


static func _coef_sqrt(c: int, m: int) -> String:
	if c == 1:
		return "sqrt(%d)" % m
	if c == -1:
		return "-sqrt(%d)" % m
	return "%dsqrt(%d)" % [c, m]


# k·a^m·b^n in machine syntax, exponent 1 omitted: "2a^2b^3", "ab^2".
static func _mono(k: int, m: int, n: int) -> String:
	var s := "" if k == 1 else str(k)
	s += "a" if m == 1 else "a^%d" % m
	s += "b" if n == 1 else "b^%d" % n
	return s


# One signed term of a sum, e.g. [−3, 1] -> "-3x" (first) / " - 3x" (later).
static func _term_str(c: int, deg: int, first: bool) -> String:
	var mag := absi(c)
	var body := ""
	if deg == 0:
		body = str(mag)
	else:
		body = ("" if mag == 1 else str(mag)) + ("x" if deg == 1 else "x^%d" % deg)
	if first:
		return ("-" if c < 0 else "") + body
	return (" - " if c < 0 else " + ") + body


static func _join_terms(terms: Array) -> String:
	var s := ""
	for i in terms.size():
		s += _term_str(terms[i][0], terms[i][1], i == 0)
	return s


# Integer polynomial helpers: Array index = degree, e.g. [−12, 5, 2] = 2x² + 5x − 12.
static func _poly_str(c: Array) -> String:
	var terms := []
	for deg in range(c.size() - 1, -1, -1):
		if c[deg] != 0:
			terms.append([c[deg], deg])
	return "0" if terms.is_empty() else _join_terms(terms)


static func _lin(a: int, b: int) -> String:
	return _poly_str([b, a])


static func _pmul(a: Array, b: Array) -> Array:
	var r := []
	r.resize(a.size() + b.size() - 1)
	r.fill(0)
	for i in a.size():
		for j in b.size():
			r[i + j] += a[i] * b[j]
	return r


static func _padd(a: Array, b: Array) -> Array:
	var r := []
	r.resize(maxi(a.size(), b.size()))
	r.fill(0)
	for i in a.size():
		r[i] += a[i]
	for i in b.size():
		r[i] += b[i]
	return r


static func _pscale(a: Array, k: int) -> Array:
	var r := []
	for v in a:
		r.append(v * k)
	return r


static func _poly_degree(c: Array) -> int:
	for deg in range(c.size() - 1, -1, -1):
		if c[deg] != 0:
			return deg
	return 0
