class_name BuildingPanel
extends PanelContainer
## The selected building's panel, centred above the hotbar: what goes in, what is made of it and
## what it can become. Like the rest of the UI it changes nothing itself: main.gd turns its
## signals into commands.

signal recipe_chosen(cell: Vector2i, recipe: String)
signal upgrade_chosen(cell: Vector2i, to: String)
signal research_chosen(stat: String)
signal tier_up_pressed
signal demolish_selected
signal clear_pressed(cell: Vector2i, raised: bool)  ## a line of belts is to be emptied
signal close_selected
signal item_take(where: String, cell: Vector2i)
signal item_slot_clicked(cell: Vector2i)  ## the tower's empty item slot was clicked
signal item_drag_start(where: String, cell: Vector2i)  ## an item pressed in its slot: carry it
signal link_pressed  ## the Twinstone is to get another twin, one that stands already
signal twin_wanted   ## ... or one that is to be built

const PIPE_WATER := preload("res://game/ui/shaders/pipe_water.gdshader")
const SIZE := Vector2(720, 450)  ## for every building (the largest one's), so small ones feel roomy
const ITEM_SLOT_SIZE := Vector2(190, 56)

var _world: SimWorld
var _thumbs: Thumbnails
var _hud: GameHud             # tooltips and pictures
var _box: VBoxContainer
var _title_row: HBoxContainer
var _key := ""                # what is shown now; rebuilt when it changes
var _figures: Callable        # updates the numbers in what is shown
var _empty_slot: Control      # the tower's empty item slot (a drop target)
var _slot_cell := Vector2i.ZERO


func setup(world: SimWorld, thumbs: Thumbnails, hud: GameHud) -> void:
	_world = world
	_thumbs = thumbs
	_hud = hud
	add_theme_stylebox_override("panel", UiTheme.plate("panel", 26, 22))
	anchor_top = 1.0
	anchor_bottom = 1.0
	anchor_left = 0.5
	anchor_right = 0.5
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = SIZE
	visible = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)


## Builds what is shown anew at the next look (new pictures are ready).
func rebuild() -> void:
	_key = "?"


## The tower whose empty item slot is under the mouse, or null.
func slot_under_mouse() -> Variant:
	if _empty_slot != null and is_instance_valid(_empty_slot) and _empty_slot.is_visible_in_tree() \
			and _empty_slot.get_global_rect().has_point(get_viewport().get_mouse_position()):
		return _slot_cell
	return null


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)  # gone at once, so the new rows start at index 0
		c.queue_free()
	_figures = Callable()


## Rebuilds the info panel when something else is selected, or when it changes; else only its figures.
func show_building(selected: Variant) -> void:
	var key := ""
	if selected != null and _world.grid.in_bounds(selected) and (_world.grid.get_cell(selected) != SimGrid.Cell.EMPTY or _world.bridges.has(selected)):
		var b: SimBuilding = _world.buildings.get(selected)
		key = "%s:%s:%s" % [selected, BuildCatalog.id_for(_world, selected), b.recipe if b is SimFactory else ""]
		if b != null and b.construction > 0:
			key += ":building"
		if b is SimMiner:
			key += ":L%d" % b.level
		if b is SimTower:
			key += ":%d:%d:%s:%d:%s" % [b.level(), _world.tier, b.item, b.ammo_pick, b.item != "" and _world.wave_running()]
		elif b is SimWorkshop:
			key += ":%s" % b.held
		elif b is SimTownHall:
			key += ":%d" % _world.tier
		elif b is SimTwinstone:
			key += ":%s:%d:%s" % [b.twin, _world.flow_from(b), _has_others(b)]
	if key != _key:
		_key = key
		_clear()
		visible = key != ""
		if key == "":
			return
		offset_top = offset_bottom  # grow anew from the bottom
		_fill(selected)
		var line: bool = _world.grid.get_cell(selected) in [SimGrid.Cell.BELT, SimGrid.Cell.PIPE, SimGrid.Cell.WALL_HOLE] or _world.buildings.get(selected) == null
		if _box.get_child_count() == 1 or line:  # walls, belts and pipes: a small panel
			custom_minimum_size = Vector2(440, 0)
		else:
			# Same size for every building: the content sits in the middle, under the header.
			custom_minimum_size = SIZE
			_box.add_child(Rule.new())
			_box.move_child(_box.get_child(-1), 1)
			for at in [2, -1]:
				var pad := Control.new()
				pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
				pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_box.add_child(pad)
				_box.move_child(pad, at)
	if _figures.is_valid():
		_figures.call()


func _fill(cell: Vector2i) -> void:
	var id := BuildCatalog.id_for(_world, cell)
	var entry := BuildCatalog.info(id)
	var b: SimBuilding = _world.buildings.get(cell)
	if id == "bridge":
		b = _world.bridges[cell]
	var header := Ui.row(14)
	header.add_child(_hud.framed_icon(id, 62, "tile"))
	var names := Ui.column(5)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_row = Ui.row(10)
	var title: String = entry.get("name", "?")
	var desc: String = entry.get("desc", "")
	var title_l := Ui.heading(title, 28)
	title_l.mouse_filter = Control.MOUSE_FILTER_STOP
	if desc != "":
		_hud.tip(title_l, func(box: VBoxContainer):
			_hud.tip_head(box, id, title)
			box.add_child(Ui.text(desc, UiTheme.TEXT)))
	_title_row.add_child(title_l)
	if b is SimTower and b.ammo_item != SimBuilding.Item.NONE:
		_title_row.add_child(Ui.badge("LEVEL %d" % b.level()))
	elif b is SimTownHall:
		_title_row.add_child(Ui.badge("TIER %d" % _world.tier))
	if b is SimTower:
		_title_row.add_child(Ui.trait_row(b.type))
	names.add_child(_title_row)
	header.add_child(names)
	var demolish := Ui.glyph_button("trash", Vector2(42, 42), 22, UiTheme.BAD)
	demolish.tooltip_text = "Demolish [Delete]"
	demolish.pressed.connect(func(): demolish_selected.emit())
	header.add_child(demolish)
	var close := Ui.glyph_button("close", Vector2(42, 42), 16)
	close.pressed.connect(func(): close_selected.emit())
	header.add_child(close)
	_box.add_child(header)

	if b != null and b.construction > 0:
		var bar := Ui.big_bar()
		_box.add_child(bar.root)
		_figures = func() -> void:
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
	elif b is SimPortal:
		_fill_portal(b)
	elif b is SimTwinstone:
		_fill_twinstone(b)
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
	(inner.material as ShaderMaterial).shader = PIPE_WATER
	(inner.material as ShaderMaterial).set_shader_parameter("wet", wet)
	tube.add_child(inner)
	for part in [null, tube, null]:
		if part == null:
			part = Ui.panel("fill", 0)
			part.custom_minimum_size = Vector2(18, 54)
		row.add_child(part)
	_box.add_child(row)
	_box.add_child(Ui.centred(Ui.text("Water flowing" if wet else "Empty", UiTheme.GOOD if wet else UiTheme.TEXT_DIM)))


## A little map of the splitter: items come in at the bottom; the three outputs sit round it.
## Click one to shut it (a red cross) or open it again. At each stands how many items a minute take that way.
func _fill_splitter(cell: Vector2i) -> void:
	const SIDE := Vector2(72, 72)
	const ARROW := {"front": "arrow", "left": "arrow_left", "right": "arrow_right"}
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var toggles := {}
	var rates := {}
	for slot in ["", "front", "", "left", "core", "right", "", "in", ""]:
		var piece: Control
		match slot:
			"": piece = Control.new()
			"core": piece = _hud.icon_rect("splitter", SIDE.x)
			"in":
				piece = Control.new()
				var way_in := GlyphIcon.new("arrow", 24)
				way_in.color = UiTheme.TEXT_DIM
				Ui.in_middle(way_in, piece)
				rates[slot] = _rate_below(piece, way_in)
			_:
				var tb := Ui.glyph_button(ARROW[slot], SIDE, 24)
				tb.tooltip_text = "Open or shut"
				tb.pressed.connect(func(): _world.queue_command({"type": "splitter_toggle", "cell": cell, "side": slot}))
				toggles[slot] = tb
				rates[slot] = _rate_below(tb, tb.get_child(0))
				piece = tb
		piece.custom_minimum_size = SIDE
		grid.add_child(piece)
	_box.add_child(grid)
	_box.add_child(Ui.centred(Ui.text("per minute", UiTheme.TEXT_DIM, 12)))
	_figures = func() -> void:
		var sp := _world.buildings.get(cell) as SimSplitter
		if sp != null:
			rates["in"].text = "%d" % roundi(sp.flow.per_minute(_world.tick))
			for which in toggles:
				var side := SimSplitter.side_of(sp.dir, which)
				var open := not sp.is_closed(side)
				rates[which].text = "%d" % roundi(sp.flows[side].per_minute(_world.tick)) if open and sp.linked(_world, side) else ""
				((toggles[which] as Button).get_child(0) as GlyphIcon).kind = ARROW[which] if open else "close"
				UiTheme.dress(toggles[which], "button" if open else "chosen")


## Moves a sign up a little and puts a number under it.
func _rate_below(on: Control, sign: Control) -> Label:
	sign.position.y -= 11
	var l := Ui.centred(Ui.heading("", 20))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -31
	l.offset_bottom = -6
	return l


## How much of the belt's capacity is in use, in items per minute; red when it is full.
func _fill_belt(b: SimBelt) -> void:
	var cell := b.cell
	var cap: float = [60.0, 60.0, 90.0, 120.0][b.tier]  # items per minute at full speed
	var gauge := Ui.big_bar()
	var fill := (gauge.root as ProgressBar).get_theme_stylebox("fill") as StyleBoxTexture
	var row := Ui.row(10, true)
	row.add_child(gauge.root)
	var raised := b.elevated
	row.add_child(Ui.word_button("CLEAR", func(): clear_pressed.emit(cell, raised), Vector2(92, 36), 16))
	_box.add_child(row)
	_figures = func() -> void:
		var belt: SimBelt = _world.bridges.get(cell) if raised else _world.buildings.get(cell) as SimBelt
		if belt == null:
			return
		var rate := minf(belt.flow.per_minute(_world.tick), cap)
		var share := rate / cap
		gauge.update.call(share, "%.0f / %.0f per min" % [rate, cap])
		var tint := Color.WHITE.lerp(Color(1.25, 0.42, 0.38), clampf((share - 0.6) / 0.4, 0.0, 1.0))
		if fill.modulate_color != tint:
			fill.modulate_color = tint


## A tower's item slot: a plus to drop an item on, or the item with a button to take it off.
func _item_slot(cell: Vector2i, item: String) -> Control:
	var slot := Ui.panel("slot" if item == "" else "tag", 8, 6)
	slot.custom_minimum_size = ITEM_SLOT_SIZE  # the same size empty or full: the panel never jumps
	if item == "":
		slot.tooltip_text = "Item slot"
		slot.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				item_slot_clicked.emit(cell))
		_empty_slot = slot
		_slot_cell = cell
		var plus := GlyphIcon.new("plus", 20)
		plus.color = Color(UiTheme.TEXT_DIM, 0.6)
		plus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.add_child(plus)
		return slot
	_hud.tip(slot, func(box: VBoxContainer): _hud.item_tip(box, item))
	# Press and drag it away: to the inventory, onto another tower or down on the ground.
	slot.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				item_drag_start.emit("tower", cell)
			else:
				_hud.inventory_release.emit(_hud.is_mouse_over_inventory()))
	var inner := Ui.row(8)
	inner.add_child(_hud.icon_rect("titem_" + item, 44))
	var name_l := Ui.text(SimItems.item_name(item), UiTheme.TEXT, 15)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(name_l)
	var take := Ui.glyph_button("take", Vector2(38, 38), 20)
	_hud.tip(take, func(box: VBoxContainer): box.add_child(Ui.text("Take off", UiTheme.TEXT)))
	take.pressed.connect(func(): item_take.emit("tower", cell))
	take.disabled = _world.wave_running()  # it stays while the monsters come
	take.modulate.a = 0.35 if take.disabled else 1.0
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
		face.add_child(_hud.icon_rect("titem_" + SimRecipes.RECIPES[f.recipe].item, 44))
	var what := Ui.text(SimRecipes.RECIPES[f.recipe].name if f.recipe != "" else "Choose an item", UiTheme.TEXT, 16)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.add_child(what)
	face.add_child(GlyphIcon.new("down", 16))
	Ui.fill(pick, face, 6)
	holder.add_child(pick)
	var drop := Ui.panel("bar", 8)
	drop.top_level = true
	drop.z_index = 60
	drop.visible = false
	holder.add_child(drop)
	var rows := GridContainer.new()  # two columns: all of them fit on a small screen
	rows.columns = 2
	drop.add_child(rows)
	pick.pressed.connect(func():
		drop.visible = not drop.visible
		if drop.visible:
			drop.reset_size()
			# Open upwards: the panel sits at the bottom of the screen.
			drop.global_position = pick.global_position + Vector2((pick.size.x - drop.size.x) / 2.0, -drop.size.y - 4)
			drop.size.x = maxf(drop.size.x, pick.size.x))
	for rid in f.recipe_ids():
		var r: Dictionary = SimRecipes.RECIPES[rid]
		if r.get("tier", 1) > _world.tier:
			continue  # only items that can be forged now
		var btn := Ui.button(Vector2(230, 46), "chosen" if rid == f.recipe else "bare")
		btn.disabled = f.forging() and rid != f.recipe
		btn.modulate.a = 0.45 if btn.disabled else 1.0
		var line := Ui.row(10)
		line.add_child(_hud.icon_rect("titem_" + r.item, 38))
		line.add_child(Ui.text(r.name, UiTheme.TEXT, 15))
		Ui.fill(btn, line, 4)
		_hud.tip(btn, func(box: VBoxContainer): _recipe_tip(box, rid))
		btn.pressed.connect(func():
			drop.visible = false
			recipe_chosen.emit(cell, rid))
		rows.add_child(btn)
	_box.add_child(holder)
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
		water_card = _water_card(96)
		in_row.add_child(water_card.root)
	var mid := _work_column("", r.ticks, "FORGED")
	var out := Ui.column(4)
	out.custom_minimum_size.x = 116
	var out_icon := _hud.icon_rect("titem_" + r.item, 84)
	out_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.add_child(out_icon)
	out.add_child(Ui.centred(Ui.text(r.name, UiTheme.TEXT)))
	_box.add_child(_flow([_framed(in_row, "INPUT"), mid.root, _framed(out, "OUTPUT")]))
	var shown_held := f.held
	_figures = func() -> void:
		var fac := _world.building_at(cell) as SimWorkshop
		if fac == null or fac.held != shown_held:
			return  # (the panel is rebuilt: its key includes the held item)
		var missing := false
		for item in in_cards:
			var have := mini(fac.stock(item), r.inputs[item])
			if fac.forging():
				have = r.inputs[item]  # already in the forge
			in_cards[item].big.text = str(have)
			Ui.paint(in_cards[item].big, UiTheme.GOOD if have >= r.inputs[item] else UiTheme.TEXT)
			missing = missing or have < r.inputs[item]
		if not water_card.is_empty():
			water_card.fill.call(fac.watered)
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
		v.add_child(_hud.icon_rect(BuildCatalog.ITEM_ICON[r.out], 54))
		v.add_child(Ui.centred(Ui.text(r.name, UiTheme.TEXT, 13)))
		Ui.fill(btn, v)
		btn.pressed.connect(func(): recipe_chosen.emit(cell, rid))
		recipes.add_child(btn)
	_box.add_child(recipes)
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
	_box.add_child(_flow([_framed(in_row, "INPUT"), mid.root, _framed(out_card.root, "OUTPUT")]))
	var st := {"last": -1, "prod": 0.0}  # productivity is a smoothed share of time spent working
	_figures = func() -> void:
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
		if fac.output >= fac.output_max():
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
func _rate_card(item: int, rate: float, cap := 0) -> Dictionary:
	var card := _info_card(BuildCatalog.ITEM_ICON[item], BuildCatalog.ITEM_NAMES[item], ("%.1f" % rate).trim_suffix(".0"), "per minute")
	card.fill = func(n: int) -> void:
		card.extra.text = "" if cap <= 1 else "%d / %d stored" % [n, cap]  # towers are no stores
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
	_box.add_child(row)
	_figures = func() -> void:
		var at := _world.buildings.get(cell) as SimTower
		if at != null:
			for k in btns:
				UiTheme.dress(btns[k], "tile_chosen" if k == at.aura_focus else "tile")


## Water as an input: there or not.
func _water_card(wide := 124) -> Dictionary:
	var card := _info_card("pump", "Water", "", "", wide)
	var sign := GlyphIcon.new("close", 26)
	Ui.in_middle(sign, card.big)
	card.fill = func(wet: bool) -> void:
		sign.kind = "check" if wet else "close"
		sign.color = UiTheme.GOOD if wet else UiTheme.BAD
	return card


## Water Cannon: its water, the jet, and how far that carries the monsters.
func _fill_water_cannon(t: SimTower) -> void:
	var cell := t.cell
	var water := _water_card()
	var mid := _work_column("%.1f s / jet" % (t.cooldown_ticks / float(SimWorld.TICK_RATE)), t.cooldown_ticks)
	var back := _info_card("", "Washes back", "%d" % (t.wash / 1000), "tiles")
	back.extra.text = "Armored and bosses: half"
	_box.add_child(_flow([_framed(water.root, "INPUT"), mid.root, _framed(back.root, "OUTPUT")]))
	var aim_btns := _aim_row(cell)
	var slot := Ui.row(12, true)
	slot.add_child(_item_slot(cell, t.item))
	_box.add_child(slot)
	var st := {"prod": 0.0}
	_figures = func() -> void:
		var tw := _world.buildings.get(cell) as SimTower
		if tw == null:
			return
		for k in aim_btns:
			UiTheme.dress(aim_btns[k], "chosen" if k == tw.aim else "button")
		water.fill.call(tw.watered)
		var firing := tw.cooldown > 0
		var dry: bool = not tw.has_ammo() and not _world.infinite_ammo
		st.prod = lerpf(st.prod, 1.0 if firing else 0.0, clampf(get_process_delta_time() / 4.0, 0.0, 1.0))
		mid.update.call("Needs water" if dry else ("Firing" if firing else "Ready"),
			UiTheme.BAD if dry else (UiTheme.GOOD if firing else UiTheme.TEXT_DIM), tw.cooldown_ticks - tw.cooldown if firing else 0, st.prod)


## Which monster the tower shoots: a symbol for each priority, with tooltips, under its name.
func _aim_row(cell: Vector2i) -> Dictionary:
	var row := Ui.row(4)
	row.add_child(Ui.caption("PRIORITY"))
	var btns := {}
	for opt in [["first", "Furthest along the road", "aim_first"], ["strongest", "Most health", "aim_strongest"],
			["nearest", "Nearest to the tower", "aim_nearest"], ["healers", "Healers first", "mend"]]:
		var ab := Ui.glyph_button(opt[2], Vector2(34, 28), 15)
		_hud.tip(ab, func(box: VBoxContainer): box.add_child(Ui.text(opt[1], UiTheme.TEXT)))
		ab.pressed.connect(func(): _world.queue_command({"type": "set_aim", "cell": cell, "aim": opt[0]}))
		row.add_child(ab)
		btns[opt[0]] = ab
	_title_row.get_parent().add_child(row)
	return btns


## Like the factory: the ammo it needs on the left, the attack in the middle, what it deals on
## the right; under them the item slot and the upgrades.
func _fill_tower(t: SimTower) -> void:
	if t.wash > 0:
		_fill_water_cannon(t)
		return
	var cell := t.cell
	# Which ammo it takes, when it can take more than one kind (plain or magic).
	var kinds: Array = [t.ammo_item]
	if t.special_item() != SimBuilding.Item.NONE and _world.tier >= 2:
		kinds.append(t.special_item())
	var picked := clampi(t.ammo_pick, 0, kinds.size() - 1)
	var ammo_card := _rate_card(kinds[picked], t.ammo_per_minute())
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
	if t.most_struck() > 1:
		tags += "\n%d targets" % t.most_struck()
	if t.min_range > 0:
		tags += "\nblind under %.1f tiles" % (t.min_range / 1000.0)
	var mid := _work_column("%.1f s / attack%s" % [t.cooldown_ticks / float(SimWorld.TICK_RATE), tags], t.cooldown_ticks)
	var dmg_card := _info_card("", "Damage", "0", "per second" if t.most_struck() == 1 else "per second each")
	_box.add_child(_flow([_framed(ammo_box, "INPUT"), mid.root, _framed(dmg_card.root, "OUTPUT")]))
	# Level: progress to the next one, beside the tower's name.
	var lvl_bar := ProgressBar.new()
	lvl_bar.custom_minimum_size = Vector2(90, 12)
	lvl_bar.show_percentage = false
	lvl_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_row.add_child(lvl_bar)
	var lvl_next := Ui.text("", UiTheme.TEXT_DIM, 12)
	_title_row.add_child(lvl_next)
	var aim_btns := _aim_row(cell)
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
			_hud.tip(btn, func(box: VBoxContainer): _fill_upgrade_compare(box, from, to))
			up_btns[to] = btn
			slot_row.add_child(btn)
	_box.add_child(slot_row)

	var tst := {"prod": 0.0}
	_figures = func() -> void:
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


## Tooltip for an Item Forger recipe: the item, what it does and what it costs.
func _recipe_tip(box: VBoxContainer, rid: String) -> void:
	var rr: Dictionary = SimRecipes.RECIPES[rid]
	_hud.item_tip(box, rr.item)
	var costs := _hud.cost_row(rr.inputs)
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
	_hud.tip_head(box, to, b.name)
	box.add_child(Ui.text(b.desc, UiTheme.TEXT))
	box.add_child(Ui.trait_row(to))
	var rows := [
		["Damage", a.damage, b.damage, "%d", true],
		["Shots / s", _shots_per_s(a), _shots_per_s(b), "%.1f", true],
		["Damage / s", a.damage * _shots_per_s(a), b.damage * _shots_per_s(b), "%.0f", true],
		["Range", a.range / 1000.0, b.range / 1000.0, "%.1f tiles", true],
		["Splash", a.splash / 1000.0, b.splash / 1000.0, "%.1f tiles", true],
		["Targets", maxi(a.get("hits", 1), a.get("chain", 0)), maxi(b.get("hits", 1), b.get("chain", 0)), "%d", true],
		["Blind spot", a.get("min_range", 0) / 1000.0, b.get("min_range", 0) / 1000.0, "%.1f tiles", false],
		["Slow", a.get("slow_pct", 0), b.get("slow_pct", 0), "%d %%", true],
		["Ammo / min", _ammo_of(from), _ammo_of(to), "%d", false],
	]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	for r in rows:
		var same := is_equal_approx(float(r[1]), float(r[2]))
		if same and (r[0] != "Ammo / min" or r[1] == 0):  # what it needs is always told
			continue
		var better: bool = (float(r[2]) > float(r[1])) == r[4]
		grid.add_child(Ui.text(r[0]))
		grid.add_child(Ui.text(r[3] % r[1]))
		var arrow := GlyphIcon.new("arrow_right", 13)
		arrow.color = UiTheme.TEXT_DIM
		grid.add_child(arrow)
		grid.add_child(Ui.text(r[3] % r[2], UiTheme.TEXT if same else (UiTheme.GOOD if better else UiTheme.BAD)))
	box.add_child(grid)
	if b.get("aim", "first") != a.get("aim", "first"):
		box.add_child(Ui.text("Aims at the toughest monster" if b.get("aim") == "strongest" else "Aims at the monster closest to the exit", UiTheme.GOOD))


## Ammo that a type of tower uses a minute, 0 when it needs none.
static func _ammo_of(type: String) -> float:
	var none: bool = SimTowerTypes.TYPES[type].ammo_item == SimBuilding.Item.NONE
	return 0.0 if none else SimTower.new(0, Vector2i.ZERO, 0, type).ammo_per_minute()


func _upgrade_button(cell: Vector2i, to: String) -> Button:
	var b := Ui.button(Vector2(232, 68))
	b.pressed.connect(func(): upgrade_chosen.emit(cell, to))
	var h := Ui.row(10)
	h.add_child(_hud.icon_rect(to, 56))
	var v := Ui.column(0)
	v.add_child(Ui.text(SimTowerTypes.TYPES[to].name, UiTheme.TEXT, 15))
	var cost := _world.upgrade_cost(to)
	if not cost.is_empty():
		v.add_child(_hud.cost_row(cost, 20))
	h.add_child(v)
	Ui.fill(b, h)
	return b


## War Academy: a research tree. The academy is the root; a branch of five levels grows from it
## for each stat, and some go on for ever: their last node always stands for the level to come. Click
## the next node of a branch to research it; the academy then takes exactly what that node costs, and
## it completes once everything is delivered.
func _fill_academy() -> void:
	var tree := Ui.row(0)
	tree.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # not stretched: the trunk ends at the last branch
	var root_node := Ui.glyph_button("star", Vector2(42, 42), 25)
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
		for lv in SimAcademy.MAX_LEVEL + int(SimAcademy.ENDLESS.has(stat)):
			if lv > 0:
				row.add_child(_tree_line(Vector2(10, 2)))
			var n := _tree_node(Ui.roman(lv + 1))
			_hud.tip(n, func(box: VBoxContainer):
				var level := lv + 1 if lv < SimAcademy.MAX_LEVEL else maxi(lv, _world.research[stat]) + 1
				box.add_child(Ui.heading("%s %s" % [info.name, Ui.roman(level)], 22))
				box.add_child(Ui.text(info.desc, UiTheme.TEXT))
				box.add_child(_hud.cost_row(SimAcademy.cost(stat, level))))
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
	layout.add_child(_framed(req, "NEEDED"))
	_box.add_child(layout)
	_figures = func() -> void:
		var ac := _world.academy()
		if ac == null:
			return
		for stat in nodes:
			var level: int = _world.research.get(stat, 0)
			for lv in nodes[stat].size():
				var node: Button = nodes[stat][lv]
				var next: bool = lv == level or lv == SimAcademy.MAX_LEVEL and level > lv
				var state := "button" if next else ("done" if lv < level else "locked")
				if next and ac.target == stat:
					state = "target"
				UiTheme.dress(node, state)
				node.disabled = state != "button"
				if lv == SimAcademy.MAX_LEVEL:
					node.text = Ui.roman(maxi(lv, level) + 1)
		for item in have:
			var need: int = ac.target_cost.get(item, 0)
			have[item].root.visible = need > 0
			have[item].big.text = str(mini(ac.stock(item), need))
			Ui.paint(have[item].big, UiTheme.GOOD if ac.stock(item) >= need else UiTheme.TEXT)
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
	var kept := _kept_in_hall()
	var next := _world.tier + 1
	if _world.tier >= SimTownHall.MAX_TIER:
		var done := Ui.row(10, true)
		var tick := GlyphIcon.new("check", 24)
		tick.color = UiTheme.GOOD
		done.add_child(tick)
		done.add_child(Ui.text("Everything is unlocked", UiTheme.TEXT, 17))
		_box.add_child(done)
		_box.add_child(kept.root)
		_figures = kept.update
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
	grid.columns = 3 if BuildCatalog.unlocks(next).size() <= 9 else 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for u in BuildCatalog.unlocks(next):
		var piece := Ui.column(0)
		piece.custom_minimum_size.x = 88
		piece.add_child(_hud.icon_rect(u.icon, 46))
		piece.add_child(Ui.centred(Ui.text(u.name, UiTheme.TEXT, 12)))
		grid.add_child(piece)
	out.add_child(grid)
	_box.add_child(_flow([_framed(in_row, "NEEDED"), _framed(out, "TIER %d" % next)]))
	var btn := Ui.word_button("UPGRADE TO TIER %d" % next, func(): tier_up_pressed.emit(), Vector2(300, 48), 24, "red")
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(kept.root)
	_box.add_child(btn)
	_figures = func() -> void:
		kept.update.call()
		var hall := _world.town_hall()
		if hall == null:
			return
		for item in cards:
			var have := mini(hall.stock(item), cost[item])
			cards[item].big.text = str(have)
			Ui.paint(cards[item].big, UiTheme.GOOD if have >= cost[item] else UiTheme.TEXT)
		var waved := _world.waves_cleared >= need_wave
		if not wave_card.is_empty():
			wave_card.big.text = str(mini(_world.waves_cleared, need_wave))
			Ui.paint(wave_card.big, UiTheme.GOOD if waved else UiTheme.TEXT)
		btn.disabled = not hall.can_pay(cost) or not waved


## What the hall keeps for the player (SimWorld.reserve), to spend on anything.
func _kept_in_hall() -> Dictionary:
	var row := Ui.row(6, true)
	row.add_child(Ui.caption("STORED", 14))
	var numbers := {}
	for item in SimStorehouse.ACCEPTS:
		var one := Ui.row(4)
		one.add_child(_hud.icon_rect(BuildCatalog.ITEM_ICON[item], 28))
		numbers[item] = Ui.heading("", 21)
		one.add_child(numbers[item])
		row.add_child(one)
	return {"root": row, "update": func() -> void:
		var any := false
		for item in numbers:
			var n: int = _world.reserve.get(item, 0)
			numbers[item].get_parent().visible = n > 0
			numbers[item].text = str(n)
			any = any or n > 0
		row.visible = any}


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
			else (2 if item == SimBuilding.Item.MINERAL else (4 if item in [SimBuilding.Item.AETHER, SimBuilding.Item.AETHER_GLASS] else 1))
		if _world.tier < need:
			continue  # only goods the player can get yet
		var spot := Ui.column(2)
		spot.add_child(_hud.framed_icon(BuildCatalog.ITEM_ICON[item], 50))
		labels[item] = Ui.centred(Ui.heading("0", 21))
		spot.add_child(labels[item])
		shelf.add_child(spot)
	_box.add_child(shelf)
	var bar := Ui.big_bar()
	_box.add_child(bar.root)
	_figures = func() -> void:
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
	_box.add_child(Ui.centred(Ui.caption("NEXT LIFE", 14)))
	var bar := Ui.big_bar("fill_red")
	_box.add_child(bar.root)
	_figures = func() -> void:
		var e2 := _world.buildings.get(cell) as SimEater
		if e2 != null:
			bar.update.call(e2.points / float(SimEater.LIFE_POINTS), "%d / %d" % [e2.points, SimEater.LIFE_POINTS])


## Portal: whether it is open, and the energy it holds.
func _fill_portal(p: SimPortal) -> void:
	var cell := p.cell
	var state := Ui.heading("", 26)
	_box.add_child(Ui.centred(state))
	_box.add_child(Ui.centred(Ui.caption("AETHER ENERGY", 14)))
	var bar := Ui.big_bar()
	_box.add_child(bar.root)
	_figures = func() -> void:
		var now := _world.buildings.get(cell) as SimPortal
		if now != null:
			state.text = "OPEN" if now.open else "CLOSED"
			Ui.paint(state, UiTheme.TEXT if now.open else UiTheme.TEXT_DIM)
			bar.update.call(now.energy / float(SimPortal.ENERGY_MAX), "%d / %d" % [now.energy, SimPortal.ENERGY_MAX])


func _has_others(s: SimTwinstone) -> bool:
	return _world.buildings.values().any(func(b: SimBuilding) -> bool: return b is SimTwinstone and b != s and b.cell != s.twin)


## Twinstone: what goes through it and which way, and the place where its twin stands.
func _fill_twinstone(s: SimTwinstone) -> void:
	var cell := s.cell
	var twin := s.twin
	var relink := func(word: String, side: Vector2, px: int) -> Button:
		return Ui.word_button(word, func(): link_pressed.emit(), side, px)
	if twin == SimTwinstone.NOWHERE:
		_box.add_child(Ui.centred(Ui.heading("NO TWIN", 26, UiTheme.BAD)))
		var ways := Ui.row(12, true)
		if _has_others(s):
			ways.add_child(relink.call("Link", Vector2(180, 48), 24))
		var build := Ui.word_button("Build twin", func(): twin_wanted.emit(), Vector2(180, 48))
		_hud.tip(build, func(box: VBoxContainer): box.add_child(_hud.cost_row(_world.cost_of(SimGrid.Cell.TWINSTONE))))
		ways.add_child(build)
		_box.add_child(ways)
		return
	var flow := _world.flow_from(s)
	var goods := Ui.row(4, true)
	goods.custom_minimum_size = Vector2(124, 66)
	goods.visible = false
	var rate := Ui.centred(Ui.heading("", 30))
	var card := Ui.column(1)
	for part: Control in [goods, rate, Ui.centred(Ui.text("per minute", UiTheme.TEXT_DIM, 12))]:
		card.add_child(part)
	var ways := Ui.column(4)
	for way: String in [["arrow_right"], ["arrow_right", "arrow_left"], ["arrow_left"]][[1, 2, -1, 0].find(flow) % 3]:
		var a := GlyphIcon.new(way, 34)
		a.color = UiTheme.BRONZE if flow != 0 else UiTheme.TEXT_DIM
		ways.add_child(a)
	var there := TwinView.new(_world, _hud, Vector2(330, 196), true)
	there.pressed.connect(func(): _hud.place_chosen.emit(twin))
	there.show_stone(twin)
	var other := Ui.column(6)
	other.add_child(there)
	if _has_others(s):
		var again: Button = relink.call("Relink", Vector2(110, 32), 17)
		again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		other.add_child(again)
	var row := Ui.row(14, true)
	for part: Control in [_framed(card, {1: "INPUT", -1: "OUTPUT", 2: "BOTH WAYS"}.get(flow, "INPUT")), ways, _framed(other, "LINKED WITH")]:
		row.add_child(part)
	_box.add_child(row)
	var shown := []
	_figures = func() -> void:
		var here := _world.buildings.get(cell) as SimTwinstone
		var its := _world.buildings.get(twin) as SimTwinstone
		if here == null or its == null:
			return
		var out := here.traffic(_world.tick)
		var back := its.traffic(_world.tick)
		var through: Array = out.goods + back.goods.filter(func(g: int) -> bool: return not out.goods.has(g))
		rate.text = str(roundi(out.rate + back.rate))
		Ui.paint(rate, UiTheme.TEXT if out.rate + back.rate > 0.0 else UiTheme.TEXT_DIM)
		if through != shown:
			shown.assign(through)
			for pic in goods.get_children():
				pic.free()
			goods.visible = not through.is_empty()
			for g: int in through.slice(0, 3):
				goods.add_child(_hud.icon_rect(BuildCatalog.ITEM_ICON[g], 66 if through.size() == 1 else 40))


## Miner or harvester: the node on the left, the work in the middle, the output on the right.
func _fill_miner(m: SimMiner) -> void:
	var cell := m.cell
	var node := _info_card(BuildCatalog.ITEM_ICON[m.item], BuildCatalog.ITEM_NAMES[m.item], "∞", "")
	var mid := _work_column("%.2f s / item" % (m.interval() / float(SimWorld.TICK_RATE)), m.interval())
	var out_card := _rate_card(m.item, 60.0 * SimWorld.TICK_RATE / m.interval(), SimMiner.BUFFER_MAX)
	_box.add_child(_flow([_framed(node.root, "NODE"), mid.root, _framed(out_card.root, "OUTPUT")]))
	var st := {"prod": 0.0}
	_figures = func() -> void:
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
		col.add_child(_hud.icon_rect(icon_id, 66))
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
		Ui.paint(status, col)
		bar.value = value
		share.text = "%d %%" % roundi(prod * 100.0)}
