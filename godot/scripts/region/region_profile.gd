class_name RegionProfile
extends Resource
## The "look + maths" of one region, as data. A new region = a new .tres of
## this resource (see resources/regions/) plugged into a scene that instances
## the core scenes/regions/RegionTemplate.tscn (player, maths, environment).
## region.gd applies it to whatever rig the region uses: the optional modules
## (e.g. scenes/regions/modules/OutdoorGlass.tscn = sun + fill + glass ground)
## or the region's own nodes, found by name (Sun, FillLight, GlassReflection).
## Each section has an apply_* toggle so a region can keep its own hand-made
## values instead (e.g. the castle's marble floor isn't a glass ground).
##
## Anything not covered here (architecture, landmarks, props, unique effects)
## is added as child nodes in the region's own scene, on top of the template.

@export var region_name := "Unnamed Region"

@export_group("Maths")
## Problem generator with `generate(rng, tier) -> Dictionary` (see arithmetic_problems.gd).
@export var generator_script: Script
## Card colour per tier (♙ ♘ ♛). Empty = keep MathField defaults.
@export var tier_colors: Array[Color] = []
## Rectangular wander area (full X/Z size, centred on MathField) for indoor
## regions, so cards stay between the walls. (0, 0) = keep the 45 m circle.
@export var math_area_size := Vector2.ZERO

@export_group("Sky")  # night_sky.gdshader parameters
@export var apply_sky := true
@export var sky_top_color := Color(0.004, 0.004, 0.012)
@export var sky_horizon_color := Color(0.045, 0.02, 0.075)
@export var sky_ground_color := Color(0.003, 0.002, 0.01)
@export_range(0.0, 2.0) var star_density := 1.0
@export_range(0.0, 4.0) var star_brightness := 1.0
@export_range(0.0, 2.0) var star_saturation := 1.3
@export_range(0.0, 3.0) var galaxy_brightness := 1.0
@export_range(0.0, 2.0) var milky_way_strength := 1.0
@export var milky_way_normal := Vector3(0.85, 0.3, 0.45)
## Lower sky = mirror of the upper sky: needed by see-through reflecting water
## (modules/BlackWater.tscn) so it reflects the real stars at no extra cost.
@export var sky_mirror_below_horizon := false

@export_group("Light & fog")
## Ambient/fog/glow go to the WorldEnvironment; sun/fill only if those nodes exist.
@export var apply_environment := true
@export var apply_lights := true
@export var ambient_color := Color(0.7, 0.55, 0.9)
@export var ambient_energy := 0.45
@export var sun_color := Color(1, 0.8, 0.7)
@export var sun_energy := 1.1
## Sun direction as Euler degrees (x = pitch, y = yaw).
@export var sun_rotation_deg := Vector3(-17.5, 38.0, 12.0)
@export var fill_color := Color(0.55, 0.6, 0.95)
@export var fill_energy := 0.3
@export var fog_color := Color(0.8, 0.55, 0.75)
@export var fog_density := 0.0015
@export var glow_intensity := 0.9

@export_group("Glass ground")  # glass_ground.gdshader parameters
@export var apply_ground := true
@export var glass_tint := Color(0.55, 0.68, 0.9)
@export_range(0.0, 0.5) var glass_tint_strength := 0.1
@export_range(0.0, 0.6) var glass_base_transparency := 0.04
@export_range(0.0, 3.0) var glass_reflection_gain := 1.4
@export var pane_spacing := 8.0
@export_range(0.0, 0.3) var pane_line_width := 0.03
@export var pane_line_color := Color(0.8, 0.9, 1.0)
@export_range(0.0, 1.0) var pane_line_alpha := 0.35

@export_group("Dust")  # sparkles riding on the Player
@export var dust_color := Color(0.9, 0.8, 1.0, 0.7)
@export var dust_amount := 50
