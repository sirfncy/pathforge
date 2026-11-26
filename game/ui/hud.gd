class_name GameHud
extends Control
## Spelets gränssnitt, i stil med Warcraft 3:
## - resursfält upptill (våg, nedräkning, resurser, liv) med knappar för paus, hastighet, ljud och meny
## - informationspanel nere till vänster för det som är valt (fabriken visar in -> ut som i Satisfactory)
## - kommandopanel nere till höger: Bygg öppnar byggmenyn med bild, namn och pris
## Gränssnittet ändrar aldrig simuleringen själv; det skickar signaler som main.gd gör om till kommandon.

signal build_chosen(id: String)
signal demolish_toggled
signal rotate_pressed
signal cancel_pressed
signal pause_toggled
signal speed_cycled
signal mute_toggled
signal recipe_chosen(cell: Vector2i, recipe: String)
signal demolish_selected
signal restart_pressed
signal quit_pressed
signal next_wave_pressed
signal minimap_jump(world_xz: Vector2)

var _world: SimWorld
var _thumbs: Thumbnails

# Övre fältet
var _wave_label: Label
var _next_label: Label
var _res := {}   # nyckel -> {"icon": TextureRect, "label": Label}
var _pause_btn: Button
var _speed_btn: Button
var _mute_btn: Button
var _next_wave_btn: Button
var minimap: Minimap

# Nedre delen
var _info_panel: PanelContainer
var _info_box: VBoxContainer
var _info_key := ""            # vad infopanelen visar just nu; byggs om när det ändras
var _info_refresh: Callable    # uppdaterar siffrorna i den byggda panelen
var _card_panel: PanelContainer
var _card_grid: GridContainer
var _card_title: Label
var _build_menu_open := false
var _build_cards := {}         # id -> Button
var _mode_label: Label

# Överlägg
var _toast: Label
var _toast_time := 0.0
var _wave_banner: Label
var _wave_banner_time := 0.0
var _last_wave := 0
var _end_panel: PanelContainer
var _end_title: Label
var _menu_panel: PanelContainer
var _help_panel: PanelContainer


func setup(world: SimWorld, thumbs: Thumbnails) -> void:
	_world = world
	_thumbs = thumbs
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_minimap()
	_build_info_panel()
	_build_command_card()
	_build_overlays()
	thumbs.ready_all.connect(_on_icons_ready)


## Ligger musen över gränssnittet? Då ska klick inte gå till spelplanen.
func is_mouse_over_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null and hovered != self


func show_toast(text: String, bad := true) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", UiTheme.BAD if bad else UiTheme.GOOD)
	_toast_time = 2.2


func toggle_help() -> void:
	_help_panel.visible = not _help_panel.visible


func toggle_menu() -> void:
	_menu_panel.visible = not _menu_panel.visible


func is_menu_open() -> bool:
	return _menu_panel.visible


func open_build_menu(open: bool) -> void:
	_build_menu_open = open
	_fill_command_card()


# ---------------------------------------------------------------- övre fältet

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)

	var waves := VBoxContainer.new()
	waves.add_theme_constant_override("separation", 0)
	_wave_label = Label.new()
	_wave_label.add_theme_font_size_override("font_size", 20)
	_wave_label.add_theme_color_override("font_color", UiTheme.GOLD)
	_next_label = Label.new()
	_next_label.add_theme_font_size_override("font_size", 14)
	_next_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	waves.add_child(_wave_label)
	waves.add_child(_next_label)
	waves.custom_minimum_size.x = 300
	row.add_child(waves)
	_next_wave_btn = _small_button("Nästa våg nu", "Kalla in nästa våg direkt [N]", func(): next_wave_pressed.emit())
	_next_wave_btn.custom_minimum_size = Vector2(130, 36)
	row.add_child(_next_wave_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	for key in ["item_mineral", "item_metal", "lives", "kills"]:
		row.add_child(_resource_chip(key))
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer2)

	_pause_btn = _small_button("Paus", "Pausa/fortsätt [Mellanslag]", func(): pause_toggled.emit())
	_speed_btn = _small_button("1×", "Spelhastighet [+]", func(): speed_cycled.emit())
	_mute_btn = _small_button("Ljud", "Ljud på/av [M]", func(): mute_toggled.emit())
	var help := _small_button("?", "Kortkommandon [H]", toggle_help)
	var menu := _small_button("Meny", "Meny [F10]", toggle_menu)
	for b in [_pause_btn, _speed_btn, _mute_btn, help, menu]:
		row.add_child(b)


func _resource_chip(key: String) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var symbol := Label.new()  # används tills ikonerna finns, och för liv/dödade
	symbol.add_theme_font_size_override("font_size", 20)
	match key:
		"lives":
			symbol.text = "♥"
			symbol.add_theme_color_override("font_color", Color(0.95, 0.3, 0.3))
			box.tooltip_text = "Liv. Varje monster som tar sig ut kostar ett."
		"kills":
			symbol.text = "☠"
			box.tooltip_text = "Dödade monster"
		"item_mineral":
			box.tooltip_text = "Mineraler i fabrikernas lager. Betalar torn och blir ammo."
		"item_metal":
			box.tooltip_text = "Metall i fabrikernas lager. Behövs till kanontorn och granater."
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 20)
	label.custom_minimum_size.x = 56
	box.add_child(icon)
	box.add_child(symbol)
	box.add_child(label)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	_res[key] = {"icon": icon, "symbol": symbol, "label": label}
	return box


func _small_button(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(54, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------ informationspanel

func _build_minimap() -> void:
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 10
	panel.offset_bottom = -10
	panel.offset_top = -10
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := UiTheme.panel_box()
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	minimap = Minimap.new()
	minimap.setup(_world)
	minimap.jump.connect(func(p: Vector2): minimap_jump.emit(p))
	panel.add_child(minimap)


func _build_info_panel() -> void:
	_info_panel = PanelContainer.new()
	_info_panel.anchor_top = 1.0
	_info_panel.anchor_bottom = 1.0
	_info_panel.offset_left = 10 + _world.grid.width * Minimap.CELL + 12 + 10
	_info_panel.offset_bottom = -10
	_info_panel.offset_top = -10
	_info_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info_panel.custom_minimum_size = Vector2(560, 180)
	_info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_info_panel)
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override("separation", 6)
	_info_panel.add_child(_info_box)


func _clear_info() -> void:
	for c in _info_box.get_children():
		c.queue_free()
	_info_refresh = Callable()


func _icon_rect(key: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = _thumbs.get_icon(key)
	return t


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", UiTheme.GOLD)
	return l


func _small(text: String, color := UiTheme.TEXT_DIM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	return l


## Bygger om infopanelen för det valda (eller det som pekas på).
func _update_info(selected: Variant, hover_text: String) -> void:
	var key := "none"
	if selected != null and _world.grid.in_bounds(selected) and _world.grid.get_cell(selected) != SimGrid.Cell.EMPTY:
		var b: SimBuilding = _world.buildings.get(selected)
		key = "%s:%s:%s" % [selected, BuildCatalog.id_for(_world, selected), b.recipe if b is SimFactory else ""]
	if key != _info_key:
		_info_key = key
		_clear_info()
		if key == "none":
			_fill_info_overview()
		else:
			_fill_info_building(selected)
	if _info_refresh.is_valid():
		_info_refresh.call(hover_text)


func _fill_info_overview() -> void:
	var head := _title("Pathforge")
	var line := _small("")
	var hint := _small("", UiTheme.TEXT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_box.add_child(head)
	_info_box.add_child(line)
	_info_box.add_child(hint)
	_info_refresh = func(hover_text: String) -> void:
		var started := _world.waves_started()
		if started < _world.waves.size():
			var w: Dictionary = _world.waves[started]
			head.text = "Nästa våg: %s" % w.name
			line.text = "%d monster · %d HP · %s" % [w.count, w.hp, _speed_word(w.speed)]
		else:
			head.text = "Sista vågen"
			line.text = "Håll ut!"
		hint.text = hover_text if hover_text != "" else "Bygg gruvor på noderna, dra band till en fabrik och vidare till tornen. Klicka på en byggnad för att se den."


func _speed_word(speed: int) -> String:
	if speed >= 90: return "mycket snabba"
	if speed >= 70: return "snabba"
	if speed >= 50: return "normal fart"
	return "långsamma"


func _fill_info_building(cell: Vector2i) -> void:
	var id := BuildCatalog.id_for(_world, cell)
	var entry := BuildCatalog.by_id(id)
	var b: SimBuilding = _world.buildings.get(cell)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_icon_rect(id, 56))
	var names := VBoxContainer.new()
	names.add_child(_title(entry.get("name", "?")))
	var desc := _small(entry.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	names.add_child(desc)
	header.add_child(names)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var demolish := Button.new()
	demolish.text = "Riv"
	demolish.tooltip_text = "Riv byggnaden [Delete]"
	demolish.focus_mode = Control.FOCUS_NONE
	demolish.pressed.connect(func(): demolish_selected.emit())
	header.add_child(demolish)
	_info_box.add_child(header)

	if b is SimFactory:
		_fill_factory(cell, b)
	elif b is SimTower:
		_fill_tower(b)
	elif b is SimMiner:
		_fill_miner(b)
	elif b is SimBelt:
		var l := _small("")
		_info_box.add_child(l)
		_info_refresh = func(_h: String) -> void:
			var belt := _world.buildings.get(cell) as SimBelt
			if belt != null:
				l.text = "Bär: %s" % (BuildCatalog.ITEM_NAMES.get(belt.item, "inget") if belt.item != SimBuilding.Item.NONE else "inget")


## Fabriken som i Satisfactory: receptval överst, råvaror till vänster, produkt till höger.
func _fill_factory(cell: Vector2i, f: SimFactory) -> void:
	var recipes := HBoxContainer.new()
	recipes.add_theme_constant_override("separation", 6)
	recipes.add_child(_small("Recept:"))
	for rid in SimRecipes.ORDER:
		var r: Dictionary = SimRecipes.RECIPES[rid]
		var btn := Button.new()
		btn.text = r.name
		btn.icon = _thumbs.get_icon(BuildCatalog.ITEM_ICON[r.out])
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(130, 34)
		btn.toggle_mode = true
		btn.button_pressed = rid == f.recipe
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): recipe_chosen.emit(cell, rid))
		recipes.add_child(btn)
	_info_box.add_child(recipes)

	var r: Dictionary = f.get_recipe()
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 14)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER

	var inputs := VBoxContainer.new()
	var in_labels := {}
	for item in r.inputs:
		var row := HBoxContainer.new()
		row.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 36))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -2)
		col.add_child(_small("%s · %d per sats" % [BuildCatalog.ITEM_NAMES[item], r.inputs[item]], UiTheme.TEXT))
		var stock := _small("")
		col.add_child(stock)
		row.add_child(col)
		inputs.add_child(row)
		in_labels[item] = stock
	flow.add_child(_framed(inputs, "IN"))

	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var arrow := Label.new()
	arrow.text = "➜"
	arrow.add_theme_font_size_override("font_size", 30)
	arrow.add_theme_color_override("font_color", UiTheme.GOLD)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110, 14)
	bar.show_percentage = false
	bar.max_value = r.ticks
	var secs := _small("%.1f s per sats" % (r.ticks / float(SimWorld.TICK_RATE)))
	var rate := _small("%d / min" % roundi(60.0 * SimWorld.TICK_RATE / r.ticks * r.out_count))
	for c in [arrow, bar, secs, rate]:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mid.add_child(c)
	flow.add_child(mid)

	var out := HBoxContainer.new()
	out.add_child(_icon_rect(BuildCatalog.ITEM_ICON[r.out], 48))
	var ocol := VBoxContainer.new()
	ocol.add_child(_small("%s · %d per sats" % [BuildCatalog.ITEM_NAMES[r.out], r.out_count], UiTheme.TEXT))
	var olabel := _small("")
	ocol.add_child(olabel)
	out.add_child(ocol)
	flow.add_child(_framed(out, "UT"))
	_info_box.add_child(flow)

	var warn := _small("", UiTheme.BAD)
	_info_box.add_child(warn)
	_info_refresh = func(_h: String) -> void:
		var fac := _world.buildings.get(cell) as SimFactory
		if fac == null:
			return
		for item in in_labels:
			var have := fac.stock(item)
			var lab: Label = in_labels[item]
			lab.text = "I lager: %d / %d" % [have, SimFactory.INPUT_MAX]
			lab.add_theme_color_override("font_color", UiTheme.TEXT_DIM if have > 0 else UiTheme.BAD)
		bar.value = fac.progress
		olabel.text = "Klara: %d / %d" % [fac.output, SimFactory.OUTPUT_MAX]
		var out_b: SimBuilding = _world.buildings.get(fac.front())
		if out_b == null:
			warn.text = "Inget band eller torn framför fabriken – produkterna stannar i lagret."
		elif fac.output >= SimFactory.OUTPUT_MAX:
			warn.text = "Utlagret är fullt."
		else:
			warn.text = ""


func _framed(content: Control, caption: String) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.05, 0.04, 0.03, 0.8), UiTheme.GOLD_DIM, 1))
	var v := VBoxContainer.new()
	var cap := _small(caption, UiTheme.GOLD)
	v.add_child(cap)
	v.add_child(content)
	panel.add_child(v)
	return panel


func _fill_tower(t: SimTower) -> void:
	var cell := t.cell
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_icon_rect(BuildCatalog.ITEM_ICON[t.ammo_item], 36))
	var col := VBoxContainer.new()
	var ammo_l := _small("", UiTheme.TEXT)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(220, 14)
	bar.show_percentage = false
	bar.max_value = SimTower.AMMO_MAX
	col.add_child(ammo_l)
	col.add_child(bar)
	row.add_child(col)
	_info_box.add_child(row)
	var stats := _small("Skada %d%s · Räckvidd %.1f rutor · %.1f skott/s" % [
		t.damage, " i område" if t.splash > 0 else "", t.range_units / float(SimWorld.UNIT),
		SimWorld.TICK_RATE / float(t.cooldown_ticks)], UiTheme.TEXT)
	_info_box.add_child(stats)
	var warn := _small("", UiTheme.BAD)
	_info_box.add_child(warn)
	_info_refresh = func(_h: String) -> void:
		var tw := _world.buildings.get(cell) as SimTower
		if tw == null:
			return
		ammo_l.text = "%s: %d / %d" % [BuildCatalog.ITEM_NAMES[tw.ammo_item], tw.ammo, SimTower.AMMO_MAX]
		bar.value = tw.ammo
		warn.text = "Slut på ammo! Dra ett band hit från en fabrik." if tw.ammo == 0 and not _world.infinite_ammo else ""


func _fill_miner(m: SimMiner) -> void:
	var cell := m.cell
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_icon_rect(BuildCatalog.ITEM_ICON[m.item], 40))
	var col := VBoxContainer.new()
	col.add_child(_small("Bryter %s · %d / min" % [BuildCatalog.ITEM_NAMES[m.item].to_lower(),
		60 * SimWorld.TICK_RATE / SimMiner.INTERVAL], UiTheme.TEXT))
	var buf := _small("")
	col.add_child(buf)
	row.add_child(col)
	_info_box.add_child(row)
	var warn := _small("", UiTheme.BAD)
	_info_box.add_child(warn)
	_info_refresh = func(_h: String) -> void:
		var mn := _world.buildings.get(cell) as SimMiner
		if mn == null:
			return
		buf.text = "I lager: %d / %d" % [mn.buffer, SimMiner.BUFFER_MAX]
		warn.text = "Lagret är fullt – inget tar emot framför gruvan." if mn.buffer >= SimMiner.BUFFER_MAX else ""


# -------------------------------------------------------------- kommandopanel

func _build_command_card() -> void:
	_card_panel = PanelContainer.new()
	_card_panel.anchor_left = 1.0
	_card_panel.anchor_right = 1.0
	_card_panel.anchor_top = 1.0
	_card_panel.anchor_bottom = 1.0
	_card_panel.offset_right = -10
	_card_panel.offset_bottom = -10
	_card_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_card_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card_panel)
	var v := VBoxContainer.new()
	_card_panel.add_child(v)
	var top := HBoxContainer.new()
	_card_title = _title("Kommandon")
	_card_title.add_theme_font_size_override("font_size", 18)
	top.add_child(_card_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_mode_label = _small("", UiTheme.GOLD)
	top.add_child(_mode_label)
	v.add_child(top)
	_card_grid = GridContainer.new()
	_card_grid.columns = 3
	_card_grid.add_theme_constant_override("h_separation", 6)
	_card_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(_card_grid)
	_fill_command_card()


func _fill_command_card() -> void:
	for c in _card_grid.get_children():
		c.queue_free()
	_build_cards.clear()
	if _build_menu_open:
		_card_title.text = "Bygg"
		for e in BuildCatalog.ENTRIES:
			var card := _build_card(e)
			_build_cards[e.id] = card
			_card_grid.add_child(card)
		_card_grid.add_child(_command_button("Tillbaka", "Esc", "Stäng byggmenyn", func(): cancel_pressed.emit()))
	else:
		_card_title.text = "Kommandon"
		_card_grid.add_child(_command_button("Bygg", "B", "Öppna byggmenyn", func(): open_build_menu(true)))
		_card_grid.add_child(_command_button("Riv", "X", "Riv byggnader: klicka eller dra över dem", func(): demolish_toggled.emit()))
		_card_grid.add_child(_command_button("Vrid", "R", "Vrid nästa byggnad (Shift+R åt andra hållet)", func(): rotate_pressed.emit()))
		_card_grid.add_child(_command_button("Paus", "Space", "Pausa eller fortsätt", func(): pause_toggled.emit()))
		_card_grid.add_child(_command_button("Fart", "+", "Växla spelhastighet 1× / 2× / 3×", func(): speed_cycled.emit()))
		_card_grid.add_child(_command_button("Hjälp", "H", "Visa kortkommandon", toggle_help))


func _command_button(text: String, key: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "%s\n[%s]" % [text, key]
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(118, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


## Kort i byggmenyn: bild, namn, pris och snabbtangent.
func _build_card(e: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 118)
	b.tooltip_text = "%s\n%s" % [e.name, e.desc]
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): build_chosen.emit(e.id))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	var icon := _icon_rect(e.id, 62)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var title := Label.new()
	title.text = e.name
	title.add_theme_font_size_override("font_size", 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title)
	var price := HBoxContainer.new()
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost := _world.cost_of(e.kind, e.tower)
	if cost.is_empty():
		var free := _small("Gratis", UiTheme.GOOD)
		free.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.add_child(free)
	for item in cost:
		var ic := _icon_rect(BuildCatalog.ITEM_ICON[item], 18)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.add_child(ic)
		var n := _small(str(cost[item]), UiTheme.TEXT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.set_meta("item", item)
		n.set_meta("amount", cost[item])
		price.add_child(n)
	v.add_child(price)
	b.add_child(v)
	var key := _small(OS.get_keycode_string(e.key), UiTheme.GOLD)
	key.position = Vector2(8, 4)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key)
	b.set_meta("price_box", price)
	return b


# ------------------------------------------------------------------ överlägg

func _build_overlays() -> void:
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 86
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)

	_wave_banner = Label.new()
	_wave_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_wave_banner.offset_top = -180
	_wave_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_banner.add_theme_font_size_override("font_size", 48)
	_wave_banner.add_theme_constant_override("outline_size", 10)
	_wave_banner.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.0))
	_wave_banner.add_theme_color_override("font_color", UiTheme.GOLD)
	_wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_banner.modulate.a = 0.0
	add_child(_wave_banner)

	_end_panel = _center_panel()
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 14)
	_end_title = _title("")
	_end_title.add_theme_font_size_override("font_size", 56)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_title)
	var again := _small_button("Spela igen", "[R]", func(): restart_pressed.emit())
	again.custom_minimum_size = Vector2(220, 48)
	ev.add_child(again)
	_end_panel.add_child(ev)

	_menu_panel = _center_panel()
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	mv.add_child(_title("Meny"))
	for spec in [["Fortsätt", toggle_menu], ["Starta om", func(): restart_pressed.emit()],
			["Kortkommandon", _help_from_menu],
			["Avsluta", func(): quit_pressed.emit()]]:
		var b := _small_button(spec[0], "", spec[1])
		b.custom_minimum_size = Vector2(240, 44)
		mv.add_child(b)
	_menu_panel.add_child(mv)

	_help_panel = _center_panel()
	var hv := VBoxContainer.new()
	hv.add_child(_title("Kortkommandon"))
	var txt := Label.new()
	txt.text = """B  byggmeny        1–6  välj byggnad direkt        N  nästa våg nu
R  vrid  (Shift+R åt andra hållet)
Dra med vänster musknapp  bygg band/staket i en rad
X  rivläge        Delete  riv vald byggnad
Högerklick / Esc  avbryt bygge eller val
Mellanslag  paus        +  / −  spelhastighet
WASD / pilar / musen mot kanten / mittenknapp  flytta kameran
Mushjul  zooma        M  ljud av/på        F10  meny"""
	txt.add_theme_font_size_override("font_size", 17)
	hv.add_child(txt)
	var close := _small_button("Stäng", "[H]", toggle_help)
	hv.add_child(close)
	_help_panel.add_child(hv)


func _help_from_menu() -> void:
	_menu_panel.visible = false
	toggle_help()


func _center_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := UiTheme.panel_box()
	sb.set_content_margin_all(24)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


func _on_icons_ready() -> void:
	for key in _res:
		var t: Texture2D = _thumbs.get_icon(key)
		if t != null:
			_res[key].icon.texture = t
			_res[key].symbol.visible = false
	_info_key = ""   # bygg om panelerna med ikoner
	_fill_command_card()


# -------------------------------------------------------------- uppdatering

## state: {"paused", "speed", "muted", "mode", "build_id", "dir", "selected", "hover_text"}
func refresh(state: Dictionary, delta: float) -> void:
	var started := _world.waves_started()
	_wave_label.text = "Byggtid" if started == 0 else "Våg %d / %d · %s" % [started, _world.waves.size(), _world.waves[started - 1].name]
	var next := _world.ticks_to_next_wave()
	if next >= 0:
		_next_label.text = "Nästa: %s om %d s" % [_world.waves[started].name, ceili(next / float(SimWorld.TICK_RATE))]
		_next_label.add_theme_color_override("font_color", UiTheme.BAD if next < 5 * SimWorld.TICK_RATE else UiTheme.TEXT_DIM)
	else:
		_next_label.text = "Sista vågen"
	_res.item_mineral.label.text = str(_world.stock(SimBuilding.Item.MINERAL))
	_res.item_metal.label.text = str(_world.stock(SimBuilding.Item.METAL))
	_res.lives.label.text = "%d" % _world.lives
	_res.lives.label.add_theme_color_override("font_color", UiTheme.BAD if _world.lives <= 5 else UiTheme.TEXT)
	_res.kills.label.text = str(_world.killed)

	_pause_btn.text = "Spela" if state.paused else "Paus"
	_next_wave_btn.disabled = next < 0 or _world.result != SimWorld.Result.PLAYING
	_speed_btn.text = "%d×" % state.speed
	_mute_btn.text = "Tyst" if state.muted else "Ljud"

	match state.mode:
		"build":
			var e := BuildCatalog.by_id(state.build_id)
			_mode_label.text = "Bygger: %s" % e.get("name", "")
		"demolish":
			_mode_label.text = "Rivläge"
		_:
			_mode_label.text = ""

	# Byggkort: markera valt och gråa pris man inte har råd med.
	for id in _build_cards:
		var card: Button = _build_cards[id]
		var e := BuildCatalog.by_id(id)
		var afford := _world.can_afford(e.kind, e.tower)
		card.modulate = Color(1, 1, 1) if afford else Color(0.75, 0.6, 0.6)
		var sel: bool = state.mode == "build" and state.build_id == id
		if sel:
			card.add_theme_stylebox_override("normal", _selected_box())
		else:
			card.remove_theme_stylebox_override("normal")
		for n in (card.get_meta("price_box") as HBoxContainer).get_children():
			if n.has_meta("item"):
				var ok := _world.stock(n.get_meta("item")) >= int(n.get_meta("amount"))
				(n as Label).add_theme_color_override("font_color", UiTheme.TEXT if ok else UiTheme.BAD)

	_update_info(state.selected, state.hover_text)

	# Toast och vågbanner tonar ut.
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
	if started > _last_wave:
		_last_wave = started
		_wave_banner.text = "Våg %d: %s" % [started, _world.waves[started - 1].name]
		_wave_banner_time = 3.0
	_wave_banner_time = maxf(_wave_banner_time - delta, 0.0)
	_wave_banner.modulate.a = clampf(_wave_banner_time / 0.8, 0.0, 1.0)

	match _world.result:
		SimWorld.Result.WON:
			_end_title.text = "Seger!"
			_end_title.add_theme_color_override("font_color", UiTheme.GOOD)
			_end_panel.visible = true
		SimWorld.Result.LOST:
			_end_title.text = "Förlust"
			_end_title.add_theme_color_override("font_color", UiTheme.BAD)
			_end_panel.visible = true
		_:
			_end_panel.visible = false


var _sel_box: StyleBoxFlat
func _selected_box() -> StyleBoxFlat:
	if _sel_box == null:
		_sel_box = UiTheme.panel_box(Color(0.4, 0.3, 0.12, 0.98), Color(1.0, 0.85, 0.4), 3)
		_sel_box.set_content_margin_all(6)
	return _sel_box
