extends "res://tests/test_base.gd"
## Tests: ui.


func _test_progress_is_saved() -> void:
	var path := "user://test_progress.cfg"
	var progress := Progress.new(path)
	progress.mark_cleared(1)
	progress.mark_cleared(2)
	var reloaded := Progress.new(path)
	reloaded.load_from_disk()
	check(reloaded.is_cleared(1) and reloaded.is_cleared(2), "saved levels survive closing the game")
	check(reloaded.is_unlocked(3) and not reloaded.is_unlocked(4), "saving a level unlocks only the next one")
	check(reloaded.next_level(8) == 3, "continue goes to the first unsaved level")
	check(not reloaded.intro_seen, "the opening scene shows on first launch")
	reloaded.mark_intro_seen()
	var again := Progress.new(path)
	again.load_from_disk()
	check(again.intro_seen and again.is_cleared(2), "the opening scene is skipped once seen, progress kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_trophies() -> void:
	var ids := {}
	for entry in Trophies.LIST:
		ids[entry[0]] = true
	check(Trophies.LIST.size() == 12 and ids.size() == 12, "there are 12 trophies with unique ids")
	var path := "user://test_trophies.cfg"
	var progress := Progress.new(path)
	check(progress.unlock_trophy("gold") and not progress.unlock_trophy("gold"), "a trophy unlocks only once")
	var reloaded := Progress.new(path)
	reloaded.load_from_disk()
	check(reloaded.has_trophy("gold") and reloaded.trophy_count() == 1 and not reloaded.has_trophy("boss"),
			"trophies survive closing the game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_sound_settings_are_saved() -> void:
	var path := "user://test_settings.cfg"
	var progress := Progress.new(path)
	check(progress.music_on and progress.sound_on, "music and sound are on by default")
	progress.set_music_on(false)
	progress.set_sound_on(false)
	var reloaded := Progress.new(path)
	reloaded.load_from_disk()
	check(not reloaded.music_on and not reloaded.sound_on, "muting music and sound survives closing the game")
	check(not reloaded.is_cleared(1), "saving settings does not mark levels as cleared")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_volumes_are_saved() -> void:
	var path := "user://test_volume.cfg"
	var progress := Progress.new(path)
	check(progress.music_volume == Progress.DEFAULT_VOLUME, "music starts at the default volume")
	progress.set_music_volume(3)
	progress.set_sound_volume(0)
	var reloaded := Progress.new(path)
	reloaded.load_from_disk()
	check(reloaded.music_volume == 3 and reloaded.sound_volume == 0 and not reloaded.sound_on,
			"volume bars survive closing the game (0 = off)")
	check(progress.shake == 10, "screen shake starts at full strength")
	progress.set_shake(0)
	var again := Progress.new(path)
	again.load_from_disk()
	check(again.shake == 0, "screen shake off survives closing the game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Every character the Glitch can show in its speech bubble must exist in the pixel font,
## or it is drawn as a blank.
func _test_boss_text_has_glyphs() -> void:
	# Read from the source: loading GlitchLayer here would need the Sfx autoload.
	var source := FileAccess.get_file_as_string("res://scripts/game/glitch_layer.gd")
	var quoted := RegEx.create_from_string("\"([^\"]*)\"")
	var text := ""
	var in_lines := false
	for line in source.split("\n"):
		if line.begins_with("const TAUNTS") or line.begins_with("const HURT_LINES") \
				or line.begins_with("const LOW_LINES") or line.begins_with("const NOISE_CHARS"):
			in_lines = true
		if in_lines:
			for m in quoted.search_all(line):
				text += m.get_string(1)
			if line.begins_with("]") or (line.begins_with("const") and line.ends_with("]")) \
					or line.begins_with("const NOISE_CHARS"):
				in_lines = false
	check(text.length() > 100, "boss speech lines found in glitch_layer.gd")
	var missing := ""
	for ch in text:
		if not PixelFont.GLYPHS.has(ch) and not missing.contains(ch):
			missing += ch
	check(missing.is_empty(), "boss speech only uses characters the pixel font has (missing: '%s')" % missing)


## The ending lands its pieces in order, one after the other, and Pip finishes walking after the last.
func _test_ending_timing() -> void:
	var ordered := true
	for n in range(1, Landscape.TILES):
		ordered = ordered and EndingScreen.land_time(n) > EndingScreen.land_time(n - 1)
	check(ordered, "ending pieces land one after another")
	check(EndingScreen.walk_end() > EndingScreen.land_time(Landscape.TILES - 1), "Pip finishes walking after the last piece lands")
	check(EndingScreen.walk_end() < 15.0, "the ending text appears within 15 seconds")


func tests() -> Dictionary:
	return {
		"ending_timing": _test_ending_timing,
		"progress_is_saved": _test_progress_is_saved,
		"trophies": _test_trophies,
		"sound_settings_are_saved": _test_sound_settings_are_saved,
		"volumes_are_saved": _test_volumes_are_saved,
		"boss_text_has_glyphs": _test_boss_text_has_glyphs,
	}
