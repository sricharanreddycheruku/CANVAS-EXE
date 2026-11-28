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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_deaths_are_counted() -> void:
	var path := "user://test_deaths.cfg"
	var progress := Progress.new(path)
	progress.add_death()
	progress.add_death()
	progress.record_save(1, true, 12.5)
	progress.record_save(2, false, 30.0)
	var reloaded := Progress.new(path)
	reloaded.load_from_disk()
	check(reloaded.deaths == 2, "the death count survives closing the game")
	check(reloaded.gold_levels() == [1] and reloaded.cleared_levels() == [1, 2], "gold and saved level lists")
	check(is_equal_approx(reloaded.total_best_time(), 42.5), "best times add up")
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
	check(progress.shake == 4, "screen shake starts low")
	progress.set_shake(0)
	var again := Progress.new(path)
	again.load_from_disk()
	check(again.shake == 0, "screen shake off survives closing the game")
	# A save from before the settings version still holds shake 10: it moves to 4 once.
	var old := ConfigFile.new()
	old.set_value("settings", "shake", 10)
	old.save(path)
	var migrated := Progress.new(path)
	migrated.load_from_disk()
	check(migrated.shake == 4, "an old save's full shake drops to the new default")
	migrated.set_shake(7)
	var kept := Progress.new(path)
	kept.load_from_disk()
	check(kept.shake == 7, "a shake chosen after the migration is kept")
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


## Pausing in the short window after Pip dies must not leave Pip dead after Resume.
func _test_pause_after_death() -> void:
	# The autoloads are not in the tree in this runner, so keep the music off and build the scene by hand.
	Music.set_on(false)
	var game = load("res://scripts/game/game.gd").new()
	game._find_levels()
	game._build_scene()
	game.load_level(2)
	game.player.alive = false
	game.menu.open_pause()
	game._restart_after_death(game._death_token)
	check(not game.player.alive, "the respawn waits while paused")
	game._resume_play()
	check(game.player.alive and game.state == game.State.PLAY and game.tools.enabled,
			"resuming after pausing mid-death brings Pip back")
	game.free()


## Standing still for a long while shows the level's hint under the canvas.
func _test_idle_hint() -> void:
	Music.set_on(false)
	var game = load("res://scripts/game/game.gd").new()
	game._find_levels()
	game._build_scene()
	InputSetup.register()
	game.load_level(1)
	check(game.frame._message.is_empty(), "no hint when a level starts")
	for i in int(game.HINT_IDLE / 0.05) + 2:
		game._physics_process(0.05)
	check(game.frame._message == game.level.hint, "the hint appears after the player idles")
	game.free()


func tests() -> Dictionary:
	return {
		"progress_is_saved": _test_progress_is_saved,
		"deaths_are_counted": _test_deaths_are_counted,
		"sound_settings_are_saved": _test_sound_settings_are_saved,
		"volumes_are_saved": _test_volumes_are_saved,
		"boss_text_has_glyphs": _test_boss_text_has_glyphs,
		"pause_after_death": _test_pause_after_death,
		"idle_hint": _test_idle_hint,
		"world_ground_colours": _test_every_world_has_ground_colours,
	}


func _test_every_world_has_ground_colours() -> void:
	for w in range(1, 5):
		check(CanvasView.TERRAIN[w].size() >= 5, "world %d ground has the five colours the drawing reads" % w)
