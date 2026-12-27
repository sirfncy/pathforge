class_name SettingsPanel
extends PanelContainer
## Settings dialog: window mode, window resolution, interface size, volume and graphics quality. Changes apply at once
## and are saved.

signal closed

var _music: VolumeBar
var _sound: VolumeBar


func _ready() -> void:
	GameSettings.load_settings()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiTheme.plate("panel", 34, 28))
	var v := Ui.column(14)
	v.custom_minimum_size.x = 440
	add_child(v)
	v.add_child(Ui.window_head("SETTINGS", func():
		visible = false
		closed.emit()))
	v.add_child(Rule.new())

	var mode := _option(v, "Display", GameSettings.MODE_NAMES, GameSettings.MODES.find(GameSettings.window_mode))
	var res_names := []
	for r in GameSettings.RESOLUTIONS:
		res_names.append("%d × %d" % [r.x, r.y])
	var res := _option(v, "Window size", res_names, GameSettings.RESOLUTIONS.find(GameSettings.resolution))
	var scale_names := []
	for s in GameSettings.UI_SCALES:
		scale_names.append("%d %%" % roundi(s * 100))
	var ui := _option(v, "Interface size", scale_names, GameSettings.UI_SCALES.find(GameSettings.ui_scale))
	_music = _volume(v, "Music", GameSettings.music, func(p: int): GameSettings.music = p)
	_sound = _volume(v, "Sound", GameSettings.sound, func(p: int): GameSettings.sound = p)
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


func _row(label: String) -> HBoxContainer:
	var row := Ui.row(4)
	var l := Ui.text(label, UiTheme.TEXT, 17)
	l.custom_minimum_size.x = 170
	row.add_child(l)
	return row


## A volume to drag. When everything is muted (M) both are off, and touching one brings the sound back.
func _volume(parent: Control, label: String, percent: int, set_it: Callable) -> VolumeBar:
	var row := _row(label)
	var bar := VolumeBar.new(0 if GameSettings.muted else percent)
	row.add_child(bar)
	parent.add_child(row)
	bar.changed.connect(func(p: int) -> void:
		set_it.call(p)
		GameSettings.apply_volume()
		if GameSettings.muted:
			for a in get_tree().get_nodes_in_group("game_audio"):
				a.toggle_mute()
			_music.show_percent(GameSettings.music)
			_sound.show_percent(GameSettings.sound))
	bar.chosen.connect(func() -> void:
		GameSettings.save_settings()
		get_tree().call_group("game_audio", "play", "click"))  # how loud that is
	return bar


func _option(parent: Control, label: String, items: Array, selected: int) -> OptionButton:
	var row := _row(label)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(240, 40)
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
