class_name Lighting
extends Node3D
## All light on the world in one place: the sun (at night the moon), the sky that fills the
## shadows, and how the finished picture is graded. Weather tells it what time it is and how
## hard it rains. When it gets dark the lamps come on (see Lamps).

const DAY_LENGTH := 300.0
## The day, one row per moment: second, sunlight, its power, height and direction in degrees,
## skylight, its power, darkness (0..1). Sun and moon change places while neither of them shines.
const DAY := [
	[0.0, Color(1.0, 0.87, 0.64), 2.55, 46.0, -26.0, Color(1.0, 1.0, 1.0), 0.65, 0.0],
	[150.0, Color(1.0, 0.87, 0.64), 2.55, 46.0, -26.0, Color(1.0, 1.0, 1.0), 0.65, 0.0],
	[186.0, Color(1.0, 0.78, 0.46), 2.45, 31.0, -33.0, Color(0.8, 0.83, 0.98), 0.6, 0.25],
	[204.0, Color(1.0, 0.7, 0.38), 2.25, 28.0, -34.0, Color(0.68, 0.74, 0.96), 0.56, 0.45],
	[222.0, Color(1.0, 0.56, 0.34), 0.0, 21.0, -36.0, Color(0.38, 0.45, 0.78), 0.62, 0.85],
	[222.0, Color(0.6, 0.73, 1.0), 0.0, 38.0, 48.0, Color(0.38, 0.45, 0.78), 0.62, 0.85],
	[236.0, Color(0.6, 0.73, 1.0), 0.95, 48.0, 44.0, Color(0.27, 0.36, 0.68), 0.46, 1.0],
	[272.0, Color(0.6, 0.73, 1.0), 0.95, 48.0, 44.0, Color(0.27, 0.36, 0.68), 0.46, 1.0],
	[283.0, Color(0.6, 0.73, 1.0), 0.0, 40.0, 40.0, Color(0.46, 0.53, 0.8), 0.64, 0.75],
	[283.0, Color(1.0, 0.72, 0.5), 0.0, 24.0, -10.0, Color(0.46, 0.53, 0.8), 0.64, 0.75],
	[291.0, Color(1.0, 0.82, 0.58), 1.95, 33.0, -16.0, Color(0.86, 0.9, 1.0), 0.62, 0.2],
	[300.0, Color(1.0, 0.87, 0.64), 2.55, 46.0, -26.0, Color(1.0, 1.0, 1.0), 0.65, 0.0],
]
const SHADOW := 0.92  ## how dark the shadows are; the sky lights them up
const MIST := [Color(0.021, 0.036, 0.042), Color(0.007, 0.012, 0.022)]  ## where the world ends, by day and by night (linear, as in ground.gdshaderinc)

var env := make_environment()
var sun := DirectionalLight3D.new()


func _init() -> void:
	env.background_mode = Environment.BG_COLOR
	env.ssao_enabled = true
	env.ssao_radius = 1.0  # soft shade where things meet the ground, no dark lines round every stone
	env.ssao_intensity = 1.3
	env.ssao_detail = 0.0
	env.ssao_sharpness = 0.6
	env.glow_enabled = true
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.fog_light_color = Color(0.5, 0.56, 0.62)  # the grey veil of a shower
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	# One shadow map is enough: the camera only sees a thin slice of depth (see CameraRig).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	show_time(0.0)


## The sky and the grading, shared by the game, the title picture and the icons. The sky is
## not seen, but it lights the shadows blue from above and green from below, and it is what
## metal mirrors. AgX keeps the colour in bright light where other curves burn out to white.
static func make_environment() -> Environment:
	var e := Environment.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.4, 0.56, 0.9)
	look.sky_horizon_color = Color(0.74, 0.74, 0.74)
	look.sky_curve = 0.25
	look.ground_horizon_color = Color(0.52, 0.52, 0.45)
	look.ground_bottom_color = Color(0.3, 0.31, 0.18)
	look.ground_curve = 0.1
	look.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = look
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.3
	e.tonemap_agx_contrast = 1.45
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.3
	e.adjustment_contrast = 1.14
	# Cool in the dark, warm in the light.
	var grade := Gradient.new()
	grade.set_color(0, Color(0.004, 0.01, 0.026))
	grade.set_color(1, Color(1.0, 0.99, 0.965))
	grade.add_point(0.25, Color(0.234, 0.246, 0.27))
	grade.add_point(0.6, Color(0.61, 0.603, 0.588))
	var curve := GradientTexture1D.new()
	curve.gradient = grade
	e.adjustment_color_correction = curve
	return e


## time: seconds into the day (see DAY); wet: 0 = dry, 1 = pouring rain.
func show_time(time: float, wet := 0.0) -> void:
	time = fposmod(time, DAY_LENGTH)
	var k := 1
	while k < DAY.size() - 1 and time >= DAY[k][0]:
		k += 1
	var a: Array = DAY[k - 1]
	var b: Array = DAY[k]
	var x := smoothstep(a[0], b[0], time)
	var dark: float = lerpf(a[7], b[7], x)
	# Rain: an overcast sky takes over from the sun, and nothing throws a sharp shadow.
	sun.light_color = (a[1] as Color).lerp(b[1], x).lerp(Color(0.88, 0.92, 1.0), wet * 0.75)
	sun.light_energy = lerpf(a[2], b[2], x) * lerpf(1.0, 0.42, wet)
	sun.visible = sun.light_energy > 0.01
	sun.rotation_degrees = Vector3(-lerpf(a[3], b[3], x), lerpf(a[4], b[4], x), 0)
	sun.shadow_opacity = lerpf(SHADOW, 0.45, wet)
	env.ambient_light_color = (a[5] as Color).lerp(b[5], x).lerp(Color(0.7, 0.72, 0.76) * (1.0 - dark * 0.6), wet * 0.6)
	env.ambient_light_sky_contribution = 1.0 - maxf(dark * 0.8, wet * 0.6)
	env.ambient_light_energy = lerpf(a[6], b[6], x)
	env.background_color = (MIST[0] as Color).lerp(MIST[1], dark).linear_to_srgb()
	env.glow_intensity = lerpf(0.5, 0.85, dark)
	env.adjustment_saturation = lerpf(1.3, 1.2, dark) - 0.18 * wet
	env.fog_enabled = wet > 0.0
	env.fog_density = wet * 0.0035
	Lamps.power = smoothstep(0.02, 1.0, maxf(dark, wet * 0.5)) * 0.6
	RenderingServer.global_shader_parameter_set("lamps", Lamps.power)
	RenderingServer.global_shader_parameter_set("dark", dark)
	RenderingServer.global_shader_parameter_set("wet", wet)
