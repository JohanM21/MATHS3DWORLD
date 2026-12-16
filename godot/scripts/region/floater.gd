extends Node3D
## Reusable "floating in the air" behaviour for any prop (chairs, books, chess
## pieces, chandeliers...): attach it to the prop's node, place the node where
## it should hover, and tune the exports. Region-agnostic, no physics.
##
## Motion = the placed transform + vertical bob + slow spin around a local axis
## + gentle sway tilt + optional horizontal orbit (books circling a point).
## Each instance gets a random phase so a group never moves in sync.
## PERF: one transform write per frame, nothing else; dozens are negligible.

## Up/down amplitude (m) and speed (cycles per second).
@export var bob_height := 0.35
@export var bob_speed := 0.12
## Spin in degrees per second around `spin_axis` (local, in the placed rotation).
@export var spin_speed := 6.0
@export var spin_axis := Vector3.UP
## Max tilt (degrees) of the slow rocking sway.
@export var sway_deg := 4.0
## Horizontal orbit around the placed position (0 = none), degrees per second.
@export var orbit_radius := 0.0
@export var orbit_speed := 10.0

var _base: Transform3D
var _phase := 0.0
var _t := 0.0


func _ready() -> void:
	_base = transform
	# Deterministic per-node phase (stable between runs, different per prop).
	_phase = fmod(float(hash(get_path())), 1000.0) * 0.001  # 0..1
	_t = _phase * 10.0


func _process(delta: float) -> void:
	_t += delta
	var pos := _base.origin
	pos.y += sin((_t * bob_speed + _phase) * TAU) * bob_height
	var orbit_ang := deg_to_rad(_t * orbit_speed) + _phase
	if orbit_radius > 0.0:
		pos += Vector3(cos(orbit_ang), 0.0, sin(orbit_ang)) * orbit_radius
	var b := _base.basis
	var axis := spin_axis.normalized() if spin_axis != Vector3.ZERO else Vector3.UP
	b = b * Basis(axis, deg_to_rad(_t * spin_speed))
	var sway := deg_to_rad(sway_deg)
	b = Basis(Vector3.RIGHT, sin(_t * 0.21 + _phase) * sway) \
		* Basis(Vector3.FORWARD, sin(_t * 0.17 + _phase * 2.0) * sway) * b
	transform = Transform3D(b, pos)
