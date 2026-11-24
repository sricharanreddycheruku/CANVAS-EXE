extends "res://tests/test_base.gd"
## Tests: levels.


func _test_loader_errors() -> void:
	var errors: Array[String] = []
	LevelLoader.parse("ink: 3\ntools: pencil, laser\n---\n...", errors)
	check(errors.size() >= 3, "loader reports a bad tool, a short grid and missing P/S")


func _test_all_levels_valid() -> void:
	var count := 0
	for i in range(1, 100):
		var path := "res://levels/%02d.txt" % i
		if not FileAccess.file_exists(path):
			break
		count += 1
		var errors: Array[String] = []
		var level := LevelLoader.load_file(path, errors)
		check(errors.is_empty(), "%s loads cleanly %s" % [path, str(errors)])
		check(level.hint.length() <= 60, "%s hint is one short line" % path)
	check(count == Progress.STORY, "there are 16 levels (found %d)" % count)


## Every level is played start to finish by the bot following its `bot:` lines, within its ink,
## and within its par so the gold floppy is reachable.
func _test_levels_beatable() -> void:
	for path in _level_paths():
		var errors: Array[String] = []
		var level := LevelLoader.load_file(path, errors)
		var name := path.get_file()
		if level.bot.is_empty():
			check(false, "%s has a bot solution" % name)
			continue
		_trace = OS.get_environment("BOT_TRACE") == name
		var result := _play(level)
		_trace = false
		check(result["won"], "%s is beatable with its solution %s" % [name, result["error"]])
		if level.par > 0:
			check(result["ink_used"] <= level.par, "%s: the solution earns gold (%d ink, par %d)" % [name, result["ink_used"], level.par])


## The idea each level teaches is really needed: the obvious shortcut fails.
func _test_tricks_required() -> void:
	_check_fails("01.txt", ["auto 6"], "hello: the gap needs a bridge")
	_check_fails("03.txt", ["auto 8"], "spring_over: the wall needs the spring")
	_check_fails("03.txt", ["pick 3 6", "pencil 10 13 green", "until 10 1", "auto 8"], "spring_over: the ledge gap needs a bridge")
	_check_fails("04.txt", ["line 6 11 10 11 black", "until 12 1", "line 14 11 18 11 black", "auto 6"],
			"undo_bridge can't be crossed without undo")
	_check_fails("05.txt", ["pick 16 3", "pencil 10 13 green", "pencil 18 13 green", "auto 10"],
			"hilltop: the wall in the way needs erasing")
	_check_fails("06.txt", ["pick 4 4", "fill 12 13 blue", "auto 10"], "make_a_splash: the second red strip needs covering")
	_check_fails("07.txt", ["pick 3 4", "fill 12 10 blue", "auto 10"], "leaky_bucket can't be filled without the plug")
	_check_fails("08.txt", ["line 12 12 17 12 black", "auto 6"], "bug_bridge: the bug eats the bridge unless squashed")
	_check_fails("10.txt", ["auto 6"], "cut_and_paste: the wall needs moving")
	_check_fails("10.txt", ["move 4 12 5 1 8 1", "auto 8"], "cut_and_paste: the bar has to move on to the second gap")
	_check_fails("11.txt", ["pick 19 4", "pencil 20 11 yellow", "auto 6"], "power_and_trapdoor: the trapdoor needs erasing")
	_check_fails("11.txt", ["erase 8 14", "auto 6"], "power_and_trapdoor: the door needs the wire")
	_check_fails("12.txt", ["pick 27 4", "pencil 19 12 yellow", "auto 10"], "move_the_pad: the spring has to move")
	_check_fails("13.txt", ["pick 16 4", "pencil 23 12 yellow", "pick 4 4", "fill 27 13 blue", "auto 14"],
			"relay: the gap needs the moved bar")
	_check_fails("13.txt", ["move 4 12 8 1 8 1", "pick 4 4", "fill 27 13 blue", "auto 14"],
			"relay: the door needs the mended wire")
	_check_fails("14.txt", ["auto 8"], "corruption: the pit needs a bridge before it spreads")
	_check_fails("14.txt", ["line 16 12 20 12 black", "auto 8"], "corruption: the hot strip needs covering")
	_check_fails("15.txt", ["pick 14 5", "pencil 14 2 yellow", "line 12 12 16 12 black", "wait 20", "auto 10"],
			"last_stand: unplugged corruption eats the wire and the bridge")
	_check_fails("15.txt", ["pick 27 5", "pencil 2 4 blue", "line 12 12 16 12 black", "auto 10"],
			"last_stand: the door needs the mended wire")
	_check_fails("16.txt", ["pick 29 2", "fill 13 6 red", "auto 8"],
			"glitch_exe can't be beaten by filling before the corruption grows")
	_check_fails("16.txt", ["pick 29 2", "line 19 15 24 15 black", "wait 4.5", "fill 13 6 red", "wait 9", "fill 14 6 red",
			"wait 3", "fill 15 6 red", "wait 1", "walk 1 4"], "glitch_exe can't be beaten by staying in the first pool")
	_check_fails("16.txt", ["pick 29 2", "wait 4.5", "fill 13 6 red", "until 15 1 j", "wait 0.5", "fill 14 6 red",
			"until 27 1 j", "wait 0.5", "fill 15 6 red", "wait 1", "walk 1 4"], "glitch_exe needs the bridge over the pit")


func _test_old_save_reset() -> void:
	var path := "user://test_old.cfg"
	var old := ConfigFile.new()
	old.set_value("progress", "cleared", [1, 2, 20])
	old.set_value("settings", "music_volume", 3)
	old.save(path)
	var progress := Progress.new(path)
	progress.load_from_disk()
	check(progress.cleared_count() == 0 and not progress.is_cleared(20), "a save from the old level list starts fresh")
	check(progress.music_volume == 3, "old settings are kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_level_text_round_trip() -> void:
	var all_same := true
	for path in _level_paths():
		var errors: Array[String] = []
		var a := LevelLoader.load_file(path, errors)
		var b := LevelLoader.parse(LevelLoader.to_text(a), errors)
		if not errors.is_empty() or a.cells != b.cells or a.spawn != b.spawn or a.goal != b.goal \
				or a.ink != b.ink or a.world != b.world or a.tools != b.tools or a.colors != b.colors:
			all_same = false
	check(all_same, "every level survives being written out by the editor and read back")


func _test_editor_tools() -> void:
	var model := CanvasModel.new()
	model.set_cell(Vector2i(3, 3), Mat.LOCKED)
	model.set_cell(Vector2i(4, 3), Mat.LOCKED)
	var player := Player.new()
	player.model = model
	player.spawn(Vector2i(10, 10))
	var brushes := LevelData.new()
	brushes.tools.assign(["pencil", "eraser", "picker", "fill"])
	brushes.colors.assign(ToolController.EDITOR_PALETTE)
	brushes.goal = Vector2i(-1, -1)
	var history := History.new(0)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(brushes, model, history, player)
	tools.free_edit = true
	tools.select_color(Mat.DOOR)
	tools._press(Vector2i(10, 10))
	tools._end_stroke()
	check(model.get_cell(Vector2i(10, 10)) == Mat.DOOR and history.ink == 0,
			"the editor paints doors for free, even where Pip stands")
	tools.select_tool("eraser")
	tools._press(Vector2i(3, 3))
	tools._end_stroke()
	check(model.get_cell(Vector2i(3, 3)) == Mat.PAPER, "the editor erases locked pixels")
	tools.select_tool("fill")
	tools.select_color(Mat.BLUE)
	tools._press(Vector2i(0, 0))
	check(model.get_cell(Vector2i(31, 17)) == Mat.BLUE and model.get_cell(Vector2i(4, 3)) == Mat.LOCKED,
			"the editor fill floods the paper and stops at other materials")
	tools.undo()
	check(model.get_cell(Vector2i(31, 17)) == Mat.PAPER, "editor edits can be undone")
	var placed := []
	tools.marker_placed.connect(func(kind: int, cell: Vector2i) -> void: placed.append([kind, cell]))
	tools.select_tool("pencil")
	tools.select_color(ToolController.MARK_DISK)
	tools._press(Vector2i(20, 5))
	check(placed == [[ToolController.MARK_DISK, Vector2i(20, 5)]] and model.get_cell(Vector2i(20, 5)) == Mat.PAPER,
			"the disk brush places the goal instead of painting")
	tools.free()
	player.free()


func tests() -> Dictionary:
	return {
		"loader_errors": _test_loader_errors,
		"all_levels_valid": _test_all_levels_valid,
		"levels_beatable": _test_levels_beatable,
		"tricks_required": _test_tricks_required,
		"old_save_reset": _test_old_save_reset,
		"level_text_round_trip": _test_level_text_round_trip,
		"editor_tools": _test_editor_tools,
	}
