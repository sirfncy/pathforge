class_name WavePanel
extends PanelContainer
## The panel at the top: which wave it is, who comes, and how many are left. While a wave runs it
## also shows the next one; between waves the button that calls it. A monster's traits are small
## symbols (with their names while you can prepare). Red, the game's accent, is the only colour.

const MARK := Color(0.86, 0.84, 0.8)  ## symbols
const NAMES := 4  ## so many traits have room for their names

var _world: SimWorld
var _thumbs: Thumbnails
var _tip: Callable       ## tip(control, builder), from the HUD
var _trait_tip: Callable ## builds the tip of a trait: (box, trait)
var _shown := ""         ## what the panel was built for; the rest is only refreshed

var _number: Label
var _of: Label
var _portrait: Medallion
var _name: Label
var _marks: HBoxContainer   ## the traits of the wave under way, beside its name
var _named: HBoxContainer   ## the traits of the coming wave with their names, under it
var _meter: Meter
var _left: Label
var _fight: HBoxContainer   ## meter and number, while a wave runs
var _next: HBoxContainer
var _next_portrait: Medallion
var _next_marks: HBoxContainer
var _start: StartButton
var _wave := 0


func setup(world: SimWorld, thumbs: Thumbnails, tip: Callable, trait_tip: Callable, start: StartButton, auto: Control) -> void:
	_world = world
	_thumbs = thumbs
	_tip = tip
	_trait_tip = trait_tip
	_start = start
	add_theme_stylebox_override("panel", UiTheme.plate("bar", 16, 6))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_top = GameHud.EDGE
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := Ui.row(12)
	add_child(row)

	# WAVE 9/30
	var count := Ui.column(-5)
	count.add_child(Ui.centred(Ui.caption("WAVE")))
	var figures := Ui.row(1, true)
	_number = Ui.heading("", 28)
	figures.add_child(_number)
	_of = Ui.heading("", 16, UiTheme.TEXT_DIM)
	_of.size_flags_vertical = Control.SIZE_SHRINK_END
	figures.add_child(_of)
	count.add_child(figures)
	row.add_child(count)
	row.add_child(line())

	# Who comes, and how many are left.
	_portrait = Medallion.new(46)
	_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip.call(_portrait, func(box: VBoxContainer): _wave_tip(box, _wave))
	row.add_child(_portrait)
	var who := Ui.column(1)
	who.custom_minimum_size.x = 156
	var title := Ui.row(7)
	_name = Ui.heading("", 21)
	title.add_child(_name)
	_marks = Ui.row(4)
	title.add_child(_marks)
	who.add_child(title)
	_named = Ui.row(10)
	who.add_child(_named)
	_fight = Ui.row(8)
	_meter = Meter.new(122)
	_meter.color = Color(0.76, 0.17, 0.13)
	_fight.add_child(_meter)
	_left = Ui.heading("", 15)
	_fight.add_child(_left)
	who.add_child(_fight)
	row.add_child(who)
	row.add_child(line())

	# The next wave, or the button that calls it.
	_next = Ui.row(8)
	_next_portrait = Medallion.new(34)
	_next_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip.call(_next_portrait, func(box: VBoxContainer): _wave_tip(box, _wave + 1))
	_next.add_child(_next_portrait)
	var after := Ui.column(0)
	after.add_child(Ui.centred(Ui.caption("NEXT")))
	_next_marks = Ui.row(4)
	after.add_child(_next_marks)
	_next.add_child(after)
	row.add_child(_next)
	row.add_child(_start)
	row.add_child(auto)


func refresh() -> void:
	var started := _world.waves_started()
	var running := _world.wave_running()
	_wave = started - 1 if running else started  # the wave under way, else the next one
	var over := _wave >= _world.waves.size()
	var key := "%d %s" % [_wave, running]
	if key != _shown:
		_shown = key
		_build(running, over)
	if over:
		return
	_portrait.picture = _picture(_wave)  # (made in the background, so not there at once)
	if _next.visible:
		_next_portrait.picture = _picture(_wave + 1)
	if running:
		_meter.value = _strength()
	if _start.visible:
		_start.offer(_world.early_offer())
	# How far the next wave has come.
	var due := _world.ticks_to_next_wave()
	var clock := 0.0
	if due >= 0:
		var span := SimWaves.START_COUNTDOWN_TICKS if started == 0 else _world.wave_gap_ticks if running else SimWaves.BREATH_TICKS
		clock = clampf(1.0 - float(due) / maxf(span, 1.0), 0.0, 1.0)
	_portrait.clock = 0.0 if running else clock
	_next_portrait.clock = clock


## Fills in the panel for a new wave, or when the wave under way starts or ends.
func _build(running: bool, over: bool) -> void:
	_portrait.visible = not over
	_fight.visible = running
	_number.text = str(mini(_wave + 1, _world.waves.size()))
	_of.text = "" if _world.endless else "/%d" % _world.waves.size()
	for box: HBoxContainer in [_marks, _named, _next_marks]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_next.visible = running and _wave + 1 < _world.waves.size()
	_start.visible = not running and not over
	_named.visible = false
	if over:
		_name.text = "All waves beaten"
		return
	var wv: Dictionary = _world.waves[_wave]
	_name.text = plural(wv)
	if running:
		_meter.jump(1.0)
		_add_marks(_marks, _wave, false)
	else:
		_add_marks(_named, _wave, wv.get("traits", []).size() + int(wv.get("boss", false)) <= NAMES)
		_named.visible = _named.get_child_count() > 0
	if _next.visible:
		_add_marks(_next_marks, _wave + 1, false)
		_next_marks.visible = _next_marks.get_child_count() > 0


func _picture(wave: int) -> Texture2D:
	return _thumbs.get_icon(MonsterView.portrait_of(wave))


## How much of the wave under way is left, 0…1: its monsters, or a boss's health, and when it is dead
## the young it called. One that splits
## stands for those that will come out of it too, so the meter never goes back up.
func _strength() -> float:
	var wv: Dictionary = _world.waves[_wave]
	if wv.get("boss", false):
		return _boss_strength()
	var young := SimTraits.SPLIT_HP / 100.0
	var whole := 1.0 + (SimTraits.SPLIT_INTO * young if wv.get("traits", []).has("split") else 0.0)
	var alive := 0
	var worth := 0.0
	for m in _world.monsters:
		if m.wave == _wave:
			alive += 1
			worth += young if m.young else whole
	var to_come: int = wv.count - mini(int((_world.tick - _world.wave_starts[_wave]) / wv.interval) + 1, wv.count)
	_left.text = str(to_come + alive)
	return (to_come * whole + worth) / (wv.count * whole)


func _boss_strength() -> float:
	var young := 0
	for m in _world.monsters:
		if m.wave != _wave:
			continue
		if m.boss:
			var health := float(m.hp) / m.max_hp
			_left.text = "%d%%" % ceili(health * 100.0)
			return health
		young += 1
	_left.text = str(young) if young > 0 else ""
	return 1.0 if _world.tick <= _world.wave_starts[_wave] + 1 else 0.0


## A wave's traits as symbols, with or without their names; a boss has a skull first.
func _add_marks(box: HBoxContainer, wave: int, named: bool) -> void:
	var traits: Array = _world.waves[wave].get("traits", [])
	if _world.waves[wave].get("boss", false):
		var skull := symbol("boss", "Boss", named, 1.0)
		skull.mouse_filter = Control.MOUSE_FILTER_STOP
		skull.tooltip_text = "Boss"
		box.add_child(skull)
	for tr in SimTraits.MONSTER_ORDER:
		if traits.has(tr):
			var m := mark(tr, named)
			m.mouse_filter = Control.MOUSE_FILTER_STOP
			_tip.call(m, _trait_tip.bind(tr))
			box.add_child(m)


## One trait: its symbol, with or without its name.
static func mark(tr: String, named: bool, big := 1.0) -> HBoxContainer:
	return symbol(tr, SimTraits.MONSTER[tr].name, named, big)


## A symbol from GlyphIcon with a word beside it, in the quiet tone of the panels.
static func symbol(kind: String, text: String, named: bool, big: float) -> HBoxContainer:
	var m := Ui.row(int(4 * big))
	var g := GlyphIcon.new(kind, 17 * big)
	g.color = MARK
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.add_child(g)
	if named:
		m.add_child(Ui.text(text, MARK, int(13 * big)))
	return m


## A wave in a tooltip: who, how many, and how tough.
func _wave_tip(box: VBoxContainer, wave: int) -> void:
	if wave >= _world.waves.size():
		return
	var wv: Dictionary = _world.waves[wave]
	box.add_child(Ui.heading(plural(wv), 22))
	box.add_child(Ui.text("%s HP" % Ui.short(wv.hp) if wv.count == 1 else "%d × %s HP" % [wv.count, Ui.short(wv.hp)], UiTheme.TEXT))
	for tr in SimTraits.MONSTER_ORDER:
		if wv.get("traits", []).has(tr):
			box.add_child(Ui.text("%s: %s" % [SimTraits.MONSTER[tr].name, SimTraits.MONSTER[tr].desc]))
	if _world.gates.size() > 1 and wave + 1 >= SimWaves.GATE_OPENS and wv.count > 1:
		box.add_child(symbol("gates", "From both rifts", true, 1.0))


## "Ravagers", and when they come round again "Ravagers II".
static func plural(wv: Dictionary) -> String:
	var kind: String = wv.name.get_slice(" ", 0)
	return wv.name if wv.count == 1 or kind.ends_with("s") else kind + "s" + wv.name.trim_prefix(kind)


static func line() -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(UiTheme.BRONZE, 0.4)
	c.custom_minimum_size = Vector2(1, 36)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
