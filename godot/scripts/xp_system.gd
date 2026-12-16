extends Node
## Player level/XP tracker. Region-agnostic: any system can call add_xp()
## (math_field.gd does, with an amount scaled to the problem's difficulty).
## Not persisted to disk: level/XP reset each run, like the solved counter.

signal xp_changed(xp: int, xp_to_next: int, level: int)
signal leveled_up(new_level: int)

## XP needed for level 1 -> 2. Each further level needs `growth` times more.
@export var base_xp_to_next := 100
@export var growth := 1.25

var level := 1
var xp := 0  # XP earned since the current level started


func xp_to_next() -> int:
	return int(round(base_xp_to_next * pow(growth, level - 1)))


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		leveled_up.emit(level)
	xp_changed.emit(xp, xp_to_next(), level)
