class_name GameSettings
extends RefCounted
## Display settings, stored in user://settings.cfg and applied at startup.
## The interface scales with the window (stretch mode canvas_items); ui_scale adjusts it further.

const PATH := "user://settings.cfg"
const MODES := ["windowed", "maximized", "fullscreen"]
const MODE_NAMES := ["Window", "Maximized window", "Fullscreen"]
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3200, 1800)]
const UI_SCALES := [0.85, 1.0, 1.15, 1.3, 1.5]

static var window_mode := "maximized"
static var resolution := Vector2i(1920, 1080)
static var ui_scale := 1.0
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	window_mode = cfg.get_value("display", "window_mode", window_mode)
	resolution = cfg.get_value("display", "resolution", resolution)
	ui_scale = cfg.get_value("display", "ui_scale", ui_scale)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.save(PATH)


## Applies the settings to the window. Skipped for developer runs (they pass their own --resolution).
static func apply(tree: SceneTree) -> void:
	load_settings()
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
