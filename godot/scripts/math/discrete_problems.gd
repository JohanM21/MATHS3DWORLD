extends RefCounted
## Problem generator for the fourth region, "Discrete mathematics" (the buried
## temple under the Analysis sea, scenes/regions/discrete/Discrete.tscn):
## counting, factorials, binomials, divisibility and modular arithmetic,
## graphs, recurrences. Same interface as arithmetic_problems.gd /
## algebra_problems.gd / analysis_problems.gd (`generate(rng, tier)`); the
## temple's MathArea (math_area.gd `generator_script`) plugs it in.
##
## Every answer is a whole number, form "number" (so typing the question back,
## e.g. "binom(9)(4)", is refused: right value, but not a number). The words
## go in `task` (the card's title); `prompt` holds only machine syntax the
## parser reads ("7!", "binom(9)(4)", "n = 8", "|A| = 5", "x + y + z = 10",
## "x = 3a + 2, x = 5b + 3"...), because it is drawn as maths (MathBox.from_prompt).
## Constants are picked first and the answer computed from them: always exact.

const A := preload("res://scripts/math/arithmetic_problems.gd")  # shared static helpers

const TEMPLATES := {
	1: ["_factorial", "_handshakes", "_subsets", "_remainder", "_sum_first", "_gcd", "_pigeonhole",
		"_degree_sum"],
	2: ["_binom", "_podium", "_mod_power", "_divisible_or", "_complete_graph", "_lcm", "_sum_binom"],
	3: ["_derangements", "_catalan", "_cayley", "_totient", "_crt", "_stars_bars", "_fib_strings",
		"_euler_planar"],
}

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

# n! = 1·2·…·n
func _factorial(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 7)
	return _num("Compute", "%d!" % n, _fact(n),
		"n! is the product 1 × 2 × … × n (the number of ways to order n objects).")


# each pair once: C(n, 2) = n(n − 1)/2
func _handshakes(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 12)
	return _num("Handshakes: each pair of n people shakes hands once", "n = %d" % n, str(n * (n - 1) / 2),
		"Each of the n people shakes n − 1 hands, but that counts every handshake twice.")


# 2^n subsets
func _subsets(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(3, 8)
	return _num("How many subsets does the set A have?", "|A| = %d" % n, str(1 << n),
		"Each element is either in the subset or not: 2 choices per element (the empty set counts).")


func _remainder(rng: RandomNumberGenerator) -> Dictionary:
	var m := rng.randi_range(3, 9)
	var a := rng.randi_range(25, 200)
	return _num("Remainder of the division by %d" % m, str(a), str(a % m),
		"Find the biggest multiple of %d that is ≤ %d; the remainder is what is left over." % [m, a])


# Gauss: 1 + 2 + … + n = n(n + 1)/2
func _sum_first(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(10, 40)
	return _num("Compute the sum", "sum_(k=1)^(%d)(k)" % n, str(n * (n + 1) / 2),
		"Pair the first and last terms: (1 + n), (2 + (n − 1)), … all equal n + 1.")


func _gcd(rng: RandomNumberGenerator) -> Dictionary:
	var g := rng.randi_range(2, 12)
	var a := rng.randi_range(2, 12)
	var b := rng.randi_range(2, 12)
	while A._gcd(a, b) != 1 or a == b:
		b = rng.randi_range(2, 12)
	return _num("Greatest common divisor of the two numbers", "%d, %d" % [g * a, g * b], str(g),
		"List the divisors of the smaller number, or use Euclid: gcd(a, b) = gcd(b, a mod b).")


# pigeonhole: c colours -> c + 1 socks guarantee a pair
func _pigeonhole(rng: RandomNumberGenerator) -> Dictionary:
	var c := rng.randi_range(2, 9)
	return _num("Socks of c colours, drawn in the dark: fewest draws to be sure of a pair", "c = %d" % c,
		str(c + 1), "Pigeonhole: with one sock of each colour you still have no pair; the next one makes it.")


# handshake lemma: the degrees add up to 2E
func _degree_sum(rng: RandomNumberGenerator) -> Dictionary:
	var e := rng.randi_range(5, 30)
	return _num("Sum of all vertex degrees of a graph with E edges", "E = %d" % e, str(2 * e),
		"Every edge has two ends, and each end adds 1 to the degree of a vertex.")


# =================================================================== TIER 2

func _binom(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(6, 12)
	var k := rng.randi_range(2, n - 2)
	return _num("Compute", "binom(%d)(%d)" % [n, k], str(_choose(n, k)),
		"C(n, k) = n! / (k!(n − k)!): the number of k-element subsets of an n-element set.")


# ordered podium: n(n − 1)(n − 2)
func _podium(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(5, 12)
	return _num("Podiums (gold, silver, bronze) possible with n runners", "n = %d" % n,
		str(n * (n - 1) * (n - 2)),
		"n choices for gold, then n − 1 for silver, then n − 2 for bronze: the order matters.")


# a^e mod m by repeated squaring (computed exactly here)
func _mod_power(rng: RandomNumberGenerator) -> Dictionary:
	var m: int = [5, 7, 9, 11, 13][rng.randi() % 5]
	var a := rng.randi_range(2, 9)
	while a % m == 0:
		a = rng.randi_range(2, 9)
	var e := rng.randi_range(10, 40)
	var r := 1
	for i in e:
		r = (r * a) % m
	return _num("Remainder of the division by %d" % m, "%d^(%d)" % [a, e], str(r),
		"Work modulo %d: compute the first powers of %d mod %d until they repeat, then use the cycle." % [m, a, m])


# inclusion–exclusion: |A ∪ B| = |A| + |B| − |A ∩ B|
func _divisible_or(rng: RandomNumberGenerator) -> Dictionary:
	var pair: Array = [[2, 3], [3, 5], [2, 5], [3, 7], [4, 5], [2, 7]][rng.randi() % 6]
	var n: int = [60, 100, 120, 150, 200, 210][rng.randi() % 6]
	var a: int = pair[0]
	var b: int = pair[1]
	return _num("How many of 1, 2, …, N are divisible by %d or %d?" % [a, b], "N = %d" % n,
		str(n / a + n / b - n / (a * b)),
		"Inclusion–exclusion: multiples of %d + multiples of %d − multiples of both (of %d)." % [a, b, a * b])


func _complete_graph(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(8, 20)
	return _num("Number of edges of the complete graph", "K_(%d)" % n, str(n * (n - 1) / 2),
		"Every pair of the n vertices is joined by exactly one edge: C(n, 2).")


func _lcm(rng: RandomNumberGenerator) -> Dictionary:
	var a := rng.randi_range(4, 18)
	var b := rng.randi_range(4, 18)
	while b == a:
		b = rng.randi_range(4, 18)
	return _num("Least common multiple of the two numbers", "%d, %d" % [a, b], str(a * b / A._gcd(a, b)),
		"lcm(a, b) = a × b / gcd(a, b).")


# Σ C(n, k) = 2^n
func _sum_binom(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 10)
	return _num("Compute the sum", "sum_(k=0)^(%d)(binom(%d)(k))" % [n, n], str(1 << n),
		"Count all subsets of an n-element set by their size k.")


# =================================================================== TIER 3

const DERANGEMENTS := [1, 0, 1, 2, 9, 44, 265, 1854, 14833]


func _derangements(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 7)
	return _num("Derangements: n hats handed back so that nobody gets their own", "n = %d" % n,
		str(DERANGEMENTS[n]),
		"Inclusion–exclusion gives D(n) = n! (1 − 1/1! + 1/2! − … ), or use D(n) = (n − 1)(D(n−1) + D(n−2)).")


func _catalan(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 8)
	return _num("Compute (a Catalan number)", "binom(%d)(%d)/%d" % [2 * n, n, n + 1],
		str(_choose(2 * n, n) / (n + 1)),
		"Compute the binomial coefficient first, then divide: the result is always a whole number.")


# Cayley: n^(n − 2) labelled trees
func _cayley(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(4, 7)
	return _num("Labelled trees on n vertices (Cayley's formula)", "n = %d" % n, str(A._ipow(n, n - 2)),
		"Cayley: there are n^(n − 2) trees on n labelled vertices.")


func _totient(rng: RandomNumberGenerator) -> Dictionary:
	var n: int = [12, 18, 20, 24, 28, 30, 36, 40, 42, 45, 48, 60, 72, 84, 90, 100][rng.randi() % 16]
	var phi := 0
	for k in range(1, n + 1):
		if A._gcd(k, n) == 1:
			phi += 1
	return _num("Euler's totient φ(n): numbers from 1 to n coprime to n", "n = %d" % n, str(phi),
		"φ(n) = n × Π (1 − 1/p) over the distinct primes p dividing n.")


# Chinese remainder theorem: smallest positive solution
func _crt(rng: RandomNumberGenerator) -> Dictionary:
	var sets: Array = [[3, 5], [3, 7], [4, 5], [5, 7], [4, 7], [3, 4, 5], [3, 5, 7]]
	var mods: Array = sets[rng.randi() % sets.size()]
	var big := 1
	for m in mods:
		big *= m
	var x := rng.randi_range(1, big - 1)
	var parts := PackedStringArray()
	var letters := ["a", "b", "c"]
	for i in mods.size():
		parts.append("x = %d%s + %d" % [mods[i], letters[i], x % int(mods[i])])
	return _num("Smallest positive x (a, b, c are whole numbers)", ", ".join(parts), str(x),
		"Chinese remainder theorem: list the numbers with the first remainder, keep the first that fits the others.")


# stars and bars: C(n + k − 1, k − 1)
func _stars_bars(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(5, 12)
	var four := rng.randf() < 0.4
	var eq := ("a + b + c + d = %d" if four else "x + y + z = %d") % n
	var k := 4 if four else 3
	return _num("Solutions in whole numbers ≥ 0", eq, str(_choose(n + k - 1, k - 1)),
		"Stars and bars: arrange n stars and %d bars in a row, C(n + %d, %d)." % [k - 1, k - 1, k - 1])


# no two consecutive 1s: a(n) = a(n−1) + a(n−2), a(1) = 2, a(2) = 3
func _fib_strings(rng: RandomNumberGenerator) -> Dictionary:
	var n := rng.randi_range(5, 12)
	var a := 2
	var b := 3
	for i in n - 2:
		var t := a + b
		a = b
		b = t
	return _num("Binary strings of length n with no two 1s in a row", "n = %d" % n, str(b),
		"Split on the first symbol: 0 then any good string of length n − 1, or 10 then one of length n − 2.")


# Euler: V − E + F = 2
func _euler_planar(rng: RandomNumberGenerator) -> Dictionary:
	var v := rng.randi_range(6, 12)
	var e := rng.randi_range(v, 3 * v - 6)
	return _num("Faces of a connected planar graph (the outer face counts)", "V = %d, E = %d" % [v, e],
		str(e - v + 2), "Euler's formula for connected plane graphs: V − E + F = 2.")


# =================================================================== helpers

func _num(task: String, prompt: String, value: String, hint: String) -> Dictionary:
	return {"task": task, "prompt": prompt, "source": value, "answer": value,
		"form": "number", "vars": [], "hint": hint}


static func _fact(n: int) -> String:
	var r := 1
	for k in range(2, n + 1):
		r *= k
	return str(r)


static func _choose(n: int, k: int) -> int:
	var r := 1
	for i in k:
		r = r * (n - i) / (i + 1)  # exact at every step (product of i+1 consecutive / (i+1)!)
	return r
