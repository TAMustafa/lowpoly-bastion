extends Node
## Sound effects + two-layer adaptive music (calm / battle crossfade) on Music and SFX buses.
## Volumes persist in user://settings.cfg.

const SETTINGS_PATH := "user://settings.cfg"
const DIR := "res://assets/audio/"

## name: [volume_db, pitch_variation, min_interval_ms]
const SOUNDS := {
	"bolt": [-13.0, 0.10, 45],
	"cannon": [-7.0, 0.08, 60],
	"explosion": [-6.0, 0.10, 70],
	"hit": [-20.0, 0.15, 35],
	"pop": [-10.0, 0.15, 40],
	"coin": [-15.0, 0.04, 70],
	"build": [-4.0, 0.05, 0],
	"upgrade": [-4.0, 0.0, 0],
	"sell": [-6.0, 0.0, 0],
	"leak": [-3.0, 0.0, 150],
	"wave_start": [-5.0, 0.0, 0],
	"wave_clear": [-5.0, 0.0, 0],
	"click": [-12.0, 0.05, 30],
	"error": [-9.0, 0.0, 200],
	"victory": [-3.0, 0.0, 0],
	"frost": [-9.0, 0.08, 120],
	"zap": [-9.0, 0.1, 80],
	"orb": [-13.0, 0.1, 60],
	"flame": [-17.0, 0.12, 280],
	"beam": [-20.0, 0.05, 220],
	"heal": [-13.0, 0.05, 400],
	"income": [-6.0, 0.0, 300],
	"defeat": [-3.0, 0.0, 0],
}
const POOL_SIZE := 24
const MUSIC_DB := -9.0
const SILENT_DB := -45.0

var volumes := {"master": 0.8, "music": 0.6, "sfx": 0.8}

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}
var _calm: AudioStreamPlayer
var _battle: AudioStreamPlayer
var _battle_on := false
var _fade: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for sound_name in SOUNDS:
		var path: String = DIR + sound_name + ".wav"
		if ResourceLoader.exists(path):
			_streams[sound_name] = load(path)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_calm = _music_player("music_calm", MUSIC_DB)
	_battle = _music_player("music_battle", SILENT_DB)
	_load_settings()
	_apply_volumes()
	if _calm.stream:
		_calm.play()
	if _battle.stream:
		_battle.play()

func _exit_tree() -> void:
	# Release streams so the engine shuts down without leaked-resource warnings.
	for p in _pool + [_calm, _battle]:
		p.stop()
		p.stream = null
	_streams.clear()

func play(sound_name: String, pitch: float = 1.0) -> void:
	var stream: AudioStream = _streams.get(sound_name)
	if stream == null:
		return
	var cfg: Array = SOUNDS[sound_name]
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound_name, -100000)) < int(cfg[2]):
		return
	_last_play[sound_name] = now
	var p := _free_player()
	p.stream = stream
	p.volume_db = float(cfg[0])
	var v: float = cfg[1]
	p.pitch_scale = pitch * randf_range(1.0 - v, 1.0 + v)
	p.play()

## Crossfades music to the battle layer while enemies are on the field.
func set_battle(on: bool) -> void:
	if on == _battle_on or _calm == null:
		return
	_battle_on = on
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	_fade.tween_property(_battle, "volume_db", MUSIC_DB if on else SILENT_DB, 1.5 if on else 3.0)
	_fade.tween_property(_calm, "volume_db", SILENT_DB if on else MUSIC_DB, 1.5 if on else 3.0)

## One-line summary for diagnostics.
func status() -> String:
	return "streams=%d calm_playing=%s battle_playing=%s" % [_streams.size(), _calm.playing, _battle.playing]

func set_volume(kind: String, value: float) -> void:
	volumes[kind] = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()

# ---------------------------------------------------------------- internals

func _free_player() -> AudioStreamPlayer:
	for i in POOL_SIZE:
		var p := _pool[(_next + i) % POOL_SIZE]
		if not p.playing:
			_next = (_next + i + 1) % POOL_SIZE
			return p
	var stolen := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	return stolen

func _music_player(stream_name: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = db
	var s: AudioStream = _streams.get(stream_name)
	if s == null and ResourceLoader.exists(DIR + stream_name + ".wav"):
		s = load(DIR + stream_name + ".wav")
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
	p.stream = s
	add_child(p)
	return p

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func _apply_volumes() -> void:
	for pair in [["Master", "master"], ["Music", "music"], ["SFX", "sfx"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		var v: float = volumes[pair[1]]
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in volumes:
		volumes[k] = float(cfg.get_value("audio", k, volumes[k]))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	for k in volumes:
		cfg.set_value("audio", k, volumes[k])
	cfg.save(SETTINGS_PATH)
