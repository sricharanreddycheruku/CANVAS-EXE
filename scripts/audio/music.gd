extends Node
## Looping background music (autoloaded as `Music`). Like the sound effects, the music is
## synthesised in code at startup, so the game ships no audio files or third-party assets.
## One track per world plus the menus, ending and boss. Each loop is made of a soft lead and a
## triangle-wave bass, and plays its tune twice, the second time an octave up with a bar of bass
## dropped out, so a loop runs 14 to 16 seconds. Notes are [midi, length_in_steps] pairs.

const RATE := 22050
const STEP := 0.125  # seconds per eighth note
const VOLUME_DB := -14.0
const DROP_STEPS := 8  # one bar without bass in the middle of each loop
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
	if not OS.has_feature("web"):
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
	if not TRACKS.has(_current):
		return
	# Tracks are synthesised the first time they play, so startup stays fast (in browsers too).
	if not _streams.has(_current):
		_streams[_current] = _render(TRACKS[_current])
	_player.stream = _streams[_current]
	_player.play()


static func _render(track: Dictionary) -> AudioStreamWAV:
	var lead: Array = track.lead.duplicate()
	for note in track.lead:
		lead.append([note[0] + 12 if note[0] > 0 else 0, note[1]])
	var steps := 0
	for note in lead:
		steps += note[1]
	var frames := int(RATE * STEP * steps)
	var mix := PackedFloat32Array()
	mix.resize(frames)
	mix.fill(0.0)
	_mix_part(mix, lead, true, 0.13)
	var bass := PackedFloat32Array()
	bass.resize(frames)
	bass.fill(0.0)
	_mix_part(bass, _looped(track.bass, steps), true, 0.18)
	_drop_out(bass, steps / 2, DROP_STEPS)
	for i in frames:
		mix[i] += bass[i]
	if track.has("drums"):
		_mix_drums(mix, _looped(track.drums, steps))

	# Add a gentle breathing rest before looping so repeating chiptune loops feel musical and less fatiguing.
	var rest_steps := 4
	var total_frames := int(RATE * STEP * (steps + rest_steps))
	var bytes := PackedByteArray()
	bytes.resize(total_frames * 2)
	bytes.fill(0)
	for i in frames:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = total_frames
	wav.data = bytes
	return wav


## Silences `length` steps of a voice from step `from`, with short fades so it never clicks. The
## second pass of every loop drops its bass for a bar, which keeps a long listen from feeling flat.
static func _drop_out(voice: PackedFloat32Array, from: int, length: int) -> void:
	var start := int(RATE * STEP * from)
	var end := mini(int(RATE * STEP * (from + length)), voice.size())
	var fade := int(RATE * 0.04)
	for i in range(start, end):
		voice[i] *= clampf(minf(float(i - start), float(end - i)) / fade, 0.0, 1.0)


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
					mix[i] += sin(TAU * hz * n / RATE) * 0.2 * env
				2:
					mix[i] += rng.randf_range(-1.0, 1.0) * 0.08 * env
				3:
					mix[i] += rng.randf_range(-1.0, 1.0) * 0.03 * env
		at += length
