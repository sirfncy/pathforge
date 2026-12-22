class_name Weather
extends Node
## Time of day and rain, for the look only (the game itself never changes). Mostly it is a
## bright day; then the sun sinks, the lamps come on for a short moonlit night, and sometimes
## it rains for a while. How that looks is up to Lighting; the rain is one particle system
## that follows the camera.

const RAIN_FIRST := 320.0     ## the first shower comes on the second day ...
const RAIN_EVERY := 340.0     ## ... then one this often, at another hour every day ...
const RAIN_SECONDS := 60.0    ## ... and lasts this long
const RAIN_FADE := 15.0       ## seconds for a shower to build up and to die away

var light: Lighting
var follow: Node3D            ## the camera rig: the rain falls around what the player sees

var _t := 0.0
var _rain: GPUParticles3D


func setup(p_light: Lighting, p_follow: Node3D) -> void:
	light = p_light
	follow = p_follow
	_t = randf() * 60.0
	for a in OS.get_cmdline_user_args():  # dev: --weather=night, evening, morning or rain to look at it
		if a.begins_with("--weather="):
			_t = {"evening": 196.0, "night": 250.0, "morning": 290.0, "rain": RAIN_FIRST + 25.0}.get(a.trim_prefix("--weather="), 0.0)
	_rain = GPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 0.9
	_rain.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 16, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.5, 16)
	pm.direction = Vector3(0.22, -1, 0.06)  # the wind drives it a little sideways
	pm.spread = 2.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 17.0
	pm.gravity = Vector3(0, -9, 0)
	_rain.process_material = pm
	_rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var drop := QuadMesh.new()  # a thin streak, fading at both ends
	drop.size = Vector2(0.018, 0.85)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.5, Color.WHITE)
	var streak := GradientTexture2D.new()
	streak.gradient = fade
	streak.width = 2
	streak.height = 32
	streak.fill_to = Vector2(0, 1)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_texture = streak
	dm.albedo_color = Color(0.7, 0.8, 0.95, 0.5)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	drop.material = dm
	_rain.draw_pass_1 = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)


## 0 = dry, 1 = full rain: a shower builds up and dies away over RAIN_FADE seconds.
func _wet() -> float:
	var p := fmod(_t - RAIN_FIRST, RAIN_EVERY)
	if p < 0.0 or p >= RAIN_SECONDS:
		return 0.0
	return smoothstep(0.0, RAIN_FADE, p) * (1.0 - smoothstep(RAIN_SECONDS - RAIN_FADE, RAIN_SECONDS, p))


func _process(delta: float) -> void:
	_t += delta
	var wet := _wet()
	light.show_time(_t, wet)
	_rain.emitting = wet > 0.0
	_rain.amount_ratio = wet  # a few drops first, then the full shower
	if follow != null:
		_rain.global_position = follow.global_position + Vector3(0, 9, 0)
