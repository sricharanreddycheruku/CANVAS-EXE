extends Node
## Plays the game's short sound effects by name (autoloaded as `Sfx`).
## The sounds are written by tools/gen_sfx.py; a missing file is simply silent.

const SOUNDS = ["jump", "land", "draw", "erase", "fill", "undo", "error", "death", "save",
		"spring", "swim", "pick", "click", "glitch", "burn", "boss_dead", "gold", "power", "door", "crunch"]
const VOICES := 8

## Off when the player mutes sound effects in the pause menu (saved in Progress).
var enabled := true
## 0-1 loudness from the pause menu's volume bar.
var volume := 0.8

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for sound in SOUNDS:
		var path := "res://audio/%s.wav" % sound
		if ResourceLoader.exists(path):
			_streams[sound] = load(path)
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null
	_streams.clear()


## Volume 0-10 from the pause menu; 0 mutes.
func set_volume(level: int) -> void:
	volume = level / 10.0
	enabled = level > 0


func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	var stream = _streams.get(sound)
	if stream == null or not enabled or volume <= 0.0:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db + linear_to_db(maxf(volume, 0.001))
	player.play()
