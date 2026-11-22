class_name Progress
extends RefCounted
## Which levels the player has saved (cleared), and the sound settings. Stored in
## user://progress.cfg so they survive closing the game. Level 1 is always open; each saved
## level unlocks the next one.

const DEFAULT_PATH := "user://progress.cfg"
const DEFAULT_VOLUME := 8

var path := DEFAULT_PATH
## Volumes 0-10 (0 is off), set with the bars in the pause menu.
var music_volume := DEFAULT_VOLUME
var sound_volume := DEFAULT_VOLUME
## Screen shake strength 0-10 (0 is off), for players who find it uncomfortable.
var shake := 10
var music_on: bool:
	get:
		return music_volume > 0
var sound_on: bool:
	get:
		return sound_volume > 0
## True once the opening scene has played (or been skipped), so it only shows on first launch.
var intro_seen := false
var _cleared := {}
## Levels saved within their par ink (gold floppy), and each level's fastest save in seconds.
var _gold := {}
var _best_time := {}
var _trophies := {}


func _init(p_path := DEFAULT_PATH) -> void:
	path = p_path


func load_from_disk() -> void:
	_cleared.clear()
	_gold.clear()
	_best_time.clear()
	_trophies.clear()
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	for index in config.get_value("progress", "cleared", []):
		_cleared[int(index)] = true
	for index in config.get_value("progress", "gold", []):
		_gold[int(index)] = true
	for id in config.get_value("progress", "trophies", []):
		_trophies[str(id)] = true
	intro_seen = config.get_value("progress", "intro_seen", false)
	var times: Dictionary = config.get_value("progress", "best_time", {})
	for index in times:
		_best_time[int(index)] = float(times[index])
	var old_music: bool = config.get_value("settings", "music", true)
	var old_sound: bool = config.get_value("settings", "sound", true)
	music_volume = config.get_value("settings", "music_volume", DEFAULT_VOLUME if old_music else 0)
	sound_volume = config.get_value("settings", "sound_volume", DEFAULT_VOLUME if old_sound else 0)
	shake = config.get_value("settings", "shake", 10)


func save_to_disk() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "cleared", _cleared.keys())
	config.set_value("progress", "gold", _gold.keys())
	config.set_value("progress", "best_time", _best_time)
	config.set_value("progress", "trophies", _trophies.keys())
	config.set_value("progress", "intro_seen", intro_seen)
	config.set_value("settings", "music_volume", music_volume)
	config.set_value("settings", "sound_volume", sound_volume)
	config.set_value("settings", "shake", shake)
	config.save(path)


func set_music_volume(volume: int) -> void:
	music_volume = clampi(volume, 0, 10)
	save_to_disk()


func set_shake(level: int) -> void:
	shake = clampi(level, 0, 10)
	save_to_disk()


func set_sound_volume(volume: int) -> void:
	sound_volume = clampi(volume, 0, 10)
	save_to_disk()


func set_music_on(on: bool) -> void:
	set_music_volume(DEFAULT_VOLUME if on else 0)


func set_sound_on(on: bool) -> void:
	set_sound_volume(DEFAULT_VOLUME if on else 0)


func mark_intro_seen() -> void:
	intro_seen = true
	save_to_disk()


func mark_cleared(index: int) -> void:
	_cleared[index] = true
	save_to_disk()


## Records a save: gold if `gold`, and the time if it beats the best. Returns true for a new record.
func record_save(index: int, gold: bool, seconds: float) -> bool:
	_cleared[index] = true
	if gold:
		_gold[index] = true
	var record: bool = not _best_time.has(index) or seconds < _best_time[index]
	if record:
		_best_time[index] = seconds
	save_to_disk()
	return record


## Unlocks a trophy and saves. Returns true only the first time.
func unlock_trophy(id: String) -> bool:
	if _trophies.has(id):
		return false
	_trophies[id] = true
	save_to_disk()
	return true


func has_trophy(id: String) -> bool:
	return _trophies.has(id)


func trophy_count() -> int:
	return _trophies.size()


func has_gold(index: int) -> bool:
	return _gold.has(index)


func gold_count() -> int:
	return _gold.size()


## Fastest save of a level in seconds, or -1 if never saved.
func best_time(index: int) -> float:
	return _best_time.get(index, -1.0)


func is_cleared(index: int) -> bool:
	return _cleared.has(index)


func is_unlocked(index: int) -> bool:
	return index == 1 or _cleared.has(index) or _cleared.has(index - 1)


func cleared_count() -> int:
	return _cleared.size()


## The level to continue from: the first one not saved yet (level 1 once everything is saved).
func next_level(count: int) -> int:
	for index in range(1, count + 1):
		if not _cleared.has(index):
			return index
	return 1
