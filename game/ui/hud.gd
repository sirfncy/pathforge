class_name GameHud
extends Control
## Everything on the screen over the world: the wave at the top, goods and lives in the corner
## with the quest under them, the hotbar at the bottom with the selected building's panel above it,
## the items in one corner and Build / Demolish in the other; and the windows (build menu, menu,
## item cards, the end). Put together from the pieces in Ui, in the plates of UiTheme.
## The UI never changes the simulation itself; it emits signals that main.gd turns into commands.

signal build_chosen(id: String)
signal demolish_toggled
signal recipe_chosen(cell: Vector2i, recipe: String)
signal demolish_selected
signal close_selected
signal restart_pressed
signal quit_pressed
signal next_wave_pressed
signal save_pressed
signal load_pressed
signal upgrade_chosen(cell: Vector2i, to: String)
signal tier_up_pressed
signal research_chosen(stat: String)
signal item_take(where: String, cell: Vector2i)
signal item_slot_clicked(cell: Vector2i)  ## the open tower's empty item slot was clicked
signal item_drag_start(where: String, cell: Vector2i)  ## an item pressed in its slot: carry it
signal inventory_grab(slot: int)
signal inventory_release(over_ui: bool)
signal card_picked(i: int)  ## one of the offered item cards was chosen

const EDGE := 10.0      ## between the panels and the edge of the screen
const TILE := 84.0      ## side of the hotbar's buttons
const BAR_TOP := EDGE + TILE + 14.0 + 6.0  ## what stands on the hotbar starts this high up
const FADED := Color(0.82, 0.8, 0.78, 0.62)  ## what you can't build now

var _world: SimWorld
var _thumbs: Thumbnails

# Top bar
var _wave_panel: WavePanel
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

# Bottom section
var _info_panel: PanelContainer
var _info_box: VBoxContainer
var _info_key := ""            # what the info panel currently shows; rebuilt when it changes
var _info_refresh: Callable    # updates the numbers in the built panel
var _build_window: PanelContainer
var _build_list: VBoxContainer
var _build_scroll: ScrollContainer
var _build_cards := {}         # id -> Button (cards in the build window)
var _hotbar_slots := {}        # id -> Button
var _cat_btns := {}            # category -> Button
var _cat_panel: PanelContainer ## row of buildings for the open category
var _cat_row: HBoxContainer
var _open_cat := ""

# Overlays
var _toast: Label
var _toast_time := 0.0
var _wave_banner: WaveBanner
var _count_label: Label     ## big "5, 4, 3, 2, 1" before the first wave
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
	_tip = Ui.panel("bar", 14, 10)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.top_level = true
	_tip.z_index = 100
	_tip.visible = false
	_tip_box = Ui.column(6)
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


## A tooltip heading: picture and name.
func _tip_head(box: VBoxContainer, icon: String, text: String) -> void:
	var head := Ui.row(10)
	head.add_child(_icon_rect(icon, 40))
	var l := Ui.heading(text, 22)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(l)
	box.add_child(head)


## A picture in a small frame of its own (see UiTheme.PLATES).
func _framed_icon(key: String, px: float, plate := "slot") -> PanelContainer:
	var p := Ui.panel(plate, 5)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_icon_rect(key, px))
	return p


## What something costs: a small picture and a number for each good.
func _cost_row(cost: Dictionary, px := 22, gap := 12) -> HBoxContainer:
	var row := Ui.row(gap)
	for item in cost:
		var c := Ui.row(4)
		c.add_child(_icon_rect(BuildCatalog.ITEM_ICON[item], px))
		var n := Ui.text(str(cost[item]), UiTheme.TEXT)
		n.set_meta("item", item)
		c.add_child(n)
		row.add_child(c)
	return row


## A tall bar with its text inside; soft stripes glide along what is done.
## update(share 0..1, text).
func _big_bar(fill := "fill") -> Dictionary:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(360, 32)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.add_theme_stylebox_override("fill", UiTheme.plate(fill, 0))
	var stripes := ColorRect.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripes.material = ShaderMaterial.new()
	(stripes.material as ShaderMaterial).shader = _stripe_shader()
	stripes.position = Vector2(3, 3)
	bar.add_child(stripes)
	var text := Ui.centred(Ui.text("", Color.WHITE))
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.add_theme_constant_override("outline_size", 4)
	text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	bar.add_child(text)
	return {"root": bar, "update": func(share: float, words: String) -> void:
		bar.value = share
		stripes.size = Vector2(maxf(bar.size.x * share - 6.0, 0.0), bar.size.y - 6.0)
		text.text = words}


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
	thumbs.ready_all.connect(_on_icons_ready)


## Is the mouse over the UI? Then clicks should not reach the game board.
func is_mouse_over_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null and hovered != self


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
	_build_window.visible = open
	_figures_wait = 0.0
	if open:  # as large as its content, as far as there is room
		var need := _build_list.get_combined_minimum_size()
		_build_scroll.custom_minimum_size = Vector2(need.x + 4.0, minf(need.y, get_viewport_rect().size.y - 160.0))


func is_build_menu_open() -> bool:
	return _build_window.visible


# ---------------------------------------------------------------- top bar

## The bar in the top right corner: goods in store, lives, kills and the menu.
func _build_top_bar() -> void:
	var bar := Ui.panel("bar", 14, 5)
	(bar.get_theme_stylebox("panel") as StyleBox).content_margin_right = 7
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_right = -EDGE
	bar.offset_top = EDGE
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	var row := Ui.row(14)
	bar.add_child(row)
	for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON, SimBuilding.Item.AETHER]:
		var pic := _icon_rect(BuildCatalog.ITEM_ICON[item], 30)
		_top_res[item] = _stat_chip(pic, BuildCatalog.ITEM_NAMES[item])
		row.add_child(_top_res[item][0])
	row.add_child(VSeparator.new())
	var heart := GlyphIcon.new("aim_strongest", 22)
	heart.color = Color(0.82, 0.19, 0.15)
	_top_lives = _stat_chip(heart, "Lives")
	row.add_child(_top_lives[0])
	var skull := GlyphIcon.new("boss", 20)
	skull.color = UiTheme.TEXT_DIM
	_top_kills = _stat_chip(skull, "Kills")
	row.add_child(_top_kills[0])
	row.add_child(VSeparator.new())
	var menu_btn := Ui.glyph_button("menu", Vector2(38, 34), 18)
	menu_btn.tooltip_text = "Menu [F10]"
	menu_btn.pressed.connect(toggle_menu)
	row.add_child(menu_btn)

	# The quest panel, under the bar on the right.
	_quest_panel = Ui.panel("bar", 14, 10)
	_quest_panel.anchor_left = 1.0
	_quest_panel.anchor_right = 1.0
	_quest_panel.offset_right = -EDGE
	_quest_panel.offset_top = EDGE + 52
	_quest_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quest_panel)
	_quest_box = Ui.column(4)
	_quest_panel.add_child(_quest_box)

	# The wave, the button that starts it and the auto toggle, together at the top.
	var start := Ui.word_button("START WAVE", func(): next_wave_pressed.emit(), Vector2(128, 42), 20, "red")
	start.tooltip_text = "Start wave [N]"
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# "Auto" with a little toggle under it: on, the waves come by themselves.
	var auto_col := Ui.column(1)
	auto_col.add_child(Ui.centred(Ui.caption("AUTO")))
	_auto_toggle = CheckButton.new()
	_auto_toggle.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:  # just the switch, no button box
		_auto_toggle.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_auto_toggle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the 4× switch, scaled down smoothly
	_auto_toggle.add_theme_icon_override("unchecked", _switch_icon(false))
	_auto_toggle.add_theme_icon_override("checked", _switch_icon(true))
	_auto_toggle.tooltip_text = "Waves start by themselves"
	_auto_toggle.toggled.connect(func(on: bool): _world.queue_command({"type": "auto_waves", "on": on}))
	auto_col.add_child(_auto_toggle)
	_wave_panel = WavePanel.new()
	add_child(_wave_panel)
	_wave_panel.setup(_world, _thumbs, tip, _trait_tip, start, auto_col)


## The current quest and its steps, ticked off as they are done. Rebuilt only when it changes.
func _update_quest_panel() -> void:
	_quest_panel.visible = _world.quests and _world.quest < SimWorld.QUEST_COUNT
	if not _quest_panel.visible:
		return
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
	_quest_box.add_child(Ui.caption("QUEST %d / %d" % [_world.quest + 1, SimWorld.QUEST_COUNT]))
	for st in steps:
		var row := Ui.row(8)
		var mark := GlyphIcon.new("check" if st[1] else "todo", 13)
		mark.color = UiTheme.GOOD if st[1] else UiTheme.TEXT_DIM
		row.add_child(mark)
		var ql := Ui.text(st[0], UiTheme.TEXT_DIM if st[1] else UiTheme.TEXT)
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a narrow box: long steps wrap
		ql.custom_minimum_size.x = 214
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
	_inv_panel = Ui.panel("bar", 10, 8)
	_inv_panel.anchor_top = 1.0  # bottom-left corner
	_inv_panel.anchor_bottom = 1.0
	_inv_panel.offset_left = EDGE
	_inv_panel.offset_bottom = -EDGE
	_inv_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var col := Ui.column(6)
	col.add_child(Ui.centred(Ui.caption("ITEMS")))
	var slots := GridContainer.new()  # two columns: short enough to stay clear of the info panel
	slots.columns = 2
	slots.add_theme_constant_override("h_separation", 5)
	slots.add_theme_constant_override("v_separation", 5)
	col.add_child(slots)
	for i in SimWorld.INVENTORY_SIZE:
		var b := Ui.button(Vector2(50, 50), "slot")
		Ui.fill(b, _icon_rect("", 40), 4)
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
		tip(b, func(box: VBoxContainer):
			if slot < _world.inventory.size():
				_item_tip(box, _world.inventory[slot])
			else:
				box.add_child(Ui.text("Empty", UiTheme.TEXT_DIM)))
	_inv_panel.add_child(col)
	add_child(_inv_panel)
	_drag_icon = _icon_rect("", 60)
	_drag_icon.size = Vector2(60, 60)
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
			var it: String = _world.inventory[i] if i < _world.inventory.size() else ""
			var pic: TextureRect = _inv_slots[i].get_child(0)
			pic.texture = _thumbs.get_icon("titem_" + it) if it != "" else null
			pic.modulate.a = 0.3 if i == carry_slot else 1.0
			UiTheme.dress(_inv_slots[i], "tile" if it != "" else "slot")
	_drag_icon.visible = carrying != ""
	if carrying != "":
		_drag_icon.texture = _thumbs.get_icon("titem_" + carrying)
		_drag_icon.position = get_viewport().get_mouse_position() - _drag_icon.size / 2.0


# ------------------------------------------------------------------ item cards
var _cards_layer: Control
var _cards_row: HBoxContainer
var _cards_key := ""


## Every fifth wave: three item cards over a dimmed screen; the player picks one.
func _build_item_cards() -> void:
	_cards_layer = ColorRect.new()
	_cards_layer.color = Color(0, 0, 0, 0.6)
	_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_layer.visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards_layer.add_child(center)
	var col := Ui.column(22)
	center.add_child(col)
	col.add_child(Ui.centred(Ui.heading("PICK ONE", 44)))
	_cards_row = Ui.row(26)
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
		var b := Ui.button(Vector2(268, 356), "card")
		var v := Ui.column(12)
		v.alignment = BoxContainer.ALIGNMENT_BEGIN  # the pictures in line, however long the text
		v.add_child(_framed_icon("titem_" + it, 128))
		v.add_child(Ui.centred(Ui.heading(SimItems.item_name(it), 28)))
		v.add_child(Rule.new())
		var effect := Ui.centred(Ui.text(SimItems.ITEMS[it].effect, UiTheme.TEXT, 15))
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(effect)
		Ui.fill(b, v, 30)
		b.pressed.connect(func() -> void: card_picked.emit(i))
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


# ------------------------------------------------------------ info panel

func _build_info_panel() -> void:
	# The selected building's panel: centred at the bottom, just above the hotbar.
	_info_panel = Ui.panel("panel", 26, 22)
	_info_panel.anchor_top = 1.0
	_info_panel.anchor_bottom = 1.0
	_info_panel.anchor_left = 0.5
	_info_panel.anchor_right = 0.5
	_info_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_info_panel.custom_minimum_size = BUILDING_PANEL_SIZE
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
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.texture = _thumbs.get_icon(key) if key != "" else null
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A small on/off switch drawn in code: a light grey track with a bronze border (so it reads on the dark bar),
## the game's red when on, with a white knob.
func _switch_icon(on: bool) -> ImageTexture:
	const SS := 4  # drawn at 4× and shown at 24×13, so it stays sharp on high-density screens
	var w := 24.0
	var h := 13.0
	var img := Image.create(int(w) * SS, int(h) * SS, false, Image.FORMAT_RGBA8)
	var track := UiTheme.ACCENT if on else Color(0.3, 0.28, 0.26)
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


## What a monster trait does, and what beats it.
func _trait_tip(box: VBoxContainer, tr: String) -> void:
	var info: Dictionary = SimTraits.MONSTER[tr]
	box.add_child(Ui.heading(info.name, 22))
	box.add_child(Ui.text(info.desc, UiTheme.TEXT))
	var chip := _trait_chip(info.counter)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(chip)
	var names: Array[String] = []
	for id in SimTraits.towers_with(info.counter):
		names.append(SimTowerTypes.TYPES[id].name)
	var l := Ui.text(", ".join(names))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 240
	box.add_child(l)


## A small tag for a tower trait: the symbol of the monster trait it beats, and its name.
func _trait_chip(tr: String) -> PanelContainer:
	var chip := Ui.panel("tag", 8, 2)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.add_child(WavePanel.symbol(SimTraits.beaten_by(tr), SimTraits.TOWER[tr].name, true, 0.9))
	return chip


## A tower type's traits as a row of chips (empty when it has none).
func _tower_trait_row(type: String) -> HBoxContainer:
	var row := Ui.row(6)
	for tr in SimTraits.tower_traits(type):
		var chip := _trait_chip(tr)
		chip.tooltip_text = SimTraits.TOWER[tr].desc
		row.add_child(chip)
	return row


## Every building's panel has this size (the largest one's), so small ones feel roomy.
const BUILDING_PANEL_SIZE := Vector2(720, 450)


## Rebuilds the info panel when something else is selected, or when it changes; else only its figures.
func _update_info(selected: Variant) -> void:
	var key := ""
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
		_clear_info()
		_info_panel.visible = key != ""
		if key == "":
			return
		_info_panel.offset_top = _info_panel.offset_bottom  # grow anew from the bottom
		_fill_info_building(selected)
		if _info_box.get_child_count() == 1:  # only the name (a wall): a small panel
			_info_panel.custom_minimum_size = Vector2(400, 0)
		else:
			# Same size for every building: the content sits in the middle, under the header.
			_info_panel.custom_minimum_size = BUILDING_PANEL_SIZE
			_info_box.add_child(Rule.new())
			_info_box.move_child(_info_box.get_child(-1), 1)
			for at in [2, -1]:
				var pad := Control.new()
				pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
				pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_info_box.add_child(pad)
				_info_box.move_child(pad, at)
	if _info_refresh.is_valid():
		_info_refresh.call()


## A picture and its number. Returns [box, number].
func _stat_chip(pic: Control, name: String) -> Array:
	var box := Ui.row(5)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.tooltip_text = name
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var n := Ui.heading("0", 21)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(n)
	return [box, n]


var _title_row: HBoxContainer  ## the selected building's name row (the level bar goes there)


func _fill_info_building(cell: Vector2i) -> void:
	var id := BuildCatalog.id_for(_world, cell)
	var entry := BuildCatalog.info(id)
	var b: SimBuilding = _world.buildings.get(cell)
	var header := Ui.row(14)
	header.add_child(_framed_icon(id, 62, "tile"))
	var names := Ui.column(5)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_row = Ui.row(10)
	var title: String = entry.get("name", "?")
	var desc: String = entry.get("desc", "")
	var title_l := Ui.heading(title, 28)
	title_l.mouse_filter = Control.MOUSE_FILTER_STOP
	if desc != "":
		tip(title_l, func(box: VBoxContainer):
			_tip_head(box, id, title)
			box.add_child(Ui.text(desc, UiTheme.TEXT)))
	_title_row.add_child(title_l)
	if b is SimTower and b.ammo_item != SimBuilding.Item.NONE:
		_title_row.add_child(_badge("LEVEL %d" % b.level()))
	elif b is SimTownHall:
		_title_row.add_child(_badge("TIER %d" % _world.tier))
	if b is SimTower:
		_title_row.add_child(_tower_trait_row(b.type))
	names.add_child(_title_row)
	header.add_child(names)
	var demolish := Ui.glyph_button("trash", Vector2(42, 42), 22, UiTheme.BAD)
	demolish.tooltip_text = "Demolish [Delete]"
	demolish.pressed.connect(func(): demolish_selected.emit())
	header.add_child(demolish)
	var close := Ui.glyph_button("close", Vector2(42, 42), 16)
	close.pressed.connect(func(): close_selected.emit())
	header.add_child(close)
	_info_box.add_child(header)

	if b != null and b.construction > 0:
		var bar := _big_bar()
		_info_box.add_child(bar.root)
		_info_refresh = func() -> void:
			var bb: SimBuilding = _world.buildings.get(cell)
			if bb != null:
				var done := 1.0 - float(bb.construction) / maxi(bb.construction_total, 1)
				bar.update.call(done, "Building  ·  %d %%" % roundi(100.0 * done))
	elif b is SimWorkshop:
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
		_fill_pipe(b)
	elif b is SimSplitter:
		_fill_splitter(cell)
	elif b is SimBelt:
		_fill_belt(b)


## A glass section of pipe between two copper flanges: water streams through it, rippling and
## bubbling, when it is joined to a pump; otherwise it is an empty tube.
func _fill_pipe(b: SimBuilding) -> void:
	var wet: bool = _world.water.has(b.cell)
	if b is SimPump:  # the pump's water is counted at its outlet, where the pipes join
		wet = _world.water.has((b as SimPump).outlet())
	var row := Ui.row(0, true)
	var tube := Ui.panel("groove", 0)
	tube.custom_minimum_size = Vector2(340, 38)
	tube.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var inner := ColorRect.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.material = ShaderMaterial.new()
	(inner.material as ShaderMaterial).shader = _water_shader()
	(inner.material as ShaderMaterial).set_shader_parameter("wet", wet)
	tube.add_child(inner)
	for part in [null, tube, null]:
		if part == null:
			part = Ui.panel("fill", 0)
			part.custom_minimum_size = Vector2(18, 54)
		row.add_child(part)
	_info_box.add_child(row)
	_info_box.add_child(Ui.centred(Ui.text("Water flowing" if wet else "Empty", UiTheme.GOOD if wet else UiTheme.TEXT_DIM)))


## A little map of the splitter: items come in at the bottom; the three outputs sit round it.
## Click one to shut it (a red cross) or open it again.
func _fill_splitter(cell: Vector2i) -> void:
	const SIDE := Vector2(58, 58)
	const ARROW := {"front": "▲", "left": "◀", "right": "▶", "in": "▲"}
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var toggles := {}
	for slot in ["", "front", "", "left", "core", "right", "", "in", ""]:
		var piece: Control
		match slot:
			"": piece = Control.new()
			"core": piece = _icon_rect("splitter", SIDE.x)
			"in": piece = Ui.centred(Ui.text(ARROW["in"], UiTheme.TEXT_DIM, 24))
			_:
				var tb := Ui.button(SIDE)
				tb.add_theme_font_size_override("font_size", 24)
				tb.tooltip_text = "Open or shut"
				tb.pressed.connect(func(): _world.queue_command({"type": "splitter_toggle", "cell": cell, "side": slot}))
				toggles[slot] = tb
				piece = tb
		piece.custom_minimum_size = SIDE
		grid.add_child(piece)
	_info_box.add_child(grid)
	_info_refresh = func() -> void:
		var sp := _world.buildings.get(cell) as SimSplitter
		if sp != null:
			for which in toggles:
				var open := not sp.is_closed(SimSplitter.side_of(sp.dir, which))
				(toggles[which] as Button).text = ARROW[which] if open else "✕"
				UiTheme.dress(toggles[which], "button" if open else "chosen")


## How much of the belt's capacity is in use, in items per minute; red when it is full.
func _fill_belt(b: SimBelt) -> void:
	var cell := b.cell
	var cap: float = [60.0, 60.0, 90.0, 120.0][b.tier]  # items per minute at full speed
	var gauge := _big_bar()
	var fill := (gauge.root as ProgressBar).get_theme_stylebox("fill") as StyleBoxTexture
	_info_box.add_child(gauge.root)
	# Measured in game ticks (right at any game speed, and while paused) over a sliding
	# window of about ten seconds, so the reading settles on a steady value.
	var samples: Array = []  # [tick, items passed so far]
	var st := {"rate": 0.0}
	_info_refresh = func() -> void:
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
			st.rate = cap if per_min >= cap * 0.95 else per_min  # a full belt: exactly its capacity
		var share: float = st.rate / cap
		gauge.update.call(share, "%.0f / %.0f per min" % [st.rate, cap])
		var tint := Color.WHITE.lerp(Color(1.25, 0.42, 0.38), clampf((share - 0.6) / 0.4, 0.0, 1.0))
		if fill.modulate_color != tint:
			fill.modulate_color = tint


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
		vec3 deep = vec3(0.03, 0.2, 0.28);
		vec3 bright = vec3(0.24, 0.62, 0.7);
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


## A tower's item slot: a plus to drop an item on, or the item with a button to take it off.
func _item_slot(cell: Vector2i, item: String) -> Control:
	var slot := Ui.panel("slot" if item == "" else "tag", 8, 6)
	slot.custom_minimum_size = ITEM_SLOT_SIZE  # the same size empty or full: the panel never jumps
	if item == "":
		slot.tooltip_text = "Item slot"
		slot.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				item_slot_clicked.emit(cell))
		_tower_slot = slot
		_tower_slot_cell = cell
		var plus := GlyphIcon.new("plus", 20)
		plus.color = Color(UiTheme.TEXT_DIM, 0.6)
		plus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.add_child(plus)
		return slot
	tip(slot, func(box: VBoxContainer): _item_tip(box, item))
	# Press and drag it away: to the inventory, onto another tower or down on the ground.
	slot.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				item_drag_start.emit("tower", cell)
			else:
				inventory_release.emit(_inv_panel.get_global_rect().has_point(get_viewport().get_mouse_position())))
	var inner := Ui.row(8)
	inner.add_child(_icon_rect("titem_" + item, 44))
	var name_l := Ui.text(SimItems.item_name(item), UiTheme.TEXT, 15)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(name_l)
	var take := Ui.glyph_button("take", Vector2(38, 38), 20)
	tip(take, func(box: VBoxContainer): box.add_child(Ui.text("Take off", UiTheme.TEXT)))
	take.pressed.connect(func(): item_take.emit("tower", cell))
	inner.add_child(take)
	slot.add_child(inner)
	return slot


## Item Forger: pick an item to forge (only those unlocked now), then the forge itself:
## inputs -> progress -> the item.
func _fill_item_factory(cell: Vector2i) -> void:
	var f := _world.building_at(cell) as SimWorkshop
	# What to forge: the button shows the chosen item; the list opens over the panel. What an
	# item does and costs is in its tooltip.
	var holder := Ui.row(0, true)
	var pick := Ui.button(Vector2(310, 56))
	var face := Ui.row(10)
	if f.recipe != "":
		face.add_child(_icon_rect("titem_" + SimRecipes.RECIPES[f.recipe].item, 44))
	var what := Ui.text(SimRecipes.RECIPES[f.recipe].name if f.recipe != "" else "Choose an item", UiTheme.TEXT, 16)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.add_child(what)
	face.add_child(GlyphIcon.new("down", 16))
	Ui.fill(pick, face, 10)
	holder.add_child(pick)
	var drop := Ui.panel("bar", 8)
	drop.top_level = true
	drop.z_index = 60
	drop.visible = false
	holder.add_child(drop)
	var rows := Ui.column(2)
	drop.add_child(rows)
	pick.pressed.connect(func():
		drop.visible = not drop.visible
		if drop.visible:
			drop.reset_size()
			# Open upwards: the panel sits at the bottom of the screen.
			drop.global_position = pick.global_position + Vector2(0, -drop.size.y - 4)
			drop.size.x = maxf(drop.size.x, pick.size.x))
	for rid in f.recipe_ids():
		var r: Dictionary = SimRecipes.RECIPES[rid]
		if r.get("tier", 1) > _world.tier:
			continue  # only items that can be forged now
		var btn := Ui.button(Vector2(294, 46), "chosen" if rid == f.recipe else "bare")
		btn.disabled = f.forging() and rid != f.recipe
		btn.modulate.a = 0.45 if btn.disabled else 1.0
		var line := Ui.row(10)
		line.add_child(_icon_rect("titem_" + r.item, 38))
		line.add_child(Ui.text(r.name, UiTheme.TEXT, 15))
		Ui.fill(btn, line, 4)
		tip(btn, func(box: VBoxContainer): _recipe_tip(box, rid))
		btn.pressed.connect(func():
			drop.visible = false
			recipe_chosen.emit(cell, rid))
		rows.add_child(btn)
	_info_box.add_child(holder)
	if f.recipe == "":
		return
	var r: Dictionary = f.get_recipe()
	var in_cards := {}
	var in_row := Ui.row(4)
	for item in r.inputs:
		in_cards[item] = _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of %d" % r.inputs[item], 96)
		in_row.add_child(in_cards[item].root)
	var water_card: Dictionary = {}
	if r.get("water", false):  # the finest items are quenched: water is an input too
		water_card = _info_card("pump", "Water", "✗", "", 96)
		in_row.add_child(water_card.root)
	var mid := _work_column("", r.ticks, "FORGED")
	var out := Ui.column(4)
	out.custom_minimum_size.x = 116
	var out_icon := _icon_rect("titem_" + r.item, 84)
	out_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.add_child(out_icon)
	out.add_child(Ui.centred(Ui.text(r.name, UiTheme.TEXT)))
	_info_box.add_child(_flow([_framed(in_row, "INPUT"), mid.root, _framed(out, "OUTPUT")]))
	var shown_held := f.held
	_info_refresh = func() -> void:
		var fac := _world.building_at(cell) as SimWorkshop
		if fac == null or fac.held != shown_held:
			return  # (the panel is rebuilt: its key includes the held item)
		var missing := false
		for item in in_cards:
			var have := mini(fac.stock(item), r.inputs[item])
			if fac.forging():
				have = r.inputs[item]  # already in the forge
			in_cards[item].big.text = str(have)
			_paint(in_cards[item].big, UiTheme.GOOD if have >= r.inputs[item] else UiTheme.TEXT)
			missing = missing or have < r.inputs[item]
		if not water_card.is_empty():
			water_card.big.text = "✓" if fac.watered else "✗"
			_paint(water_card.big, UiTheme.GOOD if fac.watered else UiTheme.BAD)
			missing = missing or not fac.watered
		out_icon.modulate.a = 1.0 if fac.held != "" else 0.35 + 0.65 * fac.progress / float(r.ticks)
		var word := "%d s left" % ceili((r.ticks - fac.progress) / float(SimWorld.TICK_RATE) / (1.5 if fac.watered else 1.0))
		var col := UiTheme.GOOD
		if fac.held != "":
			word = "Inventory full"
			col = UiTheme.BAD
		elif missing:
			word = "Needs water" if r.get("water", false) and not fac.watered else "Waiting"
			col = UiTheme.TEXT_DIM
		mid.update.call(word, col, fac.progress, fac.progress / float(r.ticks))


## Factory like in Satisfactory: recipe choice on top, inputs on the left, product on the right,
## with rates per minute, and in the middle the cycle, the productivity and a one-word status.
func _fill_factory(cell: Vector2i, f: SimFactory) -> void:
	var recipes := Ui.row(10, true)
	for rid in f.recipe_ids():
		var r: Dictionary = SimRecipes.RECIPES[rid]
		if r.get("tier", 1) > _world.tier:
			continue  # e.g. aether ammo before aether can be harvested
		var btn := Ui.button(Vector2(120, 92), "tile_chosen" if rid == f.recipe else "tile")
		var v := Ui.column(2)
		v.add_child(_icon_rect(BuildCatalog.ITEM_ICON[r.out], 54))
		v.add_child(Ui.centred(Ui.text(r.name, UiTheme.TEXT, 13)))
		Ui.fill(btn, v)
		btn.pressed.connect(func(): recipe_chosen.emit(cell, rid))
		recipes.add_child(btn)
	_info_box.add_child(recipes)
	if f.recipe == "":
		return
	var r: Dictionary = f.get_recipe()
	var per_min: float = 60.0 * SimWorld.TICK_RATE / r.ticks  # batches per minute at full speed
	var in_cards := {}
	var in_row := Ui.row(4)
	for item in r.inputs:
		in_cards[item] = _rate_card(item, per_min * r.inputs[item], f.input_max())
		in_row.add_child(in_cards[item].root)
	var mid := _work_column("%.1f s / cycle" % (r.ticks / float(SimWorld.TICK_RATE)), r.ticks)
	var out_card := _rate_card(r.out, per_min * r.out_count, f.output_max())
	_info_box.add_child(_flow([_framed(in_row, "INPUT"), mid.root, _framed(out_card.root, "OUTPUT")]))
	var st := {"last": -1, "prod": 0.0}  # productivity is a smoothed share of time spent working
	_info_refresh = func() -> void:
		var fac := _world.buildings.get(cell) as SimFactory
		if fac == null:
			return
		var missing := false
		for item in in_cards:
			in_cards[item].fill.call(fac.stock(item))
			missing = missing or fac.stock(item) < r.inputs[item]
		out_card.fill.call(fac.output)
		var working: bool = fac.progress != st.last and st.last >= 0
		st.last = fac.progress
		st.prod = lerpf(st.prod, 1.0 if working else 0.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		var word := "Producing"
		var col := UiTheme.GOOD
		if fac.output + r.out_count > fac.output_max():
			word = "Output full"
			col = UiTheme.BAD
		elif missing:
			word = "Idle"
			col = UiTheme.TEXT_DIM
		mid.update.call(word, col, fac.progress, st.prod)


## The boxes of a production panel side by side, with arrows between them.
func _flow(parts: Array) -> HBoxContainer:
	var row := Ui.row(12, true)
	for i in parts.size():
		if i > 0:
			var a := GlyphIcon.new("aim_first", 20)
			a.color = UiTheme.BRONZE
			row.add_child(a)
		row.add_child(parts[i])
	return row


## Card for one item: large picture, name, rate per minute and what is stored.
## Returns {"root": Control, "fill": Callable(amount)}.
func _rate_card(item: int, rate: float, cap: int) -> Dictionary:
	var card := _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], ("%.1f" % rate).trim_suffix(".0"), "per minute")
	card.fill = func(n: int) -> void:
		card.extra.text = "" if cap <= 1 else "%d / %d stored" % [n, cap]  # towers store nothing
	return card


## A tray with its caption on top (INPUT / OUTPUT).
func _framed(content: Control, caption: String) -> Control:
	var panel := Ui.panel("tray", 14, 10)
	var v := Ui.column(4)
	v.add_child(Ui.centred(Ui.caption(caption)))
	var mid := CenterContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(content)
	v.add_child(mid)
	panel.add_child(v)
	return panel


## Aura Tower: pick the stat it boosts for every tower in its range.
func _fill_aura(t: SimTower) -> void:
	var cell := t.cell
	var row := Ui.row(14, true)
	var btns := {}
	for f in [["damage", "DAMAGE"], ["speed", "SPEED"], ["range", "RANGE"]]:
		var focus: String = f[0]
		var b := Ui.button(Vector2(150, 124), "tile")
		var v := Ui.column(4)
		var g := GlyphIcon.new("stat_" + focus, 38)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(g)
		v.add_child(Ui.centred(Ui.heading("+%d %%" % SimTower.AURA_PCT[focus], 28)))
		v.add_child(Ui.centred(Ui.caption(f[1])))
		Ui.fill(b, v)
		b.pressed.connect(func(): _world.queue_command({"type": "aura_focus", "cell": cell, "focus": focus}))
		row.add_child(b)
		btns[focus] = b
	_info_box.add_child(row)
	_info_refresh = func() -> void:
		var at := _world.buildings.get(cell) as SimTower
		if at != null:
			for k in btns:
				UiTheme.dress(btns[k], "tile_chosen" if k == at.aura_focus else "tile")


## Like the factory: the ammo it needs on the left, the attack in the middle, what it deals on
## the right; under them the item slot and the upgrades.
func _fill_tower(t: SimTower) -> void:
	var cell := t.cell
	# Which ammo it takes, when it can take more than one kind (plain or magic).
	var kinds: Array = [t.ammo_item]
	if t.special_item() != SimBuilding.Item.NONE and _world.tier >= 2:
		kinds.append(t.special_item())
	var picked := clampi(t.ammo_pick, 0, kinds.size() - 1)
	var ammo_card := _rate_card(kinds[picked], t.ammo_per_minute(), SimTower.AMMO_MAX)
	var ammo_box := Ui.column(6)
	ammo_box.add_child(ammo_card.root)
	if kinds.size() > 1:
		var pick := OptionButton.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.custom_minimum_size = Vector2(160, 36)
		for i in kinds.size():
			pick.add_icon_item(_thumbs.get_icon(BuildCatalog.ITEM_ICON[kinds[i]]), BuildCatalog.ITEM_NAMES[kinds[i]], i)
		pick.get_popup().add_theme_constant_override("icon_max_width", 24)
		pick.add_theme_constant_override("icon_max_width", 24)
		pick.select(picked)
		pick.item_selected.connect(func(i: int): _world.queue_command({"type": "set_ammo", "cell": cell, "pick": i}))
		ammo_box.add_child(pick)
	var tags := ""
	if t.volley > 1:
		tags += "\n%d shots" % t.volley
	if t.hits > 1:
		tags += "\n%d targets" % t.hits
	if t.min_range > 0:
		tags += "\nblind under %.1f tiles" % (t.min_range / 1000.0)
	var mid := _work_column("%.1f s / attack%s" % [t.cooldown_ticks / float(SimWorld.TICK_RATE), tags], t.cooldown_ticks)
	var dmg_card := _info_card("", "Damage", "0", "per second")
	_info_box.add_child(_flow([_framed(ammo_box, "INPUT"), mid.root, _framed(dmg_card.root, "OUTPUT")]))
	# Level: progress to the next one, beside the tower's name.
	var lvl_bar := ProgressBar.new()
	lvl_bar.custom_minimum_size = Vector2(90, 12)
	lvl_bar.show_percentage = false
	lvl_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_row.add_child(lvl_bar)
	var lvl_next := Ui.text("", UiTheme.TEXT_DIM, 12)
	_title_row.add_child(lvl_next)
	# Priority: which monster the tower shoots – three symbols with tooltips, under its name.
	var aim_row := Ui.row(4)
	aim_row.add_child(Ui.caption("PRIORITY"))
	var aim_btns := {}
	for opt in [["first", "Furthest along the road"], ["strongest", "Most health"], ["nearest", "Nearest to the tower"]]:
		var ab := Ui.glyph_button("aim_" + opt[0], Vector2(34, 28), 15)
		tip(ab, func(box: VBoxContainer): box.add_child(Ui.text(opt[1], UiTheme.TEXT)))
		ab.pressed.connect(func(): _world.queue_command({"type": "set_aim", "cell": cell, "aim": opt[0]}))
		aim_row.add_child(ab)
		aim_btns[opt[0]] = ab
	_title_row.get_parent().add_child(aim_row)
	# The item slot, with the upgrade paths to its right. Upgrades the Town Hall has not
	# unlocked yet are not shown; hovering one shows what it changes.
	var slot_row := Ui.row(12, true)
	slot_row.add_child(_item_slot(cell, t.item))
	var up_btns := {}
	if _world.tier >= 2:  # tower upgrades appear with Town Hall tier 2
		for to in SimTowerTypes.TYPES[t.type].get("upgrades", []):
			if SimTowerTypes.TYPES[to].get("tier", 2) > _world.tier:
				continue
			var btn := _upgrade_button(cell, to)
			var from: String = t.type
			tip(btn, func(box: VBoxContainer): _fill_upgrade_compare(box, from, to))
			up_btns[to] = btn
			slot_row.add_child(btn)
	_info_box.add_child(slot_row)

	var tst := {"prod": 0.0}
	_info_refresh = func() -> void:
		var tw := _world.buildings.get(cell) as SimTower
		if tw == null:
			return
		for k in aim_btns:
			UiTheme.dress(aim_btns[k], "chosen" if k == tw.aim else "button")
		ammo_card.fill.call([tw.ammo, tw.special_ammo, tw.aether_ammo][clampi(tw.ammo_pick, 0, 2)])
		var firing: bool = tw.cooldown > 0
		var empty: bool = not tw.has_ammo() and not _world.infinite_ammo
		var word := "Firing" if firing else ("No ammo" if empty else "Ready")
		var wcol := UiTheme.GOOD if firing else (UiTheme.BAD if empty else UiTheme.TEXT_DIM)
		tst.prod = lerpf(tst.prod, 1.0 if firing else 0.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		mid.update.call(word, wcol, tw.cooldown_ticks - tw.cooldown if firing else 0, tst.prod)
		dmg_card.big.text = "%.0f" % tw.dps()
		var facts: Array[String] = ["%d kills" % tw.kills]
		if tw.level() > 1:
			facts.append("+%d %% (level)" % (SimTower.LEVEL_DAMAGE_PCT * (tw.level() - 1)))
		if tw.aether_ammo > 0:
			facts.append("%d %s" % [tw.aether_ammo, BuildCatalog.ITEM_NAMES[tw.aether_item()].to_lower()])
		elif tw.special_ammo > 0:
			facts.append("%d %s" % [tw.special_ammo, BuildCatalog.ITEM_NAMES[tw.special_item()].to_lower()])
		dmg_card.extra.text = "\n".join(facts)
		var lo := SimTower.kills_for_level(tw.level())
		var hi := SimTower.kills_for_level(tw.level() + 1)
		lvl_bar.max_value = hi - lo
		lvl_bar.value = tw.kills - lo
		lvl_next.text = "%d / %d kills" % [tw.kills, hi]
		for to in up_btns:
			(up_btns[to] as Button).disabled = not _world.can_pay(_world.upgrade_cost(to))


## Tooltip for a tower item: its picture, name and effect.
func _item_tip(box: VBoxContainer, it: String) -> void:
	_tip_head(box, "titem_" + it, SimItems.item_name(it))
	box.add_child(Ui.text(SimItems.ITEMS[it].effect, UiTheme.TEXT))


## Tooltip for an Item Forger recipe: the item, what it does and what it costs.
func _recipe_tip(box: VBoxContainer, rid: String) -> void:
	var rr: Dictionary = SimRecipes.RECIPES[rid]
	_item_tip(box, rr.item)
	var costs := _cost_row(rr.inputs)
	if rr.get("water", false):  # water, shown like the other inputs
		var drop := GlyphIcon.new("drop", 20)
		costs.add_child(drop)
	box.add_child(costs)


## Shots per second of a tower type, bursts included.
func _shots_per_s(t: Dictionary) -> float:
	var burst: int = t.get("burst", 1)
	return 30.0 * burst / float(t.cooldown + t.get("burst_gap", 0) * (burst - 1))


## Upgrade preview: "Arrow Tower -> Volley Tower", what it does, then every stat that changes
## as old -> new; what gets worse is red.
func _fill_upgrade_compare(box: VBoxContainer, from: String, to: String) -> void:
	var a: Dictionary = SimTowerTypes.TYPES[from]
	var b: Dictionary = SimTowerTypes.TYPES[to]
	_tip_head(box, to, b.name)
	box.add_child(Ui.text(b.desc, UiTheme.TEXT))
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
		grid.add_child(Ui.text(r[0]))
		grid.add_child(Ui.text(r[3] % r[1]))
		grid.add_child(Ui.text("→"))
		grid.add_child(Ui.text(r[3] % r[2], UiTheme.GOOD if better else UiTheme.BAD))
	box.add_child(grid)
	if b.get("aim", "first") != a.get("aim", "first"):
		box.add_child(Ui.text("Aims at the toughest monster" if b.get("aim") == "strongest" else "Aims at the monster closest to the exit", UiTheme.GOOD))


func _upgrade_button(cell: Vector2i, to: String) -> Button:
	var b := Ui.button(Vector2(232, 68))
	b.pressed.connect(func(): upgrade_chosen.emit(cell, to))
	var h := Ui.row(10)
	h.add_child(_icon_rect(to, 56))
	var v := Ui.column(0)
	v.add_child(Ui.text(SimTowerTypes.TYPES[to].name, UiTheme.TEXT, 15))
	var cost := _world.upgrade_cost(to)
	if not cost.is_empty():
		v.add_child(_cost_row(cost, 20))
	h.add_child(v)
	Ui.fill(b, h)
	return b


## War Academy: a research tree. The academy is the root; a branch of five levels grows from it
## for each stat. Click the next node of a branch to research it; the academy then takes exactly
## what that node costs, and it completes once everything is delivered.
func _fill_academy() -> void:
	const NUMERALS := ["I", "II", "III", "IV", "V"]
	var tree := Ui.row(0)
	tree.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # not stretched: the trunk ends at the last branch
	var root_node := _tree_node("★")
	root_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.dress(root_node, "done")
	tree.add_child(root_node)
	tree.add_child(_tree_line(Vector2(14, 2)))
	var trunk := MarginContainer.new()  # the line the branches hang from: from the middle of the first to the last
	trunk.add_theme_constant_override("margin_top", 21)
	trunk.add_theme_constant_override("margin_bottom", 21)
	var stem := _tree_line(Vector2(2, 0))
	(stem.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	trunk.add_child(stem)
	tree.add_child(trunk)
	var rows := Ui.column(8)
	var nodes := {}  # stat -> Array of node buttons
	for stat in SimAcademy.ORDER:
		var info: Dictionary = SimAcademy.STATS[stat]
		var row := Ui.row(0)
		row.add_child(_tree_line(Vector2(12, 2)))
		var name_l := Ui.text(info.name, UiTheme.TEXT, 13)
		name_l.custom_minimum_size.x = 104
		name_l.tooltip_text = info.desc
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(name_l)
		var list := []
		for lv in SimAcademy.MAX_LEVEL:
			if lv > 0:
				row.add_child(_tree_line(Vector2(10, 2)))
			var n := _tree_node(NUMERALS[lv])
			tip(n, func(box: VBoxContainer):
				box.add_child(Ui.heading("%s %s" % [info.name, NUMERALS[lv]], 22))
				box.add_child(Ui.text(info.desc, UiTheme.TEXT))
				box.add_child(_cost_row(SimAcademy.cost(lv + 1))))
			n.pressed.connect(func(): research_chosen.emit(stat))
			row.add_child(n)
			list.append(n)
		nodes[stat] = list
		rows.add_child(row)
	tree.add_child(rows)
	# To the right of the tree: what the chosen research needs, delivered so far of each.
	var layout := Ui.row(18, true)
	layout.add_child(tree)
	var req := Ui.row(4)
	var have := {}
	for item in SimAcademy.ACCEPTS:
		have[item] = _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of 0", 84)
		req.add_child(have[item].root)
	var deliver := _framed(req, "NEEDED")
	layout.add_child(deliver)
	_info_box.add_child(layout)
	_info_refresh = func() -> void:
		var ac := _world.academy()
		if ac == null:
			return
		for stat in nodes:
			var level: int = _world.research.get(stat, 0)
			for lv in nodes[stat].size():
				var state := "done" if lv < level else ("button" if lv == level else "locked")
				if lv == level and ac.target == stat:
					state = "target"
				UiTheme.dress(nodes[stat][lv], state)
				(nodes[stat][lv] as Button).disabled = state != "button"
		deliver.visible = ac.target != ""
		for item in have:
			var need: int = ac.target_cost.get(item, 0) if deliver.visible else 0
			have[item].big.text = str(mini(ac.stock(item), need))
			_paint(have[item].big, UiTheme.GOOD if ac.stock(item) >= need else UiTheme.TEXT)
			have[item].cap.text = "of %d" % need


## A node in the research tree: a small square button with a label.
func _tree_node(text: String) -> Button:
	var b := Ui.button(Vector2(42, 42))
	b.text = text
	b.add_theme_font_override("font", UiTheme.title_font())
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_disabled_color", UiTheme.TEXT)
	return b


func _tree_line(size: Vector2) -> Control:
	var c := Ui.row(0)
	var line := ColorRect.new()
	line.color = Color(UiTheme.BRONZE, 0.7)
	line.custom_minimum_size = size
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(line)
	return c


## Town Hall: what has to be delivered on the left, what the next tier gives on the right.
func _fill_town_hall() -> void:
	var next := _world.tier + 1
	if _world.tier >= SimTownHall.MAX_TIER:
		var done := Ui.row(10, true)
		var tick := GlyphIcon.new("check", 24)
		tick.color = UiTheme.GOOD
		done.add_child(tick)
		done.add_child(Ui.text("Everything is unlocked", UiTheme.TEXT, 17))
		_info_box.add_child(done)
		return
	var cost := _world.next_tier_cost()
	var in_row := Ui.row(6, true)
	var cards := {}
	for item in cost:
		cards[item] = _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], "0", "of %d" % cost[item], 100)
		in_row.add_child(cards[item].root)
	var need_wave := _world.tier_wave_needed()
	var wave_card := {}
	if need_wave > 0:  # beating a wave is part of the price
		wave_card = _info_card("wave", "Wave", "0", "of %d" % need_wave, 100)
		in_row.add_child(wave_card.root)
	var out := Ui.column(8)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for u in SimTownHall.TIER_UNLOCKS.get(next, []):
		var piece := Ui.column(0)
		piece.custom_minimum_size.x = 88
		piece.add_child(_icon_rect(UNLOCK_ICONS.get(u, ""), 50))
		piece.add_child(Ui.centred(Ui.text(UNLOCK_NAMES.get(u, u), UiTheme.TEXT, 12)))
		grid.add_child(piece)
	out.add_child(grid)
	_info_box.add_child(_flow([_framed(in_row, "NEEDED"), _framed(out, "TIER %d" % next)]))
	var btn := Ui.word_button("UPGRADE TO TIER %d" % next, func(): tier_up_pressed.emit(), Vector2(300, 48), 24, "red")
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_info_box.add_child(btn)
	_info_refresh = func() -> void:
		var hall := _world.town_hall()
		if hall == null:
			return
		for item in cards:
			var have := mini(hall.stock(item), cost[item])
			cards[item].big.text = str(have)
			_paint(cards[item].big, UiTheme.GOOD if have >= cost[item] else UiTheme.TEXT)
		var waved := _world.waves_cleared >= need_wave
		if not wave_card.is_empty():
			wave_card.big.text = str(mini(_world.waves_cleared, need_wave))
			_paint(wave_card.big, UiTheme.GOOD if waved else UiTheme.TEXT)
		btn.disabled = not hall.can_pay(cost) or not waved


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


## A small tag (LEVEL 2, TIER 1) beside a panel's title.
func _badge(text: String) -> Control:
	var p := Ui.panel("tag", 9, 2)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(Ui.centred(Ui.caption(text, 13)))
	return p


## Storehouse: how much of everything, and how full it is.
func _fill_storehouse(sh: SimStorehouse) -> void:
	var cell := sh.cell
	var shelf := HFlowContainer.new()
	shelf.alignment = FlowContainer.ALIGNMENT_CENTER
	shelf.add_theme_constant_override("h_separation", 10)
	shelf.add_theme_constant_override("v_separation", 8)
	var labels := {}
	for item in SimStorehouse.ACCEPTS:
		var need := 3 if item in [SimBuilding.Item.IRON, SimBuilding.Item.IRON_BAR, SimBuilding.Item.STEEL] \
			else (2 if item == SimBuilding.Item.MINERAL else (4 if item == SimBuilding.Item.AETHER_GLASS else 1))
		if _world.tier < need:
			continue  # only goods the player can get yet
		var spot := Ui.column(2)
		spot.add_child(_framed_icon(BuildCatalog.ITEM_ICON[item], 50))
		labels[item] = Ui.centred(Ui.heading("0", 21))
		spot.add_child(labels[item])
		shelf.add_child(spot)
	_info_box.add_child(shelf)
	var bar := _big_bar()
	_info_box.add_child(bar.root)
	_info_refresh = func() -> void:
		var s2 := _world.buildings.get(cell) as SimStorehouse
		if s2 == null:
			return
		var total := 0
		for item in labels:
			var n: int = s2.stored.get(item, 0)
			total += n
			(labels[item] as Label).text = str(n)
		var room := SimStorehouse.CAPACITY * maxi(labels.size(), 1)
		bar.update.call(total / float(room), "%d / %d" % [total, room])


## Resource Eater: how full it is towards the next life.
func _fill_eater(ea: SimEater) -> void:
	var cell := ea.cell
	_info_box.add_child(Ui.centred(Ui.caption("NEXT LIFE", 14)))
	var bar := _big_bar("fill_red")
	_info_box.add_child(bar.root)
	_info_refresh = func() -> void:
		var e2 := _world.buildings.get(cell) as SimEater
		if e2 != null:
			bar.update.call(e2.points / float(SimEater.LIFE_POINTS), "%d / %d" % [e2.points, SimEater.LIFE_POINTS])


## Miner or harvester: the node on the left, the work in the middle, the output on the right.
func _fill_miner(m: SimMiner) -> void:
	var cell := m.cell
	var node := _info_card(BuildCatalog.ITEM_ICON[m.item], BuildCatalog.ITEM_NAMES[m.item], "∞", "")
	var mid := _work_column("%.2f s / item" % (m.interval() / float(SimWorld.TICK_RATE)), m.interval())
	var out_card := _rate_card(m.item, 60.0 * SimWorld.TICK_RATE / m.interval(), SimMiner.BUFFER_MAX)
	_info_box.add_child(_flow([_framed(node.root, "NODE"), mid.root, _framed(out_card.root, "OUTPUT")]))
	var st := {"prod": 0.0}
	_info_refresh = func() -> void:
		var mn := _world.buildings.get(cell) as SimMiner
		if mn == null:
			return
		out_card.fill.call(mn.buffer)
		var full: bool = mn.buffer >= SimMiner.BUFFER_MAX
		st.prod = lerpf(st.prod, 0.0 if full else 1.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		mid.update.call("Output full" if full else "Working", UiTheme.BAD if full else UiTheme.GOOD, mn.timer, st.prod)


## Picture, name, a big figure and a caption under it; `extra` for more lines.
func _info_card(icon_id: String, name: String, big_text: String, caption: String, wide := 124) -> Dictionary:
	var col := Ui.column(1)
	col.custom_minimum_size.x = wide
	if icon_id != "":
		col.add_child(_icon_rect(icon_id, 66))
	col.add_child(Ui.centred(Ui.text(name, UiTheme.TEXT)))
	var big := Ui.centred(Ui.heading(big_text, 30))
	col.add_child(big)
	var cap := Ui.centred(Ui.text(caption, UiTheme.TEXT_DIM, 12))
	col.add_child(cap)
	var extra := Ui.centred(Ui.text("", UiTheme.TEXT_DIM, 12))
	col.add_child(extra)
	return {"root": col, "big": big, "extra": extra, "cap": cap}


## The middle of a production panel: status word, cycle bar, cycle time and the productivity.
## update(word, colour, bar value, productivity 0..1).
func _work_column(cycle_text: String, bar_max: int, caption := "PRODUCTIVITY") -> Dictionary:
	var mid := Ui.column(5)
	mid.custom_minimum_size.x = 140
	var status := Ui.centred(Ui.heading("", 20))
	mid.add_child(status)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(140, 15)
	bar.show_percentage = false
	bar.max_value = maxi(bar_max, 1)
	mid.add_child(bar)
	mid.add_child(Ui.centred(Ui.text(cycle_text, UiTheme.TEXT_DIM, 12)))
	var share := Ui.centred(Ui.heading("0 %", 28))
	mid.add_child(share)
	mid.add_child(Ui.centred(Ui.caption(caption, 11)))
	return {"root": mid, "update": func(word: String, col: Color, value: float, prod: float) -> void:
		status.text = word
		_paint(status, col)
		bar.value = value
		share.text = "%d %%" % roundi(prod * 100.0)}


# -------------------------------------------------------------- command panel

## Build and Demolish, in the bottom right corner.
func _build_command_card() -> void:
	var panel := Ui.panel("bar", 7)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_right = -EDGE
	panel.offset_bottom = -EDGE
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row := Ui.row(5)
	panel.add_child(row)
	var build := _slot_button(TILE, "", "B", "Build", "build")
	build.pressed.connect(func(): open_build_menu(not _build_window.visible))
	row.add_child(build)
	_demolish_btn = _slot_button(TILE, "", "X", "Demolish", "trash")
	_demolish_btn.pressed.connect(func(): demolish_toggled.emit())
	row.add_child(_demolish_btn)


var _demolish_btn: Button


# ------------------------------------------------------ hotkey bar and satchel

## Hotkey bar at the bottom centre: one button per category (keys 1–4). Picking a
## category opens a row with its buildings just above the bar.
func _build_hotbar() -> void:
	var bar := _bottom_panel(-EDGE)
	var row := Ui.row(5)
	bar.add_child(row)
	for i in BuildCatalog.CATEGORIES.size():
		var cat: String = BuildCatalog.CATEGORIES[i]
		var b := _slot_button(TILE, "", str(i + 1), cat, cat.to_lower())
		b.pressed.connect(func(): open_category(cat))
		b.mouse_entered.connect(func():
			_cat_seen[cat] = true
			_update_new_badges())
		_cat_btns[cat] = b
		row.add_child(b)
	_cat_panel = _bottom_panel(-BAR_TOP)
	_cat_panel.visible = false
	_cat_row = Ui.row(5)
	_cat_panel.add_child(_cat_row)


func _bottom_panel(bottom: float) -> PanelContainer:
	var p := Ui.panel("bar", 7)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_bottom = bottom
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(p)
	return p


## Square button with a building's picture (or a drawn symbol), its name under it and a small
## key hint in the corner.
func _slot_button(side: float, icon_id: String, key: String, name: String, glyph := "") -> Button:
	var b := Ui.button(Vector2(side, side), "tile")
	var v := Ui.column(0)
	var pic: Control = GlyphIcon.new(glyph, 32) if glyph != "" else _icon_rect(icon_id, 48)
	pic.set_meta("icon_id", icon_id)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pic)
	v.add_child(_name_line(name, 11))
	Ui.fill(b, v, 6)
	if key != "":
		b.add_child(_hotkey_label(key))
	return b


## A building's name under its picture; a long one takes two lines.
func _name_line(name: String, px: int) -> Label:
	var l := Ui.centred(Ui.text(name, UiTheme.TEXT, px))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	return l


## A building in a tooltip: what it does, what it beats and what it costs.
func _building_tip(box: VBoxContainer, e: Dictionary) -> void:
	_tip_head(box, e.id, e.name)
	var what := Ui.text(e.desc, UiTheme.TEXT)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 250
	box.add_child(what)
	if not SimTraits.tower_traits(e.get("tower", "")).is_empty():
		box.add_child(_tower_trait_row(e.tower))
	var cost := _world.cost_of(e.kind, e.tower)
	if not cost.is_empty():
		box.add_child(_cost_row(cost))


## Opens the row of buildings for a category above the bar (or closes it if it is open).
func open_category(cat: String) -> void:
	if _open_cat == cat and _cat_panel.visible:
		close_category()
		return
	_open_cat = cat
	for c in _cat_row.get_children():
		c.queue_free()
	_hotbar_slots.clear()
	for e in BuildCatalog.in_category(cat, _world.tier):
		var id: String = e.id
		var b := _slot_button(TILE + 10.0, id, "", e.name)
		tip(b, func(box: VBoxContainer): _building_tip(box, e))
		_set_new_badge(b, _new_ids.has(id))
		b.mouse_entered.connect(func():  # seen once hovered
			if _new_ids.erase(id):
				_update_new_badges())
		b.pressed.connect(func(): build_chosen.emit(id))
		_hotbar_slots[id] = b
		_cat_row.add_child(b)
	# Collapse to zero width around the anchor; the row's own size then grows it evenly.
	_cat_panel.offset_left = 0
	_cat_panel.offset_right = 0
	_cat_panel.visible = true


func close_category() -> void:
	_cat_panel.visible = false
	_open_cat = ""


func is_category_open() -> bool:
	return _cat_panel.visible


# ------------------------------------------------------------ build window

## The build menu: every building with its picture and price, one shelf for each category.
func _build_window_panel() -> void:
	_build_window = _center_panel()
	var v := Ui.column(10)
	_build_window.add_child(v)
	v.add_child(Ui.window_head("BUILD", func(): open_build_menu(false)))
	_build_scroll = ScrollContainer.new()
	_build_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_build_scroll)
	_build_list = Ui.column(8)
	_build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_scroll.add_child(_build_list)
	_fill_build_window()


func _fill_build_window() -> void:
	for c in _build_list.get_children():
		_build_list.remove_child(c)
		c.queue_free()
	_build_cards.clear()
	for cat in BuildCatalog.CATEGORIES:
		var head := Ui.row(12)
		head.add_child(Ui.heading(cat.to_upper(), 20))
		head.add_child(Rule.new(true))
		_build_list.add_child(head)
		var shelf := Ui.row(8)
		for e in BuildCatalog.in_category(cat, _world.tier):
			_build_cards[e.id] = _build_card(e)
			shelf.add_child(_build_cards[e.id])
		_build_list.add_child(shelf)


## Small, discreet hotkey hint in a button's top-left corner.
func _hotkey_label(key: String) -> Label:
	var l := Ui.caption(key, 13)
	l.position = Vector2(9, 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Build menu card: picture, name, price and hotkey.
func _build_card(e: Dictionary) -> Button:
	var b := Ui.button(Vector2(120, 134), "tile")
	tip(b, func(box: VBoxContainer): _building_tip(box, e))
	b.pressed.connect(func():
		open_build_menu(false)
		build_chosen.emit(e.id))
	var v := Ui.column(1)
	var pic := _icon_rect(e.id, 70)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pic)
	v.add_child(_name_line(e.name, 13))
	var price := _cost_row(_world.cost_of(e.kind, e.tower), 22, 9)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(price)
	Ui.fill(b, v, 8)
	if e.key != KEY_NONE:
		b.add_child(_hotkey_label(OS.get_keycode_string(e.key)))
	b.set_meta("price", price)
	return b


# ------------------------------------------------------------------ overlays

func _build_overlays() -> void:
	_toast = Ui.heading("", 24)
	_toast.add_theme_stylebox_override("normal", UiTheme.plate("bar", 20, 8))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 92
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.modulate.a = 0.0
	add_child(Ui.centred(_toast))

	# Chat: Enter opens a line at the bottom; Enter sends it. Cheat codes go to the world.
	_chat = LineEdit.new()
	_chat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_chat.custom_minimum_size = Vector2(420, 42)
	_chat.offset_left = -210
	_chat.offset_right = 210
	_chat.offset_top = -170
	_chat.offset_bottom = -128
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

	# Dev: the cheat codes, in a small box at the left edge.
	_cheat_box = Ui.text("CHEATS  (Enter)\n%s" % "\n".join(CHEATS), Color(UiTheme.TEXT_DIM, 0.75), 11)
	_cheat_box.add_theme_constant_override("outline_size", 3)
	_cheat_box.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_cheat_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_cheat_box.offset_left = 10
	_cheat_box.visible = OS.is_debug_build()  # not listed in the exported game
	add_child(_cheat_box)

	_wave_banner = WaveBanner.new()
	add_child(_wave_banner)

	_count_label = Ui.centred(Ui.heading("", 230, Color.WHITE))
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_count_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_count_label.add_theme_constant_override("outline_size", 18)
	_count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_count_label.visible = false
	add_child(_count_label)

	_blood = ColorRect.new()
	_blood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://game/ui/shaders/blood.gdshader")
	_blood.material = bm
	_blood.visible = false
	add_child(_blood)

	_build_end_panel()
	_build_menu()
	_build_help()


func _build_end_panel() -> void:
	_end_panel = _center_panel()
	var v := Ui.column(12)
	v.custom_minimum_size.x = 640
	_end_title = Ui.centred(Ui.heading("", 100))
	v.add_child(_end_title)
	_end_sub = Ui.centred(Ui.text("", UiTheme.TEXT_DIM, 18))
	v.add_child(_end_sub)
	v.add_child(Rule.new())
	_end_tiles = Ui.row(10, true)  # stat tiles: a big number over a small caption
	v.add_child(_end_tiles)
	_end_stats = Ui.centred(Ui.text("", UiTheme.TEXT_DIM, 15))
	v.add_child(_end_stats)
	var row := Ui.row(10, true)
	row.add_child(Ui.word_button("TRY AGAIN", func(): restart_pressed.emit(), Vector2(190, 52), 24, "red"))
	row.add_child(Ui.word_button("LOAD", func(): load_pressed.emit(), Vector2(190, 52)))
	row.add_child(Ui.word_button("QUIT", func(): quit_pressed.emit(), Vector2(190, 52)))
	v.add_child(row)
	_end_panel.add_child(v)


func _build_menu() -> void:
	_menu_panel = _center_panel()
	var v := Ui.column(10)
	v.add_child(Ui.centred(Ui.heading("MENU", 38)))
	v.add_child(Rule.new())
	v.add_child(Ui.word_button("RESUME", toggle_menu))
	v.add_child(Ui.word_button("SAVE", func(): save_pressed.emit()))
	_load_btn = Ui.word_button("LOAD", func(): load_pressed.emit())
	v.add_child(_load_btn)
	v.add_child(Ui.word_button("SETTINGS", _open_settings))
	v.add_child(Ui.word_button("SHORTCUTS", _help_from_menu))
	v.add_child(Ui.word_button("RESTART", func(): restart_pressed.emit()))
	v.add_child(Ui.word_button("QUIT", func(): quit_pressed.emit()))
	_menu_panel.add_child(v)


const KEYS := [["B", "Build menu"], ["X", "Demolish"], ["1 – 9", "Category, building"], ["Delete", "Demolish the selected"],
	["R", "Rotate"], ["Right click", "Cancel"], ["Drag", "Belts and walls in a line"], ["Space", "Pause"],
	["W A S D", "Move the camera"], ["N", "Next wave"], ["Wheel", "Zoom"], ["M", "Sound"],
	["F5", "Quick save"], ["F9", "Quick load"], ["F10", "Menu"], ["H", "Shortcuts"]]


func _build_help() -> void:
	_help_panel = _center_panel()
	var v := Ui.column(14)
	v.add_child(Ui.centred(Ui.heading("SHORTCUTS", 38)))
	v.add_child(Rule.new())
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 9)
	for pair in KEYS:
		var key := _badge(pair[0])
		key.size_flags_horizontal = Control.SIZE_SHRINK_END
		grid.add_child(key)
		var what := Ui.text(pair[1], UiTheme.TEXT, 16)
		what.custom_minimum_size.x = 200
		grid.add_child(what)
	v.add_child(grid)
	var close := Ui.word_button("CLOSE", toggle_help, Vector2(180, 46))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)
	_help_panel.add_child(v)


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
	var p := Ui.panel("panel", 34, 28)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.visible = false
	add_child(p)
	return p


func _on_icons_ready() -> void:
	_info_key = "?"   # rebuild the panels with icons
	for b in _hotbar_slots.values():
		for pic in b.find_children("*", "TextureRect", true, false):
			pic.texture = _thumbs.get_icon(pic.get_meta("icon_id"))
	_fill_build_window()


# -------------------------------------------------------------- update

## state: {"paused", "speed", "muted", "mode", "build_id", "dir", "selected", "hover_text"}
var _shown_tier := 1   ## the tier the build lists were made for
var _new_ids := {}     ## buildings unlocked during this game that the player hasn't hovered yet
var _cat_seen := {}    ## categories whose NEW tag the player has hovered away


## A small "NEW" tag on the top edge of a slot (or none).
func _set_new_badge(b: Button, on: bool) -> void:
	var old := b.get_node_or_null("NewBadge")
	if (old != null) == on:
		return
	if not on:
		old.free()
		return
	var tag := Ui.panel("tag_red", 7, 1)
	tag.name = "NewBadge"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.anchor_left = 0.5  # centred: clear of the hotkey number
	tag.anchor_right = 0.5
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.offset_top = -9
	tag.add_child(Ui.heading("NEW", 11))
	b.add_child(tag)


## New tier: the buildings it unlocks appear in the lists, tagged NEW.
func _on_tier_changed() -> void:
	for e in BuildCatalog.ENTRIES:
		if e.get("tier", 1) > _shown_tier and e.get("tier", 1) <= _world.tier:
			_new_ids[e.id] = true
			_cat_seen.erase(e.category)
	_shown_tier = _world.tier
	_update_new_badges()
	_fill_build_window()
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


## state: {"mode", "build_id", "selected", "carry_item", "carry_slot"}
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
	_update_inventory(state)
	_update_item_cards()
	# Figures, prices and buttons ten times a second (and at once when you do something).
	var doing := [state.mode, state.build_id, state.selected, state.get("carry_item", "")]
	_figures_wait -= delta
	if _figures_wait <= 0.0 or doing != _figures_for:
		_figures_wait = 0.1
		_figures_for = doing
		_update_figures(state)
	# The building panel sits above the hotbar, and above the open category row too.
	var panel_bottom := -BAR_TOP - (_cat_panel.size.y + 6.0 if _cat_panel.visible else 0.0)
	if not is_equal_approx(_info_panel.offset_bottom, panel_bottom):
		_info_panel.offset_bottom = panel_bottom
		_info_panel.offset_top = panel_bottom
	_update_info(state.selected)

	# The toast fades out.
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
	# Countdown before the first wave: big pulsing numbers.
	var cd := _world.countdown_ticks()
	_count_label.visible = cd > 0 and cd <= SimWaves.COUNTDOWN_TICKS and not _build_window.visible  # big numbers only for the last 5 s
	if cd > 0:
		_count_label.text = str(ceili(cd / float(SimWorld.TICK_RATE)))
		var frac := float(cd % SimWorld.TICK_RATE) / SimWorld.TICK_RATE  # 1 -> 0 during each second
		_count_label.pivot_offset = _count_label.size / 2.0
		_count_label.scale = Vector2.ONE * (1.0 + 0.35 * frac)
		_count_label.modulate.a = 0.35 + 0.65 * frac
	var started := _world.waves_started()
	if started > _last_wave:
		_last_wave = started
		_wave_banner.announce(started - 1, _world.waves[started - 1])
	if _build_window.visible:
		_wave_banner.dismiss()
	_update_end(delta)


## The end of the game: blood floods the screen on defeat; the panel fades in after a moment.
func _update_end(delta: float) -> void:
	if _world.result == SimWorld.Result.PLAYING:
		_end_panel.visible = false
		_blood.visible = false
		_end_time = 0.0
		return
	_count_label.visible = false
	_wave_banner.dismiss()
	_end_time += delta
	var lost := _world.result == SimWorld.Result.LOST
	if _end_tiles.get_child_count() == 0:
		_end_title.text = "DEFEAT" if lost else "VICTORY"
		_paint(_end_title, UiTheme.BAD if lost else UiTheme.GOOD)
		_end_sub.text = "The pass has fallen. The monsters pour into the valley." if lost \
			else "The last of them lies still. The pass holds."
		var waves := _world.waves_started()
		var secs := _world.tick / SimWorld.TICK_RATE
		var facts := [[str(waves) if _world.endless else "%d/%d" % [waves, _world.waves.size()], "WAVES"], [str(_world.killed), "SLAIN"]]
		if not lost:
			facts.append([str(_world.lives), "LIVES LEFT"])
		facts.append_array([["%d:%02d" % [secs / 60, secs % 60], "TIME"], [str(_world.towers.size()), "TOWERS"]])
		for fact in facts:
			var tile := Ui.panel("tray", 14, 8)
			tile.custom_minimum_size.x = 112
			var col := Ui.column(0)
			col.add_child(Ui.centred(Ui.heading(fact[0], 38)))
			col.add_child(Ui.centred(Ui.caption(fact[1])))
			tile.add_child(col)
			_end_tiles.add_child(tile)
		_end_stats.text = "%s   ·   Seed %d" % [SimWorld.DIFFICULTY_NAMES[_world.difficulty], _world.map_seed]
	_blood.visible = lost
	if lost:
		(_blood.material as ShaderMaterial).set_shader_parameter("amount", clampf(_end_time / 2.5, 0.0, 1.0))
	var pause := 1.2 if lost else 0.4
	_end_panel.visible = _end_time > pause
	_end_panel.modulate.a = clampf((_end_time - pause) / 0.8, 0.0, 1.0)


var _figures_wait := 0.0
var _figures_for := []


## A colour or a box is only set when it changes: setting it makes Godot lay out the text again.
static func _paint(l: Control, color: Color) -> void:
	if not l.has_theme_color_override("font_color") or l.get_theme_color("font_color") != color:
		l.add_theme_color_override("font_color", color)


## Wave, lives, resources, and which buildings you can afford.
func _update_figures(state: Dictionary) -> void:
	_wave_panel.visible = _world.result == SimWorld.Result.PLAYING
	_update_quest_panel()
	var played := _world.tick / SimWorld.TICK_RATE
	_time_label.text = "%d:%02d" % [played / 60, played % 60]
	_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	_wave_panel.refresh()
	(_top_lives[1] as Label).text = str(_world.lives)
	_paint(_top_lives[1], UiTheme.BAD if _world.lives <= 5 else UiTheme.TEXT)
	(_top_kills[1] as Label).text = str(_world.killed)
	for item in _top_res:
		var amount := _world.stock(item)
		_top_res[item][1].text = str(amount)
		var pic: TextureRect = _top_res[item][0].get_child(0)
		if pic.texture == null:
			pic.texture = _thumbs.get_icon(BuildCatalog.ITEM_ICON[item])  # icons are made in the background
		var shown := true
		match item:  # resources show once they can be mined
			SimBuilding.Item.MINERAL: shown = _world.tier >= 2
			SimBuilding.Item.AETHER: shown = _world.tier >= 4 or amount > 0
			SimBuilding.Item.IRON: shown = _world.tier >= 3
		_top_res[item][0].visible = shown

	# The chosen building is red; what you can't build (its price, or only one allowed) fades back.
	var chosen: String = state.build_id if state.mode == "build" else ""
	if _build_window.visible:
		for id in _build_cards:
			var card: Button = _build_cards[id]
			var e := BuildCatalog.by_id(id)
			card.modulate = Color.WHITE if _world.can_afford(e.kind, e.tower) else FADED
			UiTheme.dress(card, "tile_chosen" if id == chosen else "tile")
			for part in (card.get_meta("price") as Control).get_children():
				var n: Label = part.get_child(1)
				_paint(n, UiTheme.TEXT if _world.stock(n.get_meta("item")) >= int(n.text) else UiTheme.BAD)
	for id in _hotbar_slots:
		var e := BuildCatalog.by_id(id)
		var can: bool = _world.can_afford(e.kind, e.tower) \
			and not (e.kind == SimGrid.Cell.TOWN_HALL and (_world.has_town_hall() or not _world.town_hall_unlocked())) \
			and not (e.kind == SimGrid.Cell.ACADEMY and _world.academy() != null) \
			and e.get("tier", 1) <= _world.tier
		_hotbar_slots[id].modulate = Color.WHITE if can else FADED
		UiTheme.dress(_hotbar_slots[id], "tile_chosen" if id == chosen else "tile")
	for cat in _cat_btns:
		UiTheme.dress(_cat_btns[cat], "tile_chosen" if cat == _open_cat and _cat_panel.visible else "tile")
	UiTheme.dress(_demolish_btn, "tile_chosen" if state.mode == "demolish" else "tile")
	if _auto_toggle.button_pressed != _world.auto_waves:
		_auto_toggle.set_pressed_no_signal(_world.auto_waves)

