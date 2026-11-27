class_name SettingsPanel
extends PanelContainer
## Settings dialog: window mode, window resolution, interface size and graphics quality. Changes apply at once
## and are saved.

signal closed


func _ready() -> void:
	GameSettings.load_settings()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := UiTheme.panel_box(Color(0.03, 0.035, 0.04, 0.95))
	sb.set_content_margin_all(28)
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size.x = 440
	add_child(v)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_override("font", UiTheme.title_font())
	title.add_theme_font_size_override("font_size", 36)
	v.add_child(title)

	var mode := _option(v, "Display", GameSettings.MODE_NAMES, GameSettings.MODES.find(GameSettings.window_mode))
	var res_names := []
	for r in GameSettings.RESOLUTIONS:
		res_names.append("%d × %d" % [r.x, r.y])
	var res := _option(v, "Window size", res_names, GameSettings.RESOLUTIONS.find(GameSettings.resolution))
	var scale_names := []
	for s in GameSettings.UI_SCALES:
		scale_names.append("%d %%" % roundi(s * 100))
	var ui := _option(v, "Interface size", scale_names, GameSettings.UI_SCALES.find(GameSettings.ui_scale))
	var snd := _option(v, "Sound", ["On", "Off"], 1 if GameSettings.muted else 0)
	snd.item_selected.connect(func(i: int):
		GameSettings.muted = i == 1
		for a in get_tree().get_nodes_in_group("game_audio"):
			if a.muted != GameSettings.muted:
				a.toggle_mute()
		GameSettings.save_settings())
	var gfx := _option(v, "Graphics", GameSettings.QUALITY_NAMES, GameSettings.QUALITIES.find(GameSettings.quality))
	gfx.item_selected.connect(func(i: int):
		GameSettings.quality = GameSettings.QUALITIES[i]
		GameSettings.apply_graphics(get_tree())
		GameSettings.save_settings())

	res.disabled = GameSettings.window_mode != "windowed"
	mode.item_selected.connect(func(i: int):
		GameSettings.window_mode = GameSettings.MODES[i]
		res.disabled = GameSettings.window_mode != "windowed"
		_apply())
	res.item_selected.connect(func(i: int):
		GameSettings.resolution = GameSettings.RESOLUTIONS[i]
		_apply())
	ui.item_selected.connect(func(i: int):
		GameSettings.ui_scale = GameSettings.UI_SCALES[i]
		_apply())

	var close := Button.new()
	close.text = "Done"
	close.custom_minimum_size = Vector2(140, 44)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.add_theme_font_size_override("font_size", 17)
	close.pressed.connect(func():
		visible = false
		closed.emit())
	v.add_child(close)


func _option(parent: Control, label: String, items: Array, selected: int) -> OptionButton:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 170
	l.add_theme_font_size_override("font_size", 17)
	row.add_child(l)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(240, 38)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in items:
		o.add_item(it)
	o.select(maxi(selected, 0))
	o.focus_mode = Control.FOCUS_NONE
	row.add_child(o)
	parent.add_child(row)
	return o


func _apply() -> void:
	GameSettings.apply(get_tree())
	GameSettings.save_settings()
