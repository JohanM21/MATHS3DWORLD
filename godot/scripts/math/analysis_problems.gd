extends RefCounted
## Problem generator for the third region, "Analysis" (the black sea past the
## Algebra temple): derivatives, limits, integrals. Same interface as
## arithmetic_problems.gd / algebra_problems.gd (`generate(rng, tier)`); the
## sea's MathArea (math_area.gd `generator_script`) plugs it in.
##
## Like algebra, the question goes in `prompt` (machine syntax: lim_(x->a)(…),
## int_(a)^(b)(…)dx, shown in 2D on the card / box) and `source` holds the
## expected answer:
##   * limits / integrals: an exact number, form "number" (so typing the
##     question back is refused: it has the right value but isn't a number);
##   * derivatives: the derivative as an expression in x, checked by value at
##     sample points (vars ["x"]) — polynomials must be expanded, the rest may
##     be written any way. `e` is Euler's number (math_expr.gd).
## Every template picks its constants first and builds the answer from them,
## so answers are always exact.

const A := preload("res://scripts/math/arithmetic_problems.gd")  # shared static helpers
const MathExpr := preload("res://scripts/math/math_expr.gd")

const TEMPLATES := {
	1: ["_deriv_poly", "_limit_plug", "_integral_line"],
	2: ["_limit_hole", "_deriv_trig", "_deriv_power", "_integral_quad"],
	3: ["_deriv_product", "_deriv_chain", "_limit_classic", "_integral_trick"],
}
const DERIV_HINT := "  Type f′(x) as an expression in x."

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

# d/dx (a x^n + b x^m + c): power rule term by term.
func _deriv_poly(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(2, 5)
	var m := rng.randi_range(1, n - 1)
	var c := [0, 0, 0, 0, 0, 0]
	c[n] = A._nz(rng, -6, 6)
	c[m] = A._nz(rng, -9, 9)
	c[0] = A._nz(rng, -9, 9)
	var d := []
	for k in range(1, c.size()):
		d.append(c[k] * k)
	return _deriv(A._poly_str(c), A._poly_str(d), "expanded",
		"Power rule: (xⁿ)′ = n·xⁿ⁻¹, constants vanish, and each term is differentiated separately.")


# lim_(x->a) of a polynomial: it's continuous, so just substitute.
func _limit_plug(rng: RandomNumberGenerator) -> Dictionary:
	var a := A._nz(rng, -4, 4)
	var c := [A._nz(rng, -9, 9), A._nz(rng, -6, 6), A._nz(rng, -3, 3)]
	var value: int = c[2] * a * a + c[1] * a + c[0]
	return _num("Compute the limit", "lim_(x->%d)(%s)" % [a, A._poly_str(c)], str(value),
		"A polynomial is continuous: the limit is simply its value at x = %d." % a)


# int_(0)^(b) (k x + c) dx = k b²/2 + c b.
func _integral_line(rng: RandomNumberGenerator) -> Dictionary:
	var b := rng.randi_range(1, 5)
	var k := A._nz(rng, -6, 6)
	var c := A._nz(rng, -6, 6)
	return _num("Compute the integral", "int_(0)^(%d)(%s)dx" % [b, A._lin(k, c)],
		A._frac(k * b * b + 2 * c * b, 2),
		"An antiderivative of kx + c is kx²/2 + cx; evaluate it at the top bound minus at 0.")


# =================================================================== TIER 2

# lim_(x->a) (x² + (b − a)x − ab)/(x − a) = lim (x − a)(x + b)/(x − a) = a + b.
func _limit_hole(rng: RandomNumberGenerator) -> Dictionary:
	var a := A._nz(rng, -5, 5)
	var b := A._nz(rng, -6, 6)
	while b == -a:
		b = A._nz(rng, -6, 6)
	var num := A._poly_str([-a * b, b - a, 1])
	return _num("Compute the limit", "lim_(x->%d)((%s)/(%s))" % [a, num, A._lin(1, -a)], str(a + b),
		"0/0: factor the numerator — it contains (x − %d) — cancel it, then substitute." % a)


# d/dx (a sin x + b cos x) = a cos x − b sin x.
func _deriv_trig(rng: RandomNumberGenerator) -> Dictionary:
	var a := A._nz(rng, -7, 7)
	var b := A._nz(rng, -7, 7)
	return _deriv("%ssin(x) %s %scos(x)" % [_k(a), _sgn(b), _k(absi(b))],
		"%scos(x) %s %ssin(x)" % [_k(a), _sgn(-b), _k(absi(b))], "any",
		"(sin x)′ = cos x and (cos x)′ = −sin x.")


# d/dx (a x^n + b/x) = a n x^(n−1) − b/x².
func _deriv_power(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(2, 4)
	var a := A._nz(rng, -5, 5)
	var b := A._nz(rng, -8, 8)
	var f := "%s%s %s %d/x" % [_k(a), _xp(n), _sgn(b), absi(b)]
	var d := "%s%s %s %d/x^2" % [_k(a * n), _xp(n - 1), _sgn(-b), absi(b)]
	return _deriv(f, d, "any",
		"Write 1/x as x⁻¹: the power rule gives (x⁻¹)′ = −x⁻² = −1/x².")


# int_(a)^(b) (c x² + d x) dx = c(b³ − a³)/3 + d(b² − a²)/2.
func _integral_quad(rng: RandomNumberGenerator) -> Dictionary:
	var a := rng.randi_range(-2, 1)
	var b := rng.randi_range(a + 1, 3)
	var c := A._nz(rng, -4, 4)
	var d := A._nz(rng, -5, 5)
	var integrand := A._poly_str([0, d, c])
	return _num("Compute the integral", "int_(%d)^(%d)(%s)dx" % [a, b, integrand],
		A._frac(2 * c * (b * b * b - a * a * a) + 3 * d * (b * b - a * a), 6),
		"Antiderivative: c·x³/3 + d·x²/2. Then F(%d) − F(%d); a fraction is fine." % [b, a])


# =================================================================== TIER 3

# Product rule: (x^n e^x)′ = n x^(n−1) e^x + x^n e^x, or (x sin x)′ = sin x + x cos x.
func _deriv_product(rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() < 0.5:
		var n := rng.randi_range(2, 4)
		return _deriv("x^%d e^(x)" % n, "%d%s e^(x) + x^%d e^(x)" % [n, _xp(n - 1), n], "any",
			"Product rule: (uv)′ = u′v + uv′, and (eˣ)′ = eˣ.")
	var k := A._nz(rng, -4, 4)
	return _deriv("%sx sin(x)" % _k(k), "%ssin(x) %s %sx cos(x)" % [_k(k), _sgn(k), _k(absi(k))], "any",
		"Product rule: (uv)′ = u′v + uv′ with u = %sx, v = sin x." % _k(k))


# Chain rule: ((ax + b)^n)′ = n a (ax + b)^(n−1), (e^(kx²))′ = 2kx e^(kx²), (sin(kx))′ = k cos(kx).
func _deriv_chain(rng: RandomNumberGenerator) -> Dictionary:
	match rng.randi() % 3:
		0:
			var a := A._nz(rng, -4, 4)
			var b := A._nz(rng, -6, 6)
			var n := rng.randi_range(3, 5)
			var inner := A._lin(a, b)
			return _deriv("(%s)^%d" % [inner, n], "%d(%s)^%d" % [n * a, inner, n - 1], "any",
				"Chain rule: (uⁿ)′ = n·uⁿ⁻¹·u′ with u = %s." % MathExpr.display(inner))
		1:
			var k := A._nz(rng, -3, 3)
			return _deriv("e^(%sx^2)" % _k(k), "%dx e^(%sx^2)" % [2 * k, _k(k)], "any",
				"Chain rule: (eᵘ)′ = u′·eᵘ with u = %sx²." % _k(k))
	var k := rng.randi_range(2, 6) * (1 if rng.randf() < 0.6 else -1)
	return _deriv("sin(%dx)" % k, "%dcos(%dx)" % [k, k], "any",
		"Chain rule: (sin u)′ = u′·cos u with u = %dx." % k)


# Classic limits: sin(ax)/x → a, (e^(ax) − 1)/x → a, rational at ∞ → ratio of leading coefficients.
func _limit_classic(rng: RandomNumberGenerator) -> Dictionary:
	var a := A._nz(rng, -6, 6)
	match rng.randi() % 3:
		0:
			return _num("Compute the limit", "lim_(x->0)(sin(%dx)/x)" % a, str(a),
				"Use sin(u)/u → 1 as u → 0, with u = %dx: multiply and divide by %d." % [a, a])
		1:
			return _num("Compute the limit", "lim_(x->0)((e^(%dx) - 1)/x)" % a, str(a),
				"(eᵘ − 1)/u → 1 as u → 0 (it is the derivative of eˣ at 0), with u = %dx." % a)
	var c := A._nz(rng, -5, 5)
	var num := A._poly_str([A._nz(rng, -9, 9), A._nz(rng, -5, 5), a])
	var den := A._poly_str([A._nz(rng, -9, 9), 0, c])
	return _num("Compute the limit", "lim_(x->inf)((%s)/(%s))" % [num, den], A._frac(a, c),
		"Divide top and bottom by x²: every other term goes to 0 as x → ∞.")


# Integrals with a trick: odd part cancels on [−b, b]; ∫ sin over [0, π]; ∫ cos over [0, π/2].
func _integral_trick(rng: RandomNumberGenerator) -> Dictionary:
	var a := A._nz(rng, -6, 6)
	match rng.randi() % 3:
		0:
			var b := rng.randi_range(1, 4)
			var k := A._nz(rng, -5, 5)
			var integrand := "%sx^3 %s %d" % [_k(k), _sgn(a), absi(a)]
			return _num("Compute the integral", "int_(-%d)^(%d)(%s)dx" % [b, b, integrand], str(2 * b * a),
				"On a symmetric interval the odd part (x³) integrates to 0: only the constant is left.")
		1:
			return _num("Compute the integral", "int_(0)^(pi)(%ssin(x))dx" % _k(a), str(2 * a),
				"An antiderivative of sin x is −cos x; cos π = −1 and cos 0 = 1.")
	return _num("Compute the integral", "int_(0)^(pi/2)(%scos(x))dx" % _k(a), str(a),
		"An antiderivative of cos x is sin x; sin(π/2) = 1 and sin 0 = 0.")


# ================================================================= HELPERS

# Coefficient in front of a letter/function: 1 -> "", -1 -> "-", else the number.
static func _k(v: int) -> String:
	return "" if v == 1 else ("-" if v == -1 else str(v))


# x to a power, exponent 1 omitted: "x", "x^3".
static func _xp(n: int) -> String:
	return "x" if n == 1 else "x^%d" % n


# " + " / " - " joining a following term whose magnitude is written separately.
static func _sgn(v: int) -> String:
	return "-" if v < 0 else "+"


# A derivative to find: f in `prompt`, f′ in `source` (checked by value in x).
func _deriv(f: String, df: String, form: String, hint: String) -> Dictionary:
	return {"task": "Differentiate", "prompt": f, "source": df, "answer": df,
		"form": form, "vars": ["x"], "hint": hint + DERIV_HINT}


# A limit / integral with an exact number as the answer.
func _num(task: String, prompt: String, value: String, hint: String) -> Dictionary:
	return {"task": task, "prompt": prompt, "source": value, "answer": value,
		"form": "number", "vars": [], "hint": hint}
