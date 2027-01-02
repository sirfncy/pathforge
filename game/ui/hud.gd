class_name GameHud
extends Control
## Everything on the screen over the world: the wave at the top, goods and lives in the corner
## with the quest under them, the hotbar at the bottom with the selected building's panel above it,
## the items in one corner and Build / Demolish in the other; and the windows (build menu, menu,
## item cards, the end). Put together from the pieces in Ui, in the plates of UiTheme.
## The UI never changes the simulation itself; it emits signals that main.gd turns into commands.

signal build_chosen(id: String)
signal demolish_toggled
signal restart_pressed
signal quit_pressed
signal next_wave_pressed
signal place_chosen(cell: Vector2i)  ## a place on the map the player wants to see
signal save_pressed
signal load_pressed
signal inventory_grab(slot: int)
signal inventory_release(over_ui: bool)
signal card_picked(i: int)  ## one of the offered item cards was chosen

const EDGE := 10.0      ## between the panels and the edge of the screen
const TILE := 84.0      ## side of the hotbar's buttons
const BAR_TOP := EDGE + TILE + 14.0 + 6.0  ## what stands on the hotbar starts this high up
const TOAST_TOP := 92.0  ## the messages hang below the wave's panel
const FADED := Color(0.82, 0.8, 0.78, 0.62)  ## what you can't build now

var _world: SimWorld
var _thumbs: Thumbnails

# Top bar
var _wave_panel: WavePanel
var _wave_notes: WaveNotes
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
var building_panel := BuildingPanel.new()  ## the selected building's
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
var _gates_known := 1
var _beaten := 0  ## so many waves were beaten when it was last looked at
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
func tip_head(box: VBoxContainer, icon: String, text: String) -> void:
	var head := Ui.row(10)
	head.add_child(icon_rect(icon, 40))
	var l := Ui.heading(text, 22)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(l)
	box.add_child(head)


## A picture in a small frame of its own (see UiTheme.PLATES).
func framed_icon(key: String, px: float, plate := "slot") -> PanelContainer:
	var p := Ui.panel(plate, 5)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(icon_rect(key, px))
	return p


## Are the pictures made? It takes the first few seconds.
func has_icons() -> bool:
	return _thumbs.get_icon("belt") != null


func icon_rect(key: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.texture = _thumbs.get_icon(key) if key != "" else null
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## What something costs: a small picture and a number for each good.
func cost_row(cost: Dictionary, px := 22, gap := 12) -> HBoxContainer:
	var row := Ui.row(gap)
	for item in cost:
		var c := Ui.row(4)
		c.add_child(icon_rect(BuildCatalog.ITEM_ICON[item], px))
		var n := Ui.text(str(cost[item]), UiTheme.TEXT)
		n.set_meta("item", item)
		c.add_child(n)
		row.add_child(c)
	return row


## Tooltip for a tower item: its picture, name and effect.
func item_tip(box: VBoxContainer, it: String) -> void:
	tip_head(box, "titem_" + it, SimItems.item_name(it))
	box.add_child(Ui.text(SimItems.ITEMS[it].effect, UiTheme.TEXT))


## What a monster trait does, and what beats it.
func _trait_tip(box: VBoxContainer, tr: String) -> void:
	var info: Dictionary = SimTraits.MONSTER[tr]
	box.add_child(Ui.heading(info.name, 22))
	box.add_child(Ui.text(info.desc, UiTheme.TEXT))
	if tr == "mend":  # the one to look for
		var who := Medallion.new(56)
		who.picture = _thumbs.get_icon("monster_" + MonsterView.HEALER[0])
		who.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(who)
	if info.counter == "":
		return
	var chip := Ui.trait_chip(info.counter)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(chip)
	var names: Array[String] = []
	for id in SimTraits.towers_with(info.counter):
		names.append(SimTowerTypes.TYPES[id].name)
	var l := Ui.text(", ".join(names))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 240
	box.add_child(l)


func setup(world: SimWorld, thumbs: Thumbnails) -> void:
	_world = world
	_thumbs = thumbs
	_shown_tier = world.tier
	_gates_known = world.gates_known()
	_beaten = world.waves_cleared
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_time_control()
	_build_inventory()
	add_child(building_panel)
	building_panel.setup(world, thumbs, self)
	_build_command_card()
	_build_hotbar()
	_build_window_panel()
	_build_tip()
	_build_overlays()
	_build_item_cards()
	thumbs.ready_all.connect(_on_icons_ready)


## Is the mouse over the UI? Then clicks should not reach the game board.
func is_mouse_over_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null and hovered != self


var _chat: LineEdit
var _cheat_box: Label
const CHEATS := ["givemeeverything", "greedisgood", "allitems", "noammo", "killall", "unlocktier2", "unlocktier3", "unlocktier4", "unlocktier5", "unlocktier6"]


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
		_load_btn.disabled = Versions.saves_here().is_empty()


func open_build_menu(open: bool) -> void:
	_build_window.visible = open
	_figures_wait = 0.0
	if open:  # as large as its content, as far as there is room
		var need := _build_list.get_combined_minimum_size()
		var room := get_viewport_rect().size
		var fit := minf(1.0, (room.x - 16.0) / (need.x + 72.0))  # with a large interface it shrinks to the width there is
		_build_scroll.custom_minimum_size = Vector2(need.x + 4.0, minf(need.y, (room.y - 160.0) / fit))
		_build_window.pivot_offset_ratio = Vector2(0.5, 0.5)
		_build_window.scale = Vector2.ONE * fit


func is_build_menu_open() -> bool:
	return _build_window.visible


# ---------------------------------------------------------------- top bar

## The bar in the top right corner: goods in store, lives, kills and the menu.
var _top_bar: PanelContainer


func _build_top_bar() -> void:
	var bar := Ui.panel("bar", 14, 5)
	(bar.get_theme_stylebox("panel") as StyleBox).content_margin_right = 7
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_right = -EDGE
	bar.offset_top = EDGE
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	_top_bar = bar
	var row := Ui.row(14)
	bar.add_child(row)
	for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON, SimBuilding.Item.AETHER]:
		var pic := icon_rect(BuildCatalog.ITEM_ICON[item], 30)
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
	var start := StartButton.new(prize_picture)
	start.pressed.connect(func(): next_wave_pressed.emit())
	start.tooltip_text = "Start wave [N]"
	# "Auto" with a little toggle under it: on, the waves come by themselves.
	var auto_col := Ui.column(1)
	auto_col.add_child(Ui.centred(Ui.caption("AUTO")))
	_auto_toggle = CheckButton.new()
	_auto_toggle.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:  # just the switch, no button box
		_auto_toggle.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_auto_toggle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_auto_toggle.add_theme_icon_override("unchecked", GlyphIcon.picture("switch_off", Vector2i(30, 18)))
	_auto_toggle.add_theme_icon_override("checked", GlyphIcon.picture("switch_on", Vector2i(30, 18)))
	_auto_toggle.tooltip_text = "Waves start by themselves"
	_auto_toggle.toggled.connect(func(on: bool): _world.queue_command({"type": "auto_waves", "on": on}))
	auto_col.add_child(_auto_toggle)
	_wave_panel = WavePanel.new()
	add_child(_wave_panel)
	_wave_panel.setup(_world, _thumbs, tip, _trait_tip, start, auto_col)
	_wave_notes = WaveNotes.new()
	add_child(_wave_notes)
	_wave_notes.setup(_world, self)
	_wave_notes.chosen.connect(func(cell: Vector2i): place_chosen.emit(cell))
	_wave_notes.wanted.connect(func(id: String): build_chosen.emit(id))
	for box: Control in [self, _top_bar, _wave_panel]:
		box.resized.connect(_place_wave_panel)


## The wave has the middle of the screen, but moves aside for the resources (and the clock goes
## under it) where a large interface leaves no room for them all.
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


func _place_wave_panel() -> void:
	var half := _wave_panel.size.x / 2.0
	var room := _top_bar.position.x - 6.0 - half - size.x / 2.0  # how far right of the middle it may lie
	var aside := maxf(minf(room, 0.0), EDGE + half - size.x / 2.0)
	for box: Control in [_wave_panel, _wave_notes]:
		box.offset_left = aside
		box.offset_right = aside
	_wave_notes.offset_top = EDGE + _wave_panel.size.y + 5.0
	if _clock != null:
		_clock.position.y = 0.0 if size.x / 2.0 + aside - half > 90.0 else _wave_panel.size.y + EDGE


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
			steps.append(["Deliver both to a Storehouse", _world.stock(SimBuilding.Item.WOOD) > 0 and _world.stock(SimBuilding.Item.STONE) > 0])
		"towers":
			_tower_steps(steps, SimWorld.QUEST_TOWERS, "ammo")
			var longer := _world.bare_road_length() + SimWorld.QUEST_ROAD
			var road := _world.road_length()
			steps.append(["Make the road longer with walls: %d / %d" % [mini(road, longer), longer], road >= longer])
		"wave3":
			_tower_steps(steps, SimWorld.QUEST_MORE)
			steps.append(["Beat wave 3: %d / 3" % mini(_world.waves_cleared, 3), _world.waves_cleared >= 3])
		"town_hall":
			steps.append(["Build a Town Hall", false])
		"tier2", "tier3", "tier4", "tier5", "tier6":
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
		"slow_tower":
			_tower_steps(steps, SimWorld.QUEST_SLOW, "minerals")
		"upgrade":
			var better := mini(_world.count_upgraded(), SimWorld.QUEST_UPGRADES)
			steps.append(["Upgrade %d towers: %d / %d" % [SimWorld.QUEST_UPGRADES, better, SimWorld.QUEST_UPGRADES], false])
		"magic_ammo":
			steps.append(["Build an Arcane Ammo Factory", _world.has_finished(SimArmory)])
			steps.append(["Set a tower to magic ammo", _world.towers.any(func(t: SimTower) -> bool: return t.ammo_pick == 1)])
			steps.append(["Feed it magic ammo", false])
		"item_factory": steps.append(["Build an Item Forger", false])
		"equip_item": steps.append(["Put an item on a tower", false])
		"sniper":
			steps.append(["Build a Sniper Tower", _world.count_towers("sniper") > 0])
			steps.append(["Feed it magic arrows", false])
		"research":
			steps.append(["Build a War Academy", _world.has_finished(SimAcademy)])
			steps.append(["Research an upgrade", false])
		"aether_miner": steps.append(["Build a Miner on the aether node", false])
		"pump": steps.append(["Build a Water Pump next to water", false])
		"water_cannon":
			steps.append(["Build a Water Cannon", _world.count_towers("water") > 0])
			steps.append(["Lay a pipe to it", false])
		"storm_tower":
			steps.append(["Build a Storm Tower", _world.count_towers("storm") > 0])
			steps.append(["Feed it aether energy", false])
		"twinstones":
			var stones := _world.buildings.values().filter(func(b: SimBuilding) -> bool: return b is SimTwinstone).size()
			steps.append(["Build 2 Twinstones: %d / 2" % mini(stones, 2), stones >= 2])
			steps.append(["Link them", false])
		"portal": steps.append(["Build a Portal on the monsters' road", false])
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


## A step for each kind of tower in wanted (type: how many), and one for what all of them are fed.
func _tower_steps(steps: Array, wanted: Dictionary, food := "") -> void:
	var fed := 0
	var all := 0
	for type: String in wanted:
		var need: int = wanted[type]
		var n := mini(_world.count_towers(type), need)
		steps.append(["Build %d %ss: %d / %d" % [need, SimTowerTypes.TYPES[type].name, n, need], n >= need])
		fed += mini(_world.count_towers(type, true), need)
		all += need
	if food != "":
		steps.append(["Feed them %s: %d / %d" % [food, fed, all], fed >= all])


# ------------------------------------------------------------------ inventory

func is_mouse_over_inventory() -> bool:
	return _inv_panel.visible and _inv_panel.get_global_rect().has_point(get_viewport().get_mouse_position())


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
		Ui.fill(b, icon_rect("", 40), 4)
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
				item_tip(box, _world.inventory[slot])
			else:
				box.add_child(Ui.text("Empty", UiTheme.TEXT_DIM)))
	_inv_panel.add_child(col)
	add_child(_inv_panel)
	_drag_icon = icon_rect("", 60)
	_drag_icon.size = Vector2(60, 60)
	_drag_icon.visible = false
	_drag_icon.z_index = 90  # it is carried over every panel
	add_child(_drag_icon)


## Beside the tile where something is to be built or torn down: how much longer the road becomes.
var _road_note: Label


func _update_road_note(state: Dictionary) -> void:
	if _road_note == null:
		_road_note = Ui.heading("", 22)
		_road_note.add_theme_constant_override("outline_size", 6)
		_road_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		add_child(_road_note)
		move_child(_road_note, 0)  # under every panel
	var gain: Array = state.get("road_gain", [])  # for the road from every gate
	_road_note.visible = not gain.is_empty() and state.get("hover") != null
	if _road_note.visible:
		_road_note.text = "%+d" % gain[0] if gain.size() == 1 or gain[0] == gain[1] else "%+d / %+d" % gain
		var at := get_viewport().get_camera_3d().unproject_position(GridView.cell_to_world(state.hover) + Vector3(0.7, 0, 0))
		_road_note.position = at - Vector2(0, _road_note.size.y / 2.0)


## While a twin is picked for a Twinstone, or built for the one that lacks it: which it will be.
var _twin_card: PanelContainer
var _twin_word: Label
var _twin_view: TwinView


func _update_twin_card(state: Dictionary, bottom: float) -> void:
	var with := SimTwinstone.NOWHERE
	var word := ""
	if state.mode == "link":
		word = "LINK WITH"
		if state.hover != null and state.hover != state.selected and _world.buildings.get(state.hover) is SimTwinstone:
			with = state.hover
	elif state.mode == "build" and state.build_id == "twinstone":
		var lone := _world.lone_twinstone()
		if lone != null:
			word = "LINKS WITH"
			with = lone.cell
	if word == "":
		if _twin_card != null:
			_twin_card.queue_free()
			_twin_card = null
		return
	if _twin_card == null:
		_twin_card = _bottom_panel(bottom)
		_twin_word = Ui.centred(Ui.caption("", 14))
		_twin_view = TwinView.new(_world, self, Vector2(270, 160))
		var parts := Ui.column(6)
		parts.add_child(_twin_word)
		parts.add_child(_twin_view)
		_twin_card.add_child(parts)
	_twin_card.offset_bottom = bottom
	_twin_word.text = word
	if _twin_view.stone != with:
		_twin_view.show_stone(with)


## Pointing at a Twinstone tells which its twin is.
var _twin_wait := 0.0
var _twin_tipped: Variant = null


func _update_twin_tip(state: Dictionary, delta: float) -> void:
	var at: Variant = state.hover if state.mode == "none" else null
	var s: SimTwinstone = null
	if at != null and at != state.selected:
		s = _world.buildings.get(at) as SimTwinstone
	if s == null or s.construction > 0 or (state.selected != null and s.twin == state.selected):  # the panel tells it already
		_twin_wait = 0.0
		_twin_tipped = null
		if _tip_owner == self:
			_hide_tip()
		return
	_twin_wait += delta
	if _twin_wait > 0.12 and _twin_tipped != [at, s.twin]:
		_twin_tipped = [at, s.twin]
		_show_tip(self, func(box: VBoxContainer) -> void:
			if s.twin == SimTwinstone.NOWHERE:
				box.add_child(Ui.centred(Ui.heading("NO TWIN", 20, UiTheme.BAD)))
				return
			box.add_child(Ui.centred(Ui.caption("LINKED WITH", 14)))
			var there := TwinView.new(_world, self, Vector2(270, 160))
			box.add_child(there)
			there.show_stone(s.twin))


## Shows the items held, and the carried one following the mouse.
func _update_inventory(state: Dictionary) -> void:
	var carrying: String = state.get("carry_item", "")
	var carry_slot: int = state.get("carry_slot", -1)
	_inv_panel.visible = _world.result == SimWorld.Result.PLAYING \
		and (not _world.quests or _world.tier >= 2 or not _world.inventory.is_empty() or not _world.ground_items.is_empty())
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
		v.add_child(framed_icon("titem_" + it, 128))
		v.add_child(Ui.centred(Ui.heading(SimItems.item_name(it), 28)))
		v.add_child(Rule.new())
		var effect := Ui.centred(Ui.text(SimItems.ITEMS[it].effect, UiTheme.TEXT, 15))
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(effect)
		Ui.fill(b, v, 30)
		b.pressed.connect(func() -> void: card_picked.emit(i))
		_cards_row.add_child(b)


var _clock: Control  ## game time, FPS and seed, in the top left corner


func _build_time_control() -> void:
	_clock = Control.new()
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock)
	var line := func(y: float, px: int, color: Color) -> Label:
		var l := Label.new()
		l.position = Vector2(10, y)
		l.add_theme_font_size_override("font_size", px)
		l.add_theme_color_override("font_color", color)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clock.add_child(l)
		return l
	_time_label = line.call(8.0, 14, Color(UiTheme.TEXT, 0.85))
	_fps_label = line.call(28.0, 12, Color(UiTheme.TEXT_DIM, 0.8))
	(line.call(44.0, 12, Color(UiTheme.TEXT_DIM, 0.8)) as Label).text = "Seed %d" % _world.map_seed if _world.map_seed != 0 else ""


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
	_tools.append(panel)
	var row := Ui.row(5)
	panel.add_child(row)
	var build := _slot_button(TILE, "", "B", "Build", "build")
	build.pressed.connect(func(): open_build_menu(not _build_window.visible))
	row.add_child(build)
	_demolish_btn = _slot_button(TILE, "", "X", "Demolish", "trash")
	_demolish_btn.pressed.connect(func(): demolish_toggled.emit())
	row.add_child(_demolish_btn)


var _demolish_btn: Button
var _tools: Array[Control] = []  ## the bars to build with: gone when the game is over
var _end_load: Button


# ------------------------------------------------------ hotkey bar and satchel

## Hotkey bar at the bottom centre: one button per category (keys 1–4). Picking a
## category opens a row with its buildings just above the bar.
func _build_hotbar() -> void:
	var bar := _bottom_panel(-EDGE)
	_tools.append(bar)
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
	var pic: Control = GlyphIcon.new(glyph, 42) if glyph != "" else icon_rect(icon_id, 48)
	pic.set_meta("icon_id", icon_id)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL if glyph == "" else Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	v.add_child(_name_line(name, 11))
	Ui.fill(b, v, 6)
	if key != "":
		b.add_child(_key_cap(key))
	return b


## A building's name under its picture; a long one takes two lines.
func _name_line(name: String, px: int) -> Label:
	var l := Ui.centred(Ui.text(name, UiTheme.TEXT, px))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	return l


## A building in a tooltip: what it does, what it beats and what it costs.
func _building_tip(box: VBoxContainer, e: Dictionary) -> void:
	tip_head(box, e.id, e.name)
	var what := Ui.text(e.desc, UiTheme.TEXT)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 250
	box.add_child(what)
	if not SimTraits.tower_traits(e.get("tower", "")).is_empty():
		box.add_child(Ui.trait_row(e.tower))
	var cost := _world.cost_of(e.kind, e.tower)
	if not cost.is_empty():
		box.add_child(cost_row(cost))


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
		var head := Ui.row(10)
		var glyph := GlyphIcon.new(cat.to_lower(), 22)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(glyph)
		head.add_child(Ui.heading(cat.to_upper(), 20))
		head.add_child(Rule.new(true))
		_build_list.add_child(head)
		var shelf := Ui.row(8)
		for e in BuildCatalog.in_category(cat, _world.tier):
			_build_cards[e.id] = _build_card(e)
			shelf.add_child(_build_cards[e.id])
		_build_list.add_child(shelf)


## The key that does the same as a button, in the corner of it.
func _key_cap(key: String) -> Control:
	var cap := Ui.panel("tag", 5, 0)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.position = Vector2(4, 4)
	cap.add_child(Ui.centred(Ui.caption(key, 12)))
	return cap


## Build menu card: picture, name, price and hotkey.
func _build_card(e: Dictionary) -> Button:
	var b := Ui.button(Vector2(120, 134), "tile")
	tip(b, func(box: VBoxContainer): _building_tip(box, e))
	b.pressed.connect(func():
		open_build_menu(false)
		build_chosen.emit(e.id))
	var v := Ui.column(1)
	var pic := icon_rect(e.id, 70)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pic)
	v.add_child(_name_line(e.name, 13))
	var price := cost_row(_world.cost_of(e.kind, e.tower), 22, 9)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(price)
	Ui.fill(b, v, 8)
	var fit := func() -> void: b.custom_minimum_size.x = maxf(120.0, price.get_combined_minimum_size().x + 24.0)  # a long price
	price.minimum_size_changed.connect(fit)
	fit.call()
	if e.key != KEY_NONE:
		b.add_child(_key_cap(OS.get_keycode_string(e.key)))
	b.set_meta("price", price)
	return b


# ------------------------------------------------------------------ overlays

func _build_overlays() -> void:
	_toast = Ui.heading("", 24)
	_toast.add_theme_stylebox_override("normal", UiTheme.plate("bar", 20, 8))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = TOAST_TOP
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

	# Dev: the cheat codes, under the clock.
	_cheat_box = Ui.text("CHEATS  (Enter)\n%s" % "\n".join(CHEATS), Color(UiTheme.TEXT_DIM, 0.75), 11)
	_cheat_box.add_theme_constant_override("outline_size", 3)
	_cheat_box.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_cheat_box.position = Vector2(10, 74)
	_cheat_box.visible = OS.is_debug_build()  # not listed in the exported game
	_clock.add_child(_cheat_box)

	_wave_banner = WaveBanner.new()
	add_child(_wave_banner)
	move_child(_wave_banner, 0)  # under every panel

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
	_end_load = Ui.word_button("LOAD", func(): load_pressed.emit(), Vector2(190, 52))
	row.add_child(_end_load)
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
	v.add_child(Ui.centred(Ui.text(Versions.label(), UiTheme.TEXT_DIM, 13)))
	_menu_panel.add_child(v)


const KEYS := [["B", "Build menu"], ["X", "Demolish"], ["1 – 9", "Category, building"], ["Delete", "Demolish the selected"],
	["R", "Rotate"], ["Q", "Copy a building"], ["Z", "Undo"], ["Right click", "Cancel"], ["Drag", "Belts and walls in a line"],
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
		var key := Ui.badge(pair[0])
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
	building_panel.rebuild()
	_wave_notes.rebuild()
	for b in _hotbar_slots.values():
		for pic in b.find_children("*", "TextureRect", true, false):
			pic.texture = _thumbs.get_icon(pic.get_meta("icon_id"))
	_fill_build_window()


# -------------------------------------------------------------- update

## state: {"speed", "muted", "mode", "build_id", "dir", "selected", "hover_text"}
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
	_update_road_note(state)
	# Figures, prices and buttons ten times a second (and at once when you do something).
	var doing := [state.mode, state.build_id, state.selected, state.get("carry_item", "")]
	_figures_wait -= delta
	if _figures_wait <= 0.0 or doing != _figures_for:
		_figures_wait = 0.1
		_figures_for = doing
		_update_figures(state)
	# The building panel sits above the hotbar, and above the open category row too.
	var panel_bottom := -BAR_TOP - (_cat_panel.size.y + 6.0 if _cat_panel.visible else 0.0)
	if not is_equal_approx(building_panel.offset_bottom, panel_bottom):
		building_panel.offset_bottom = panel_bottom
		building_panel.offset_top = panel_bottom
	building_panel.show_building(state.selected if state.mode != "link" and _world.result == SimWorld.Result.PLAYING else null)
	_update_twin_card(state, panel_bottom)
	_update_twin_tip(state, delta)

	# The toast fades out.
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
	if _toast_time > 0.0:  # under the notes from the last wave, when there are any
		var notes := _wave_notes.offset_top + _wave_notes.size.y + 6.0
		_toast.offset_top = maxf(TOAST_TOP, notes) if _wave_notes.visible else TOAST_TOP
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
		if not _world.early_paid.is_empty():
			_bring(_world.early_paid)
	if _world.gates_known() > _gates_known:  # the ground begins to give way
		_gates_known = _world.gates_known()
		_wave_banner.tell("WAVE %d" % SimWaves.GATE_OPENS, "SECOND RIFT")
	if _world.waves_cleared != _beaten:  # two waves before Stealth, and again just before it, while nothing sees it
		_beaten = _world.waves_cleared
		var unseen := _world.stealth_ahead()
		if unseen >= 0 and not _world.wave_running() and _world.watchers().is_empty():
			_wave_banner.tell("NEXT WAVE" if unseen == started else "WAVE %d" % (unseen + 1), "STEALTH", {}, "Build a tower with Detect")
	if _build_window.visible or _cards_layer.visible:
		_wave_banner.dismiss()
	_update_end(delta)


## The picture of what an early start brings (SimWorld.early_offer).
func prize_picture(offer: Dictionary, px: float) -> Control:
	match offer.what:
		SimWaves.LIFE:
			var heart := GlyphIcon.new("aim_strongest", px)
			heart.color = Color(0.9, 0.24, 0.19)
			return heart
		SimWaves.ITEM: return icon_rect("titem_" + offer.item, px)
	return icon_rect(BuildCatalog.ITEM_ICON[offer.what], px)


## What an early start brought flies from the button to where it is kept.
func _bring(offer: Dictionary) -> void:
	var store: Control = _top_res[offer.what][0] if _top_res.has(offer.what) else _top_bar.get_child(0)
	var gift := Ui.row(4)
	gift.add_child(Ui.heading("+%d" % offer.count, 22))
	gift.add_child(prize_picture(offer, 24))
	add_child(gift)
	gift.position = _wave_panel.position + Vector2(_wave_panel.size.x * 0.72, 10)
	var tw := gift.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(gift, "position", _top_bar.position + store.position, 0.75)
	tw.parallel().tween_property(gift, "modulate:a", 0.0, 0.2).set_delay(0.58)
	tw.tween_callback(gift.queue_free)


var lives_shown := 0     ## a life is gone when its house is struck, not before
var last_stand := false  ## the last monsters through the gate are still at it


## The end of the game: on defeat blood creeps in from the edges while the village falls, then it
## floods the screen. The panel fades in after a moment.
func _update_end(delta: float) -> void:
	for tools in _tools:
		tools.visible = _world.result == SimWorld.Result.PLAYING
	if _world.result == SimWorld.Result.PLAYING:
		_end_panel.visible = false
		_blood.visible = false
		_end_time = 0.0
		return
	_count_label.visible = false
	_cat_panel.visible = false
	_wave_banner.dismiss()
	_end_time += delta
	var lost := _world.result == SimWorld.Result.LOST
	if _end_tiles.get_child_count() == 0:
		_end_load.disabled = Versions.saves_here().is_empty()
		_end_title.text = "DEFEAT" if lost else "VICTORY"
		Ui.paint(_end_title, UiTheme.ACCENT if lost else UiTheme.GOOD)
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
		if last_stand:
			_end_time = minf(_end_time, 0.8)
		(_blood.material as ShaderMaterial).set_shader_parameter("amount", clampf(_end_time / 3.2, 0.0, 1.0))
	var pause := 2.2 if lost else 0.4
	_end_panel.visible = _end_time > pause
	_end_panel.modulate.a = clampf((_end_time - pause) / 0.8, 0.0, 1.0)


var _figures_wait := 0.0
var _figures_for := []


## Wave, lives, resources, and which buildings you can afford.
func _update_figures(state: Dictionary) -> void:
	_wave_panel.visible = _world.result == SimWorld.Result.PLAYING
	_update_quest_panel()
	var played := _world.tick / SimWorld.TICK_RATE
	_time_label.text = "%d:%02d" % [played / 60, played % 60]
	_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	_wave_panel.refresh()
	_wave_notes.refresh()
	(_top_lives[1] as Label).text = str(lives_shown)
	Ui.paint(_top_lives[1], UiTheme.BAD if lives_shown <= 5 else UiTheme.TEXT)
	(_top_kills[1] as Label).text = str(_world.killed)
	for item in _top_res:
		var amount := _world.stock(item)
		_top_res[item][1].text = str(amount)
		var pic: TextureRect = _top_res[item][0].get_child(0)
		if pic.texture == null:
			pic.texture = _thumbs.get_icon(BuildCatalog.ITEM_ICON[item])  # icons are made in the background
		var shown := true
		match item:  # resources show once they can be mined
			SimBuilding.Item.MINERAL: shown = _world.tier >= 2 or amount > 0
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
				Ui.paint(n, UiTheme.TEXT if _world.stock(n.get_meta("item")) >= int(n.text) else UiTheme.BAD)
	for id in _hotbar_slots:
		var e := BuildCatalog.by_id(id)
		var can: bool = _world.can_afford(e.kind, e.tower) \
			and not (e.kind == SimGrid.Cell.TOWN_HALL and (_world.has_town_hall() or not _world.town_hall_unlocked())) \
			and not (e.kind == SimGrid.Cell.ACADEMY and _world.academy() != null) \
			and not (e.kind == SimGrid.Cell.LIFE_TREE and _world.life_tree() != null) \
			and e.get("tier", 1) <= _world.tier
		_hotbar_slots[id].modulate = Color.WHITE if can else FADED
		UiTheme.dress(_hotbar_slots[id], "tile_chosen" if id == chosen else "tile")
	for cat in _cat_btns:
		UiTheme.dress(_cat_btns[cat], "tile_chosen" if cat == _open_cat and _cat_panel.visible else "tile")
	UiTheme.dress(_demolish_btn, "tile_chosen" if state.mode == "demolish" else "tile")
	if _auto_toggle.button_pressed != _world.auto_waves:
		_auto_toggle.set_pressed_no_signal(_world.auto_waves)

