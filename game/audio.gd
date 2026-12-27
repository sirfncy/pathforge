class_name GameAudio
extends Node
## Sound and music. Loads files from assets/audio/sfx/<name>[_1.._n].(ogg|wav|mp3) and
## assets/audio/music/<build|wave>.(ogg|wav|mp3). A missing file just means silence,
## so the game also works without the sound packs.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const VOICES := 12           ## simultaneous sound effects
const MIN_GAP := {"shot_gun": 0.06, "shot_cannon": 0.12, "hit": 0.05, "death": 0.05, "shot_water": 0.2, "portal": 0.15, "split": 0.08, "mend": 1.1}
const VOLUME := {"shot_gun": -10.0, "shot_cannon": -6.0, "hit": -12.0, "explosion": -5.0,
	"death": -8.0, "leak": -2.0, "build": -6.0, "demolish": -6.0, "click": -8.0, "error": -6.0,
	"wave": -2.0, "shot_water": -15.0, "portal": -9.0, "portal_open": -13.0, "link": -11.0, "split": -9.0, "mend": -19.0,
	"breath": -15.0, "roar": -7.0, "ward": -13.0, "shatter": -9.0}

var muted := false
var _sounds := {}     # name -> Array[AudioStream]
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played := {}
var _music_a: AudioStreamPlayer
var _music_state := ""
var _music := {}      # "build"/"wave" -> AudioStream


func _ready() -> void:
	add_to_group("game_audio")
	GameSettings.apply_volume()
	muted = GameSettings.muted
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sound"
		add_child(p)
		_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_a.volume_db = -14.0
	_music_a.bus = "Music"
	add_child(_music_a)
	_load_all()


func _load_all() -> void:
	# ResourceLoader, not DirAccess: an exported game only has the imported files.
	var files := ResourceLoader.list_directory(SFX_DIR)
	if not files.is_empty():
		for f in files:
			if not (f.ends_with(".ogg") or f.ends_with(".wav") or f.ends_with(".mp3")):
				continue
			var base := f.get_basename()
			# "hit_2" and "hit" both end up under "hit" so the sounds vary.
			var parts := base.rsplit("_", true, 1)
			var key := parts[0] if parts.size() == 2 and parts[1].is_valid_int() else base
			var stream := load(SFX_DIR + f) as AudioStream
			if stream != null:
				if not _sounds.has(key):
					_sounds[key] = []
				_sounds[key].append(stream)
	for state in ["build", "wave"]:
		for ext in ["ogg", "mp3", "wav"]:
			var path := "%s%s.%s" % [MUSIC_DIR, state, ext]
			if ResourceLoader.exists(path):
				var m := load(path) as AudioStream
				if m is AudioStreamOggVorbis or m is AudioStreamMP3:
					m.set("loop", true)
				# WAV music loops via the import setting (edit/loop_mode=2 in the .import file).
				_music[state] = m
				break


## pitch = 1 as recorded; lower is deeper and slower.
func play(name: String, pitch := 1.0) -> void:
	if muted or not _sounds.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_played.get(name, -10.0) < MIN_GAP.get(name, 0.03):
		return
	_last_played[name] = now
	var list: Array = _sounds[name]
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = list[randi() % list.size()]
	p.volume_db = VOLUME.get(name, -6.0)
	p.pitch_scale = randf_range(0.93, 1.07) * pitch
	p.play()


func play_events(events: Array[Dictionary]) -> void:
	for e in events:
		match e.type:
			"shot": play("shot_" + str(SimTowerTypes.TYPES.get(e.get("tower", "arrow"), {}).get("base", "arrow")))
			"hit": play("hit")
			"splash": play("explosion")
			"kill": play("death")
			"split": play("split")
			"mend": play("mend")
			"breath": play("breath")
			"roar": play("roar")
			"brood": play("split")
			"ward": play("ward")
			"ward_broken": play("shatter")
			"leak": play("leak")
			"sent_back": play("portal")  # and it closes
			"portal_open": play("portal_open")
			"paired": play("link")
			"level_up", "tier_up": play("build")


func play_music(state: String) -> void:
	set_music_state(state)


## Switches music between build time and wave (only when the track actually differs).
func set_music_state(state: String) -> void:
	if state == _music_state:
		return
	var prev := _music_state
	_music_state = state
	if state == "wave" and prev == "build":
		play("wave")
	var m: AudioStream = _music.get(state, _music.get("build"))
	if m == null or (_music_a.stream == m and _music_a.playing):
		return
	_music_a.stream = m
	if not muted:
		_music_a.play()


func toggle_mute() -> void:
	muted = not muted
	GameSettings.muted = muted
	GameSettings.save_settings()
	if muted:
		_music_a.stop()
	elif _music_a.stream != null:
		_music_a.play()
