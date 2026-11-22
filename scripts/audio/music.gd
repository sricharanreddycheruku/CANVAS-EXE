extends Node
## Looping background music (autoloaded as `Music`). Like the sound effects, the music is
## synthesised in code at startup, so the game ships no audio files or third-party assets.
## Two tracks: "title" for the menus and "level" for play. Each track is a short loop made
## of a square-wave lead and a triangle-wave bass; notes are [midi, length_in_steps] pairs.

const RATE := 22050
const STEP := 0.125  # seconds per eighth note, so each loop is 2 seconds
const VOLUME_DB := -9.0
const TRACKS = {
	"title": {
		"lead": [[76, 2], [79, 2], [81, 2], [79, 2], [76, 4], [74, 2], [72, 2],
				[74, 2], [76, 2], [77, 2], [76, 2], [74, 4], [71, 2], [67, 2],
				[76, 2], [79, 2], [81, 2], [79, 2], [76, 4], [74, 2], [72, 2],
				[77, 2], [76, 2], [74, 2], [72, 2], [74, 2], [71, 2], [72, 4]],
		"bass": [[48, 4], [43, 4], [45, 4], [41, 4], [43, 4], [43, 4], [41, 4], [43, 4],
				[48, 4], [43, 4], [45, 4], [41, 4], [41, 4], [43, 4], [48, 8]],
		"drums": [[1, 4], [3, 2], [3, 2], [2, 4], [3, 4]],
	},
	# The ending: slow and warm, rising to a high C.
	"ending": {
		"lead": [[72, 4], [76, 4], [79, 4], [84, 4],
				[83, 2], [81, 2], [79, 4], [76, 4], [79, 4],
				[81, 4], [79, 4], [77, 4], [76, 4],
				[74, 4], [76, 2], [74, 2], [72, 8]],
		"bass": [[48, 8], [45, 8], [41, 8], [43, 8], [41, 8], [43, 8], [41, 4], [43, 4], [48, 8]],
		"drums": [[1, 4], [3, 4], [2, 4], [3, 4]],
	},
	"level": {
		"lead": [[72, 2], [75, 1], [74, 1], [72, 2], [70, 2], [67, 2], [70, 2], [74, 4]],
		"bass": [[48, 2], [48, 2], [55, 2], [55, 2], [46, 2], [46, 2], [43, 2], [43, 2]],
	},
	# World 1, Hills: a bouncy major tune.
	"hills": {
		"lead": [[72, 2], [76, 2], [79, 2], [76, 2], [77, 2], [76, 2], [74, 4],
				[72, 2], [74, 2], [76, 2], [79, 2], [81, 4], [79, 4],
				[81, 2], [79, 2], [77, 2], [76, 2], [74, 2], [76, 2], [77, 4],
				[76, 2], [74, 2], [72, 2], [71, 2], [72, 8]],
		"bass": [[48, 2], [55, 2], [48, 2], [55, 2], [45, 2], [52, 2], [45, 2], [52, 2],
				[41, 2], [48, 2], [41, 2], [48, 2], [43, 2], [50, 2], [43, 2], [50, 2]],
		"drums": [[1, 2], [3, 2], [2, 2], [3, 2]],
	},
	# World 2, Caves: slow and minor, with an echo of the lead an octave down.
	"caves": {
		"lead": [[69, 4], [72, 2], [71, 2], [69, 4], [64, 4], [65, 4], [64, 2], [62, 2], [64, 8],
				[69, 4], [72, 2], [76, 2], [74, 4], [72, 4], [71, 4], [68, 4], [69, 8]],
		"bass": [[45, 8], [41, 8], [43, 8], [40, 8]],
		"drums": [[1, 4], [0, 2], [3, 2], [0, 4], [3, 4]],
	},
	# World 3, Blocks: a marching tune.
	"blocks": {
		"lead": [[74, 2], [74, 2], [77, 2], [79, 2], [81, 4], [79, 4], [77, 2], [76, 2], [74, 2], [72, 2], [74, 8],
				[74, 2], [77, 2], [81, 2], [84, 2], [83, 4], [81, 4], [79, 2], [77, 2], [76, 2], [74, 2], [74, 8]],
		"bass": [[50, 2], [50, 2], [50, 2], [57, 2], [48, 2], [48, 2], [48, 2], [55, 2],
				[46, 2], [46, 2], [46, 2], [53, 2], [45, 2], [45, 2], [45, 2], [52, 2]],
		"drums": [[1, 2], [2, 2], [1, 1], [1, 1], [2, 2]],
	},
	# World 4, the Glitch: tense, with stutters.
	"glitch": {
		"lead": [[76, 1], [77, 1], [76, 2], [0, 2], [71, 2], [72, 2], [71, 2], [0, 4],
				[76, 1], [77, 1], [76, 2], [0, 2], [79, 2], [77, 2], [76, 2], [0, 4],
				[64, 1], [64, 1], [65, 2], [64, 2], [62, 2], [64, 4], [0, 4],
				[76, 1], [76, 1], [77, 1], [77, 1], [76, 2], [74, 2], [72, 2], [71, 6]],
		"bass": [[40, 1], [40, 1], [0, 2], [40, 1], [40, 1], [0, 2], [41, 2], [40, 2]],
		"drums": [[1, 2], [3, 1], [3, 1], [2, 2], [3, 1], [1, 1]],
	},
	# GLITCH.EXE itself: fast and loud.
	"boss": {
		"lead": [[76, 1], [79, 1], [83, 1], [79, 1], [76, 1], [79, 1], [84, 2], [83, 1], [79, 1], [76, 1], [79, 1], [83, 4],
				[77, 1], [81, 1], [84, 1], [81, 1], [77, 1], [81, 1], [86, 2], [84, 1], [81, 1], [77, 1], [81, 1], [84, 4],
				[76, 1], [79, 1], [83, 1], [88, 1], [86, 2], [83, 2], [84, 2], [83, 2], [79, 2], [76, 2],
				[75, 2], [76, 2], [79, 2], [83, 2], [76, 8]],
		"bass": [[40, 1], [52, 1], [40, 1], [52, 1], [40, 1], [52, 1], [40, 1], [52, 1],
				[41, 1], [53, 1], [41, 1], [53, 1], [43, 1], [55, 1], [43, 1], [55, 1]],
		"drums": [[1, 1], [3, 1], [2, 1], [3, 1], [1, 1], [1, 1], [2, 1], [3, 1]],
	},
}

var _player := AudioStreamPlayer.new()
var _streams := {}
var _current := ""
var _on := true
var _level_db := 0.0
var _duck_db := 0.0


func _ready() -> void:
	_player.volume_db = VOLUME_DB
	add_child(_player)


## Stops the music at exit and gives the audio thread a moment to drop its playback, so the
## engine has nothing left to report as leaked.
func _exit_tree() -> void:
	_player.stop()
	OS.delay_msec(150)
	_player.stream = null
	_streams.clear()


## Switches to a track, or does nothing if it is already the current one.
func play(track: String) -> void:
	if track == _current:
		return
	_current = track
	if _on:
		_start()


## Volume 0-10 from the pause menu; 0 stops the music.
func set_volume(level: int) -> void:
	_level_db = linear_to_db(maxf(level / 10.0, 0.001))
	_apply_volume()
	if level <= 0:
		set_on(false)
	elif not _on or not _player.playing:
		set_on(true)


func _apply_volume() -> void:
	_player.volume_db = VOLUME_DB + _level_db + _duck_db


## Music on or off. Turning it off stops playback; turning it on resumes the current track.
func set_on(on: bool) -> void:
	_on = on
	if on:
		_start()
	else:
		_player.stop()


func _start() -> void:
	if not TRACKS.has(_current) and _current != "intro":
		return
	# Tracks are synthesised the first time they play, so startup stays fast (in browsers too).
	if not _streams.has(_current):
		_streams[_current] = _render_pad() if _current == "intro" else _render(TRACKS[_current])
	_player.stream = _streams[_current]
	_player.play()


## The cold open's pad: a slow swell of soft sine chords that fades out into the title music.
## It plays once, with no loop.
static func _render_pad() -> AudioStreamWAV:
	var seconds := 11.6
	var frames := int(RATE * seconds)
	var mix := PackedFloat32Array()
	mix.resize(frames)
	mix.fill(0.0)
	var chords := [[45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59], [45, 52, 57, 60]]
	var chord_len := frames / chords.size()
	for c in chords.size():
		for midi in chords[c]:
			var hz := 440.0 * pow(2.0, (midi - 69) / 12.0)
			for n in chord_len + RATE:
				var i: int = c * chord_len + n
				if i >= frames:
					break
				var edge := minf(1.0, n / (RATE * 1.5)) * (1.0 if n < chord_len else 1.0 - float(n - chord_len) / RATE)
				var wobble := 1.0 + 0.004 * sin(TAU * 0.3 * i / RATE)
				mix[i] += sin(TAU * hz * wobble * i / RATE) * 0.05 * edge
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in frames:
		var t := float(i) / frames
		var env := minf(1.0, t * 6.0) * minf(1.0, (1.0 - t) * 8.0)
		bytes.encode_s16(i * 2, int(clampf(mix[i] * env, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


static func _render(track: Dictionary) -> AudioStreamWAV:
	var steps := 0
	for note in track.lead:
		steps += note[1]
	var frames := int(RATE * STEP * steps)
	var mix := PackedFloat32Array()
	mix.resize(frames)
	mix.fill(0.0)
	_mix_part(mix, track.lead, false, 0.14)
	_mix_part(mix, _looped(track.bass, steps), true, 0.22)
	if track.has("drums"):
		_mix_drums(mix, _looped(track.drums, steps))

	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in frames:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = frames
	wav.data = bytes
	return wav


## Adds one voice's notes into the mix. Each note decays exponentially over its length.
static func _mix_part(mix: PackedFloat32Array, notes: Array, triangle: bool, vol: float) -> void:
	var at := 0
	for note in notes:
		var length := int(RATE * STEP * note[1])
		if note[0] > 0:
			var hz := 440.0 * pow(2.0, (note[0] - 69) / 12.0)
			for n in length:
				var i := at + n
				if i >= mix.size():
					break
				var phase := fposmod(hz * n / RATE, 1.0)
				var wave := 4.0 * absf(phase - 0.5) - 1.0 if triangle else (1.0 if phase < 0.5 else -1.0)
				var env := exp(-3.0 * float(n) / length) * minf(1.0, n / 40.0)
				mix[i] += wave * vol * env
		at += length


## Repeats a short pattern until it is `steps` long, so bass and drums can loop under a long lead.
static func _looped(notes: Array, steps: int) -> Array:
	var out := []
	var total := 0
	if notes.is_empty():
		return out
	while total < steps:
		for note in notes:
			out.append(note)
			total += note[1]
			if total >= steps:
				break
	return out


## Noise drums: 1 kick (a falling thump), 2 snare (a burst of noise), 3 hi-hat (a tick), 0 rest.
static func _mix_drums(mix: PackedFloat32Array, hits: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var at := 0
	for hit in hits:
		var length := int(RATE * STEP * hit[1])
		var kind: int = hit[0]
		var dur: float = [0.0, 0.12, 0.09, 0.025][kind] * RATE
		for n in mini(length, int(dur)):
			var i := at + n
			if i >= mix.size():
				break
			var env := exp(-5.0 * n / dur)
			match kind:
				1:
					var hz := lerpf(110.0, 45.0, n / dur)
					mix[i] += sin(TAU * hz * n / RATE) * 0.35 * env
				2:
					mix[i] += rng.randf_range(-1.0, 1.0) * 0.16 * env
				3:
					mix[i] += rng.randf_range(-1.0, 1.0) * 0.06 * env
		at += length
