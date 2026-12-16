extends Marker3D
## An extra wander area for a MathField: put one anywhere in a region (e.g. the
## Algebra temple on the upper floor) and list it in the field's `extra_areas`.
## Its cards behave exactly like the field's own and share the field's answer
## box, generator, XP bar and solved counter (one HUD per region, however many
## rooms have problems). This node's position = area centre; its y = the floor
## level the cards look for.

## Full X/Z size of a rectangular area; ZERO = circle of `radius`.
@export var size := Vector2(20, 20)
@export var radius := 20.0
## Cards wandering in this area (on top of the field's own `problem_count`).
@export var problem_count := 6
