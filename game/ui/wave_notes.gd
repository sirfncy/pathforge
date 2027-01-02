class_name WaveNotes
extends HBoxContainer
## Under the wave's panel, between two waves: the towers that lacked ammo in the last one and for how
## long, the worst first; and before the second gate opens, in which wave it does. A click leads there.
## And for two waves before one with Stealth, also while they run: what sees it, in red until one stands loaded.

signal chosen(cell: Vector2i)  ## the player wants to see that place
signal wanted(id: String)      ## the player wants to build that

const MOST := 6  ## so many towers are shown, the rest as a number

var _world: SimWorld
var _hud: GameHud
var _shown := []


func setup(world: SimWorld, hud: GameHud) -> void:
	_world = world
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)


## The buildings' pictures have come.
func rebuild() -> void:
	_shown = []
	refresh()


func refresh() -> void:
	var rift := _world.second_gate() > 0.0 and _world.second_gate() < 1.0
	var hungry := _world.hungry_towers()
	var unseen := _world.stealth_ahead()
	var key := [rift, unseen, unseen == _world.waves_started(), _world.watchers().size() if unseen >= 0 else 0, _world.tier]
	for t in hungry:
		key.append_array([t.id, t.type, t.hungry])
	if key == _shown:
		return
	_shown = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if unseen >= 0:
		add_child(_stealth_note(unseen))
	if rift:
		add_child(_rift_note())
	if not hungry.is_empty():
		add_child(_ammo_note(hungry))
	visible = get_child_count() > 0
	for b: Button in find_children("*", "Button", true, false):  # only now do they know their fonts
		b.custom_minimum_size = Vector2((b.get_child(0) as Control).get_combined_minimum_size().x + 12.0, b.get_meta("tall", 34))


func _stealth_note(wave: int) -> PanelContainer:
	var ready := _world.watchers().size()
	var ink := UiTheme.TEXT if ready > 0 else UiTheme.BAD
	var note := Ui.panel("bar", 14, 6)
	note.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := Ui.row(10)
	note.add_child(row)
	var sign := GlyphIcon.new("stealth", 30)
	sign.color = ink
	sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sign)
	var what := Ui.column(-4)
	what.add_child(Ui.caption("NEXT WAVE" if wave == _world.waves_started() else "WAVE %d" % (wave + 1), 13))
	what.add_child(Ui.heading("STEALTH", 24, ink))
	row.add_child(what)
	row.add_child(WavePanel.line())
	if ready > 0:
		var seen := Ui.column(-4)
		seen.add_child(Ui.centred(Ui.caption("DETECT", 13)))
		seen.add_child(Ui.centred(Ui.heading(str(ready), 24, UiTheme.GOOD)))
		row.add_child(seen)
		return note
	row.add_child(Ui.caption("NEEDS", 13))
	for id in eyes(_world.tier):
		var e := BuildCatalog.by_id(id)
		var b := Ui.button(Vector2.ZERO, "bare")
		b.set_meta("tall", 44)
		var inside := Ui.row(4, true)
		inside.add_child(_hud.icon_rect(id, 38))
		var words := Ui.column(-3)
		words.add_child(Ui.heading(e.name, 17))
		if e.get("tier", 1) > _world.tier:
			words.add_child(Ui.caption("TIER %d" % e.tier, 12))
			b.disabled = true
		inside.add_child(words)
		Ui.fill(b, inside, 3)
		b.pressed.connect(func(): wanted.emit(id))
		row.add_child(b)
	return note


## The towers in the build menu that see Stealth: the two simplest that can be built in this tier, else the first to come.
static func eyes(tier: int) -> Array[String]:
	var all: Array[String] = []
	for id in SimTraits.towers_with("detect"):
		if not BuildCatalog.by_id(id).is_empty():
			all.append(id)
	var now := all.filter(func(id: String) -> bool: return BuildCatalog.by_id(id).get("tier", 1) <= tier)
	return now.slice(0, 2) if not now.is_empty() else all.slice(0, 1)


func _ammo_note(hungry: Array[SimTower]) -> PanelContainer:
	var note := Ui.panel("bar", 12, 4)
	var row := Ui.row(4)
	note.add_child(row)
	row.add_child(Ui.caption("NO AMMO", 13))
	for t in hungry.slice(0, MOST):
		var b := _place_button(t.cell)
		var inside := Ui.row(3, true)
		inside.add_child(_hud.icon_rect(BuildCatalog.id_for(_world, t.cell), 28))
		inside.add_child(Ui.heading("%d s" % roundi(t.hungry / float(SimWorld.TICK_RATE)), 16))
		Ui.fill(b, inside, 3)
		var name: String = SimTowerTypes.TYPES[t.type].name
		_hud.tip(b, func(box: VBoxContainer): box.add_child(Ui.text(name, UiTheme.TEXT)))
		row.add_child(b)
	if hungry.size() > MOST:
		row.add_child(Ui.heading("+%d" % (hungry.size() - MOST), 16, UiTheme.TEXT_DIM))
	return note


func _rift_note() -> PanelContainer:
	var note := Ui.panel("bar", 6, 4)
	var b := _place_button(_world.gates[1])
	var inside := Ui.row(7, true)
	inside.add_child(WavePanel.symbol("gates", "", false, 1.1))
	inside.add_child(Ui.caption("SECOND RIFT", 13))
	inside.add_child(Ui.heading("WAVE %d" % SimWaves.GATE_OPENS, 16))
	Ui.fill(b, inside, 3)
	note.add_child(b)
	return note


## A button without a frame that leads to a place on the map.
func _place_button(cell: Vector2i) -> Button:
	var b := Ui.button(Vector2.ZERO, "bare")
	b.pressed.connect(func(): chosen.emit(cell))
	return b
