extends Node3D
## The maths-problem system of one region. Drop this node into a region scene
## (Main.tscn -> "MathField"): it spawns `problem_count` floating problems
## (scenes/MathProblem.tscn) that drift slowly inside a circle of
## `area_radius` around this node, and opens the answer box (math_panel.gd)
## when the player is close to one AND facing it.
##
## Region-agnostic: the maths itself comes from `generator_script`
## (arithmetic_problems.gd for "Arithmetic Fields"); another region only needs
## another generator with the same `generate(rng, tier)` method.
##
## Flow: look at a problem from < interact_distance -> it stops, the box opens,
## player controls freeze (player.gd `controls_enabled`). Correct -> the card
## flashes and vanishes, a new problem appears elsewhere later. `max_tries`
## wrong tries -> the answer is revealed, Esc -> the card vanishes. Esc
## before that -> the card resumes drifting and won't re-open until the
## player has walked away from it.
##
## PERF: a single loop over ~12 problems per frame (distance + dot product);
## problems are recycled (never re-instanced), no physics areas.

const MathExpr := preload("res://scripts/math/math_expr.gd")
const MathPanel := preload("res://scripts/math/math_panel.gd")
const MathProblem := preload("res://scripts/math/math_problem.gd")
const XPSystem := preload("res://scripts/xp_system.gd")

## Problem generator (must have `generate(rng, tier) -> Dictionary`).
@export var generator_script: Script = preload("res://scripts/math/arithmetic_problems.gd")
@export var problem_scene: PackedScene = preload("res://scenes/MathProblem.tscn")
@export var player_path: NodePath = ^"../Player"
@export var problem_count := 12
## Problems wander inside this circle (centre = this node). Ground is ±65 m.
@export var area_radius := 45.0
## Rectangular area instead (full X/Z size, centre = this node), for indoor
## regions; set by the RegionProfile. ZERO = use `area_radius`.
@export var area_size := Vector2.ZERO
## More wander areas (scripts/math/math_area.gd nodes, e.g. another floor):
## each adds its own cards, all sharing this field's answer box / XP / counter.
@export var extra_areas: Array[NodePath] = []
## Cards look for their floor from this high above their area's centre. Lower
## it when another floor lies above the area (Algebra: the temple over the
## hall), else the hall's cards would land on the upper floor.
@export var floor_probe_height := 50.0
## New problems appear at least this far from the player (out of the way).
@export var min_spawn_distance := 14.0
## Horizontal player->problem distance at which the answer box opens.
@export var interact_distance := 3.2
## Max height difference between the player's feet and a card's floor for it to
## count as near. BUG FIX: distances were horizontal only, so a card on another
## floor (the hall's cards right under the temple's, and back) opened its box
## "from nowhere" when the player passed over / under it.
@export var interact_height := 2.5
## Closer than this AND looked at -> the card glows brighter ("you can go there").
@export var notice_distance := 10.0
## Half-angle of the "facing" cone.
@export_range(5.0, 90.0) var facing_angle_deg := 35.0
## true: facing = where the camera looks. false: where the avatar faces.
@export var use_camera_facing := true
## Chance of tier 1 / 2 / 3 (pawn / knight / queen) for each new problem.
@export var tier_weights := PackedFloat32Array([0.45, 0.35, 0.2])
@export var tier_colors: Array[Color] = [Color(0.35, 0.92, 1.0), Color(0.95, 0.45, 1.0), Color(1.0, 0.78, 0.32)]
@export var tier_glyphs: PackedStringArray = PackedStringArray(["♙", "♘", "♛"])
## XP awarded for solving a tier 1 / 2 / 3 problem (harder = more XP).
@export var xp_per_tier := PackedInt32Array([10, 25, 50])
## Tiers >= this get the "legendary" look (sparkles, foil, richer floor circle). 0 = none.
@export var legendary_tier := 3
## Mount MMO-style title crests (wings, crown, gems) round the cards of tiers
## that have one in assets/ui/title_crests.json (2 silver, 3 royal; 1 none).
@export var title_crests := false
## Wrong tries before the answer is revealed.
@export var max_tries := 3
## Seconds before a solved problem is replaced by a new one.
@export var respawn_delay := 3.0
## Seconds the "Correct!" message stays before the box closes.
@export var solved_close_delay := 1.3
## 0 = different problems every run.
@export var random_seed := 0

var solved_count := 0

var _xp := XPSystem.new()
var _generator: Object
var _problems: Array[MathProblem] = []
var _player: Node3D
var _avatar: Node3D
var _panel: MathPanel
var _active: MathProblem = null     # problem being answered
var _active_done := false           # solved or revealed: vanish when the box closes
var _dismissed: MathProblem = null  # left with Esc: re-arms once the player walks away
var _tries := 0
var _open_serial := 0               # guards the delayed close after "Correct!"
var _rng := RandomNumberGenerator.new()
var _area_generators := {}          # MathProblem -> its area's own generator


func _ready() -> void:
	# The Grimoire (scripts/tutorial/grimoire.gd) and the M wheel find fields by group.
	add_to_group("math_fields")
	if random_seed != 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	_generator = generator_script.new()
	_player = get_node_or_null(player_path) as Node3D
	if _player:
		_avatar = _player.get_node_or_null("Avatar1") as Node3D

	_panel = MathPanel.new()
	add_child(_panel)
	_panel.submitted.connect(_on_submitted)
	_panel.closed.connect(_on_panel_closed)

	add_child(_xp)
	_xp.xp_changed.connect(_panel.set_xp)
	_xp.leveled_up.connect(_panel.show_level_up)
	# Consume the boarding record once so a fresh game still starts at level 1.
	if get_tree().has_meta("transit_progress"):
		var progress: Vector3i = get_tree().get_meta("transit_progress")
		get_tree().remove_meta("transit_progress")
		_xp.level = progress.x
		_xp.xp = progress.y
		solved_count = progress.z
		_panel.set_score(solved_count)
	_panel.set_xp(_xp.xp, _xp.xp_to_next(), _xp.level)

	var exclude: Array[RID] = []
	if _player is CollisionObject3D:
		exclude.append((_player as CollisionObject3D).get_rid())
	# This node's own area first, then every extra MathArea:
	# [centre, radius, size, count, generator (null = this field's)].
	var areas: Array = [[global_position, area_radius, area_size, problem_count, null]]
	for path in extra_areas:
		var a := get_node_or_null(path) as Node3D
		if a != null:
			var gen_script: Script = a.get("generator_script")
			areas.append([a.global_position, a.get("radius"), a.get("size"), a.get("problem_count"),
				gen_script.new() if gen_script else null])
	for area in areas:
		for i in int(area[3]):
			var p := problem_scene.instantiate() as MathProblem
			add_child(p)
			p.area_center = area[0]
			p.area_radius = area[1]
			p.area_size = area[2]
			p.probe_height = floor_probe_height
			p.ray_exclude = exclude
			p.vanished.connect(_on_problem_vanished)
			_problems.append(p)
			if area[4] != null:
				_area_generators[p] = area[4]
			# First wave: some can be near the start so there's something to see.
			_spawn(p, 6.0)


## XP earned outside the cards (the Grimoire's Trials) fills the same level bar.
func award_xp(amount: int) -> void:
	_xp.add_xp(amount)


## [generator script, distance] of the problem area nearest `point` (this field's
## own area or one of its extra_areas): the Grimoire opens on that chapter.
## Uses the live generator, so Sunvale's kingdom_field.gd reports its current realm.
func generator_near(point: Vector3) -> Array:
	var own: Script = _generator.get_script() if _generator else generator_script
	var best: Array = [own, _area_distance(global_position, area_radius, area_size, point)]
	for path in extra_areas:
		var a := get_node_or_null(path) as Node3D
		if a == null:
			continue
		var d := _area_distance(a.global_position, a.get("radius"), a.get("size"), point)
		if d < best[1]:
			var s: Script = a.get("generator_script")
			best = [s if s else own, d]
	return best


# Distance from `point` to a card area (rectangle `size`, or circle `radius` if size is zero).
static func _area_distance(centre: Vector3, radius: float, size: Vector2, point: Vector3) -> float:
	var d := Vector2(point.x - centre.x, point.z - centre.z)
	var flat: float
	if size != Vector2.ZERO:
		flat = (d.abs() - size * 0.5).max(Vector2.ZERO).length()
	else:
		flat = maxf(d.length() - radius, 0.0)
	return Vector2(flat, point.y - centre.y).length()


func _process(_delta: float) -> void:
	if _player == null or _active != null:
		return
	var look := _facing_direction()
	var cos_limit := cos(deg_to_rad(facing_angle_deg))
	var ppos := _player.global_position
	var best: MathProblem = null
	var best_dist := INF
	for p in _problems:
		if not p.visible:
			continue
		var to := p.global_position - ppos
		# card node = its floor point, player origin = its feet: same level only
		var same_level := absf(to.y + p.encounter_floor_offset) < interact_height
		to.y = 0.0
		var dist := to.length()
		var approach := maxf(0.0, dist - p.encounter_radius)
		if p == _dismissed and approach > interact_distance + 2.0:
			_dismissed = null
		# Right next to it counts as facing (the camera is behind the avatar).
		var faced := same_level and (dist < 1.0 or (look != Vector3.ZERO and look.dot(to / dist) >= cos_limit))
		p.set_highlight(faced and approach < notice_distance)
		if faced and approach < interact_distance and approach < best_dist and p != _dismissed and p.is_available():
			best = p
			best_dist = approach
	if best:
		_open(best)


func _facing_direction() -> Vector3:
	var dir := Vector3.ZERO
	if use_camera_facing:
		var cam := get_viewport().get_camera_3d()
		if cam:
			dir = -cam.global_basis.z
	elif _avatar:
		dir = _avatar.global_basis.z  # the VRM avatar faces its local +Z
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.ZERO


func _open(p: MathProblem) -> void:
	_open_serial += 1
	_active = p
	_active_done = false
	_tries = 0
	p.focus()
	_set_player_controls(false)
	var tier: int = p.data.get("tier", 1)
	_panel.open(p.data, _tier_color(tier), _tier_glyph(tier), max_tries)


func _on_submitted(text: String) -> void:
	if _active == null or _active_done:
		return
	var res := MathExpr.check_answer(text, _active.data)
	if res.ok:
		solved_count += 1
		_active_done = true
		var tier: int = _active.data.get("tier", 1)
		_xp.add_xp(xp_per_tier[clampi(tier - 1, 0, xp_per_tier.size() - 1)])
		_panel.set_score(solved_count)
		_panel.show_solved(res.msg)
		_active.vanish(true)
		get_tree().create_timer(solved_close_delay).timeout.connect(_close_if_still.bind(_open_serial))
		return
	if res.attempt:
		_tries += 1
	if _tries >= max_tries:
		_active_done = true
		# Raw answer text: the panel draws it as 2D maths (math_view.gd).
		_panel.reveal(_active.data.get("answer", ""), _active.data.get("hint", ""))
		return
	_panel.set_tries(_tries, max_tries)
	# Amber for "nearly" (right value / wrong form, unreadable input), red for
	# a wrong value. The rule hint appears after the first counted mistake.
	var kind := "warn" if res.near or not res.attempt else "bad"
	_panel.show_feedback(res.msg, kind, _active.data.get("hint", "") if _tries > 0 else "")


# Closes the box after "Correct!" unless the player already left it and
# opened another problem in the meantime.
func _close_if_still(serial: int) -> void:
	if serial == _open_serial:
		_panel.close()


func _on_panel_closed() -> void:
	var p := _active
	_active = null
	_set_player_controls(true)
	if p == null:
		return
	if _active_done:
		if not p.is_vanishing():
			p.vanish(false)  # revealed: replace it with a fresh problem
	else:
		p.release()
		_dismissed = p
	_active_done = false


func _on_problem_vanished(p: MathProblem) -> void:
	if _dismissed == p:
		_dismissed = null
	get_tree().create_timer(respawn_delay).timeout.connect(_spawn.bind(p, min_spawn_distance))


func _spawn(p: MathProblem, min_player_dist: float) -> void:
	var tier := _pick_tier()
	var data: Dictionary = _area_generators.get(p, _generator).generate(_rng, tier)
	p.setup(data, _spawn_point(min_player_dist, p), _tier_color(tier), _tier_glyph(tier),
		legendary_tier > 0 and tier >= legendary_tier, tier if title_crests else 0)


# Random point in the card's own area, away from the player and from the other problems.
func _spawn_point(min_player_dist: float, self_p: MathProblem) -> Vector3:
	var ppos := _player.global_position if _player else Vector3(INF, 0, INF)
	var fallback := self_p.area_center
	for attempt in 24:
		var pt := MathProblem.area_point(_rng, self_p.area_center, self_p.area_radius, self_p.area_size)
		fallback = pt
		if Vector2(pt.x - ppos.x, pt.z - ppos.z).length() < min_player_dist:
			continue
		var crowded := false
		for q in _problems:
			# (same floor only: cards of an area above/below don't crowd this one)
			if q != self_p and q.visible and absf(q.area_center.y - self_p.area_center.y) < 1.0 \
					and Vector2(pt.x - q.global_position.x, pt.z - q.global_position.z).length() < 6.0:
				crowded = true
				break
		if not crowded:
			return pt
	return fallback


func _pick_tier() -> int:
	var total := 0.0
	for w in tier_weights:
		total += w
	var roll := _rng.randf() * total
	for i in tier_weights.size():
		roll -= tier_weights[i]
		if roll <= 0.0:
			return i + 1
	return 1


func _tier_color(tier: int) -> Color:
	return tier_colors[clampi(tier - 1, 0, tier_colors.size() - 1)] if not tier_colors.is_empty() else Color.WHITE


func _tier_glyph(tier: int) -> String:
	return tier_glyphs[clampi(tier - 1, 0, tier_glyphs.size() - 1)] if not tier_glyphs.is_empty() else "◆"


# Freeze / unfreeze the player while typing (no-op if the player script
# doesn't have the property, so the field stays usable with other players).
func _set_player_controls(on: bool) -> void:
	if _player and "controls_enabled" in _player:
		_player.set("controls_enabled", on)
