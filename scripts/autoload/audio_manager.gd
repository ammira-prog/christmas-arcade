extends Node
## Plays the Christmas music and all sound effects.
## Other scripts just call AudioManager.play_sfx("click") etc.

const SFX_NAMES: Array = ["click", "present", "bell", "star", "hit", "powerup", "gameover", "snap", "found", "wrong", "hint", "win"]
const POOL_SIZE: int = 8
const MUSIC_VOLUME_DB: float = -9.0

var music_on: bool = true
var sfx_on: bool = true

var _sfx: Dictionary = {}
var _players: Array = []
var _next_player: int = 0
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_on = bool(SaveManager.get_value("settings", "music_on", true))
	sfx_on = bool(SaveManager.get_value("settings", "sfx_on", true))
	for sfx_name in SFX_NAMES:
		var stream: AudioStream = load("res://assets/audio/%s.wav" % sfx_name)
		_sfx[sfx_name] = stream
	for i in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.volume_db = -3.0
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_VOLUME_DB
	_music.stream = load("res://assets/audio/christmas_music.ogg")
	var ogg: AudioStreamOggVorbis = _music.stream as AudioStreamOggVorbis
	if ogg != null:
		ogg.loop = true
	_music.finished.connect(_on_music_finished)
	add_child(_music)


func play_music() -> void:
	if music_on and _music.stream != null and not _music.playing:
		_music.play()


func _on_music_finished() -> void:
	if music_on:
		_music.play()


func play_sfx(sfx_name: String) -> void:
	if not sfx_on or not _sfx.has(sfx_name) or _sfx[sfx_name] == null:
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = _sfx[sfx_name]
	player.play()


func set_music_on(value: bool) -> void:
	music_on = value
	SaveManager.set_value("settings", "music_on", value)
	if value:
		play_music()
	else:
		_music.stop()


func set_sfx_on(value: bool) -> void:
	sfx_on = value
	SaveManager.set_value("settings", "sfx_on", value)
