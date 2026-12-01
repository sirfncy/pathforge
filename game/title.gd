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


## Play opens a "New game" card: a live preview of the map for the seed on the left; on the
## right the seed (type one, or roll the dice), the difficulty (‹ Normal ›) and START.
func _on_play() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	var pbox := UiTheme.panel_box()
	pbox.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", pbox)
	dim.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	panel.add_child(cols)
	# The map preview, framed in bronze.
	var frame := PanelContainer.new()
	var fbox := UiTheme.panel_box(Color(0, 0, 0, 0.6), UiTheme.BRONZE, 2)
	fbox.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", fbox)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(190, 280)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(preview)
	cols.add_child(frame)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 16)
	right.custom_minimum_size.x = 300
	cols.add_child(right)
	var head_row := HBoxContainer.new()
	right.add_child(head_row)
	var head := Label.new()
	head.text = "NEW GAME"
	head.add_theme_font_override("font", UiTheme.title_font())
	head.add_theme_font_size_override("font_size", 40)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(head)
	var close := Button.new()
	close.text = "✕"
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 22)
	close.pressed.connect(func():
		_audio.play("click")
		dim.queue_free())
	head_row.add_child(close)
	# Seed: a big field with a dice button inside its row.
	right.add_child(_caption("SEED"))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	right.add_child(seed_row)
	var field := LineEdit.new()
	field.custom_minimum_size = Vector2(0, 48)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_override("font", UiTheme.title_font())
	field.add_theme_font_size_override("font_size", 30)
	field.max_length = 12
	field.text = str(_random_seed())
	seed_row.add_child(field)
	var dice := Button.new()
	dice.text = "⚄"
	dice.tooltip_text = "Random seed"
	dice.custom_minimum_size = Vector2(48, 48)
	dice.add_theme_font_size_override("font_size", 28)
	dice.focus_mode = Control.FOCUS_NONE
	seed_row.add_child(dice)
	# Difficulty: one selector, ‹ and › to step through.
	right.add_child(_caption("DIFFICULTY"))
	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(diff_row)
	var diff_label := Label.new()
	diff_label.custom_minimum_size.x = 180
	diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diff_label.add_theme_font_override("font", UiTheme.title_font())
	diff_label.add_theme_font_size_override("font_size", 30)
	var diff_colors := [UiTheme.GOOD, Color(1.0, 0.72, 0.3), UiTheme.BAD]
	var show_diff := func() -> void:
		diff_label.text = SimWorld.DIFFICULTY_NAMES[GameSession.difficulty].to_upper()
		diff_label.add_theme_color_override("font_color", diff_colors[GameSession.difficulty])
	for step in [-1, 1]:
		var arrow := Button.new()
		arrow.text = "‹" if step < 0 else "›"
		arrow.flat = true
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 34)
		arrow.pressed.connect(func():
			_audio.play("click")
			GameSession.difficulty = posmod(GameSession.difficulty + step, SimWorld.DIFFICULTY_NAMES.size())
			show_diff.call())
		diff_row.add_child(arrow)
		if step < 0:
			diff_row.add_child(diff_label)
	show_diff.call()
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	var start := Button.new()
	start.text = "START"
	start.custom_minimum_size = Vector2(0, 58)
	start.focus_mode = Control.FOCUS_NONE
	start.add_theme_font_override("font", UiTheme.title_font())
	start.add_theme_font_size_override("font_size", 32)
	var sstyles := UiTheme.game_button_styles(Color(0.55, 0.14, 0.1))
	for st in sstyles:
		start.add_theme_stylebox_override(st, sstyles[st])
	right.add_child(start)
	var begin := func() -> void:
		_audio.play("click")
		GameSession.map_seed = _seed_from(field.text)
		GameSession.load_on_start = false
		get_tree().change_scene_to_file(GAME_SCENE)
	start.pressed.connect(begin)
	field.text_submitted.connect(func(_t: String): begin.call())
	var refresh := func() -> void:
		preview.texture = _map_preview(_seed_from(field.text))
	field.text_changed.connect(func(_t: String): refresh.call())
	dice.pressed.connect(func():
		_audio.play("click")
		field.text = str(_random_seed())
		refresh.call())
	refresh.call()
	var centre := func() -> void:
		panel.reset_size()
		panel.position = (get_viewport_rect().size - panel.size) / 2.0
	centre.call_deferred()


func _caption(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	return l


## A small top-down picture of the map a seed makes: grass, the monsters' path, water,
## rock and the resource nodes.
func _map_preview(seed_value: int) -> ImageTexture:
	var w := SimWorld.new(38, 56, SimWaves.default_waves(), seed_value)
	var g := w.grid
	var img := Image.create(g.width, g.height, false, Image.FORMAT_RGB8)
	var on_path := {}
	for c in w.flow.path_from(w.spawn_cell):
		on_path[c] = true
	var ore_cols := {SimGrid.Ore.WOOD: Color(0.12, 0.3, 0.1), SimGrid.Ore.STONE: Color(0.72, 0.72, 0.7),
		SimGrid.Ore.MINERAL: Color(0.3, 0.85, 1.0), SimGrid.Ore.IRON: Color(0.7, 0.4, 0.25), SimGrid.Ore.AETHER: Color(1.0, 0.45, 0.95)}
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var col := Color(0.3, 0.45, 0.16) if (x + y) % 2 == 0 else Color(0.28, 0.43, 0.15)
			match g.get_cell(c):
				SimGrid.Cell.WATER: col = Color(0.2, 0.36, 0.45)
				SimGrid.Cell.ROCK: col = Color(0.38, 0.35, 0.33)
			if on_path.has(c):
				col = Color(0.7, 0.57, 0.38)
			var ore := g.get_resource(c)
			if ore != SimGrid.Ore.NONE:
				col = ore_cols.get(ore, col)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _random_seed() -> int:
	return randi_range(1, 999999)


## A typed seed: a number is used as it is, any other text is hashed. Never 0 (no terrain).
func _seed_from(text: String) -> int:
	var t := text.strip_edges()
	var v := int(t) if t.is_valid_int() else hash(t)
	v = absi(v)
	return v if v != 0 else 1


func _on_continue() -> void:
	GameSession.load_on_start = true
	get_tree().change_scene_to_file(GAME_SCENE)
