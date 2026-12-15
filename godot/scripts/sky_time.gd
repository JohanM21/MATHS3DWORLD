extends WorldEnvironment
# Drives the `sky_time` global shader uniform (declared in project.godot under
# [shader_globals]) that makes the stars of shaders/night_sky.gdshader twinkle.
#
# Why not the built-in TIME? A sky shader that reads TIME makes Godot re-render
# and re-filter the sky's reflection cubemap every frame (~5 ms on integrated
# GPUs). A global uniform changes the visible sky without triggering that.

func _process(_dt: float) -> void:
	RenderingServer.global_shader_parameter_set(&"sky_time", Time.get_ticks_msec() * 0.001)
