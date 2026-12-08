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
	_music.finished.connect(_on_music_finished)
	add_child(_music)


## Which music file(s) each screen uses. The first one that exists is played.
## To use a new song, drop "music_penguin.mp3" (or .ogg / .wav) into assets/audio/.
const TRACKS: Dictionary = {
	"menu": ["christmas_music"],
	"penguin": ["music_penguin", "christmas_music"],
	"jigsaw": ["music_jigsaw", "christmas_music"],
	"hunt": ["music_hunt", "christmas_music"],
}

var _current_track: String = ""


func play_music(track: String = "menu") -> void:
	if track != _current_track or _music.stream == null:
		_current_track = track
		_music.stop()
		_music.stream = _find_stream(track)
	if music_on and _music.stream != null and not _music.playing:
		_music.play()


func _find_stream(track: String) -> AudioStream:
	for base in TRACKS.get(track, ["christmas_music"]):
		for ext in ["ogg", "mp3", "wav"]:
			var path: String = "res://assets/audio/%s.%s" % [base, ext]
			if ResourceLoader.exists(path):
				var stream: AudioStream = load(path)
				if stream != null and "loop" in stream:
					stream.loop = true
				return stream
	return null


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
		play_music(_current_track if _current_track != "" else "menu")
	else:
		_music.stop()


func set_sfx_on(value: bool) -> void:
	sfx_on = value
	SaveManager.set_value("settings", "sfx_on", value)
