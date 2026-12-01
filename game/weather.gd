class_name Weather
extends Node
## Dynamic weather, for the look only (the game itself never changes). Mostly it is a bright
## day; now and then dusk falls for a short night – the sun dims and cools, the lanterns and
## lava glow – and sometimes it rains for a while. Cheap: one particle system for the rain
## that follows the camera, and a few light values eased over time.

const DAY_SECONDS := 210.0    ## time between nights
const NIGHT_SECONDS := 90.0   ## how long a night lasts (including a slow dusk and dawn)
const RAIN_EVERY := 300.0     ## rain comes about this often ...
const RAIN_SECONDS := 60.0    ## ... and lasts this long
const RAIN_FADE := 15.0       ## seconds for a shower to build up and to die away

var env: Environment
var sun: DirectionalLight3D
var follow: Node3D            ## the camera rig: the rain falls around what the player sees

var _t := 0.0
var _day_energy := 1.75
var _day_color := Color(1.0, 0.93, 0.8)
var _day_ambient := 0.55
var _day_shadow := 0.65
var _rain: GPUParticles3D


func setup(p_env: Environment, p_sun: DirectionalLight3D, p_follow: Node3D) -> void:
	env = p_env
	sun = p_sun
	follow = p_follow
	_day_energy = sun.light_energy
	_day_color = sun.light_color
	_day_ambient = env.ambient_light_energy
	_day_shadow = sun.shadow_opacity
	_t = randf() * 60.0
	for a in OS.get_cmdline_user_args():  # dev: --weather=night or --weather=rain to look at it
		if a == "--weather=night":
			_t = DAY_SECONDS + NIGHT_SECONDS * 0.5
		elif a == "--weather=rain":
			_t = RAIN_EVERY - 120.0 + 25.0
	_rain = GPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 0.9
	_rain.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 16, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.5, 16)
	pm.direction = Vector3(0.15, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 17.0
	pm.gravity = Vector3(0, -9, 0)
	_rain.process_material = pm
	var drop := QuadMesh.new()
	drop.size = Vector2(0.025, 0.55)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.82, 0.88, 1.0, 0.6)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = dm
	_rain.draw_pass_1 = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)


## 0 = full day, 1 = deepest night, with a smooth dusk and dawn.
func _night() -> float:
	var p := fmod(_t, DAY_SECONDS + NIGHT_SECONDS) - DAY_SECONDS
	if p < 0.0:
		return 0.0
	var x := p / NIGHT_SECONDS  # 0..1 through the night
	return smoothstep(0.0, 0.35, x) * (1.0 - smoothstep(0.65, 1.0, x))


## 0 = dry, 1 = full rain: a shower builds up and dies away over RAIN_FADE seconds.
func _wet() -> float:
	var p := fmod(_t + 120.0, RAIN_EVERY)
	if p >= RAIN_SECONDS:
		return 0.0
	return smoothstep(0.0, RAIN_FADE, p) * (1.0 - smoothstep(RAIN_SECONDS - RAIN_FADE, RAIN_SECONDS, p))


func _process(delta: float) -> void:
	if env == null:
		return
	_t += delta
	var n := _night()
	var wet := _wet()
	# Rain: an overcast sky – the sun is much weaker and grey-blue, shadows go soft.
	sun.light_energy = lerpf(_day_energy, 0.65, n) * lerpf(1.0, 0.45, wet)
	sun.light_color = _day_color.lerp(Color(0.55, 0.65, 1.0), n).lerp(Color(0.7, 0.75, 0.85), wet * 0.7)
	sun.shadow_opacity = lerpf(_day_shadow, 0.3, wet)
	env.ambient_light_energy = lerpf(_day_ambient, 0.38, n) * lerpf(1.0, 0.8, wet)
	_rain.emitting = wet > 0.0
	_rain.amount_ratio = wet  # a few drops first, then the full shower
	if follow != null:
		_rain.global_position = follow.global_position + Vector3(0, 9, 0)
