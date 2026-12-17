extends "res://scripts/math/algebra_problems.gd"

func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary:
	# Advance the templates while keeping the card colour and XP in sync.
	if tier < 3:
		var problem := super.generate(rng, tier + 1)
		problem.tier = tier
		return problem
	# Choose the solution first. Distinct slopes guarantee a unique answer.
	var x := A._nz(rng, -9, 9)
	var a := rng.randi_range(3, 8)
	var b := rng.randi_range(2, a - 1)
	var c := rng.randi_range(1, 8)
	var d := rng.randi_range(1, 8)
	var k := a * (x + c) - b * (x - d)
	var rhs := "%d(x - %d)" % [b,d]
	if k != 0:
		rhs += (" + " if k > 0 else " - ") + str(abs(k))
	var result := _eq("%d(x + %d) = %s" % [a,c,rhs], str(x),
		"Expand both brackets, then collect the x terms on the left.")
	result.tier = tier
	return result
