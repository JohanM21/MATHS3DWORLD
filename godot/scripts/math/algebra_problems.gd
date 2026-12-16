extends RefCounted
## Problem generator for the second region, "Algebra": solving equations.
## Same interface as arithmetic_problems.gd (`generate(rng, tier)`), so
## math_field.gd uses it unchanged — the region's RegionProfile plugs it in.
##
## Equations can't be checked by value against an expression, so each problem
## shows the equation in `prompt` (machine syntax, may contain "=" and ",")
## while `source` holds the solution value: the checker then compares the
## player's typed number to it, with form "number" (exact integer/fraction).
## Every template picks the solution first, then builds the constants from it,
## so answers are always exact.

const A := preload("res://scripts/math/arithmetic_problems.gd")  # shared static helpers

const TEMPLATES := {
	1: ["_one_step", "_two_step", "_evaluate"],
	2: ["_both_sides", "_brackets", "_fraction_eq"],
	3: ["_brackets_both", "_two_fractions", "_system"],
}
const VALUE_HINT := "  Type only the value of x (e.g. 4 or -7/2), not \"x =\"."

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

func _one_step(rng: RandomNumberGenerator) -> Dictionary:
	var x := A._nz(rng, -12, 12)
	if rng.randf() < 0.5:
		var a := A._nz(rng, -15, 15)
		return _eq("%s = %d" % [A._lin(1, a), x + a], str(x),
			"Undo the addition: subtract the same number from both sides.")
	var k := _nz_mag(rng, 2, 9)
	return _eq("%s = %d" % [A._lin(k, 0), k * x], str(x),
		"Undo the multiplication: divide both sides by the coefficient of x.")


func _two_step(rng: RandomNumberGenerator) -> Dictionary:
	var x := A._nz(rng, -10, 10)
	var a := _nz_mag(rng, 2, 9)
	var b := A._nz(rng, -20, 20)
	return _eq("%s = %d" % [A._lin(a, b), a * x + b], str(x),
		"Move the constant first (same operation on both sides), then divide by the coefficient.")


func _evaluate(rng: RandomNumberGenerator) -> Dictionary:
	var v := A._nz(rng, -5, 5)
	var c := [A._nz(rng, -9, 9), A._nz(rng, -6, 6), _nz_mag(rng, 1, 3) * (1 if rng.randf() < 0.7 else -1)]
	var value: int = c[2] * v * v + c[1] * v + c[0]
	# source = the value (no letters to sample); the polynomial is display-only.
	var p := _make("Evaluate at x = %d" % v, str(value), str(value),
		"Replace every x by (%d) in brackets, then powers first, then products, then sums." % v)
	p["prompt"] = A._poly_str(c)
	return p


# =================================================================== TIER 2

func _both_sides(rng: RandomNumberGenerator) -> Dictionary:
	var x := A._nz(rng, -10, 10)
	var a := A._nz(rng, -9, 9)
	var c := A._nz(rng, -9, 9)
	while c == a:
		c = A._nz(rng, -9, 9)
	var b := A._nz(rng, -15, 15)
	var d := a * x + b - c * x
	return _eq("%s = %s" % [A._lin(a, b), A._lin(c, d)], str(x),
		"Gather the x terms on one side and the numbers on the other, then divide.")


func _brackets(rng: RandomNumberGenerator) -> Dictionary:
	var x := A._nz(rng, -10, 10)
	var a := _nz_mag(rng, 2, 7)
	var b := A._nz(rng, -9, 9)
	return _eq("%d(%s) = %d" % [a, A._lin(1, b), a * (x + b)], str(x),
		"Either divide both sides by the factor in front, or expand the bracket first.")


func _fraction_eq(rng: RandomNumberGenerator) -> Dictionary:
	var d := rng.randi_range(2, 6)
	var k := A._nz(rng, -6, 6)
	var b := A._nz(rng, -9, 9)
	var lhs := "x/%d %s %d" % [d, "+" if b > 0 else "-", absi(b)]
	return _eq("%s = %d" % [lhs, k + b], str(d * k),
		"Isolate x/%d first, then multiply both sides by %d." % [d, d])


# =================================================================== TIER 3

func _brackets_both(rng: RandomNumberGenerator) -> Dictionary:
	# a(x + b) + e = c(x + d)  ->  (a − c)x = cd − ab − e  (answer may be a fraction)
	var a := _nz_mag(rng, 2, 7)
	var c := _nz_mag(rng, 2, 7)
	while c == a:
		c = _nz_mag(rng, 2, 7)
	var b := A._nz(rng, -8, 8)
	var d := A._nz(rng, -8, 8)
	var e := A._nz(rng, -12, 12)
	var lhs := "%d(%s) %s %d" % [a, A._lin(1, b), "+" if e > 0 else "-", absi(e)]
	var rhs := "%d(%s)" % [c, A._lin(1, d)]
	return _eq("%s = %s" % [lhs, rhs], A._frac(c * d - a * b - e, a - c),
		"Expand both sides, collect x on one side, numbers on the other. A fraction is a fine answer.")


func _two_fractions(rng: RandomNumberGenerator) -> Dictionary:
	# (x + a)/b = (x + c)/d  ->  d(x + a) = b(x + c)  ->  x = (bc − ad)/(d − b)
	var b := rng.randi_range(2, 7)
	var d := rng.randi_range(2, 7)
	while d == b:
		d = rng.randi_range(2, 7)
	var a := A._nz(rng, -9, 9)
	var c := A._nz(rng, -9, 9)
	return _eq("(%s)/%d = (%s)/%d" % [A._lin(1, a), b, A._lin(1, c), d], A._frac(b * c - a * d, d - b),
		"Cross-multiply: (x + a)/b = (x + c)/d  ⇔  d(x + a) = b(x + c).")


func _system(rng: RandomNumberGenerator) -> Dictionary:
	# x + y = s,  kx − y = t: adding the two equations eliminates y.
	var x := A._nz(rng, -6, 6)
	var y := A._nz(rng, -6, 6)
	var k := rng.randi_range(1, 4)
	var eq1 := "x + y = %d" % (x + y)
	var eq2 := "%s - y = %d" % [A._lin(k, 0), k * x - y]
	var p := _eq("%s, %s" % [eq1, eq2], str(x),
		"Add the two equations: y cancels out, leaving one equation in x.")
	p["task"] = "Solve the system: find x"
	return p


# ================================================================= HELPERS

# An equation to solve for x: shown via `prompt`, judged on the value of x.
func _eq(prompt: String, solution: String, hint: String) -> Dictionary:
	var p := _make("Solve for x", solution, solution, hint + VALUE_HINT)
	p["prompt"] = prompt
	return p


func _make(task: String, source: String, answer: String, hint: String) -> Dictionary:
	return {"task": task, "source": source, "answer": answer, "form": "number", "vars": [], "hint": hint}


# Non-zero integer with |v| in [lo, hi], random sign.
static func _nz_mag(rng: RandomNumberGenerator, lo: int, hi: int) -> int:
	return rng.randi_range(lo, hi) * (1 if rng.randf() < 0.5 else -1)
