extends Light3D
## Fire-like flicker of a light's energy (torches, braziers, candles): attach
## it to any Light3D; the energy set in the scene is the average. Region-
## agnostic, no shadows involved; one energy write per frame.

## Relative swing of the energy (0.2 = +-20 %).
@export var amount := 0.2
@export var speed := 7.0

var _base := 1.0
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_base = light_energy
	# Deterministic per-light phase, so a row of torches never flickers in sync.
	_phase = fmod(float(hash(get_path())), 1000.0) * 0.01


func _process(delta: float) -> void:
	_t += delta * speed
	var n := sin(_t + _phase) * 0.5 + sin(_t * 2.7 + _phase * 3.0) * 0.3 + sin(_t * 5.3) * 0.2
	light_energy = _base * (1.0 + amount * n)
