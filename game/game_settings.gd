class_name GameSettings
extends RefCounted
## Display and sound settings, stored in user://settings.cfg and applied at startup.
## The interface scales with the window (stretch mode canvas_items); ui_scale adjusts it further.

const PATH := "user://settings.cfg"
const MODES := ["windowed", "maximized", "fullscreen"]
const MODE_NAMES := ["Window", "Maximized window", "Fullscreen"]
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3200, 1800)]
const UI_SCALES := [0.85, 1.0, 1.15, 1.3, 1.5]
const QUALITIES := ["low", "medium", "high"]
const QUALITY_NAMES := ["Low (fastest)", "Medium", "High"]

const NORMAL := 80  ## the volume as the sounds are mixed; there is some more above it

static var window_mode := "maximized"
static var resolution := Vector2i(1920, 1080)
static var ui_scale := 1.0
static var quality := "medium"
static var muted := false
static var music := NORMAL  ## percent
static var sound := NORMAL
static var _resize_hooked := false
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		quality = _first_quality()
		return
	window_mode = cfg.get_value("display", "window_mode", window_mode)
	resolution = cfg.get_value("display", "resolution", resolution)
	ui_scale = cfg.get_value("display", "ui_scale", ui_scale)
	quality = cfg.get_value("graphics", "quality", quality)
	muted = cfg.get_value("audio", "muted", muted)
	music = clampi(cfg.get_value("audio", "music", music), 0, 100)
	sound = clampi(cfg.get_value("audio", "sound", sound), 0, 100)


## Before anyone has chosen: the graphics built into an ordinary PC get the light version.
static func _first_quality() -> String:
	var own_card := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	return "medium" if own_card or RenderingServer.get_video_adapter_vendor() == "Apple" else "low"


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)  # another version of the game may keep more in it
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sound", sound)
	cfg.save(PATH)


## Music and Sound each have a bus of their own. They are made here: a bus layout in the project would be the
## shell's, which updates never reach. Louder than mixed, the sounds could go over the top: a limiter holds them.
static func apply_volume() -> void:
	load_settings()
	for bus: Array in [["Music", music], ["Sound", sound]]:
		var at := AudioServer.get_bus_index(bus[0])
		if at < 0:
			at = AudioServer.bus_count
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, bus[0])
			AudioServer.add_bus_effect(at, AudioEffectHardLimiter.new())
		AudioServer.set_bus_mute(at, bus[1] == 0)
		AudioServer.set_bus_volume_db(at, volume_db(bus[1]))


## Squared, so that every step sounds about as large.
static func volume_db(percent: int) -> float:
	return linear_to_db(maxf(pow(percent / float(NORMAL), 2.0), 0.0001))


## Applies the settings to the window. Skipped for developer runs (they pass their own --resolution).
static func apply(tree: SceneTree) -> void:
	load_settings()
	apply_graphics(tree)
	apply_cursor()  # uses assets/ui/cursor.png when present (Kenney's pointer, recoloured gunmetal)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			# Developer runs (renders, demos): a plain window so --resolution is exact.
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			return
	if DisplayServer.get_name() == "headless":
		return
	match window_mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"maximized":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var screen := DisplayServer.screen_get_usable_rect()
			var size := Vector2i(mini(resolution.x, screen.size.x), mini(resolution.y, screen.size.y))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
	tree.root.content_scale_factor = ui_scale


## Graphics quality: shadows, anti-aliasing, ambient occlusion and the 3D render scale.
## The 3D scene is rendered at a capped internal resolution (upscaled with FSR) so big
## windows (5K, Retina) stay fast – the interface is always drawn at full sharpness.
const TARGET_PIXELS := {"low": 1280 * 720, "medium": 1920 * 1080, "high": 2560 * 1440}
static func apply_graphics(tree: SceneTree) -> void:
	load_settings()
	var vp := tree.root
	var shadow_size := 4096
	var soft := RenderingServer.SHADOW_QUALITY_SOFT_LOW
	var ssao := true
	var scale := 1.0
	match quality:
		"high":
			soft = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM  # softer still looks the same and costs 1 ms
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		"low":
			shadow_size = 2048
			soft = RenderingServer.SHADOW_QUALITY_HARD
			ssao = false
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		_:
			shadow_size = 2048
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var pixels := float(vp.size.x * vp.size.y)
	if pixels > 0.0:
		scale = clampf(sqrt(TARGET_PIXELS.get(quality, TARGET_PIXELS.medium) / pixels), 0.4, 1.0)
	if not _resize_hooked:
		_resize_hooked = true
		vp.size_changed.connect(_on_window_resized.bind(tree))
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 1.4  # the default sharpens so hard that edges get a dark line round them
	vp.mesh_lod_threshold = (2.0 if quality == "low" else 1.0) / scale  # a mesh may be off by one pixel, of those that are drawn
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	var scene := tree.current_scene
	if scene == null:
		return
	for we in scene.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		if env != null:
			env.ssao_enabled = ssao
	for n in tree.get_nodes_in_group("fine_detail"):  # the grass
		(n as Node3D).visible = quality != "low"
	for sun in scene.find_children("*", "DirectionalLight3D", true, false):
		(sun as DirectionalLight3D).shadow_blur = 2.2 if quality == "high" else 1.4  # soft edges


static func _on_window_resized(tree: SceneTree) -> void:
	apply_graphics(tree)


static var _cursor_set := false

## The game's mouse pointer: assets/ui/cursor.png if it exists, otherwise the system pointer.
static func apply_cursor() -> void:
	if _cursor_set or DisplayServer.get_name() == "headless":
		return
	_cursor_set = true
	if ResourceLoader.exists("res://assets/ui/cursor.png"):
		Input.set_custom_mouse_cursor(load("res://assets/ui/cursor.png"), Input.CURSOR_ARROW, Vector2(4, 3))  # the fingertip


static var _axe := false

## Demolish mode shows an axe instead of the gauntlet.
static func set_demolish_cursor(on: bool) -> void:
	if on == _axe or DisplayServer.get_name() == "headless":
		return
	_axe = on
	if on and ResourceLoader.exists("res://assets/ui/cursor_axe.png"):
		Input.set_custom_mouse_cursor(load("res://assets/ui/cursor_axe.png"), Input.CURSOR_ARROW, Vector2(5, 5))
	elif ResourceLoader.exists("res://assets/ui/cursor.png"):
		Input.set_custom_mouse_cursor(load("res://assets/ui/cursor.png"), Input.CURSOR_ARROW, Vector2(4, 3))
