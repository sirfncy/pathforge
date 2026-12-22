class_name GameHud
extends Control
## The game's UI, in the style of Warcraft 3:
## - resource bar at the top (wave, countdown, resources, lives) with buttons for pause, speed, sound and menu
## - info panel at the bottom left for the current selection (the factory shows in -> out like Satisfactory)
## - command panel at the bottom right: Build opens the build menu with image, name and price
## The UI never changes the simulation itself; it emits signals that main.gd turns into commands.

signal build_chosen(id: String)
signal demolish_toggled
signal rotate_pressed
signal cancel_pressed
signal pause_toggled
signal speed_cycled
signal speed_selected(speed: int)
signal mute_toggled
signal recipe_chosen(cell: Vector2i, recipe: String)
signal demolish_selected
signal close_selected
signal restart_pressed
signal quit_pressed
signal next_wave_pressed
signal begin_pressed
signal save_pressed
signal load_pressed
signal upgrade_chosen(cell: Vector2i, to: String)
signal tier_up_pressed
signal research_chosen(stat: String)
signal miner_upgrade(cell: Vector2i)
signal item_take(where: String, cell: Vector2i)
signal item_slot_clicked(cell: Vector2i)
signal item_drag_start(where: String, cell: Vector2i)  ## an item pressed in its slot: carry it  ## the open tower's empty item slot was clicked
signal inventory_grab(slot: int)
signal inventory_release(over_ui: bool)
signal card_picked(i: int)  ## one of the offered item cards was chosen

var _world: SimWorld
var _thumbs: Thumbnails

# Top bar
var _next_label: Label
var _trait_row: HBoxContainer  ## the coming wave's monster traits, next to _next_label
var _trait_key := ""           ## what _trait_row shows now (rebuilt only when it changes)
var _wave_box: PanelContainer  ## next wave, and the "Start wave" button
var _wave_btn: Button
var _auto_toggle: CheckButton
var _quest_panel: PanelContainer  ## the current quest, top right under the lives
var _quest_box: VBoxContainer
var _quest_key := ""
var _time_label: Label
var _top_lives: Array  ## [box, number] in the top-right bar
var _top_kills: Array
var _top_res := {}  ## item -> [chip, label]: stock in the Town Hall and storehouses
var _fps_label: Label
var camera: Camera3D        ## set by main; used to place markers for towers off screen
var _edge_marks: Control    ## red markers at the screen edge pointing to empty towers

# Bottom section
var _info_panel: PanelContainer
var _info_box: VBoxContainer
var _info_key := ""            # what the info panel currently shows; rebuilt when it changes
var _info_refresh: Callable    # updates the numbers in the built panel
var _card_panel: PanelContainer
var _card_grid: GridContainer
var _card_title: Label
var _build_window: PanelContainer
var _build_list: VBoxContainer
var _build_scroll: ScrollContainer
var _build_cards := {}         # id -> Button (cards in the build window)
var _mode_label: Label
var _hotbar_slots := {}        # id -> Button
var _cat_btns := {}            # category -> Button
var _cat_panel: PanelContainer ## row of buildings for the open category
var _cat_row: HBoxContainer
var _open_cat := ""

# Overlays
var _toast: Label
var _toast_time := 0.0
var _wave_banner: Label
var _count_label: Label     ## big "5, 4, 3, 2, 1" before the first wave
var _coming_label: Label    ## "They are coming!"
var _coming_time := 0.0
var _wave_banner_time := 0.0
var _last_wave := 0
var _end_panel: PanelContainer
var _end_title: Label
var _end_sub: Label
var _end_stats: Label
var _end_tiles: HBoxContainer
var _blood: ColorRect
var _end_time := 0.0
var _menu_panel: PanelContainer
var _help_panel: PanelContainer
var _intro_panel: PanelContainer
var _load_btn: Button


## Hover tooltips: one floating, bronze-framed card that follows the mouse. tip() attaches
## it to a control; the builder fills the card each time the mouse enters.
var _tip: PanelContainer
var _tip_box: VBoxContainer
var _tip_owner: Control


func tip(ctrl: Control, build: Callable) -> void:
	ctrl.tooltip_text = ""
	ctrl.mouse_entered.connect(func(): _show_tip(ctrl, build))
	ctrl.mouse_exited.connect(func():
		if _tip_owner == ctrl:
			_hide_tip())


func _build_tip() -> void:
	_tip = PanelContainer.new()
	var sb := UiTheme.panel_box()
	sb.set_content_margin_all(12)
	_tip.add_theme_stylebox_override("panel", sb)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.top_level = true
	_tip.z_index = 100
	_tip.visible = false
	_tip_box = VBoxContainer.new()
	_tip_box.add_theme_constant_override("separation", 6)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_box.custom_minimum_size.x = 260
	_tip.add_child(_tip_box)
	add_child(_tip)


func _show_tip(ctrl: Control, build: Callable) -> void:
	for ch in _tip_box.get_children():
		ch.free()
	build.call(_tip_box)
	for ch in _tip_box.find_children("*", "Control", true, false):
		(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_owner = ctrl
	_tip.visible = true
	_tip.reset_size()
	_place_tip()


func _hide_tip() -> void:
	_tip.visible = false
	_tip_owner = null


func _place_tip() -> void:
	var vs := get_viewport_rect().size
	var p := get_viewport().get_mouse_position() + Vector2(18, 18)
	_tip.size = _tip.get_combined_minimum_size()
	p.x = minf(p.x, vs.x - _tip.size.x - 8)
	# In the lower half (the hotbar, the panels) always above the mouse, never flipping.
	if get_viewport().get_mouse_position().y > vs.y * 0.5 or p.y + _tip.size.y > vs.y - 8:
		p.y = maxf(get_viewport().get_mouse_position().y - _tip.size.y - 12, 8.0)
	_tip.position = p


## A tooltip heading: icon and name.
func _tip_head(box: VBoxContainer, icon: String, text: String, col: Color = UiTheme.TEXT) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_icon_rect(icon, 32))
	var nm := _title(text)
	nm.add_theme_font_size_override("font_size", 20)
	nm.add_theme_color_override("font_color", col)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(nm)
	box.add_child(head)


func setup(world: SimWorld, thumbs: Thumbnails) -> void:
	_world = world
	_thumbs = thumbs
	_shown_tier = world.tier
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_time_control()
	_build_info_panel()
	_build_command_card()
	_build_hotbar()
	_build_window_panel()
	_build_tip()
	_build_overlays()
	_build_inventory()
	_build_item_cards()
	_edge_marks = Control.new()
	_edge_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_marks.draw.connect(_draw_edge_marks)
	add_child(_edge_marks)
	thumbs.ready_all.connect(_on_icons_ready)


## Is the mouse over the UI? Then clicks should not reach the game board.
func is_mouse_over_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null and hovered != self


## Towers without ammo that are off screen get a red arrow at the nearest screen edge.
func _draw_edge_marks() -> void:
	return  # turned off: the off-screen arrows were more noise than help
	var rect := _edge_marks.get_rect().grow(-28.0)
	var center := rect.get_center()
	var col := Color(1.0, 0.22, 0.16, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0))
	for t in _world.towers:
		if t.has_ammo() or t.construction > 0:
			continue
		var p := camera.unproject_position(Vector3(t.cell.x + 0.5, 1.0, t.cell.y + 0.5)) / get_viewport().get_canvas_transform().get_scale()
		if rect.has_point(p):
			continue
		var dir := (p - center).normalized()
		var edge := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
		var side := dir.orthogonal()
		_edge_marks.draw_colored_polygon(PackedVector2Array([edge + dir * 14.0, edge - dir * 8.0 + side * 11.0, edge - dir * 8.0 - side * 11.0]), col)


var _chat: LineEdit
var _cheat_box: Label
const CHEATS := ["givemeeverything", "greedisgood", "allitems", "noammo", "killall", "unlocktier2", "unlocktier3", "unlocktier4", "unlocktier5"]


func open_chat() -> void:
	_chat.text = ""
	_chat.visible = true
	_chat.grab_focus()


func chat_open() -> bool:
	return _chat.visible


func _on_chat(text: String) -> void:
	_chat.visible = false
	_chat.release_focus()
	var t := text.strip_edges()
	if t == "":
		return
	if t.to_lower() in CHEATS:
		_world.queue_command({"type": "cheat", "code": t.to_lower()})
		show_toast("Cheat enabled: %s" % t.to_lower(), false)
	else:
		show_toast(t, false)


func show_toast(text: String, bad := true) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", UiTheme.BAD if bad else UiTheme.GOOD)
	_toast_time = 2.2


func toggle_help() -> void:
	_help_panel.visible = not _help_panel.visible


func toggle_menu() -> void:
	_menu_panel.visible = not _menu_panel.visible
	if _menu_panel.visible and _load_btn != null:
		_load_btn.disabled = not SimSave.has_save()


func is_menu_open() -> bool:
	return _menu_panel.visible


func open_build_menu(open: bool) -> void:
	# As tall as the window allows (up to 640 px of list).
	_build_scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 260.0, 240.0, 640.0)
	_build_window.visible = open


func is_build_menu_open() -> bool:
	return _build_window.visible


# ---------------------------------------------------------------- top bar

## Compact resource bar in the top right corner: wave, resources and small buttons in one row.
func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	var sb := UiTheme.panel_box()
	sb.content_margin_left = 10
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", sb)
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_right = -6
	bar.offset_top = 6
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)

	# Resources in store (Town Hall and storehouses), then lives and kills.
	for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON, SimBuilding.Item.AETHER]:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4)
		chip.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 20))
		var n := _small("0", UiTheme.TEXT)
		n.add_theme_font_size_override("font_size", 15)
		chip.add_child(n)
		chip.tooltip_text = "%s in store (Town Hall and storehouses)" % BuildCatalog.ITEM_NAMES[item]
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(chip)
		_top_res[item] = [chip, n]
	row.add_child(VSeparator.new())
	_top_lives = _stat_chip("♥", Color(0.95, 0.3, 0.3), "")
	_top_lives[0].tooltip_text = "Lives. Every monster that escapes costs one."
	_top_kills = _stat_chip("☠", UiTheme.TEXT_DIM, "")
	_top_kills[0].tooltip_text = "Monsters killed"
	row.add_child(_top_lives[0])
	row.add_child(_top_kills[0])
	row.add_child(VSeparator.new())
	var menu_btn := _small_button("", "Menu [F10]", toggle_menu)
	menu_btn.custom_minimum_size = Vector2(34, 30)
	var mc := CenterContainer.new()  # the icon, centred in the button
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(GlyphIcon.new("menu", 18))
	menu_btn.add_child(mc)
	row.add_child(menu_btn)

	# The quest panel, under the bar on the right.
	_quest_panel = PanelContainer.new()
	var qsb := UiTheme.panel_box()
	qsb.set_content_margin_all(10)
	_quest_panel.add_theme_stylebox_override("panel", qsb)
	_quest_panel.anchor_left = 1.0
	_quest_panel.anchor_right = 1.0
	_quest_panel.offset_right = -6
	_quest_panel.offset_top = 50
	_quest_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quest_panel.custom_minimum_size.x = 250
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quest_panel)
	_quest_box = VBoxContainer.new()
	_quest_box.add_theme_constant_override("separation", 4)
	_quest_panel.add_child(_quest_box)

	# Next wave, centred at the top.
	# Next wave, the button that starts it and the auto toggle, together at the top.
	_wave_box = PanelContainer.new()
	var wsb := UiTheme.panel_box()
	wsb.content_margin_left = 14
	wsb.content_margin_right = 8
	wsb.content_margin_top = 4
	wsb.content_margin_bottom = 4
	_wave_box.add_theme_stylebox_override("panel", wsb)
	_wave_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wave_box.offset_top = 6
	_wave_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_wave_box)
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 12)
	_wave_box.add_child(wrow)
	_next_label = Label.new()
	_next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_label.add_theme_font_override("font", UiTheme.title_font())
	_next_label.add_theme_font_size_override("font_size", 22)
	_next_label.add_theme_constant_override("outline_size", 6)
	_next_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_next_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrow.add_child(_next_label)
	_trait_row = HBoxContainer.new()
	_trait_row.add_theme_constant_override("separation", 6)
	_trait_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrow.add_child(_trait_row)
	_wave_btn = Button.new()
	_wave_btn.text = "Start wave"
	_wave_btn.tooltip_text = "Send the next wave now [N]"
	_wave_btn.focus_mode = Control.FOCUS_NONE
	_wave_btn.custom_minimum_size = Vector2(120, 34)
	_wave_btn.add_theme_font_override("font", UiTheme.title_font())
	_wave_btn.add_theme_font_size_override("font_size", 17)
	_style_game_button(_wave_btn, Color(0.55, 0.1, 0.07))
	_wave_btn.add_theme_color_override("font_color", Color.WHITE)
	_wave_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_wave_btn.pressed.connect(func(): next_wave_pressed.emit())
	wrow.add_child(_wave_btn)
	# "Auto" with a little toggle under it: on, the waves come by themselves.
	var auto_col := VBoxContainer.new()
	auto_col.add_theme_constant_override("separation", 0)
	auto_col.alignment = BoxContainer.ALIGNMENT_CENTER
	var auto_l := _small("Auto", Color.WHITE)
	auto_l.add_theme_font_size_override("font_size", 10)
	auto_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	auto_col.add_child(auto_l)
	_auto_toggle = CheckButton.new()
	_auto_toggle.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:  # just the switch, no button box
		_auto_toggle.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_auto_toggle.custom_minimum_size = Vector2(0, 0)
	_auto_toggle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the 4× switch, scaled down smoothly
	_auto_toggle.add_theme_icon_override("unchecked", _switch_icon(false))
	_auto_toggle.add_theme_icon_override("checked", _switch_icon(true))
	_auto_toggle.tooltip_text = "Start the waves automatically"
	_auto_toggle.toggled.connect(func(on: bool): _world.queue_command({"type": "auto_waves", "on": on}))
	auto_col.add_child(_auto_toggle)
	wrow.add_child(auto_col)


## The current quest and its steps, ticked off as they are done. Rebuilt only when it changes.
func _update_quest_panel() -> void:
	if not _world.quests or _world.quest >= SimWorld.QUEST_COUNT:
		_quest_panel.visible = false
		return
	_quest_panel.visible = true
	var steps := []  # [text, done]
	var q: String = SimWorld.QUESTS[_world.quest]
	match q:
		"miner_harvester":
			steps.append(["Build a Miner on a stone node", _world.has_plain_miner()])
			steps.append(["Build a Harvester on a wood node", _world.has_finished(SimHarvester)])
		"towers":
			for type in SimWorld.QUEST_TOWERS:
				var need: int = SimWorld.QUEST_TOWERS[type]
				var n := mini(_world.count_towers(type), need)
				steps.append(["Build %d %ss: %d / %d" % [need, SimTowerTypes.TYPES[type].name, n, need], n >= need])
		"wave3":
			steps.append(["Beat wave 3: %d / 3" % mini(_world.waves_cleared, 3), _world.waves_cleared >= 3])
		"town_hall":
			steps.append(["Build a Town Hall", false])
		"tier2", "tier3", "tier4", "tier5":
			var to := int(q.right(1))
			var need: int = SimTownHall.TIER_WAVES.get(to, 0)
			if need > 3:  # wave 3 has its own quest before the Town Hall
				steps.append(["Beat wave %d: %d / %d" % [need, mini(_world.waves_cleared, need), need], _world.waves_cleared >= need])
			var hall := _world.town_hall()
			var cost: Dictionary = SimTownHall.TIER_COSTS.get(to, {})
			for item in cost:
				var have: int = mini(hall.stock(item), cost[item]) if hall != null else 0
				steps.append(["Deliver %s to the Town Hall: %d / %d" % [BuildCatalog.ITEM_NAMES[item].to_lower(), have, cost[item]], have >= cost[item]])
			steps.append(["Upgrade it to Tier %d" % to, _world.tier >= to])
		"mineral_miner": steps.append(["Build a Miner on the mineral node", false])
		"slow_tower": steps.append(["Build a Slow Tower and feed it minerals", false])
		"item_factory": steps.append(["Build an Item Forger", false])
		"equip_item": steps.append(["Put an item on a tower", false])
		"sniper": steps.append(["Build a Sniper Tower", false])
		"aether_miner": steps.append(["Build a Miner on the aether node", false])
		"pump": steps.append(["Build a Water Pump next to water", false])
		"storm_tower": steps.append(["Build a Storm Tower", false])
	var key := "%d|%s" % [_world.quest, str(steps)]
	if key == _quest_key:
		return
	_quest_key = key
	for c in _quest_box.get_children():
		c.queue_free()
	var head := _small("QUEST %d / %d" % [_world.quest + 1, SimWorld.QUEST_COUNT], UiTheme.GOLD)
	head.add_theme_font_size_override("font_size", 11)
	_quest_box.add_child(head)
	for st in steps:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mark := _small("✓" if st[1] else "○", UiTheme.GOOD if st[1] else UiTheme.TEXT_DIM)
		mark.custom_minimum_size.x = 14
		row.add_child(mark)
		var ql := _small(st[0], UiTheme.TEXT_DIM if st[1] else UiTheme.TEXT)
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a narrow box: long steps wrap
		ql.custom_minimum_size.x = 200
		ql.add_theme_constant_override("line_spacing", -4)  # wrapped lines sit close together
		row.add_child(ql)
		_quest_box.add_child(row)


# ------------------------------------------------------------------ inventory

const ITEM_SLOT_SIZE := Vector2(190, 56)
var _tower_slot: Control  ## the open tower panel's empty item slot (a drop target)
var _tower_slot_cell := Vector2i.ZERO


func is_mouse_over_inventory() -> bool:
	return _inv_panel.visible and _inv_panel.get_global_rect().has_point(get_viewport().get_mouse_position())


## The tower whose empty item slot is under the mouse, or null.
func tower_slot_under_mouse() -> Variant:
	if _tower_slot != null and is_instance_valid(_tower_slot) and _tower_slot.is_visible_in_tree() \
			and _tower_slot.get_global_rect().has_point(get_viewport().get_mouse_position()):
		return _tower_slot_cell
	return null


## The player's tower items, in a column of slots on the left edge (like a bench of items).
## Press a slot and drag onto a tower, or click it and then click the tower.
var _inv_panel: PanelContainer
var _inv_slots: Array[Button] = []
var _inv_key := ""
var _drag_icon: TextureRect


func _build_inventory() -> void:
	_inv_panel = PanelContainer.new()
	var sb := UiTheme.panel_box()
	sb.set_content_margin_all(6)
	_inv_panel.add_theme_stylebox_override("panel", sb)
	_inv_panel.anchor_top = 1.0  # bottom-left corner
	_inv_panel.anchor_bottom = 1.0
	_inv_panel.offset_left = 8
	_inv_panel.offset_bottom = -8
	_inv_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	var head := _small("ITEMS", Color.WHITE)
	head.add_theme_font_size_override("font_size", 11)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var slots := GridContainer.new()  # two columns: short enough to stay clear of the info panel
	slots.columns = 2
	slots.add_theme_constant_override("h_separation", 5)
	slots.add_theme_constant_override("v_separation", 5)
	col.add_child(slots)
	for i in SimWorld.INVENTORY_SIZE:
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.focus_mode = Control.FOCUS_NONE
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(ic)
		b.add_child(center)
		var slot := i
		b.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					if slot < _world.inventory.size():
						inventory_grab.emit(slot)
				else:
					inventory_release.emit(_inv_panel.get_global_rect().has_point(get_viewport().get_mouse_position())))
		slots.add_child(b)
		_inv_slots.append(b)
		var inv_i: int = _inv_slots.size() - 1
		tip(b, func(box: VBoxContainer):
			if inv_i < _world.inventory.size():
				_item_tip(box, _world.inventory[inv_i], "Drag it onto a tower.")
			else:
				box.add_child(_small("Empty slot", UiTheme.TEXT_DIM)))
	_inv_panel.add_child(col)
	add_child(_inv_panel)
	_drag_icon = TextureRect.new()
	_drag_icon.custom_minimum_size = Vector2(56, 56)
	_drag_icon.size = Vector2(56, 56)
	_drag_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_icon.visible = false
	add_child(_drag_icon)


## Shows the items held, and the carried one following the mouse.
func _update_inventory(state: Dictionary) -> void:
	var carrying: String = state.get("carry_item", "")
	var carry_slot: int = state.get("carry_slot", -1)
	_inv_panel.visible = _world.quests == false or _world.tier >= 2 or not _world.inventory.is_empty() or not _world.ground_items.is_empty()
	var key := "%s|%d|%s" % [str(_world.inventory), carry_slot, _thumbs.get_icon("titem_" + SimItems.ORDER[-1]) != null]
	if key != _inv_key:
		_inv_key = key
		for i in _inv_slots.size():
			var b := _inv_slots[i]
			var ic: TextureRect = b.get_child(0).get_child(0)
			var it: String = _world.inventory[i] if i < _world.inventory.size() else ""
			ic.texture = _thumbs.get_icon("titem_" + it) if it != "" else null
			ic.modulate = Color(1, 1, 1, 0.3) if i == carry_slot else Color.WHITE
			var col: Color = TowerItemView.color_of(it) if it != "" else Color(1, 1, 1)
			var bsb := UiTheme.panel_box(Color(col, 0.16 if it != "" else 0.04), Color(col, 0.6 if it != "" else 0.12), 1)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, bsb)
	_drag_icon.visible = carrying != ""
	if carrying != "":
		_drag_icon.texture = _thumbs.get_icon("titem_" + carrying)
		_drag_icon.position = get_viewport().get_mouse_position() - Vector2(28, 28)


# ------------------------------------------------------------------ item cards
var _cards_layer: Control
var _cards_row: HBoxContainer
var _cards_key := ""


## Every fifth wave: three item cards over a dimmed screen; the player picks one.
func _build_item_cards() -> void:
	_cards_layer = ColorRect.new()
	_cards_layer.color = Color(0, 0, 0, 0.55)
	_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_cards_layer.visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_layer.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)
	var title := Label.new()
	title.text = "Pick one"
	title.add_theme_font_override("font", UiTheme.title_font())
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UiTheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 24)
	col.add_child(_cards_row)
	add_child(_cards_layer)


func _update_item_cards() -> void:
	var offer := _world.card_offer
	_cards_layer.visible = not offer.is_empty()
	var key := "%s|%s" % [str(offer), _thumbs.get_icon("titem_" + SimItems.ORDER[-1]) != null]
	if key == _cards_key:
		return
	_cards_key = key
	for c in _cards_row.get_children():
		c.queue_free()
	for i in offer.size():
		var it: String = offer[i]
		var tint := TowerItemView.color_of(it)
		var b := Button.new()
		b.custom_minimum_size = Vector2(250, 340)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", UiTheme.panel_box(Color(0.04, 0.05, 0.06, 0.95), Color(UiTheme.BRONZE, 0.7), 3))
		b.add_theme_stylebox_override("hover", UiTheme.panel_box(Color(tint * 0.25, 0.97), UiTheme.BRONZE, 3))
		b.add_theme_stylebox_override("pressed", UiTheme.panel_box(Color(tint * 0.35, 0.97), UiTheme.BRONZE.lightened(0.3), 3))
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 28
		v.offset_right = -28
		v.offset_top = 36
		v.offset_bottom = -28
		v.add_theme_constant_override("separation", 18)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(112, 112)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = _thumbs.get_icon("titem_" + it)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
		var name_l := Label.new()
		name_l.text = SimItems.item_name(it)
		name_l.add_theme_font_size_override("font_size", 20)
		name_l.add_theme_color_override("font_color", tint.lightened(0.35))
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(name_l)
		var eff := Label.new()
		eff.text = SimItems.ITEMS[it].effect
		eff.add_theme_font_size_override("font_size", 14)
		eff.add_theme_color_override("font_color", UiTheme.TEXT)
		eff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(eff)
		b.add_child(v)
		var idx := i
		b.pressed.connect(func() -> void: card_picked.emit(idx))
		_cards_row.add_child(b)


## FPS counter in the top-left corner.
func _build_time_control() -> void:
	_fps_label = Label.new()
	_fps_label.position = Vector2(10, 28)
	_fps_label.add_theme_font_size_override("font_size", 12)
	_fps_label.add_theme_color_override("font_color", Color(UiTheme.TEXT_DIM, 0.8))
	_fps_label.add_theme_constant_override("outline_size", 4)
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps_label)
	_time_label = Label.new()  # game time, above the FPS
	_time_label.position = Vector2(10, 8)
	_time_label.add_theme_font_size_override("font_size", 14)
	_time_label.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.85))
	_time_label.add_theme_constant_override("outline_size", 4)
	_time_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_label.tooltip_text = "Game time"
	add_child(_time_label)
	var seed_l := Label.new()
	seed_l.position = Vector2(10, 44)
	seed_l.add_theme_font_size_override("font_size", 12)
	seed_l.add_theme_color_override("font_color", Color(UiTheme.TEXT_DIM, 0.8))
	seed_l.add_theme_constant_override("outline_size", 4)
	seed_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	seed_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_l.text = "Seed %d" % _world.map_seed if _world.map_seed != 0 else ""
	add_child(seed_l)


func _small_button(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(24, 22)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------ info panel

func _build_info_panel() -> void:
	# The selected building's panel: centred at the bottom, just above the hotbar.
	_info_panel = PanelContainer.new()
	_info_panel.anchor_top = 1.0
	_info_panel.anchor_bottom = 1.0
	_info_panel.anchor_left = 0.5
	_info_panel.anchor_right = 0.5
	_info_panel.offset_left = 0
	_info_panel.offset_right = 0
	_info_panel.offset_bottom = -118
	_info_panel.offset_top = -118
	_info_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_info_panel.custom_minimum_size = BUILDING_PANEL_SIZE
	_info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var ipb := UiTheme.panel_box()
	ipb.set_content_margin_all(18)
	_info_panel.add_theme_stylebox_override("panel", ipb)
	add_child(_info_panel)
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override("separation", 12)
	_info_panel.add_child(_info_box)


func _clear_info() -> void:
	for c in _info_box.get_children():
		_info_box.remove_child(c)  # gone at once, so the new rows start at index 0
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
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", UiTheme.TEXT)
	return l


## A small on/off switch drawn in code: a light grey track with a bronze border (so it reads on the dark bar),
## the game's red when on, with a white knob.
func _switch_icon(on: bool) -> ImageTexture:
	const SS := 4  # drawn at 4× and shown at 24×13, so it stays sharp on high-density screens
	var w := 24.0
	var h := 13.0
	var img := Image.create(int(w) * SS, int(h) * SS, false, Image.FORMAT_RGBA8)
	var track := UiTheme.GOLD if on else Color(0.42, 0.42, 0.45)
	var border := UiTheme.BRONZE.lightened(0.25)
	var r := h / 2.0
	var knob_x := (w - r) if on else r
	var aa := 1.0 / SS  # one real pixel of edge softening
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x + 0.5, y + 0.5) / SS
			var cx := clampf(p.x, r, w - r)
			var d_track := p.distance_to(Vector2(cx, r)) - r          # rounded track
			var d_knob := p.distance_to(Vector2(knob_x, r)) - (r - 2.5)  # knob, inset inside the border
			var c := track.lerp(border, clampf((d_track + 1.0) / aa + 0.5, 0.0, 1.0))  # a 1 px bronze border
			c.a = clampf(0.5 - d_track / aa, 0.0, 1.0)
			c = c.lerp(Color(0.95, 0.95, 0.95, 1.0), clampf(0.5 - d_knob / aa, 0.0, 1.0))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(int(w), int(h)))
	return tex


## Traits as chips beside the wave label: the shown wave's, then the coming one's
## ("Next:") while a wave runs.
func _update_trait_row(started: int, running: bool) -> void:
	var now: Array = _wave_traits(started - 1) if running else _wave_traits(started)
	var nxt: Array = _wave_traits(started) if running else []
	var key := "%d %s %s %s" % [started, running, now, nxt]
	if key == _trait_key:
		return
	_trait_key = key
	for c in _trait_row.get_children():
		c.queue_free()
	_trait_row.visible = not now.is_empty() or not nxt.is_empty()
	for tr in SimTraits.MONSTER_ORDER:
		if now.has(tr):
			_trait_row.add_child(_monster_trait_chip(tr))
	if not nxt.is_empty():
		_trait_row.add_child(_small("Next:", Color.WHITE))
		for tr in SimTraits.MONSTER_ORDER:
			if nxt.has(tr):
				_trait_row.add_child(_monster_trait_chip(tr))


func _wave_traits(i: int) -> Array:
	return _world.waves[i].get("traits", []) if i >= 0 and i < _world.waves.size() else []


func _monster_trait_chip(tr: String) -> Control:
	var info: Dictionary = SimTraits.MONSTER[tr]
	var ctr: Dictionary = SimTraits.TOWER[info.counter]
	var chip := _trait_chip(info.name, ctr.color)
	tip(chip, func(box: VBoxContainer):
		var hd := _title(info.name)
		hd.add_theme_font_size_override("font_size", 20)
		box.add_child(hd)
		box.add_child(_small(info.desc, UiTheme.TEXT))
		box.add_child(_trait_chip(ctr.name, ctr.color))
		var names: Array[String] = []
		for id in SimTraits.towers_with(info.counter):
			names.append(SimTowerTypes.TYPES[id].name)
		var l := _small(", ".join(names), UiTheme.TEXT_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 240
		box.add_child(l))
	return chip


## A small coloured tag: a monster trait (coloured by its counter) or a tower trait.
func _trait_chip(text: String, col: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9)
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", sb)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := _small(text, col)
	l.add_theme_font_size_override("font_size", 12)
	chip.add_child(l)
	return chip


## A tower type's traits as a row of chips (empty when it has none).
func _tower_trait_row(type: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for tr in SimTraits.tower_traits(type):
		var info: Dictionary = SimTraits.TOWER[tr]
		var chip := _trait_chip(info.name, info.color)
		chip.tooltip_text = info.desc
		row.add_child(chip)
	return row


func _small(text: String, color := UiTheme.TEXT_DIM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	return l


## Every building's panel has this size (the largest one's), so small ones feel roomy.
const BUILDING_PANEL_SIZE := Vector2(720, 450)


## Rebuilds the info panel for the selection (or whatever is hovered).
func _update_info(selected: Variant, hover_text: String) -> void:
	var key := "none"
	if selected != null and _world.grid.in_bounds(selected) and _world.grid.get_cell(selected) != SimGrid.Cell.EMPTY:
		var b: SimBuilding = _world.buildings.get(selected)
		key = "%s:%s:%s" % [selected, BuildCatalog.id_for(_world, selected), b.recipe if b is SimFactory else ""]
		if b != null and b.construction > 0:
			key += ":building"
		if b is SimMiner:
			key += ":L%d" % b.level
		if b is SimTower:
			key += ":%d:%d:%s:%d" % [b.level(), _world.tier, b.item, b.ammo_pick]
		elif b is SimWorkshop:
			key += ":%s" % b.held
		elif b is SimTownHall:
			key += ":%d" % _world.tier
	if key != _info_key:
		_info_key = key
		_info_panel.visible = true  # the overview hides it when there is nothing to show
		_clear_info()
		_info_panel.custom_minimum_size = Vector2(0, 54) if key == "none" else BUILDING_PANEL_SIZE
		_info_box.alignment = BoxContainer.ALIGNMENT_CENTER if key == "none" else BoxContainer.ALIGNMENT_BEGIN
		# Shrink or grow from the bottom-left corner, keeping the same 10 px margin.
		_info_panel.offset_top = _info_panel.offset_bottom
		_info_panel.offset_right = _info_panel.offset_left
		if key == "none":
			_fill_info_overview()
		else:
			_fill_info_building(selected)
			# Same size for every building: the content sits in the middle, under the header.
			for k in 2:
				var pad := Control.new()
				pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
				pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_info_box.add_child(pad)
				if k == 0:
					_info_box.move_child(pad, 1)
	if _info_refresh.is_valid():
		_info_refresh.call(hover_text)


## Nothing selected: the panel only shows what the mouse is over (hidden otherwise).
func _fill_info_overview() -> void:
	var hint := _small("", UiTheme.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 260
	_info_box.add_child(hint)
	_info_refresh = func(hover_text: String) -> void:
		hint.text = ""
		_info_panel.visible = false  # no hover help text in the corner


## [box, number label]
func _stat_chip(symbol: String, color: Color, caption: String) -> Array:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var sym := Label.new()
	sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sym.text = symbol
	sym.add_theme_font_size_override("font_size", 18)
	sym.add_theme_color_override("font_color", color)
	box.add_child(sym)
	var n := _title("0")
	n.add_theme_font_size_override("font_size", 20)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(n)
	if caption == "":
		return [box, n]
	var cap := _small(caption)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(cap)
	return [box, n]


func _speed_word(speed: int) -> String:
	if speed >= 90: return "very fast"
	if speed >= 70: return "fast"
	if speed >= 50: return "normal speed"
	return "slow"


var _title_row: HBoxContainer  ## the selected building's name row (the level bar goes there)


func _fill_info_building(cell: Vector2i) -> void:
	var id := BuildCatalog.id_for(_world, cell)
	var entry := BuildCatalog.info(id)
	var b: SimBuilding = _world.buildings.get(cell)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_icon_rect(id, 56))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER  # title and tag level with the icon's middle
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	var title_l := _title(entry.get("name", "?"))
	title_l.mouse_filter = Control.MOUSE_FILTER_STOP
	var tip_name: String = entry.get("name", "?")
	var tip_desc: String = entry.get("desc", "")
	if tip_desc != "":
		tip(title_l, func(box: VBoxContainer):
			_tip_head(box, id, tip_name)
			box.add_child(_small(tip_desc, UiTheme.TEXT)))
	title_row.add_child(title_l)
	var badge := ""
	if b is SimTower and b.ammo_item != SimBuilding.Item.NONE:
		badge = "LEVEL %d" % b.level()
	elif b is SimTownHall:
		badge = "TIER %d" % _world.tier
	if badge != "":
		title_row.add_child(_badge(badge))
	if b is SimTower:
		var trow := _tower_trait_row(b.type)
		trow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(trow)
	names.add_child(title_row)
	_title_row = title_row
	header.add_child(names)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var demolish := Button.new()
	demolish.tooltip_text = "Demolish this building [Delete]"
	demolish.focus_mode = Control.FOCUS_NONE
	demolish.custom_minimum_size = Vector2(42, 42)
	var dg := GlyphIcon.new("trash", 24)
	dg.color = UiTheme.BAD
	var dc := CenterContainer.new()
	dc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dc.add_child(dg)
	demolish.add_child(dc)
	demolish.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	demolish.add_theme_color_override("font_color", UiTheme.BAD)
	demolish.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_style_game_button(demolish, Color(0.3, 0.07, 0.06))
	demolish.pressed.connect(func(): demolish_selected.emit())
	header.add_child(demolish)
	var close := Button.new()  # close the panel
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(42, 42)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.add_theme_font_size_override("font_size", 20)
	close.pressed.connect(func(): close_selected.emit())
	header.add_child(close)
	_info_box.add_child(header)

	if b != null and b.construction > 0:
		# One tall bar with the text inside it.
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(340, 30)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # half the panel, in the middle
		bar.max_value = maxi(b.construction_total, 1)
		bar.show_percentage = false
		var lab := Label.new()
		lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 14)
		lab.add_theme_color_override("font_color", Color.WHITE)
		lab.add_theme_constant_override("outline_size", 4)
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
		# A warm bronze fill with soft diagonal stripes gliding along it and a sheen sweeping over.
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.72, 0.46, 0.18)
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fill)
		var stripes := ColorRect.new()
		stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = _stripe_shader()
		stripes.material = sm
		bar.add_child(stripes)
		bar.move_child(stripes, 0)
		bar.add_child(lab)
		_info_box.add_child(bar)
		_info_refresh = func(_h: String) -> void:
			var bb: SimBuilding = _world.buildings.get(cell)
			if bb == null:
				return
			bar.value = bb.construction_total - bb.construction
			stripes.position = Vector2.ZERO
			stripes.size = Vector2(bar.size.x * bar.value / bar.max_value, bar.size.y)
			lab.text = "Under construction  ·  %d %%" % roundi(100.0 * bar.value / bar.max_value)
		return
	if b is SimWorkshop:
		_fill_item_factory(cell)
	elif b is SimFactory:
		_fill_factory(cell, b)
	elif b is SimTower and b.is_aura():
		_fill_aura(b)
	elif b is SimTower:
		_fill_tower(b)
	elif b is SimMiner:
		_fill_miner(b)
	elif b is SimEater:
		_fill_eater(b)
	elif b is SimStorehouse:
		_fill_storehouse(b)
	elif b is SimTownHall:
		_fill_town_hall()
	elif b is SimAcademy:
		_fill_academy()
	elif b is SimPipe or b is SimPump:
		var wet: bool = _world.water.has(cell)
		if b is SimPump:  # the pump's water is counted at its outlet, where the pipes join
			wet = b.construction <= 0 and _world.water.has((b as SimPump).outlet())
		# A glass section of pipe between two copper flanges: water streams through it,
		# rippling and bubbling, when it is joined to a pump; otherwise it is an empty tube.
		var pipe_row := HBoxContainer.new()
		pipe_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pipe_row.add_theme_constant_override("separation", 0)
		var copper := StyleBoxFlat.new()
		copper.bg_color = Color(0.72, 0.45, 0.25)
		copper.set_corner_radius_all(4)
		copper.border_color = Color(0.45, 0.26, 0.13)
		copper.set_border_width_all(2)
		for side in 2:
			var flange := Panel.new()
			flange.custom_minimum_size = Vector2(16, 46)
			flange.add_theme_stylebox_override("panel", copper)
			if side == 1:
				var tube := Panel.new()
				tube.custom_minimum_size = Vector2(320, 32)
				tube.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				var glass := StyleBoxFlat.new()
				glass.bg_color = Color(0.1, 0.12, 0.14)
				glass.border_color = Color(0.45, 0.26, 0.13)
				glass.border_width_top = 2
				glass.border_width_bottom = 2
				tube.add_theme_stylebox_override("panel", glass)
				tube.clip_contents = true
				var inner := ColorRect.new()
				inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				inner.offset_top = 2
				inner.offset_bottom = -2
				inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var fm := ShaderMaterial.new()
				fm.shader = _water_shader()
				fm.set_shader_parameter("wet", wet)
				inner.material = fm
				tube.add_child(inner)
				pipe_row.add_child(tube)
			pipe_row.add_child(flange)
		_info_box.add_child(pipe_row)
		var pl := _small("Water flowing" if wet else "Empty", UiTheme.GOOD if wet else UiTheme.TEXT_DIM)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_info_box.add_child(pl)
	elif b is SimSplitter:
		# A little map of the splitter: items come in at the bottom; the three outputs sit
		# around it. Click one to shut it (red cross) or open it again (blue arrow).
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		var toggles := {}
		var layout := ["", "front", "", "left", "core", "right", "", "in", ""]
		for slot in layout:
			match slot:
				"":
					var sp_gap := Control.new()
					sp_gap.custom_minimum_size = Vector2(54, 54)
					grid.add_child(sp_gap)
				"core":
					var core := _icon_rect("splitter", 54)
					grid.add_child(core)
				"in":
					var inl := _small("▲", PORT_IN)
					inl.custom_minimum_size = Vector2(54, 54)
					inl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					inl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					inl.add_theme_font_size_override("font_size", 26)
					grid.add_child(inl)
				_:
					var tb := Button.new()
					tb.custom_minimum_size = Vector2(54, 54)
					tb.focus_mode = Control.FOCUS_NONE
					tb.add_theme_font_size_override("font_size", 28)
					tb.tooltip_text = "%s output – click to open or shut" % slot.capitalize()
					var which: String = slot
					tb.pressed.connect(func(): _world.queue_command({"type": "splitter_toggle", "cell": cell, "side": which}))
					grid.add_child(tb)
					toggles[slot] = tb
		var holder := CenterContainer.new()
		holder.add_child(grid)
		_info_box.add_child(holder)
		var glyph := {"front": "▲", "left": "◀", "right": "▶"}
		var open_box := UiTheme.game_button_styles(Color(0.12, 0.3, 0.42))
		var shut_box := UiTheme.game_button_styles(Color(0.32, 0.08, 0.07))
		_info_refresh = func(_h: String) -> void:
			var sp := _world.buildings.get(cell) as SimSplitter
			if sp != null:
				for which in toggles:
					var open := not sp.is_closed(SimSplitter.side_of(sp.dir, which))
					var tb: Button = toggles[which]
					if (tb.has_meta("open") and tb.get_meta("open") == open):
						continue
					tb.set_meta("open", open)
					tb.text = glyph[which] if open else "✕"
					tb.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0) if open else Color(1.0, 0.4, 0.35))
					tb.add_theme_color_override("font_hover_color", Color.WHITE)
					var styles: Dictionary = open_box if open else shut_box
					for st in styles:
						tb.add_theme_stylebox_override(st, styles[st])
	elif b is SimBelt:
		# How much of the belt's capacity is in use: a gauge, "used / max" items per minute.
		var bl := b as SimBelt
		var cap: float = [60.0, 60.0, 90.0, 120.0][bl.tier]  # items per minute at full speed
		var gauge := ProgressBar.new()
		gauge.show_percentage = false
		gauge.custom_minimum_size = Vector2(340, 30)  # like the construction bar
		gauge.max_value = cap
		var gl := _small("", Color.WHITE)
		gl.add_theme_font_size_override("font_size", 14)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gl.add_theme_constant_override("outline_size", 4)
		gl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		gauge.add_child(gl)
		var grow := HBoxContainer.new()
		grow.alignment = BoxContainer.ALIGNMENT_CENTER
		grow.add_child(gauge)
		_info_box.add_child(grow)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.set_corner_radius_all(3)
		gauge.add_theme_stylebox_override("fill", fill_sb)
		# Measured in game ticks (right at any game speed, and while paused) over a sliding
		# window of about ten seconds, so the reading settles on a steady value.
		var samples: Array = []  # [tick, items passed so far]
		var st := {"rate": 0.0}
		_info_refresh = func(_h: String) -> void:
			var belt := _world.buildings.get(cell) as SimBelt
			if belt == null:
				return
			if samples.is_empty() or samples[-1][0] != _world.tick:
				samples.append([_world.tick, belt.passed])
			while samples.size() > 2 and _world.tick - samples[1][0] >= 10 * SimWorld.TICK_RATE:
				samples.pop_front()
			var span: int = _world.tick - samples[0][0]
			if span >= SimWorld.TICK_RATE:  # at least a second of data
				var per_min: float = (belt.passed - samples[0][1]) * 60.0 * SimWorld.TICK_RATE / span
				if per_min >= cap * 0.95:
					per_min = cap  # a full belt: exactly its capacity
				st.rate = per_min
			var share: float = st.rate / maxf(cap, 1.0)
			gauge.value = st.rate
			gl.text = "%.0f / %.0f per min" % [st.rate, cap]
			fill_sb.bg_color = UiTheme.GOOD.lerp(UiTheme.BAD, clampf((share - 0.6) / 0.4, 0.0, 1.0))  # green, red when full


## A tower item's slot: its icon, name and effect, and a button to take it.
var _stripes: Shader
var _water: Shader


## Water streaming to the right with ripples and glints: the inside of a pipe that is full.
func _water_shader() -> Shader:
	if _water == null:
		_water = Shader.new()
		_water.code = """shader_type canvas_item;
uniform bool wet = true;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	// Round-tube shading: darker at the top and bottom edges, a soft highlight band.
	float y = UV.y;
	float round_shade = 1.0 - pow(abs(y - 0.5) * 2.0, 2.0) * 0.55;
	float sheen = exp(-pow((y - 0.28) * 9.0, 2.0));
	if (!wet) {
		vec3 empty = vec3(0.13, 0.15, 0.17) * round_shade + sheen * 0.18;
		COLOR = vec4(empty, 1.0);
	} else {
		float x = FRAGCOORD.x;
		float flow = x * 0.045 - TIME * 2.4;
		float waves = sin(flow + sin(x * 0.013 - TIME) * 1.5) * 0.5 + 0.5;
		float fine = sin(x * 0.12 - TIME * 5.0 + y * 4.0) * 0.5 + 0.5;
		vec3 deep = vec3(0.05, 0.28, 0.62);
		vec3 bright = vec3(0.3, 0.72, 1.0);
		vec3 col = mix(deep, bright, waves * 0.55 + fine * 0.15) * round_shade;
		// Little bubbles drifting along with the stream.
		vec2 cell = vec2(floor((x - TIME * 70.0) / 22.0), floor(y * 3.0));
		float rnd = hash(cell);
		vec2 local = vec2(fract((x - TIME * 70.0) / 22.0), fract(y * 3.0));
		float bubble = rnd > 0.72 ? smoothstep(0.22, 0.12, distance(local, vec2(0.5, 0.5 + (rnd - 0.86) * 2.0))) : 0.0;
		col += bubble * 0.35 + sheen * 0.35;
		COLOR = vec4(col, 1.0);
	}
}
"""
	return _water


## Soft diagonal stripes that glide to the right, with a slow sheen: for building progress.
func _stripe_shader() -> Shader:
	if _stripes == null:
		_stripes = Shader.new()
		_stripes.code = """shader_type canvas_item;
void fragment() {
	float s = fract((FRAGCOORD.x + FRAGCOORD.y - TIME * 30.0) / 18.0);
	float band = smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.5, 0.58, s));
	float sheen = exp(-pow((fract(TIME * 0.35) * 1.6 - 0.3 - UV.x) * 6.0, 2.0));
	float top = 1.0 - UV.y;
	COLOR = vec4(1.0, 0.92, 0.75, band * 0.16 + sheen * 0.22 + top * 0.08);
}
"""
	return _stripes


func _item_slot(where: String, cell: Vector2i, item: String, empty_text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if item == "":
		# An empty socket: a dashed-looking dark slot that invites dropping an item in.
		var slot := PanelContainer.new()
		var esb := UiTheme.panel_box(Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.22), 1)
		esb.set_corner_radius_all(0)  # square, like the other cards
		slot.add_theme_stylebox_override("panel", esb)
		slot.custom_minimum_size = ITEM_SLOT_SIZE  # the same size empty or full: the panel never jumps
		slot.tooltip_text = "Item slot – drag an item here from your inventory"
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				item_slot_clicked.emit(cell))
		if where == "tower":
			_tower_slot = slot
			_tower_slot_cell = cell
		var plus := _small("+", Color(1, 1, 1, 0.25))
		plus.add_theme_font_size_override("font_size", 22)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(plus)
		row.add_child(slot)
		if empty_text != "":
			row.add_child(_small(empty_text))
		return row
	var box := PanelContainer.new()
	box.custom_minimum_size = ITEM_SLOT_SIZE
	tip(box, func(tb: VBoxContainer): _item_tip(tb, item, ""))
	# Press and drag it away: to the inventory, onto another tower or down on the ground.
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				item_drag_start.emit(where, cell)
			else:
				inventory_release.emit(_inv_panel.get_global_rect().has_point(get_viewport().get_mouse_position())))
	var sb := UiTheme.panel_box(Color(TowerItemView.color_of(item), 0.18), TowerItemView.color_of(item), 1)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(6)
	box.add_theme_stylebox_override("panel", sb)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.add_child(_icon_rect("titem_" + item, 40))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	var name_l := _small(SimItems.item_name(item), UiTheme.TEXT)
	name_l.add_theme_font_size_override("font_size", 15)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(name_l)
	inner.add_child(v)
	var take := Button.new()
	take.focus_mode = Control.FOCUS_NONE
	take.custom_minimum_size = Vector2(38, 38)
	take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tg := GlyphIcon.new("take", 22)
	var tcc := CenterContainer.new()
	tcc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tcc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcc.add_child(tg)
	take.add_child(tcc)
	_style_game_button(take, Color(0.2, 0.16, 0.13))
	tip(take, func(tb: VBoxContainer): tb.add_child(_small("Take" if where == "factory" else "Take off", UiTheme.TEXT)))
	take.pressed.connect(func(): item_take.emit(where, cell))
	inner.add_child(take)
	box.add_child(inner)
	row.add_child(box)
	return row


## Item Forger: pick an item to forge (only those unlocked now), a clear card for the recipe
## under the mouse, then the forge itself: inputs -> anvil with progress -> the item.
func _fill_item_factory(cell: Vector2i) -> void:
	var f := _world.building_at(cell) as SimWorkshop
	# What to forge: a dropdown. The button shows the chosen item; the list opens over the
	# panel, one row per item, and hovering a row shows what the item does and costs.
	var grid := HBoxContainer.new()
	grid.alignment = BoxContainer.ALIGNMENT_CENTER
	var pick := Button.new()
	pick.focus_mode = Control.FOCUS_NONE
	pick.custom_minimum_size = Vector2(300, 54)
	var pick_styles := UiTheme.game_button_styles(Color(0.2, 0.16, 0.13))
	for st in pick_styles:
		pick.add_theme_stylebox_override(st, pick_styles[st])
	var ph := HBoxContainer.new()
	ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	ph.add_theme_constant_override("separation", 10)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f.recipe != "":
		var pic := _icon_rect("titem_" + SimRecipes.RECIPES[f.recipe].item, 38)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(pic)
	var pn := _small(SimRecipes.RECIPES[f.recipe].name if f.recipe != "" else "Choose an item", UiTheme.TEXT)
	pn.add_theme_font_size_override("font_size", 16)
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(pn)
	var arrow := _small("▾", UiTheme.TEXT)
	arrow.add_theme_font_size_override("font_size", 20)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(arrow)
	pick.add_child(ph)
	grid.add_child(pick)
	var drop := PanelContainer.new()
	var dsb := UiTheme.panel_box()
	dsb.set_content_margin_all(6)
	drop.add_theme_stylebox_override("panel", dsb)
	drop.top_level = true
	drop.z_index = 60
	drop.visible = false
	grid.add_child(drop)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	drop.add_child(rows)
	pick.pressed.connect(func():
		drop.visible = not drop.visible
		if drop.visible:
			drop.reset_size()
			# Open upwards: the panel sits at the bottom of the screen.
			drop.global_position = pick.global_position + Vector2(0, -drop.size.y - 4)
			drop.size.x = maxf(drop.size.x, pick.size.x))
	var detail := VBoxContainer.new()  # what the recipe under the mouse (or the chosen one) does
	detail.add_theme_constant_override("separation", 4)
	var show_detail := func(rid: String) -> void:
		for ch in detail.get_children():
			ch.queue_free()
		if rid == "":
			return
		var rr: Dictionary = SimRecipes.RECIPES[rid]
		var col := TowerItemView.color_of(rr.item)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		head.add_child(_icon_rect("titem_" + rr.item, 30))
		var nm := _title(rr.name)
		nm.add_theme_font_size_override("font_size", 20)
		nm.add_theme_color_override("font_color", col.lightened(0.35))
		head.add_child(nm)
		detail.add_child(head)
		var eff := _small(SimItems.ITEMS[rr.item].effect, UiTheme.TEXT)
		eff.add_theme_font_size_override("font_size", 14)
		detail.add_child(eff)
		var costs := HBoxContainer.new()
		costs.add_theme_constant_override("separation", 14)
		costs.add_child(_small("Costs", UiTheme.GOLD))
		for item in rr.inputs:
			var c := HBoxContainer.new()
			c.add_theme_constant_override("separation", 4)
			c.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 20))
			var n := _small("%d %s" % [rr.inputs[item], BuildCatalog.ITEM_NAMES[item]], UiTheme.TEXT)
			c.add_child(n)
			costs.add_child(c)
		if rr.get("water", false):
			var wc := HBoxContainer.new()
			wc.add_theme_constant_override("separation", 4)
			wc.add_child(_icon_rect("pump", 20))
			wc.add_child(_small("Water", UiTheme.TEXT))
			costs.add_child(wc)
		var t := HBoxContainer.new()
		t.add_theme_constant_override("separation", 4)
		t.add_child(_small("Time", UiTheme.GOLD))
		t.add_child(_small("%d s" % (rr.ticks / SimWorld.TICK_RATE), UiTheme.TEXT))
		costs.add_child(t)
		detail.add_child(costs)
	for rid in f.recipe_ids():
		var r: Dictionary = SimRecipes.RECIPES[rid]
		if r.get("tier", 1) > _world.tier:
			continue  # only items that can be forged now
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(290, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.flat = rid != f.recipe
		btn.disabled = f.forging() and rid != f.recipe
		if btn.disabled:
			btn.modulate = Color(1, 1, 1, 0.45)
		var rh := HBoxContainer.new()
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		rh.add_theme_constant_override("separation", 10)
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := _icon_rect("titem_" + r.item, 32)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(ic)
		var nl := _small(r.name, UiTheme.TEXT)
		nl.add_theme_font_size_override("font_size", 15)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(nl)
		btn.add_child(rh)
		var tip_rid: String = rid
		tip(btn, func(box: VBoxContainer): _recipe_tip(box, tip_rid))
		btn.pressed.connect(func():
			drop.visible = false
			recipe_chosen.emit(cell, rid))
		rows.add_child(btn)
	_info_box.add_child(grid)  # what each item does and costs: in its tooltip; the cost also under INPUT
	if f.recipe == "":
		return
	var r: Dictionary = f.get_recipe()
	var col: Color = TowerItemView.color_of(r.item)
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 8)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER
	var in_cards := {}
	var in_col := HBoxContainer.new()
	for item in r.inputs:
		var card := _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of %d" % r.inputs[item])
		card.root.custom_minimum_size.x = 96
		in_cards[item] = card
		in_col.add_child(card.root)
	var water_card: Dictionary = {}
	if r.get("water", false):  # the finest items are quenched: water is an input too
		water_card = _info_card("pump", "Water", "✗", "from a pipe")
		water_card.root.custom_minimum_size.x = 96
		in_col.add_child(water_card.root)
	flow.add_child(_framed(in_col, "INPUT"))
	flow.add_child(_flow_arrow())
	# The forge: a glowing box in the item's colour with a big percentage and a thick bar.
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 150
	mid.add_theme_constant_override("separation", 4)
	var pct := _title("0 %")
	pct.add_theme_font_size_override("font_size", 28)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(pct)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(140, 16)
	bar.show_percentage = false
	bar.max_value = r.ticks
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	mid.add_child(bar)
	var status := _small("")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(status)
	var cap := _small("FORGING")
	cap.add_theme_font_size_override("font_size", 10)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(cap)
	var forge := PanelContainer.new()
	var fsb := UiTheme.panel_box(Color(col.darkened(0.7), 0.6), col, 2)
	fsb.set_content_margin_all(12)
	fsb.shadow_color = Color(col, 0.0)
	fsb.shadow_size = 10
	forge.add_theme_stylebox_override("panel", fsb)
	forge.add_child(mid)
	flow.add_child(forge)
	flow.add_child(_flow_arrow())
	var out := VBoxContainer.new()
	out.alignment = BoxContainer.ALIGNMENT_CENTER
	var out_icon := _icon_rect("titem_" + r.item, 56)
	out.add_child(out_icon)
	var out_name := _small(r.name, col.lightened(0.4))
	out_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.add_child(out_name)
	out.custom_minimum_size.x = 110
	flow.add_child(_framed(out, "OUTPUT"))
	_info_box.add_child(flow)
	var shown_held := f.held
	_info_refresh = func(_h: String) -> void:
		var fac := _world.building_at(cell) as SimWorkshop
		if fac == null:
			return
		if fac.held != shown_held:
			return  # the panel is rebuilt (the key includes the held item)
		var missing := false
		for item in in_cards:
			var have := mini(fac.stock(item), r.inputs[item])
			if fac.forging():
				have = r.inputs[item]  # already in the forge
			in_cards[item].big.text = str(have)
			in_cards[item].big.add_theme_color_override("font_color", UiTheme.GOOD if have >= r.inputs[item] else UiTheme.TEXT)
			missing = missing or have < r.inputs[item]
		if not water_card.is_empty():
			water_card.big.text = "✓" if fac.watered else "✗"
			water_card.big.add_theme_color_override("font_color", UiTheme.GOOD if fac.watered else UiTheme.BAD)
			missing = missing or not fac.watered
		bar.value = fac.progress
		pct.text = "%d %%" % int(100.0 * fac.progress / r.ticks)
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
		fsb.shadow_color = Color(col, 0.55 * glow) if fac.progress > 0 else Color(col, 0.0)
		out_icon.modulate = Color(1, 1, 1, 1) if fac.held != "" else Color(1, 1, 1, 0.35 + 0.65 * fac.progress / float(r.ticks))
		if fac.held != "":
			status.text = "Done – inventory full"
			status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
		elif r.get("water", false) and not fac.watered:
			status.text = "Needs water"
			status.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
		elif missing:
			status.text = "Waiting for resources"
			status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
		else:
			status.text = "%d s left%s" % [ceili((r.ticks - fac.progress) / float(SimWorld.TICK_RATE) / (1.5 if fac.watered else 1.0)), "  ·  watered" if fac.watered else ""]
			status.add_theme_color_override("font_color", UiTheme.GOOD)


## Factory like in Satisfactory: recipe choice on top, inputs on the left, product on the right.
func _fill_factory(cell: Vector2i, f: SimFactory) -> void:
	# What to make: a card per recipe with its item's icon and name under it, like the Aura
	# Tower's choices. The chosen one is red.
	var recipes := HBoxContainer.new()
	recipes.add_theme_constant_override("separation", 10)
	recipes.alignment = BoxContainer.ALIGNMENT_CENTER
	var on_st := UiTheme.game_button_styles(Color(0.55, 0.14, 0.1))
	var off_st := UiTheme.game_button_styles(Color(0.2, 0.16, 0.13))
	for rid in f.recipe_ids():
		var r: Dictionary = SimRecipes.RECIPES[rid]
		if r.get("tier", 1) > _world.tier:
			continue  # e.g. aether ammo before aether can be harvested
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(112, 88)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := _icon_rect(BuildCatalog.ITEM_ICON[r.out], 40)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
		var nl := _small(r.name, UiTheme.TEXT)
		nl.add_theme_font_size_override("font_size", 13)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nl)
		btn.add_child(v)
		var sty: Dictionary = on_st if rid == f.recipe else off_st
		for st in sty:
			btn.add_theme_stylebox_override(st, sty[st])
		btn.pressed.connect(func(): recipe_chosen.emit(cell, rid))
		recipes.add_child(btn)
	_info_box.add_child(recipes)
	var gap := Control.new()  # breathing room between the recipe buttons and the cards
	gap.custom_minimum_size.y = 8
	_info_box.add_child(gap)
	if f.recipe == "":
		return

	# Satisfactory-style: an input card and an output card with rates per minute, and in the
	# middle the cycle progress, the productivity and a one-word status.
	var r: Dictionary = f.get_recipe()
	var per_min: float = 60.0 * SimWorld.TICK_RATE / r.ticks  # batches per minute at full speed
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 8)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER

	var in_cards := {}
	var in_col := HBoxContainer.new()
	for item in r.inputs:
		var card := _rate_card(item, per_min * r.inputs[item], f.input_max())
		in_cards[item] = card
		in_col.add_child(card.root)
	flow.add_child(_framed(in_col, "INPUT"))
	flow.add_child(_flow_arrow())

	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 130
	mid.add_theme_constant_override("separation", 3)
	var status := _small("")
	status.add_theme_font_size_override("font_size", 13)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(status)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(120, 12)
	bar.show_percentage = false
	bar.max_value = r.ticks
	mid.add_child(bar)
	var cycle := _small("%.1f s / cycle" % (r.ticks / float(SimWorld.TICK_RATE)))
	cycle.add_theme_font_size_override("font_size", 12)
	cycle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(cycle)
	var prod_l := _title("0 %")
	prod_l.add_theme_font_size_override("font_size", 24)
	prod_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(prod_l)
	var prod_cap := _small("PRODUCTIVITY")
	prod_cap.add_theme_font_size_override("font_size", 10)
	prod_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(prod_cap)
	var mid_box := PanelContainer.new()
	var msb := UiTheme.panel_box(Color(0, 0, 0, 0.25))
	msb.set_content_margin_all(14)
	mid_box.add_theme_stylebox_override("panel", msb)
	mid_box.add_child(mid)
	flow.add_child(mid_box)
	flow.add_child(_flow_arrow())

	var out_card := _rate_card(r.out, per_min * r.out_count, f.output_max())
	flow.add_child(_framed(out_card.root, "OUTPUT"))
	_info_box.add_child(flow)

	var st := {"last": -1, "prod": 0.0}  # productivity is a smoothed share of time spent working
	_info_refresh = func(_h: String) -> void:
		var fac := _world.buildings.get(cell) as SimFactory
		if fac == null:
			return
		var missing := false
		for item in in_cards:
			var have := fac.stock(item)
			in_cards[item].fill.call(have)
			if have < r.inputs[item]:
				missing = true
		out_card.fill.call(fac.output)
		bar.value = fac.progress
		var working: bool = fac.progress != st.last and st.last >= 0
		st.last = fac.progress
		st.prod = lerpf(st.prod, 1.0 if working else 0.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		prod_l.text = "%d %%" % roundi(st.prod * 100.0)
		var word := "Producing"
		var col := UiTheme.GOOD
		if fac.construction > 0:
			word = "Building"
			col = UiTheme.TEXT_DIM
		elif fac.output + r.out_count > fac.output_max():
			word = "Output full"
			col = UiTheme.BAD
		elif missing:
			word = "Idle"
			col = Color(1.0, 0.75, 0.3)
		status.text = word
		status.add_theme_color_override("font_color", col)


func _flow_arrow() -> Control:
	var a := GlyphIcon.new("play", 16)
	a.color = Color(UiTheme.TEXT, 0.6)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return a


## Card for one item: large icon, name, rate per minute and what is stored.
## Returns {"root": Control, "fill": Callable(amount)}.
func _rate_card(item: int, rate: float, cap: int) -> Dictionary:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 130
	col.add_theme_constant_override("separation", 2)
	var ic := _icon_rect(BuildCatalog.ITEM_ICON[item], 52)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ic)
	var name_l := _small(BuildCatalog.ITEM_NAMES[item], UiTheme.TEXT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_l)
	var big := _title(("%.1f" % rate).trim_suffix(".0"))
	big.add_theme_font_size_override("font_size", 26)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(big)
	var unit := _small("per minute")
	unit.add_theme_font_size_override("font_size", 11)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(unit)
	var stored := _small("")
	stored.add_theme_font_size_override("font_size", 11)
	stored.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(stored)
	return {"root": col, "fill": func(n: int) -> void:
		stored.text = "" if cap <= 1 else "Stored %d / %d" % [n, cap]}  # towers store nothing


## A card with its caption as a tab along the bottom (INPUT / OUTPUT).
const PORT_IN := Color(0.45, 0.75, 1.0)
const PORT_OUT := Color(1.0, 0.7, 0.25)


func _framed(content: Control, caption: String) -> Control:
	var panel := PanelContainer.new()
	var sb := UiTheme.panel_box(Color(1, 1, 1, 0.05))
	sb.set_content_margin_all(14)
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	# The content sits in the middle of the box; the caption always lies at the bottom.
	var mid := CenterContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(content)
	v.add_child(mid)
	# Same colours as the arrows on the buildings: blue in, orange out.
	var port_col := PORT_OUT if caption == "OUTPUT" else PORT_IN
	var cap := _small(caption, port_col)
	cap.add_theme_font_size_override("font_size", 11)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tab := PanelContainer.new()
	var tsb := UiTheme.panel_box(Color(port_col, 0.14))  # a faint wash of the port colour
	tsb.set_content_margin_all(3)
	tab.add_theme_stylebox_override("panel", tsb)
	tab.add_child(cap)
	v.add_child(tab)
	panel.add_child(v)
	return panel


## Aura Tower: pick the stat it boosts for every tower in its range.
func _fill_aura(t: SimTower) -> void:
	var cell := t.cell
	# Three big cards with an icon each: sword, lightning bolt, rings. The chosen one glows red.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var btns := {}
	var on_st := UiTheme.game_button_styles(Color(0.55, 0.14, 0.1))
	var off_st := UiTheme.game_button_styles(Color(0.2, 0.16, 0.13))
	for f in [["damage", "Damage"], ["speed", "Attack speed"], ["range", "Range"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(140, 100)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gc := CenterContainer.new()
		gc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := GlyphIcon.new("stat_" + f[0], 30)  # solid white, like the hotbar icons
		gc.add_child(g)
		v.add_child(gc)
		var pct := _title("+%d %%" % SimTower.AURA_PCT[f[0]])
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pct.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pct)
		var cap := _small(f[1].to_upper())
		cap.add_theme_font_size_override("font_size", 11)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(cap)
		b.add_child(v)
		var focus: String = f[0]
		b.pressed.connect(func(): _world.queue_command({"type": "aura_focus", "cell": cell, "focus": focus}))
		row.add_child(b)
		btns[focus] = b
	_info_box.add_child(row)
	_info_refresh = func(_h: String) -> void:
		var at := _world.buildings.get(cell) as SimTower
		if at != null:
			for k in btns:
				var on: bool = k == at.aura_focus
				var ab: Button = btns[k]
				if (not ab.has_meta("on") or ab.get_meta("on") != on):
					ab.set_meta("on", on)
					var sty: Dictionary = on_st if on else off_st
					for st in sty:
						ab.add_theme_stylebox_override(st, sty[st])


func _fill_tower(t: SimTower) -> void:
	var cell := t.cell
	# Like the factory: the ammo it needs on the left, the attack in the middle, what it
	# deals on the right.
	var per_min := t.ammo_per_minute()  # ammo used firing non-stop
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	_info_box.add_child(gap)
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 8)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER
	# Under INPUT: which ammo it takes, when it can take more than one kind (plain or magic).
	var kinds: Array = [t.ammo_item]
	if t.special_item() != SimBuilding.Item.NONE and _world.tier >= 2:
		kinds.append(t.special_item())
	var picked: int = kinds[clampi(t.ammo_pick, 0, kinds.size() - 1)]
	var ammo_card := _rate_card(picked, per_min, SimTower.AMMO_MAX)
	var in_col := VBoxContainer.new()
	in_col.add_theme_constant_override("separation", 6)
	in_col.add_child(_framed(ammo_card.root, "INPUT"))
	if kinds.size() > 1:
		var pick := OptionButton.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.custom_minimum_size = Vector2(150, 34)
		for i in kinds.size():
			pick.add_icon_item(_thumbs.get_icon(BuildCatalog.ITEM_ICON[kinds[i]]), BuildCatalog.ITEM_NAMES[kinds[i]], i)
		pick.get_popup().add_theme_constant_override("icon_max_width", 22)
		pick.add_theme_constant_override("icon_max_width", 22)
		pick.select(clampi(t.ammo_pick, 0, kinds.size() - 1))
		pick.item_selected.connect(func(i: int): _world.queue_command({"type": "set_ammo", "cell": cell, "pick": i}))
		in_col.add_child(pick)
	flow.add_child(in_col)
	flow.add_child(_flow_arrow())
	var tags := ""
	if t.volley > 1:
		tags += "\n%d shots" % t.volley
	if t.hits > 1:
		tags += "\n%d targets" % t.hits
	if t.min_range > 0:
		tags += "\nblind under %.1f tiles" % (t.min_range / 1000.0)
	var mid := _work_column("%.1f s / attack%s" % [t.cooldown_ticks / float(SimWorld.TICK_RATE), tags], t.cooldown_ticks)
	flow.add_child(mid.root)
	flow.add_child(_flow_arrow())
	var dmg_card := _info_card(t.type, "Damage", "0", "per second")
	flow.add_child(_framed(dmg_card.root, "OUTPUT"))
	_info_box.add_child(flow)
	# Level: progress to the next one, and stats as "default (+bonus from levels)".
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 8)
	var lvl_bar := ProgressBar.new()
	lvl_bar.custom_minimum_size = Vector2(90, 8)
	lvl_bar.show_percentage = false
	lvl_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_row.add_child(lvl_bar)
	var lvl_next := _small("")
	lvl_next.add_theme_font_size_override("font_size", 12)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_PASS
	lvl_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_row.add_child(lvl_next)
	_title_row.add_child(lvl_row)  # to the right of the tower's name and level
	var warn := _small("", UiTheme.BAD)
	_info_box.add_child(warn)
	# The item slot, with the upgrade paths to its right (paid with minerals). Upgrades the
	# Town Hall has not unlocked yet are not shown; hovering one shows what it changes.
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 12)
	slot_row.add_child(_item_slot("tower", cell, t.item, ""))
	_info_box.add_child(slot_row)
	# Priority: which monster the tower shoots – three small icons with tooltips.
	var aim_row := HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 4)
	var aim_l := _small("Priority", UiTheme.TEXT_DIM)
	aim_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	aim_row.add_child(aim_l)
	var aim_btns := {}
	for opt in [["first", "Furthest along the road"], ["strongest", "Most health"], ["nearest", "Nearest to the tower"]]:
		var ab := Button.new()
		ab.custom_minimum_size = Vector2(28, 24)
		ab.focus_mode = Control.FOCUS_NONE
		var gi := GlyphIcon.new("aim_" + opt[0], 15)
		gi.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		gi.position -= Vector2(7.5, 7.5)
		ab.add_child(gi)
		var aim_id: String = opt[0]
		var aim_name: String = opt[1]
		tip(ab, func(box: VBoxContainer): box.add_child(_small(aim_name, UiTheme.TEXT)))
		ab.pressed.connect(func(): _world.queue_command({"type": "set_aim", "cell": cell, "aim": aim_id}))
		aim_row.add_child(ab)
		aim_btns[aim_id] = ab
	_title_row.get_parent().add_child(aim_row)  # right under the tower's name, above the production
	var aim_on := UiTheme.game_button_styles(Color(0.55, 0.14, 0.1))
	var aim_off := UiTheme.game_button_styles(Color(0.2, 0.16, 0.13))
	var upgrades: Array = SimTowerTypes.TYPES[t.type].get("upgrades", [])
	var up_btns := {}
	if _world.tier >= 2:  # tower upgrades appear with Town Hall tier 2
		for to in upgrades:
			if SimTowerTypes.TYPES[to].get("tier", 2) > _world.tier:
				continue
			var btn := _upgrade_button(cell, to)
			var from_type: String = t.type
			var to_type: String = to
			tip(btn, func(box: VBoxContainer): _fill_upgrade_compare(box, from_type, to_type))
			up_btns[to] = btn
			slot_row.add_child(btn)

	var tst := {"prod": 0.0}
	_info_refresh = func(_h: String) -> void:
		var tw := _world.buildings.get(cell) as SimTower
		if tw == null:
			return
		for k in aim_btns:
			var on: bool = k == tw.aim
			var abtn: Button = aim_btns[k]
			if (not abtn.has_meta("on") or abtn.get_meta("on") != on):
				abtn.set_meta("on", on)
				var sty: Dictionary = aim_on if on else aim_off
				for st in sty:
					abtn.add_theme_stylebox_override(st, sty[st])
		ammo_card.fill.call([tw.ammo, tw.special_ammo, tw.aether_ammo][clampi(tw.ammo_pick, 0, 2)])
		var empty: bool = not tw.has_ammo() and not _world.infinite_ammo
		var firing: bool = tw.cooldown > 0
		var word := "Firing" if firing else ("No ammo" if empty else "Waiting for monsters")
		var wcol := UiTheme.GOOD if firing else (UiTheme.BAD if empty else UiTheme.TEXT_DIM)
		if tw.construction > 0:
			word = "Building"
			wcol = UiTheme.TEXT_DIM
		tst.prod = lerpf(tst.prod, 1.0 if firing else 0.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		mid.update.call(word, wcol, tw.cooldown_ticks - tw.cooldown if firing else 0, tst.prod)
		dmg_card.big.text = "%.0f" % tw.dps()
		var lv_bonus := "  ·  +%d %% (level)" % (SimTower.LEVEL_DAMAGE_PCT * (tw.level() - 1)) if tw.level() > 1 else ""
		var extra_ammo := ""
		if tw.aether_ammo > 0:
			extra_ammo = "  ·  %d %s" % [tw.aether_ammo, BuildCatalog.ITEM_NAMES[tw.aether_item()].to_lower()]
		elif tw.special_ammo > 0:
			extra_ammo = "  ·  %d %s" % [tw.special_ammo, BuildCatalog.ITEM_NAMES[tw.special_item()].to_lower()]
		dmg_card.extra.text = "%d kills%s%s" % [tw.kills, lv_bonus, extra_ammo]
		var lv := tw.level()
		var lo := SimTower.kills_for_level(lv)
		var hi := SimTower.kills_for_level(lv + 1)
		lvl_bar.max_value = hi - lo
		lvl_bar.value = tw.kills - lo
		lvl_next.text = "%d / %d kills" % [tw.kills, hi]
		lvl_row.tooltip_text = "%d / %d kills to level %d" % [tw.kills, hi, lv + 1]
		warn.text = ""  # "No ammo" in the productivity says it
		for to in up_btns:
			var ok: bool = _world.tier >= SimTowerTypes.TYPES[to].get("tier", 2) and _world.can_pay(_world.upgrade_cost(to))
			(up_btns[to] as Button).disabled = not ok


## Upgrade preview: "Arrow Tower -> Volley Tower", what it does, then every stat that changes
## as old -> new, green when it gets better and red when worse.
## Tooltip for a tower item: its picture, name and effect.
func _item_tip(box: VBoxContainer, it: String, hint: String) -> void:
	if it == "":
		return
	_tip_head(box, "titem_" + it, SimItems.item_name(it), TowerItemView.color_of(it).lightened(0.35))
	box.add_child(_small(SimItems.ITEMS[it].effect, UiTheme.TEXT))
	if hint != "":
		box.add_child(_small(hint, UiTheme.TEXT_DIM))


## Tooltip for an Item Forger recipe: the item, what it does, what it costs, how long.
func _recipe_tip(box: VBoxContainer, rid: String) -> void:
	var rr: Dictionary = SimRecipes.RECIPES[rid]
	_tip_head(box, "titem_" + rr.item, rr.name, TowerItemView.color_of(rr.item).lightened(0.35))
	box.add_child(_small(SimItems.ITEMS[rr.item].effect, UiTheme.TEXT))
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 12)
	for item in rr.inputs:
		var c := HBoxContainer.new()
		c.add_theme_constant_override("separation", 4)
		c.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 20))
		c.add_child(_small("%d" % rr.inputs[item], UiTheme.TEXT))
		costs.add_child(c)
	if rr.get("water", false):  # water, shown like the other inputs
		var wc := HBoxContainer.new()
		wc.add_theme_constant_override("separation", 4)
		wc.add_child(GlyphIcon.new("drop", 20))
		var inf := _small("∞", Color(0.55, 0.82, 1.0))
		inf.add_theme_font_size_override("font_size", 18)
		wc.add_child(inf)
		costs.add_child(wc)
	box.add_child(costs)


## Shots per second of a tower type, bursts included.
func _shots_per_s(t: Dictionary) -> float:
	var burst: int = t.get("burst", 1)
	return 30.0 * burst / float(t.cooldown + t.get("burst_gap", 0) * (burst - 1))


func _fill_upgrade_compare(box: VBoxContainer, from: String, to: String) -> void:
	for ch in box.get_children():
		ch.queue_free()
	var a: Dictionary = SimTowerTypes.TYPES[from]
	var b: Dictionary = SimTowerTypes.TYPES[to]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_icon_rect(from, 28))
	head.add_child(_small(a.name, UiTheme.TEXT))
	head.add_child(_small("→", UiTheme.GOLD))
	head.add_child(_icon_rect(to, 28))
	var nm := _small(b.name, Color(1.0, 0.82, 0.45))
	nm.add_theme_font_size_override("font_size", 16)
	head.add_child(nm)
	box.add_child(head)
	box.add_child(_small(b.desc, UiTheme.TEXT))
	box.add_child(_tower_trait_row(to))
	var rows := [
		["Damage", a.damage, b.damage, "%d", true],
		["Shots / s", _shots_per_s(a), _shots_per_s(b), "%.1f", true],
		["Damage / s", a.damage * _shots_per_s(a) * a.get("hits", 1), b.damage * _shots_per_s(b) * b.get("hits", 1), "%.0f", true],
		["Range", a.range / 1000.0, b.range / 1000.0, "%.1f tiles", true],
		["Splash", a.splash / 1000.0, b.splash / 1000.0, "%.1f tiles", true],
		["Targets", a.get("hits", 1), b.get("hits", 1), "%d", true],
		["Chain", a.get("chain", 0), b.get("chain", 0), "%d", true],
		["Blind spot", a.get("min_range", 0) / 1000.0, b.get("min_range", 0) / 1000.0, "%.1f tiles", false],
		["Slow", a.get("slow_pct", 0), b.get("slow_pct", 0), "%d %%", true],
	]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	for r in rows:
		if is_equal_approx(float(r[1]), float(r[2])):
			continue
		var better: bool = (float(r[2]) > float(r[1])) == r[4]
		grid.add_child(_small(r[0]))
		grid.add_child(_small(r[3] % r[1], UiTheme.TEXT_DIM))
		grid.add_child(_small("→", UiTheme.TEXT_DIM))
		grid.add_child(_small(r[3] % r[2], UiTheme.GOOD if better else UiTheme.BAD))
	box.add_child(grid)
	if b.get("aim", "first") != a.get("aim", "first"):
		box.add_child(_small("Aims at the toughest monster" if b.get("aim") == "strongest" else "Aims at the monster closest to the exit", UiTheme.GOOD))
	box.add_child(_small("Keeps its ammo, kills, level and item.", UiTheme.TEXT_DIM))


func _upgrade_button(cell: Vector2i, to: String) -> Button:
	var info: Dictionary = SimTowerTypes.TYPES[to]
	var cost := _world.upgrade_cost(to)
	var b := Button.new()
	b.custom_minimum_size = Vector2(240, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Upgrade to %s\n%s\nKeeps its ammo, kills and level." % [info.name, info.desc]
	var need_tier: int = info.get("tier", 2)
	if _world.tier < need_tier:
		b.tooltip_text = "Upgrade to %s\nRequires Town Hall Tier %d." % [info.name, need_tier]
		b.modulate = Color(1, 1, 1, 0.45)
	b.pressed.connect(func(): upgrade_chosen.emit(cell, to))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := _icon_rect(to, 46)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER  # name and price in the middle, top to bottom
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := _small(info.name, UiTheme.TEXT)
	name_l.add_theme_font_size_override("font_size", 15)
	v.add_child(name_l)
	var price := HBoxContainer.new()
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cost.is_empty():
		pass  # nothing shown: free
	for item in cost:
		var pic := _icon_rect(BuildCatalog.ITEM_ICON[item], 18)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.add_child(pic)
		price.add_child(_small("%d %s" % [cost[item], BuildCatalog.ITEM_NAMES[item].to_lower()], UiTheme.TEXT_DIM))
	v.add_child(price)
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	b.add_child(h)
	return b


## War Academy: one row per global tower upgrade, with its level, cost and a buy button.
func _fill_academy() -> void:
	# A research tree like the MAM in Satisfactory: the academy is the root, three branches of
	# five levels grow from it. Click the next node of a branch to research it; the academy
	# then takes exactly what that node costs, and it completes once everything is delivered.
	var tree := HBoxContainer.new()
	tree.add_theme_constant_override("separation", 0)
	tree.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # not stretched: the trunk ends at the last branch
	var root_node := _tree_node("★", "War Academy – the start of every branch", false)
	root_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_tree_node(root_node, "done")
	tree.add_child(root_node)
	tree.add_child(_tree_line(Vector2(14, 3)))
	var trunk := ColorRect.new()  # the vertical line the three branches hang from
	trunk.color = Color(UiTheme.GOLD, 0.6)
	trunk.custom_minimum_size = Vector2(3, 0)
	trunk.size_flags_vertical = Control.SIZE_FILL
	var trunk_box := MarginContainer.new()  # from the middle of the first row to the last
	trunk_box.add_theme_constant_override("margin_top", 21)
	trunk_box.add_theme_constant_override("margin_bottom", 21)
	trunk_box.add_child(trunk)
	tree.add_child(trunk_box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	var nodes := {}  # stat -> Array of node buttons
	for stat in SimAcademy.ORDER:
		var info: Dictionary = SimAcademy.STATS[stat]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(_tree_line(Vector2(12, 3)))
		var name_l := _small(info.name, UiTheme.TEXT)
		name_l.custom_minimum_size.x = 104
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.tooltip_text = info.desc
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(name_l)
		var list := []
		for lv in SimAcademy.MAX_LEVEL:
			if lv > 0:
				row.add_child(_tree_line(Vector2(10, 3)))
			var n := _tree_node(["I", "II", "III", "IV", "V"][lv], "", true)
			var t_name: String = "%s %s" % [info.name, ["I", "II", "III", "IV", "V"][lv]]
			var t_desc: String = info.desc
			var t_cost := SimAcademy.cost(lv + 1)
			tip(n, func(box: VBoxContainer):
				var hd := _title(t_name)
				hd.add_theme_font_size_override("font_size", 20)
				box.add_child(hd)
				box.add_child(_small(t_desc, UiTheme.TEXT))
				var cr := HBoxContainer.new()
				cr.add_theme_constant_override("separation", 12)
				for item in t_cost:
					var cc := HBoxContainer.new()
					cc.add_theme_constant_override("separation", 4)
					cc.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 20))
					cc.add_child(_small(str(t_cost[item]), UiTheme.TEXT))
					cr.add_child(cc)
				box.add_child(cr))
			var s_stat: String = stat
			n.pressed.connect(func(): research_chosen.emit(s_stat))
			row.add_child(n)
			list.append(n)
		nodes[stat] = list
		rows.add_child(row)
	tree.add_child(rows)
	# To the right of the tree: what the chosen research needs, delivered so far of each.
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(tree)
	var req := HBoxContainer.new()
	req.add_theme_constant_override("separation", 4)
	var have := {}
	for item in SimAcademy.ACCEPTS:
		var card := _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of 0")
		card.root.custom_minimum_size.x = 84
		req.add_child(card.root)
		have[item] = card
	var deliver := _framed(req, "REQUIREMENTS")
	layout.add_child(deliver)
	_info_box.add_child(layout)
	_info_refresh = func(_h: String) -> void:
		var ac := _world.academy()
		if ac == null:
			return
		for stat in nodes:
			var level: int = _world.research.get(stat, 0)
			for lv in nodes[stat].size():
				var state := "done" if lv < level else ("next" if lv == level else "locked")
				if lv == level and ac.target == stat:
					state = "target"
				_style_tree_node(nodes[stat][lv], state)
				(nodes[stat][lv] as Button).disabled = state != "next" or ac.construction > 0
		deliver.visible = ac.target != ""
		if ac.target == "":
			return
		for item in have:
			var need: int = ac.target_cost.get(item, 0)
			var card: Dictionary = have[item]
			card.big.text = str(mini(ac.stock(item), need))
			card.big.add_theme_color_override("font_color", UiTheme.GOOD if ac.stock(item) >= need else UiTheme.TEXT)
			card.cap.text = "of %d" % need


## A node in the research tree: a small square button with a label.
func _tree_node(text: String, tip: String, clickable: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(40, 40)
	b.add_theme_font_override("font", UiTheme.title_font())
	b.add_theme_font_size_override("font_size", 16)
	if not clickable:
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


func _tree_line(size: Vector2) -> Control:
	var c := CenterContainer.new()
	var line := ColorRect.new()
	line.color = Color(UiTheme.GOLD, 0.6)
	line.custom_minimum_size = size
	c.add_child(line)
	return c


## done: researched (filled accent) · target: being researched (bright outline) ·
## next: can be chosen (outlined) · locked: later levels (faint).
func _style_tree_node(b: Button, state: String) -> void:
	if b.get_meta("state", "") == state:
		return
	b.set_meta("state", state)
	var fill := Color(1, 1, 1, 0.04)
	var border := Color(1, 1, 1, 0.12)
	var text := UiTheme.TEXT_DIM
	match state:
		"done":
			fill = Color(UiTheme.GOLD, 0.85)
			border = UiTheme.GOLD
			text = Color.WHITE
		"target":
			fill = Color(UiTheme.GOLD, 0.3)
			border = Color(1.0, 0.85, 0.4)
			text = Color.WHITE
		"next":
			fill = Color(1, 1, 1, 0.08)
			border = Color(UiTheme.GOLD, 0.9)
			text = UiTheme.TEXT
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := UiTheme.panel_box(fill.lightened(0.15) if st == "hover" and state == "next" else fill, border, 2)
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_disabled_color", "font_pressed_color"]:
		b.add_theme_color_override(c, text)


## Town Hall: current tier, what the next one unlocks and the upgrade button.
func _fill_town_hall() -> void:
	var next := _world.tier + 1
	if _world.tier >= SimTownHall.MAX_TIER:
		var done := HBoxContainer.new()  # centred, with a green tick in front
		done.alignment = BoxContainer.ALIGNMENT_CENTER
		done.add_theme_constant_override("separation", 10)
		var tick := GlyphIcon.new("check", 26)
		tick.color = UiTheme.GOOD
		done.add_child(tick)
		var dl := _small("Highest tier reached – everything is unlocked.", UiTheme.TEXT)
		dl.add_theme_font_size_override("font_size", 16)
		done.add_child(dl)
		_info_box.add_child(done)
		return
	var cost := _world.next_tier_cost()
	# Like the factory: what has to be delivered on the left, what the next tier gives on the right.
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 8)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER
	var in_row := HBoxContainer.new()
	in_row.add_theme_constant_override("separation", 6)
	var cards := {}
	for item in cost:
		var card := _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of %d delivered" % cost[item])
		card.root.custom_minimum_size.x = 110
		in_row.add_child(card.root)
		cards[item] = card
	var need_wave := _world.tier_wave_needed()
	var wave_card := {}
	if need_wave > 0:  # beating a wave is part of the price
		wave_card = _info_card("wave", "Wave %d" % need_wave, "0", "of %d beaten" % need_wave)
		wave_card.root.custom_minimum_size.x = 110
		in_row.add_child(wave_card.root)
	in_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var in_box := _framed(in_row, "INPUT")
	in_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	in_box.size_flags_stretch_ratio = maxf(1.0, in_row.get_child_count() * 0.7)
	flow.add_child(in_box)
	flow.add_child(_flow_arrow())
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", 6)
	var tier_l := _title("TIER %d" % next)
	tier_l.add_theme_font_size_override("font_size", 22)
	tier_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.add_child(tier_l)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	for u in SimTownHall.TIER_UNLOCKS.get(next, []):
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 84
		cell.add_theme_constant_override("separation", 0)
		var ic := _icon_rect(UNLOCK_ICONS.get(u, ""), 38)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(ic)
		var nl := _small(UNLOCK_NAMES.get(u, u), UiTheme.TEXT)
		nl.add_theme_font_size_override("font_size", 11)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(nl)
		grid.add_child(cell)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.add_child(grid)
	var out_box := _framed(out, "OUTPUT")
	out_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_child(out_box)
	_info_box.add_child(flow)
	# A clear accent button, like "Start waves".
	var btn := Button.new()
	btn.text = "Upgrade to Tier %d" % next
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 46)
	btn.add_theme_font_override("font", UiTheme.title_font())
	btn.add_theme_font_size_override("font_size", 20)
	_style_game_button(btn, Color(0.55, 0.1, 0.07))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", UiTheme.TEXT_DIM)
	btn.tooltip_text = "Run belts with the resources into any side of the Town Hall."
	btn.pressed.connect(func(): tier_up_pressed.emit())
	_info_box.add_child(btn)
	_info_refresh = func(_h: String) -> void:
		var hall := _world.town_hall()
		if hall == null:
			return
		for item in cards:
			var have := mini(hall.stock(item), cost[item])
			var big: Label = cards[item].big
			big.text = str(have)
			big.add_theme_color_override("font_color", UiTheme.GOOD if have >= cost[item] else UiTheme.TEXT)
		var waved := _world.waves_cleared >= need_wave
		if not wave_card.is_empty():
			var wbig: Label = wave_card.big
			wbig.text = str(mini(_world.waves_cleared, need_wave))
			wbig.add_theme_color_override("font_color", UiTheme.GOOD if waved else UiTheme.TEXT)
		btn.disabled = not hall.can_pay(cost) or hall.construction > 0 or not waved


## What each Town Hall unlock looks like in the panel: icon and short name.
const UNLOCK_ICONS := {"Mines on the mineral node": "item_mineral", "Tower upgrades": "volley",
	"The Slow Tower": "slow", "The Arcane Ammo Factory": "armory", "The Item Forger": "workshop", "The War Academy": "academy",
	"Belt bridges": "bridge", "The Sniper Tower": "sniper", "Mines on the aether node": "item_aether",
	"Aether ammo": "item_aether_arrow", "Aether items": "titem_crit", "Water pumps and pipes": "pump",
	"The Storm Tower": "storm", "The Storm Shiv": "titem_storm"}
const UNLOCK_NAMES := {"Mines on the mineral node": "Mineral mining", "Tower upgrades": "Tower upgrades",
	"The Slow Tower": "Slow Tower", "The Arcane Ammo Factory": "Arcane Ammo Factory", "The Item Forger": "Item Forger",
	"The War Academy": "War Academy", "Belt bridges": "Belt Bridge", "The Sniper Tower": "Sniper Tower",
	"Mines on the aether node": "Aether mining", "Aether ammo": "Aether ammo", "Aether items": "Aether items",
	"Water pumps and pipes": "Water", "The Storm Tower": "Storm Tower", "The Storm Shiv": "Storm Shiv"}


## A small accent tag (LEVEL 2, TIER 1) shown beside a panel title.
func _badge(text: String) -> Control:
	var p := PanelContainer.new()
	var sb := UiTheme.panel_box(Color(UiTheme.GOLD, 0.85), Color(UiTheme.GOLD, 0.85), 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color.WHITE)
	p.add_child(l)
	return p


func _fill_storehouse(sh: SimStorehouse) -> void:
	var cell := sh.cell
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var labels := {}
	for item in SimStorehouse.ACCEPTS:
		var need := 3 if item in [SimBuilding.Item.IRON, SimBuilding.Item.IRON_BAR, SimBuilding.Item.STEEL] \
			else (2 if item == SimBuilding.Item.MINERAL else (4 if item == SimBuilding.Item.AETHER_GLASS else 1))
		if _world.tier < need:
			continue  # only goods the player can get yet
		var chip := HBoxContainer.new()
		chip.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 30))
		var l := _small("", UiTheme.TEXT)
		l.add_theme_font_size_override("font_size", 18)
		chip.add_child(l)
		labels[item] = l
		row.add_child(chip)
	_info_box.add_child(row)
	# How full it is: the same bar as building progress – half the panel, centred, bronze
	# with gliding stripes.
	var fill_bar := ProgressBar.new()
	fill_bar.show_percentage = false
	fill_bar.custom_minimum_size = Vector2(340, 30)
	fill_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fill_bar.max_value = SimStorehouse.CAPACITY * maxi(labels.size(), 1)
	var bronze := StyleBoxFlat.new()
	bronze.bg_color = Color(0.72, 0.46, 0.18)
	bronze.set_corner_radius_all(4)
	fill_bar.add_theme_stylebox_override("fill", bronze)
	var stripes := ColorRect.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var smat := ShaderMaterial.new()
	smat.shader = _stripe_shader()
	stripes.material = smat
	fill_bar.add_child(stripes)
	var fill := _small("", Color.WHITE)
	fill.add_theme_font_size_override("font_size", 14)
	fill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.add_theme_constant_override("outline_size", 4)
	fill.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	fill_bar.add_child(fill)
	_info_box.add_child(fill_bar)
	_info_refresh = func(_h: String) -> void:
		var s2 := _world.buildings.get(cell) as SimStorehouse
		if s2 == null:
			return
		var total := 0
		for item in labels:
			var n: int = s2.stored.get(item, 0)
			total += n
			(labels[item] as Label).text = str(n)
		fill_bar.value = total
		stripes.size = Vector2(fill_bar.size.x * total / fill_bar.max_value, fill_bar.size.y)
		fill.text = "%d / %d" % [total, int(fill_bar.max_value)]


## Resource Eater: how full it is towards the next life – the striped progress bar.
func _fill_eater(ea: SimEater) -> void:
	var cell := ea.cell
	var cap := _small("NEXT LIFE", UiTheme.TEXT_DIM)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_box.add_child(cap)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(340, 30)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.max_value = SimEater.LIFE_POINTS
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.75, 0.22, 0.25)
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var stripes := ColorRect.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = _stripe_shader()
	stripes.material = sm
	bar.add_child(stripes)
	var lab := _small("", Color.WHITE)
	lab.add_theme_font_size_override("font_size", 14)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab.add_theme_constant_override("outline_size", 4)
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	bar.add_child(lab)
	_info_box.add_child(bar)
	_info_refresh = func(_h: String) -> void:
		var e2 := _world.buildings.get(cell) as SimEater
		if e2 == null:
			return
		bar.value = e2.points
		stripes.size = Vector2(bar.size.x * e2.points / float(SimEater.LIFE_POINTS), bar.size.y)
		lab.text = "%d / %d" % [e2.points, SimEater.LIFE_POINTS]


func _fill_miner(m: SimMiner) -> void:
	var cell := m.cell
	# Like the factory: the node on the left, extraction in the middle, the output on the right.
	var flow := HBoxContainer.new()
	flow.add_theme_constant_override("separation", 8)
	flow.alignment = BoxContainer.ALIGNMENT_CENTER
	var node_col := _info_card(BuildCatalog.ITEM_ICON[m.item], "%s node" % BuildCatalog.ITEM_NAMES[m.item], "∞", "never runs out")
	flow.add_child(_framed(node_col.root, "NODE"))
	flow.add_child(_flow_arrow())
	var mid := _work_column("%.2f s / item" % (m.interval() / float(SimWorld.TICK_RATE)), m.interval())
	flow.add_child(mid.root)
	flow.add_child(_flow_arrow())
	var out_card := _rate_card(m.item, 60.0 * SimWorld.TICK_RATE / m.interval(), SimMiner.BUFFER_MAX)
	flow.add_child(_framed(out_card.root, "OUTPUT"))
	_info_box.add_child(flow)
	var st := {"prod": 0.0}
	_info_refresh = func(_h: String) -> void:
		var mn := _world.buildings.get(cell) as SimMiner
		if mn == null:
			return
		out_card.fill.call(mn.buffer)
		var full: bool = mn.buffer >= SimMiner.BUFFER_MAX
		var word := "Extracting"
		var col := UiTheme.GOOD
		if mn.construction > 0:
			word = "Building"
			col = UiTheme.TEXT_DIM
		elif full:
			word = "Output full"
			col = UiTheme.BAD
		st.prod = lerpf(st.prod, 0.0 if full or mn.construction > 0 else 1.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		mid.update.call(word, col, mn.timer, st.prod)


## A card like the factory's item cards, but with fixed text (icon, name, big value, caption).
func _info_card(icon_id: String, name: String, big_text: String, caption: String) -> Dictionary:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 130
	col.add_theme_constant_override("separation", 2)
	var ic := _icon_rect(icon_id, 52)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ic)
	var name_l := _small(name, UiTheme.TEXT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_l)
	var big := _title(big_text)
	big.add_theme_font_size_override("font_size", 26)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(big)
	var cap := _small(caption)
	cap.add_theme_font_size_override("font_size", 11)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(cap)
	var extra := _small("")
	extra.add_theme_font_size_override("font_size", 11)
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(extra)
	return {"root": col, "big": big, "extra": extra, "cap": cap}


## The middle column of a production panel: status word, cycle bar, cycle time and the
## productivity. update(word, colour, bar value, productivity 0..1).
func _work_column(cycle_text: String, bar_max: int) -> Dictionary:
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 130
	mid.add_theme_constant_override("separation", 3)
	var status := _small("")
	status.add_theme_font_size_override("font_size", 13)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(status)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(120, 12)
	bar.show_percentage = false
	bar.max_value = maxi(bar_max, 1)
	mid.add_child(bar)
	var cycle := _small(cycle_text)
	cycle.add_theme_font_size_override("font_size", 12)
	cycle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(cycle)
	var prod_l := _title("0 %")
	prod_l.add_theme_font_size_override("font_size", 24)
	prod_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(prod_l)
	var prod_cap := _small("PRODUCTIVITY")
	prod_cap.add_theme_font_size_override("font_size", 10)
	prod_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(prod_cap)
	var box := PanelContainer.new()
	var msb := UiTheme.panel_box(Color(0, 0, 0, 0.25))
	msb.set_content_margin_all(14)
	box.add_theme_stylebox_override("panel", msb)
	box.add_child(mid)
	return {"root": box, "update": func(word: String, col: Color, value: float, prod: float) -> void:
		status.text = word
		status.add_theme_color_override("font_color", col)
		bar.value = value
		prod_l.text = "%d %%" % roundi(prod * 100.0)}


# -------------------------------------------------------------- command panel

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
	var csb := UiTheme.panel_box()
	csb.set_content_margin_all(5)  # same height as the hotkey bar
	_card_panel.add_theme_stylebox_override("panel", csb)
	add_child(_card_panel)
	var v := VBoxContainer.new()
	_card_panel.add_child(v)
	var top := HBoxContainer.new()
	_card_title = _title("Commands")
	_card_title.add_theme_font_size_override("font_size", 18)
	top.add_child(_card_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_mode_label = _small("", UiTheme.GOLD)
	top.add_child(_mode_label)
	v.add_child(top)
	top.visible = false  # compact: same height as the hotkey bar
	_card_grid = GridContainer.new()
	_card_grid.columns = 3
	_card_grid.add_theme_constant_override("h_separation", 6)
	_card_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(_card_grid)
	_fill_command_card()


func _fill_command_card() -> void:
	for c in _card_grid.get_children():
		c.queue_free()
	_card_title.text = "Commands"
	_card_grid.columns = 2
	_card_grid.add_child(_command_button("build", "Build", "B", "Open the build menu", func(): open_build_menu(not _build_window.visible)))
	_card_grid.add_child(_command_button("trash", "Demolish", "X", "Demolish buildings: click or drag over them", func(): demolish_toggled.emit()))


# ------------------------------------------------------ hotkey bar and satchel

## Hotkey bar at the bottom centre: one button per category (keys 1–4). Picking a
## category opens a row with its buildings just above the bar.
func _build_hotbar() -> void:
	var bar := _bottom_panel(-10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	bar.add_child(row)
	for i in BuildCatalog.CATEGORIES.size():
		var cat: String = BuildCatalog.CATEGORIES[i]
		var b := _slot_button("", str(i + 1), cat, cat.to_lower())
		b.custom_minimum_size = Vector2(76, 66 + NAME_H)
		b.pressed.connect(func(): open_category(cat))
		b.mouse_entered.connect(func():
			_cat_seen[cat] = true
			_update_new_badges())
		_cat_btns[cat] = b
		row.add_child(b)
	_cat_panel = _bottom_panel(-90 - NAME_H)
	_cat_panel.visible = false
	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 4)
	_cat_panel.add_child(_cat_row)


const NAME_H := 15  ## height of the small name line at the bottom of each hotbar slot


func _bottom_panel(bottom: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiTheme.panel_box()
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_bottom = bottom
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	return p


## Square button with a building picture (or a drawn glyph), a small key hint, and its
## name in small text along the bottom.
func _slot_button(icon_id: String, key: String, name: String, glyph := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(84, 66 + NAME_H)  # a little taller than wide: room for the name
	b.focus_mode = Control.FOCUS_NONE
	if glyph != "":
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.offset_bottom = -NAME_H
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(GlyphIcon.new(glyph, 30))
		b.add_child(center)
	else:
		var ic := _icon_rect(icon_id, 50)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		ic.offset_bottom = -NAME_H - 2
		ic.set_meta("icon_id", icon_id)
		b.add_child(ic)
	if key != "":
		var k := _hotkey_label(key)
		k.add_theme_font_size_override("font_size", 12)
		k.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.8))
		b.add_child(k)
	# The name, always shown small along the bottom edge.
	var nl := Label.new()
	nl.text = name
	nl.add_theme_font_size_override("font_size", 10)
	nl.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.85))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long name takes two lines
	nl.add_theme_constant_override("line_spacing", -3)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.anchor_left = 0.0
	nl.anchor_right = 1.0
	nl.anchor_top = 1.0
	nl.anchor_bottom = 1.0
	nl.offset_left = 2
	nl.offset_right = -2
	nl.offset_top = -NAME_H * 2 - 5
	nl.offset_bottom = -5  # breathing room under the word
	b.add_child(nl)
	return b


## Small, subtle price in the slot's top-right corner (nothing when free).
func _add_slot_price(b: Button, cost: Dictionary) -> void:
	if cost.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.offset_right = -3
	row.offset_top = 1
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	for item in cost:
		var n := Label.new()
		n.text = str(cost[item])
		n.add_theme_font_size_override("font_size", 10)
		n.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.75))
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(n)
		var ic := _icon_rect(BuildCatalog.ITEM_ICON[item], 12)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
	b.add_child(row)


## Opens the row of buildings for a category above the bar (or closes it if it is open).
func open_category(cat: String) -> void:
	if _open_cat == cat and _cat_panel.visible:
		_cat_panel.visible = false
		_open_cat = ""
		return
	_open_cat = cat
	for c in _cat_row.get_children():
		c.queue_free()
	_hotbar_slots.clear()
	var entries := BuildCatalog.in_category(cat, _world.tier)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var b := _slot_button(e.id, "", e.name)
		var tip_e: Dictionary = e
		tip(b, func(box: VBoxContainer):  # name, what it does and its price
			_tip_head(box, tip_e.id, tip_e.name)
			box.add_child(_small(tip_e.desc, UiTheme.TEXT))
			var cost := _world.cost_of(tip_e.kind, tip_e.tower)
			if not cost.is_empty():
				var pr := HBoxContainer.new()
				pr.add_theme_constant_override("separation", 12)
				for item in cost:
					var pc := HBoxContainer.new()
					pc.add_theme_constant_override("separation", 4)
					pc.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], 20))
					pc.add_child(_small(str(cost[item]), UiTheme.TEXT))
					pr.add_child(pc)
				box.add_child(pr))
		_set_new_badge(b, _new_ids.has(e.id))
		var seen_id: String = e.id
		b.mouse_entered.connect(func():  # seen once hovered
			if _new_ids.erase(seen_id):
				_update_new_badges())
		var id: String = e.id
		b.pressed.connect(func(): build_chosen.emit(id))
		_hotbar_slots[id] = b
		_cat_row.add_child(b)
	# Collapse to zero width around the anchor; the row's own size then grows it evenly.
	_cat_panel.offset_left = 0
	_cat_panel.offset_right = 0
	_cat_panel.visible = true


## The n-th building (0-based) in the open hotbar category, or "".
func category_building(n: int) -> String:
	if not _cat_panel.visible:
		return ""
	var entries := BuildCatalog.in_category(_open_cat, _world.tier)
	return entries[n].id if n < entries.size() else ""


func close_category() -> void:
	_cat_panel.visible = false
	_open_cat = ""


func is_category_open() -> bool:
	return _cat_panel.visible


# ------------------------------------------------------------ build window

## The build menu: a window in the middle of the screen with every building, grouped
## into categories, in a scrollable list.
func _build_window_panel() -> void:
	_build_window = _center_panel()
	_build_window.custom_minimum_size = Vector2(800, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_build_window.add_child(v)
	var top := HBoxContainer.new()
	var t := _title("Build")
	t.add_theme_font_size_override("font_size", 30)
	top.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var close := Button.new()
	close.text = "✕"
	close.tooltip_text = "Close [Esc]"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(32, 32)
	close.pressed.connect(func(): open_build_menu(false))
	top.add_child(close)
	v.add_child(top)
	var scroll := ScrollContainer.new()
	_build_scroll = scroll
	scroll.custom_minimum_size = Vector2(780, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_build_list = VBoxContainer.new()
	_build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_build_list)
	_fill_build_window(_build_list)


func _fill_build_window(list: VBoxContainer) -> void:
	for c in list.get_children():
		c.queue_free()
	_build_cards.clear()
	for cat in BuildCatalog.CATEGORIES:
		var head := _small(cat.to_upper(), UiTheme.GOLD)
		head.add_theme_font_override("font", UiTheme.title_font())
		head.add_theme_font_size_override("font_size", 18)
		list.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for e in BuildCatalog.in_category(cat, _world.tier):
				var card := _build_card(e)
				_build_cards[e.id] = card
				grid.add_child(card)
		list.add_child(grid)
		list.add_child(HSeparator.new())


## Command button: drawn icon, name underneath and a small, dim hotkey in the corner.
func _command_button(icon: String, text: String, key: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.tooltip_text = "%s  [%s]\n%s" % [text, key, tip]
	b.custom_minimum_size = Vector2(58, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph := GlyphIcon.new(icon, 19)
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(glyph)
	var name_l := Label.new()
	name_l.text = text
	name_l.add_theme_font_size_override("font_size", 11)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)
	b.add_child(v)
	b.add_child(_hotkey_label(key))
	return b


## Small, discreet hotkey hint in a button's top-left corner.
func _hotkey_label(key: String) -> Label:
	var l := Label.new()
	l.text = key
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(UiTheme.TEXT_DIM, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.position = Vector2(5, 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Build menu card: image, name, price and hotkey.
func _build_card(e: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 118)
	tip(b, func(box: VBoxContainer):
		_tip_head(box, e.id, e.name)
		var dl := _small(e.desc, UiTheme.TEXT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a narrow tip: wraps to two lines
		dl.custom_minimum_size.x = 220
		box.add_child(dl)
		if SimTowerTypes.TYPES.has(e.get("tower", "")):
			box.add_child(_tower_trait_row(e.tower)))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		open_build_menu(false)
		build_chosen.emit(e.id))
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
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long names take two lines
	title.custom_minimum_size.x = 104
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title)
	var price := HBoxContainer.new()
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost := _world.cost_of(e.kind, e.tower)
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
	if e.key != KEY_NONE:
		b.add_child(_hotkey_label(OS.get_keycode_string(e.key)))
	b.set_meta("price_box", price)
	return b


# ------------------------------------------------------------------ overlays

func _build_overlays() -> void:
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 60
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)

	# Chat: Enter opens a line at the bottom; Enter sends it. Cheat codes go to the world.
	_chat = LineEdit.new()
	_chat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_chat.custom_minimum_size = Vector2(420, 40)
	_chat.offset_left = -210
	_chat.offset_right = 210
	_chat.offset_top = -170
	_chat.offset_bottom = -130
	_chat.placeholder_text = "Say something…"
	_chat.add_theme_font_size_override("font_size", 17)
	_chat.visible = false
	_chat.text_submitted.connect(_on_chat)
	_chat.gui_input.connect(func(e: InputEvent):
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_chat.visible = false
			_chat.release_focus()
			_chat.accept_event())
	add_child(_chat)

	# Dev: the cheat codes, in a small box in the bottom-left corner.
	_cheat_box = Label.new()
	_cheat_box.text = "CHEATS  (Enter)\ngivemeeverything\ngreedisgood\nallitems\nnoammo\nkillall\nunlocktier2 … unlocktier5"
	_cheat_box.add_theme_font_size_override("font_size", 11)
	_cheat_box.add_theme_color_override("font_color", Color(UiTheme.TEXT_DIM, 0.75))
	_cheat_box.add_theme_constant_override("outline_size", 3)
	_cheat_box.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_cheat_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)  # for now, mid-left
	_cheat_box.offset_left = 10
	_cheat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cheat_box.visible = OS.is_debug_build()  # not listed in the exported game
	add_child(_cheat_box)

	_wave_banner = Label.new()
	_wave_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_wave_banner.offset_top = -180
	_wave_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_banner.add_theme_font_override("font", UiTheme.title_font())
	_wave_banner.add_theme_font_size_override("font_size", 64)
	_wave_banner.add_theme_constant_override("outline_size", 10)
	_wave_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_wave_banner.add_theme_color_override("font_color", Color.WHITE)
	_wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_banner.modulate.a = 0.0
	add_child(_wave_banner)

	_count_label = Label.new()
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_count_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_override("font", UiTheme.title_font())
	_count_label.add_theme_font_size_override("font_size", 230)
	_count_label.add_theme_constant_override("outline_size", 18)
	_count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.visible = false
	add_child(_count_label)
	_coming_label = Label.new()
	_coming_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_coming_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_coming_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_coming_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coming_label.text = "THEY ARE COMING!"
	_coming_label.add_theme_font_override("font", UiTheme.title_font())
	_coming_label.add_theme_font_size_override("font_size", 110)
	_coming_label.add_theme_constant_override("outline_size", 14)
	_coming_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_coming_label.add_theme_color_override("font_color", Color.WHITE)
	_coming_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coming_label.modulate.a = 0.0
	add_child(_coming_label)

	_blood = ColorRect.new()
	_blood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://game/ui/shaders/blood.gdshader")
	_blood.material = bm
	_blood.visible = false
	add_child(_blood)

	_end_panel = _center_panel()
	var esb := UiTheme.panel_box(Color(0.02, 0.0, 0.0, 0.92))
	esb.set_content_margin_all(36)
	esb.border_width_top = 3
	esb.border_color = UiTheme.BAD
	_end_panel.add_theme_stylebox_override("panel", esb)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 10)
	ev.custom_minimum_size.x = 520
	_end_title = _title("")
	_end_title.add_theme_font_size_override("font_size", 96)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_title)
	_end_sub = _small("", UiTheme.TEXT_DIM)
	_end_sub.add_theme_font_size_override("font_size", 18)
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_sub)
	_end_tiles = HBoxContainer.new()  # stat tiles: a big number over a small caption
	_end_tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_tiles.add_theme_constant_override("separation", 10)
	ev.add_child(_end_tiles)
	_end_stats = _small("", UiTheme.TEXT_DIM)
	_end_stats.add_theme_font_size_override("font_size", 15)
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_stats)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 10
	ev.add_child(spacer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for spec in [["Try again", func(): restart_pressed.emit()], ["Load game", func(): load_pressed.emit()],
			["Quit to title", func(): quit_pressed.emit()]]:
		var btn := _small_button(spec[0], "", spec[1])
		btn.custom_minimum_size = Vector2(150, 44)
		btn.add_theme_font_size_override("font_size", 17)
		row.add_child(btn)
	ev.add_child(row)
	_end_panel.add_child(ev)

	_menu_panel = _center_panel()
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	mv.add_child(_title("Menu"))
	for spec in [["Resume", toggle_menu], ["Save game", func(): save_pressed.emit()],
			["Load game", func(): load_pressed.emit()], ["Settings", _open_settings],
			["Restart", func(): restart_pressed.emit()],
			["Shortcuts", _help_from_menu],
			["Quit to title", func(): quit_pressed.emit()]]:
		var b := _small_button(spec[0], "", spec[1])
		b.custom_minimum_size = Vector2(240, 44)
		b.add_theme_font_size_override("font_size", 17)
		if spec[0] == "Load game":
			_load_btn = b
		mv.add_child(b)
	_menu_panel.add_child(mv)

	_help_panel = _center_panel()
	var hv := VBoxContainer.new()
	hv.add_child(_title("Shortcuts"))
	var txt := Label.new()
	txt.text = """B  build menu        1–9  building in open category             N  call next wave
R  rotate  (Shift+R the other way)
Drag with left mouse  build belts/fences in a line
X  demolish mode        Delete  demolish selected building
Right click / Esc  cancel building or selection
Space  pause
WASD / arrows / mouse at screen edge / middle mouse  move camera
Mouse wheel  zoom        M  sound on/off        F10  menu
F5  quick save        F9  quick load"""
	txt.add_theme_font_size_override("font_size", 17)
	hv.add_child(txt)
	var close := _small_button("Close", "[H]", toggle_help)
	close.custom_minimum_size = Vector2(120, 36)
	close.add_theme_font_size_override("font_size", 17)
	hv.add_child(close)
	_help_panel.add_child(hv)


## Intro shown when a new game starts: how the game works, and a Begin button.
func show_intro() -> void:
	if _intro_panel == null:
		_intro_panel = _center_panel()
		var sb := UiTheme.panel_box(Color(0.03, 0.035, 0.04, 0.94))
		sb.set_content_margin_all(32)
		_intro_panel.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 14)
		v.custom_minimum_size.x = 620
		var title := _title("HOLD THE PASS")
		title.add_theme_font_size_override("font_size", 44)
		v.add_child(title)
		var sub := _small("The monsters will not stop. Your factory has to keep up.", UiTheme.TEXT_DIM)
		sub.add_theme_font_size_override("font_size", 16)
		v.add_child(sub)
		var steps := [
			["1", "Monsters walk from the red portal to the green one. Each one that gets through costs a life."],
			["2", "Harvest wood and mine stone, turn them into ammo in a factory and run belts to your towers."],
			["3", "Make their path long with fences – it can never be fully blocked."],
		]
		for st in steps:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			var num := Label.new()
			num.text = st[0]
			num.custom_minimum_size = Vector2(30, 0)
			num.add_theme_font_override("font", UiTheme.title_font())
			num.add_theme_font_size_override("font_size", 30)
			num.add_theme_color_override("font_color", UiTheme.GOLD)
			row.add_child(num)
			var txt := Label.new()
			txt.text = st[1]
			txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			txt.custom_minimum_size.x = 560
			txt.add_theme_font_size_override("font_size", 16)
			row.add_child(txt)
			v.add_child(row)
		var begin := Button.new()
		begin.text = "BEGIN"
		begin.add_theme_font_override("font", UiTheme.title_font())
		begin.custom_minimum_size = Vector2(220, 52)
		begin.add_theme_font_size_override("font_size", 28)
		begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var accent := UiTheme.panel_box(UiTheme.GOLD)
		accent.set_content_margin_all(8)
		begin.add_theme_stylebox_override("normal", accent)
		var accent_hover := accent.duplicate() as StyleBoxFlat
		accent_hover.bg_color = UiTheme.GOLD.lightened(0.15)
		begin.add_theme_stylebox_override("hover", accent_hover)
		begin.add_theme_color_override("font_color", Color(0.02, 0.05, 0.1))
		begin.add_theme_color_override("font_hover_color", Color(0.02, 0.05, 0.1))
		begin.focus_mode = Control.FOCUS_NONE
		begin.pressed.connect(func():
			_intro_panel.visible = false
			begin_pressed.emit())
		v.add_child(begin)
		_intro_panel.add_child(v)
	_intro_panel.visible = true


func is_intro_open() -> bool:
	return _intro_panel != null and _intro_panel.visible


func _open_settings() -> void:
	_menu_panel.visible = false
	var p := SettingsPanel.new()
	add_child(p)
	p.closed.connect(func():
		p.queue_free()
		_menu_panel.visible = true)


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
	_info_key = ""   # rebuild the panels with icons
	for b in _cat_btns.values() + _hotbar_slots.values():
		for c in b.get_children():
			if c is TextureRect:
				if c.has_meta("icon_id"):
					c.texture = _thumbs.get_icon(c.get_meta("icon_id"))
	_fill_build_window(_build_list)


# -------------------------------------------------------------- update

## state: {"paused", "speed", "muted", "mode", "build_id", "dir", "selected", "hover_text"}
var _shown_tier := 1   ## the tier the build lists were made for
var _new_ids := {}     ## buildings unlocked during this game that the player hasn't hovered yet
var _cat_seen := {}    ## categories whose NEW tag the player has hovered away


## A small "NEW" tag in the top-left corner of a slot (or none).
func _set_new_badge(b: Button, on: bool) -> void:
	var old := b.get_node_or_null("NewBadge")
	if old != null:
		old.free()
	if not on:
		return
	var tag := PanelContainer.new()
	tag.name = "NewBadge"
	var muted := Color(0.5, 0.2, 0.18, 0.85)  # the accent, toned down
	var sb := UiTheme.panel_box(muted, muted, 0)
	sb.set_content_margin_all(1)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	tag.add_theme_stylebox_override("panel", sb)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.anchor_left = 0.5  # centred on the top edge: clear of the hotkey number and the price
	tag.anchor_right = 0.5
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.offset_top = -9
	var l := Label.new()
	l.text = "NEW"
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	tag.add_child(l)
	b.add_child(tag)


## New tier: the buildings it unlocks appear in the lists, tagged NEW.
func _on_tier_changed() -> void:
	for e in BuildCatalog.ENTRIES:
		if e.get("tier", 1) > _shown_tier and e.get("tier", 1) <= _world.tier:
			_new_ids[e.id] = true
			_cat_seen.erase(e.category)
	_shown_tier = _world.tier
	_update_new_badges()
	_fill_build_window(_build_list)
	if _cat_panel.visible:
		var cat := _open_cat
		_open_cat = ""
		open_category(cat)


func _update_new_badges() -> void:
	for cat in _cat_btns:
		var any := false
		for e in BuildCatalog.in_category(cat, _world.tier):
			any = any or _new_ids.has(e.id)
		_set_new_badge(_cat_btns[cat], any and not _cat_seen.has(cat))
	for id in _hotbar_slots:
		_set_new_badge(_hotbar_slots[id], _new_ids.has(id))


func refresh(state: Dictionary, delta: float) -> void:
	if _tip.visible:
		if not is_instance_valid(_tip_owner) or not _tip_owner.is_visible_in_tree():
			_hide_tip()
		else:
			_place_tip()
	if _world.tier != _shown_tier:
		_on_tier_changed()
	if state.get("mode", "") == "build" and _new_ids.has(state.get("build_id", "")):
		_new_ids.erase(state.build_id)  # seen: the player picked it
		_update_new_badges()
	var started := _world.waves_started()
	_wave_box.visible = _world.result == SimWorld.Result.PLAYING
	_update_quest_panel()
	var played := _world.tick / SimWorld.TICK_RATE
	_time_label.text = "%d:%02d" % [played / 60, played % 60]
	_update_inventory(state)
	_update_item_cards()
	_wave_btn.tooltip_text = "Send the next wave now [N]"
	var running := _world.wave_running()
	var shown := started - 1 if running else started  # the wave under way, else the next one
	if shown >= _world.waves.size():
		_next_label.text = "All waves beaten"
	else:
		var wv0: Dictionary = _world.waves[shown]
		var who0: String = wv0.name if wv0.count == 1 or wv0.name.ends_with("s") else wv0.name + "s"
		var boss := " (Boss)" if wv0.get("boss", false) else ""
		_next_label.text = ("Wave %d: %s%s" % [shown + 1, who0, boss]) if _world.endless \
			else "Wave %d/%d: %s%s" % [shown + 1, _world.waves.size(), who0, boss]
		if running:
			var alive := 0
			for m in _world.monsters:
				if m.wave == shown:
					alive += 1
			var left: int = wv0.count - mini(int((_world.tick - _world.wave_starts[shown]) / wv0.interval) + 1, wv0.count) + alive
			_next_label.text += "  -  %d left" % left
		_next_label.add_theme_color_override("font_color", UiTheme.BAD.lightened(0.3) if running else Color.WHITE)
	_wave_btn.visible = not running and started < _world.waves.size()
	_update_trait_row(started, running)
	(_top_lives[1] as Label).text = str(_world.lives)
	(_top_lives[1] as Label).add_theme_color_override("font_color", UiTheme.BAD if _world.lives <= 5 else UiTheme.TEXT)
	(_top_kills[1] as Label).text = str(_world.killed)
	if Engine.get_process_frames() % 10 == 0:
		for item in _top_res:
			var amount := _world.stock(item)
			_top_res[item][1].text = str(amount)
			var ic: TextureRect = _top_res[item][0].get_child(0)
			if ic.texture == null:
				ic.texture = _thumbs.get_icon(BuildCatalog.ITEM_ICON[item])  # icons are made in the background
			match item:  # resources show once they can be mined
				SimBuilding.Item.MINERAL: _top_res[item][0].visible = _world.tier >= 2
				SimBuilding.Item.AETHER: _top_res[item][0].visible = _world.tier >= 4 or amount > 0
				SimBuilding.Item.IRON: _top_res[item][0].visible = _world.tier >= 3
				_: _top_res[item][0].visible = true

	_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	_edge_marks.queue_redraw()

	match state.mode:
		"build":
			var e := BuildCatalog.by_id(state.build_id)
			_mode_label.text = "Building: %s" % e.get("name", "")
		"demolish":
			_mode_label.text = "Demolish mode"
		"carry":
			_mode_label.text = "Carrying %s – drop it on a tower, or on open ground to put it down. Right-click to cancel." % SimItems.item_name(state.get("carry_item", ""))
		_:
			_mode_label.text = ""

	# Build cards: highlight the selected one and grey out prices you can't afford.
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

	for id in _hotbar_slots:
		var hb: Button = _hotbar_slots[id]
		# What you can build stands out; what you can't (cost, or only one allowed) fades back.
		var be := BuildCatalog.by_id(id)
		var can: bool = _world.can_afford(be.kind, be.tower) \
			and not (be.kind == SimGrid.Cell.TOWN_HALL and (_world.has_town_hall() or not _world.town_hall_unlocked())) \
			and not (be.kind == SimGrid.Cell.ACADEMY and _world.academy() != null) \
			and be.get("tier", 1) <= _world.tier
		hb.modulate = Color(1.12, 1.12, 1.12, 1.0) if can else Color(0.7, 0.7, 0.7, 0.55)
		if state.mode == "build" and state.build_id == id:
			hb.add_theme_stylebox_override("normal", _selected_box())
		elif can:
			hb.add_theme_stylebox_override("normal", _affordable_box())
		else:
			hb.remove_theme_stylebox_override("normal")

	# The building panel sits above the hotbar, and above the open category row too.
	if _auto_toggle != null and _auto_toggle.button_pressed != _world.auto_waves:
		_auto_toggle.set_pressed_no_signal(_world.auto_waves)
	var panel_bottom := -118.0 - (_cat_panel.size.y + 6.0 if _cat_panel.visible else 0.0)
	if not is_equal_approx(_info_panel.offset_bottom, panel_bottom):
		_info_panel.offset_bottom = panel_bottom
		_info_panel.offset_top = panel_bottom
	# The open category stands out (active), the others not.
	for cat in _cat_btns:
		var cb: Button = _cat_btns[cat]
		var active: bool = cat == _open_cat and _cat_panel.visible
		if not cb.has_meta("active") or cb.get_meta("active") != active:
			cb.set_meta("active", active)
			if active:
				cb.add_theme_stylebox_override("normal", _selected_box())
				cb.add_theme_stylebox_override("hover", _selected_box())
			else:
				cb.remove_theme_stylebox_override("normal")
				cb.remove_theme_stylebox_override("hover")
	_update_info(state.selected, state.hover_text)

	# Toast and wave banner fade out.
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
	# Countdown before the first wave: big pulsing numbers.
	var cd := _world.countdown_ticks()
	_count_label.visible = cd > 0 and cd <= SimWaves.COUNTDOWN_TICKS  # big numbers only for the last 5 s
	if cd > 0:
		var secs := ceili(cd / float(SimWorld.TICK_RATE))
		_count_label.text = str(secs)
		var frac := float(cd % SimWorld.TICK_RATE) / SimWorld.TICK_RATE  # 1 -> 0 during each second
		_count_label.pivot_offset = _count_label.size / 2.0
		_count_label.scale = Vector2.ONE * (1.0 + 0.35 * frac)
		_count_label.modulate.a = 0.35 + 0.65 * frac
		_count_label.add_theme_color_override("font_color", Color.WHITE)
	if started > _last_wave:
		_last_wave = started  # (no "They are coming!" banner: the wave banner says it)
		_wave_banner.text = "Wave %d: %s" % [started, _world.waves[started - 1].name]
		_wave_banner_time = 3.0
	if _world.result != SimWorld.Result.PLAYING:
		_coming_time = 0.0
		_count_label.visible = false
		_wave_banner_time = 0.0
	_coming_time = maxf(_coming_time - delta, 0.0)
	_coming_label.modulate.a = clampf(_coming_time / 0.6, 0.0, 1.0)
	_coming_label.pivot_offset = _coming_label.size / 2.0
	_coming_label.scale = Vector2.ONE * (1.0 + 0.08 * (2.6 - _coming_time))
	_wave_banner_time = maxf(_wave_banner_time - delta, 0.0)
	_wave_banner.modulate.a = clampf(_wave_banner_time / 0.8, 0.0, 1.0)

	# End of the game: blood floods the screen on defeat; the panel fades in after a moment.
	if _world.result == SimWorld.Result.PLAYING:
		_end_panel.visible = false
		_blood.visible = false
		_end_time = 0.0
	else:
		_end_time += delta
		var lost := _world.result == SimWorld.Result.LOST
		var waves_done := _world.waves_started()
		_end_title.text = "DEFEAT" if lost else "VICTORY"
		_end_title.add_theme_color_override("font_color", UiTheme.BAD if lost else UiTheme.GOOD)
		_end_sub.text = "The pass has fallen. The monsters pour into the valley." if lost \
			else "The last of them lies still. The pass holds."
		if _end_tiles.get_child_count() == 0:
			var secs := _world.tick / SimWorld.TICK_RATE
			for st in [[str(waves_done) if _world.endless else "%d/%d" % [waves_done, _world.waves.size()], "WAVES"], [str(_world.killed), "SLAIN"],
					[str(_world.lives), "LIVES LEFT"] if _world.result != SimWorld.Result.LOST else [], ["%d:%02d" % [secs / 60, secs % 60], "TIME"], [str(_world.towers.size()), "TOWERS"]]:
				if st.is_empty():
					continue  # no "lives left" on a defeat
				var tile := PanelContainer.new()
				var tb := UiTheme.panel_box(Color(0, 0, 0, 0.45), Color(UiTheme.BRONZE, 0.6), 1)
				tb.set_content_margin_all(10)
				tile.add_theme_stylebox_override("panel", tb)
				tile.custom_minimum_size = Vector2(104, 0)
				var col := VBoxContainer.new()
				col.add_theme_constant_override("separation", 0)
				var num := _title(st[0])
				num.add_theme_font_size_override("font_size", 34)
				num.add_theme_color_override("font_color", Color(1.0, 0.84, 0.45))
				num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(num)
				var cap := _small(st[1], UiTheme.TEXT_DIM)
				cap.add_theme_font_size_override("font_size", 11)
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(cap)
				tile.add_child(col)
				_end_tiles.add_child(tile)
			_end_stats.text = "%s   ·   Seed %d" % [SimWorld.DIFFICULTY_NAMES[_world.difficulty], _world.map_seed]
		var esb := _end_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if esb != null:
			esb.border_color = UiTheme.BAD if lost else UiTheme.GOOD
		_blood.visible = lost
		if lost:
			(_blood.material as ShaderMaterial).set_shader_parameter("amount", clampf(_end_time / 2.5, 0.0, 1.0))
		_end_panel.visible = _end_time > (1.2 if lost else 0.4)
		_end_panel.modulate.a = clampf((_end_time - (1.2 if lost else 0.4)) / 0.8, 0.0, 1.0)


## Light background for buildings you can afford right now.
func _affordable_box() -> StyleBox:
	return UiTheme.game_button_styles(Color(0.2, 0.17, 0.14)).normal


func _selected_box() -> StyleBox:
	return UiTheme.game_button_styles(Color(0.2, 0.17, 0.14)).hover_pressed


## Gives a button the beveled, bronze-rimmed game look in a colour of its own.
func _style_game_button(b: Button, base: Color) -> void:
	var styles := UiTheme.game_button_styles(base)
	for st in styles:
		b.add_theme_stylebox_override(st, styles[st])
