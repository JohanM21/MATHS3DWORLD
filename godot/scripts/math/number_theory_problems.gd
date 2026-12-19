extends "res://scripts/math/discrete_problems.gd"

# Reuse the divisibility exercises without drawing graph or counting problems.
const TOPICS := [["_remainder","_gcd"],["_lcm","_divisible_or","_mod_power"],["_totient","_crt"]]

func generate(rng: RandomNumberGenerator, tier: int) -> Dictionary:
	var topics: Array = TOPICS[tier-1]
	var problem: Dictionary = call(topics[rng.randi_range(0,topics.size()-1)],rng)
	problem.tier = tier
	return problem
