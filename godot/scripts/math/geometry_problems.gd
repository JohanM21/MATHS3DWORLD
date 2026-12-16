extends RefCounted

func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary:
	var n := rng.randi_range(2, 6)
	var task := "Cube volume"
	var prompt := "a = %d" % n
	var value := n*n*n
	var hint := "The side length is a. Multiply length by width by height."
	if tier == 1 and rng.randf() < 0.5:
		task = "Cube surface area"
		value = 6*n*n
		hint = "Each of the six square faces has side length a."
	elif tier == 2:
		task = "Vertices of n-cube"
		prompt = "n = %d" % n
		value = 1 << n
		hint = "Each new dimension doubles the vertices. A segment has two."
	elif tier >= 3:
		if rng.randf() < 0.5:
			task = "Edges of n-cube"
			prompt = "n = %d" % n
			value = n * (1 << (n-1))
			hint = "Each of the 2^n vertices meets n edges. Each edge has two ends."
		else:
			task = "Euler characteristic"
			prompt = "g = %d" % n
			value = 2-2*n
			hint = "For a closed connected orientable surface, start at 2 for a sphere and subtract 2 per handle. The genus g counts handles."
	return {"task":task, "prompt":prompt, "source":str(value), "answer":str(value),
		"form":"number", "vars":[], "hint":hint, "tier":tier}
