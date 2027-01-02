extends Control
## Title screen: the key-art still as backdrop, the logo, and Play / Load / Settings / Quit. A newer
## version of the game is fetched meanwhile, and the corner tells how far it has come.

var _audio: GameAudio
var _updater: Updater
var _opened: Control  ## the window that is open


func _ready() -> void:
	# Developer flags (--demo-maze, --maze, ...) go straight to the game scene.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			get_tree().change_scene_to_file.call_deferred(Versions.GAME)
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

	var col := Ui.column(14)
	col.position = Vector2(90, 150)
	add_child(col)
	col.add_child(PathforgeLogo.new(142))
	var gap := Control.new()
	gap.custom_minimum_size.y = 36
	col.add_child(gap)

	var menu_panel := Ui.panel("panel", 28, 26)
	menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(menu_panel)
	var menu := Ui.column(10)
	menu_panel.add_child(menu)
	menu.add_child(_menu_button("PLAY", _on_play, "red"))
	# LOAD lists every saved game (with its version) to pick one from.
	var load_btn := _menu_button("LOAD", _open_load)
	load_btn.disabled = SimSave.list_saves().is_empty()
	menu.add_child(load_btn)
	menu.add_child(_menu_button("SETTINGS", _open_settings))
	menu.add_child(_menu_button("QUIT", func(): get_tree().quit()))
	# With a large interface on a low screen the column moves up, so that all of it is in view.
	var lift := func() -> void: col.position.y = clampf(get_viewport_rect().size.y - col.get_combined_minimum_size().y - 44.0, 8.0, 150.0)
	get_viewport().size_changed.connect(lift)
	lift.call_deferred()

	var ver := Ui.row(12)
	ver.add_child(Ui.text("%s – early build" % Versions.label(), UiTheme.TEXT_DIM, 13))
	ver.add_child(Ui.word_button("PATCH NOTES", _clicked(_open_notes), Vector2(104, 28), 15, "bare"))
	add_child(ver)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_updater = Updater.of(get_tree())
	var corner := UpdateCorner.new(_updater)
	add_child(corner)
	_updater.look()
	# A moment later, when the copy of the game that this one took over from has gone for sure.
	create_tween().tween_callback(Versions.tidy).set_delay(3.0)

	_audio = GameAudio.new()
	add_child(_audio)
	_audio.play_music("build")


func _menu_button(text: String, chosen: Callable, look := "button", side := Vector2(320, 60)) -> Button:
	return Ui.word_button(text, _clicked(chosen), side, 32, look)


## The same action, with a click.
func _clicked(then: Callable) -> Callable:
	return func() -> void:
		_audio.play("click")
		then.call()


func _open_notes() -> void:
	var col := _window("PATCH NOTES", 560)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 400
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	scroll.add_child(PatchNotes.list(540))


func _open_settings() -> void:
	var p := SettingsPanel.new()
	add_child(p)
	p.closed.connect(p.queue_free)


## A window over the dimmed screen, with its name at the top. Returns the column to fill.
func _window(text: String, wide: float) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	add_child(dim)
	_opened = dim
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	dim.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Ui.panel("panel", 34, 28)
	centre.add_child(panel)
	var col := Ui.column(14)
	col.custom_minimum_size.x = wide
	panel.add_child(col)
	col.add_child(Ui.window_head(text, _clicked(dim.queue_free)))
	col.add_child(Rule.new())
	return col


## Play opens a "New game" card: the seed (type one, or roll the dice), the difficulty and START.
func _on_play() -> void:
	var col := _window("NEW GAME", 340)
	col.add_child(Ui.caption("SEED", 14))
	var seed_row := Ui.row(8)
	col.add_child(seed_row)
	var field := LineEdit.new()
	field.custom_minimum_size = Vector2(0, 50)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_override("font", UiTheme.title_font())
	field.add_theme_font_size_override("font_size", 30)
	field.max_length = 12
	field.text = str(_random_seed())
	seed_row.add_child(field)
	var dice := Ui.glyph_button("dice", Vector2(50, 50), 28)
	dice.tooltip_text = "Random seed"
	dice.pressed.connect(_clicked(func(): field.text = str(_random_seed())))
	seed_row.add_child(dice)

	col.add_child(Ui.caption("DIFFICULTY", 14))
	var diff_row := Ui.row(8)
	col.add_child(diff_row)
	var levels: Array[Button] = []
	var show_diff := func() -> void:
		for i in levels.size():
			UiTheme.dress(levels[i], "chosen" if i == GameSession.difficulty else "button")
	for i in SimWorld.DIFFICULTY_NAMES.size():
		var b := Ui.word_button(SimWorld.DIFFICULTY_NAMES[i].to_upper(), _clicked(func():
			GameSession.difficulty = i
			show_diff.call()), Vector2(100, 46), 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		diff_row.add_child(b)
		levels.append(b)
	show_diff.call()

	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	col.add_child(gap)
	var begin := _clicked(func():
		Versions.new_game(get_tree(), _seed_from(field.text), GameSession.difficulty))
	col.add_child(Ui.word_button("START", begin, Vector2(0, 58), 32, "red"))
	field.text_submitted.connect(func(_t: String): begin.call())


func _random_seed() -> int:
	return randi_range(1, 999999)


## A typed seed: a number is used as it is, any other text is hashed. Never 0 (no terrain).
func _seed_from(text: String) -> int:
	var t := text.strip_edges()
	var v := int(t) if t.is_valid_int() else hash(t)
	v = absi(v)
	return v if v != 0 else 1


## The saved games, newest first: when it was saved, the wave and tier, whether the game did it by itself, and the version it goes on in.
## A save that is older than all versions there are is shown dimmed, saying so.
func _open_load() -> void:
	var col := _window("LOAD", 540)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 360
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var rows := Ui.column(8)
	rows.alignment = BoxContainer.ALIGNMENT_BEGIN
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for sv in SimSave.list_saves():
		var b := Ui.button(Vector2(0, 58))
		var line := Ui.row(16)
		var version := Versions.of_save(sv)
		var ink := UiTheme.TEXT if version != "" else UiTheme.TEXT_DIM
		line.add_child(Ui.heading("WAVE %d" % sv.wave, 24, ink))
		line.add_child(Ui.text("Tier %d" % sv.tier, ink, 15))
		var when := Ui.text(String(sv.saved_at).replace("T", "  "), UiTheme.TEXT_DIM, 15)
		when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(when)
		if sv.auto:
			line.add_child(Ui.text("Auto", UiTheme.TEXT_DIM, 13))
		line.add_child(Ui.text(version if version != "" else "old version", UiTheme.TEXT_DIM, 13))
		Ui.fill(b, line, 14)
		b.disabled = version == ""
		b.pressed.connect(_clicked(func():
			_opened.queue_free()  # the corner shows how its version comes, if it must be fetched
			_updater.go_on(sv)))
		rows.add_child(b)
