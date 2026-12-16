extends Marker3D
## An extra wander area for a MathField: put one anywhere in a region (e.g. the
## Algebra temple on the upper floor) and list it in the field's `extra_areas`.
## Its cards behave exactly like the field's own and share the field's answer
## box, XP bar and solved counter (one HUD per region, however many rooms have
## problems), and the field's generator unless `generator_script` is set (e.g.
## the Analysis sea inside the Algebra scene asks analysis questions). This node's position = area centre; its y = the floor
## level the cards look for.

## Full X/Z size of a rectangular area; ZERO = circle of `radius`.
@export var size := Vector2(20, 20)
@export var radius := 20.0
## Cards wandering in this area (on top of the field's own `problem_count`).
@export var problem_count := 6
## This area's own problem generator (`generate(rng, tier)`); null = the field's.
@export var generator_script: Script
