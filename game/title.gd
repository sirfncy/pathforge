extends Control
## Title screen: the key-art still as backdrop, the logo, and Play / Continue / Quit.

const GAME_SCENE := "res://game/main.tscn"

var _audio: GameAudio
var _continue_btn: Button


func _ready() -> void:
	# Developer flags (--demo-maze, --key-art, ...) go straight to the game scene.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
			return
	GameSettings.apply(get_tree())
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/title_backdrop.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Always cover the whole window, also after it is maximized or resized.
	var fit := func() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		size = get_viewport_rect().size
		bg.position = Vector2.ZERO
		bg.size = size
	get_viewport().size_changed.connect(fit)
	fit.call_deferred()

	# Darken toward the left so the logo and buttons read clearly.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.02, 0.025, 0.92))
	grad.set_color(1, Color(0.02, 0.02, 0.025, 0.0))
	grad.add_point(0.45, Color(0.02, 0.02, 0.025, 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var col := VBoxContainer.new()
	col.position = Vector2(90, 150)
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	col.add_child(PathforgeLogo.new(0.9))
	var gap := Control.new()
	gap.custom_minimum_size.y = 60
	col.add_child(gap)

	# Continue only when there is a saved game, and then first.
	if SimSave.has_save():
		_continue_btn = _menu_button("CONTINUE", _on_continue)
		col.add_child(_continue_btn)
	var play := _menu_button("PLAY", _on_play)
	col.add_child(play)
	col.add_child(_menu_button("SETTINGS", _open_settings))
	col.add_child(_menu_button("QUIT", func(): get_tree().quit()))

	var ver := Label.new()
	ver.text = "Pathforge – early build"
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 20
	ver.offset_right = 420
	ver.offset_top = -36
	add_child(ver)

	_audio = GameAudio.new()
	add_child(_audio)
	_audio.play_music("build")


func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(320, 58)
	b.add_theme_font_override("font", UiTheme.title_font())
	b.add_theme_font_size_override("font_size", 34)
	var normal := UiTheme.panel_box(Color(0, 0, 0, 0.0))
	normal.content_margin_left = 22
	var hover := UiTheme.panel_box(Color(UiTheme.GOLD, 0.22))
	hover.content_margin_left = 30
	hover.border_width_left = 4
	hover.border_color = UiTheme.GOLD
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())  # highlight only on hover
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.pressed.connect(func():
		_audio.play("click")
		cb.call())
	return b


func _open_settings() -> void:
	var p := SettingsPanel.new()
	add_child(p)
	p.closed.connect(p.queue_free)


func _on_play() -> void:
	GameSession.load_on_start = false
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_continue() -> void:
	GameSession.load_on_start = true
	get_tree().change_scene_to_file(GAME_SCENE)
