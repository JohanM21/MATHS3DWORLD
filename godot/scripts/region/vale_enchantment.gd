extends Node3D
## Sunvale's sky clock: day, sunset, a starlit night and sunrise. It drives the Sun
## node, the haze and four global shader uniforms (vale_night, vale_dusk, vale_sun,
## vale_stars), so any vale shader can react with one line. Also owns the small
## lights (pollen / fireflies, butterflies, lake lanterns) and the story captions.
##
## The sun sets and rises on the same side on purpose: every baked light direction
## in the vale shaders stays right, and shadows only crawl during twilight.

## Unit vector toward the broken moon. Keep in step with vale_sky and vale_river.
const MOON := Vector3(.4976,.4067,-.7661)
const SUN_YAW := -65.
const SUN_HEIGHT := 34.
## Hours the M wheel's "Hour" slice jumps between.
const STOPS := [9.,18.2,22.]
const STOP_NAMES := ["morning","sunset","night"]

## Hour of the day when the scene opens (0-24).
@export_range(0.,24.) var start_hour := 15.
## Real minutes for a full day and night. 0 = time stands still.
@export var day_minutes := 24.
## Soft bloom, only while it is dusk or night (costs about 1 ms on Iris Xe).
@export var night_glow := true

@onready var vale = get_parent()
@onready var sun: DirectionalLight3D = vale.get_node("Sun")
@onready var air: Environment = vale.get_node("WorldEnvironment").environment
@onready var port = vale.get_node("Player/Spaceport")

var hour := 15.
var night := 0.
var dusk := 0.
var _goal := -1.          # hour a time-lapse is heading for
var _shown := Vector3.INF # last (elevation, night, dusk) applied
var _in_hall := false
var _pollen: MultiMeshInstance3D
var _wings: MultiMeshInstance3D
var _lanterns: MultiMeshInstance3D
var _title := Label.new()
var _line := Label.new()
var _fade: Tween

func _ready():
	add_to_group("sky_clock")
	hour = start_hour
	var sky: ShaderMaterial = air.sky.sky_material
	sky.set_shader_parameter("pigment",vale.GRAIN)
	air.glow_intensity = .62
	air.glow_bloom = .02
	air.glow_hdr_threshold = 1.
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_pollen = motes(0,420)
	_wings = motes(1,46)
	_lanterns = motes(2,230)
	_captions()
	_apply(true)

func _exit_tree():
	# Leave neutral values behind for the next scene.
	RenderingServer.global_shader_parameter_set(&"vale_night",0.)
	RenderingServer.global_shader_parameter_set(&"vale_dusk",0.)

## A batch for vale_motes.gdshader. The shader places every quad by itself.
func motes(mode: int, count: int, origin := Vector3.ZERO) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400+mode
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var mat: ShaderMaterial = vale._material(preload("res://shaders/vale_motes.gdshader"))
	mat.set_shader_parameter("mode",mode)
	mat.set_shader_parameter("origin",origin)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lanterns stay on layer 1, so the lake mirrors them.
	node.layers = 1 if mode==2 else 2
	node.custom_aabb = AABB(Vector3(-4100,-40,-4100),Vector3(8200,1200,8200))
	if mode>=2:
		var c := origin if mode==3 else Vector3(0,0,90)
		var r := 190. if mode==3 else 680.
		node.custom_aabb = AABB(c-Vector3(r,20,r),Vector3(2*r,360,2*r))
	add_child(node)
	return node

## Jump to the next stop of the day as a six-second time-lapse (M wheel).
func turn_the_sky():
	_goal = STOPS[_next_stop()]

func next_name() -> String:
	return STOP_NAMES[_next_stop()]

func _next_stop() -> int:
	for i in STOPS.size():
		if hour < STOPS[i]-.6:
			return i
	return 0

func _process(delta: float):
	# Astra's concourse was lit for daytime: give it the day sun back.
	if port.hall:
		if not _in_hall:
			_in_hall = true
			_set_sky(SUN_HEIGHT,0.,0.)
		return
	if _in_hall:
		_in_hall = false
		_apply(true)
	if _goal >= 0.:
		var left := fposmod(_goal-hour,24.)
		var pace := delta*2.6
		if left <= pace:
			hour = _goal
			_goal = -1.
		else:
			hour = fposmod(hour+pace,24.)
	elif day_minutes > 0.:
		hour = fposmod(hour+delta*24./(day_minutes*60.),24.)
	_apply(false)

func _elevation(h: float) -> float:
	# High and still all day, then a three-hour descent.
	if h>=7.5 and h<=16.5:
		return SUN_HEIGHT
	var away := h-16.5 if h>12. else 7.5-h
	return lerpf(SUN_HEIGHT,-10.,clampf(away/3.,0.,1.))

func _apply(force: bool):
	var e := _elevation(hour)
	night = smoothstep(3.,-8.,e)
	dusk = smoothstep(27.,8.,e)*(1.-smoothstep(1.,-9.,e))
	var state := Vector3(e,night,dusk)
	# PERF: nothing to write while the sky stands still (most of the day).
	if not force and state.is_equal_approx(_shown):
		return
	_shown = state
	_set_sky(e,night,dusk)
	_pollen.visible = true
	_wings.visible = night<.6
	_lanterns.visible = night>.02
	_bloom()
	if vale.realms:
		vale.realms.tint_air()

# Bloom belongs to the dark hours and to the two realms that live in twilight.
func _bloom():
	var strange := 0.
	if vale.realms:
		var omen: Vector4 = vale.realms.sky_now.omen
		strange = maxf(omen.y,omen.z)*.75
	var most := maxf(maxf(night,dusk*.6),strange)
	air.glow_enabled = night_glow and most>.05
	air.glow_intensity = .62*most

## Called by vale_realms.gd while the player crosses into another realm's light.
func relight():
	if not _in_hall:
		_set_sky(_elevation(hour),night,dusk)
		_bloom()

func _set_sky(e: float, dark: float, low: float):
	var turn := deg_to_rad(SUN_YAW)
	var up := deg_to_rad(e)
	var to_sun := Vector3(sin(turn)*cos(up),sin(up),cos(turn)*cos(up))
	RenderingServer.global_shader_parameter_set(&"vale_night",dark)
	RenderingServer.global_shader_parameter_set(&"vale_dusk",low)
	RenderingServer.global_shader_parameter_set(&"vale_sun",to_sun)
	# One light plays both parts. It changes sides while its energy is zero.
	if e > -2.5:
		sun.rotation_degrees = Vector3(-maxf(e,2.),SUN_YAW,0)
		# Each realm filters the daylight in its own way (vale_realms.SKIES).
		var tint := Color(1,.921,.794)
		var power := 1.
		if vale.realms and not port.hall:
			tint = vale.realms.sky_now.sun
			power = vale.realms.sky_now.power
		sun.light_color = tint.lerp(Color(1.,.49,.22),low)
		sun.light_energy = 2.56*power*smoothstep(-2.5,13.,e)
		# PERF: 2 splits over 300 m (was 4 over 620 m), the largest GPU cost here.
		sun.directional_shadow_max_distance = 300.
	else:
		sun.look_at_from_position(Vector3.ZERO,-MOON)
		sun.light_color = Color(.66,.76,1.)
		sun.light_energy = 1.25*smoothstep(-2.5,-9.,e)
		# PERF: faint moon shadows are not visible far away. Pays for the night's bloom.
		sun.directional_shadow_max_distance = 210.

## The haze of a realm (vale_realms.gd) seen under the present sky.
func haze(day_colour: Color) -> Color:
	return day_colour.lerp(Color(.80,.43,.42),dusk*.62).lerp(Color(.050,.068,.185),night*.93)

func ambient(day_colour: Color) -> Color:
	return day_colour.lerp(Color(.80,.62,.86),dusk*.6).lerp(Color(.45,.53,.86),night)

func ambient_energy(day_energy: float) -> float:
	return day_energy*lerpf(1.,.80,dusk)*lerpf(1.,.62,night)

# ---------------------------------------------------------------- captions

func _captions():
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Cambria","Georgia","serif"])
	var rows := [[_title,30,-158.,-118.],[_line,19,-114.,-56.]]
	for row in rows:
		var label: Label = row[0]
		layer.add_child(label)
		label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_left = 120
		label.offset_right = -120
		label.offset_top = row[2]
		label.offset_bottom = row[3]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font",serif)
		label.add_theme_font_size_override("font_size",row[1])
		label.add_theme_color_override("font_outline_color",Color(.05,.03,.14,.85))
		label.add_theme_constant_override("outline_size",8)
		label.modulate.a = 0.
	_line.add_theme_color_override("font_color",Color("e9e4ff"))

## A quiet caption at the bottom of the screen. It never takes the controls.
func whisper(title: String, line: String, colour := Color("ffdc9a"), seconds := 6.):
	_title.text = title
	_line.text = line
	_title.add_theme_color_override("font_color",colour)
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for label in [_title,_line]:
		_fade.tween_property(label,"modulate:a",1.,.8)
		_fade.tween_property(label,"modulate:a",0.,1.6).set_delay(seconds)
