extends RefCounted

const Arithmetic := preload("res://scripts/math/arithmetic_problems.gd")

func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary:
	# All draws are uniform. Keep the exact fraction for the usual answer checker.
	var red := rng.randi_range(2, 7)
	var blue := rng.randi_range(2, 7)
	var n := red+blue
	var task := "Bag of r red and b blue balls. Probability of red?"
	var hint := "Divide the number of red balls by the total."
	var top := red
	var bottom := n
	var variant := rng.randi_range(0, 1)
	if tier == 1 and variant == 1:
		task = "Bag of r red and b blue balls. Probability of blue?"
		top = blue
		hint = "Divide the number of blue balls by the total."
	elif tier == 2:
		bottom = n*n
		if variant == 0:
			task = "r red, b blue. Two draws with replacement. Both red?"
			top = red*red
			hint = "The bag resets after each draw. Square the chance of red."
		else:
			task = "r red, b blue. Two draws with replacement. At least one blue?"
			top = bottom-red*red
			hint = "Subtract the probability of two reds from one."
	elif tier == 3:
		bottom = n*(n-1)
		if variant == 0:
			task = "r red, b blue. Two draws without replacement. Different colours?"
			top = 2*red*blue
			hint = "Count red then blue and blue then red. The second draw has one fewer ball."
		else:
			task = "r red, b blue. Two draws without replacement. Same colour?"
			top = red*(red-1)+blue*(blue-1)
			hint = "Add the chances of two reds and two blues. Remove the first ball before the second draw."
	var factor := Arithmetic._gcd(top,bottom)
	var answer := "%d/%d" % [top/factor,bottom/factor]
	return {"task":task, "prompt":"r = %d, b = %d" % [red,blue], "source":answer,
		"answer":answer, "form":"number", "vars":[], "hint":hint, "tier":tier}
