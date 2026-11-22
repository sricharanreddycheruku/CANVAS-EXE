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
		check(level.hint.length() <= 82, "%s hint fits the status bar" % path)
		check(not level.intro.is_empty(), "%s has a how-to intro" % path)
	check(count >= 15, "there are at least 15 levels (found %d)" % count)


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
		if name == "21.txt":
			check(level.cells[level.spawn.y * CanvasModel.W + level.spawn.x] == Mat.BLUE, "21.txt: the spawn in the pool is water")
		if level.par > 0:
			check(result["ink_used"] <= level.par, "%s: the solution earns gold (%d ink, par %d)" % [name, result["ink_used"], level.par])


## The idea each level teaches is really needed: the obvious shortcut fails.
func _test_tricks_required() -> void:
	_check_fails("04.txt", ["line 6 11 10 11 black", "until 12 1", "line 14 11 18 11 black", "auto 6"],
			"undo_bridge can't be crossed without undo")
	_check_fails("09.txt", ["pick 3 4", "fill 12 10 blue", "auto 10"], "leaky_bucket can't be filled without the plug")
	_check_fails("17.txt", ["pick 18 4", "pencil 20 3 yellow", "auto 6"],
			"circuit_breaker: powering both doors before crossing drops you into the heat")
	_check_fails("20.txt", ["pick 27 5", "wait 12", "pick 5 2", "pencil 14 2 yellow", "auto 8"],
			"power_cut: without the water plug the corruption cuts the wire")
	_check_fails("21.txt", ["pick 29 2", "fill 13 6 red", "auto 8"],
			"glitch_exe can't be beaten by filling before the corruption grows")
	_check_fails("21.txt", ["pick 29 2", "line 19 15 24 15 black", "wait 4.5", "fill 13 6 red", "wait 9", "fill 14 6 red",
			"wait 3", "fill 15 6 red", "wait 1", "walk 1 4"], "glitch_exe can't be beaten by staying in the first pool")
	_check_fails("21.txt", ["pick 29 2", "wait 4.5", "fill 13 6 red", "until 15 1 j", "wait 0.5", "fill 14 6 red",
			"until 27 1 j", "wait 0.5", "fill 15 6 red", "wait 1", "walk 1 4"], "glitch_exe needs the bridge over the pit")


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


func _test_solution_overlay() -> void:
	var overlay = load("res://scripts/fx/solution_overlay.gd").new()
	var ok := true
	for path in _level_paths():
		var errors: Array[String] = []
		var level := LevelLoader.load_file(path, errors)
		overlay.setup(level.bot)
		if not overlay.has_solution():
			ok = false
		for step in overlay.steps:
			for c in step.cells:
				if not Rect2i(0, 0, CanvasModel.W, CanvasModel.H).has_point(c):
					ok = false
	check(ok, "every level has a solution to show, all on the canvas")
	overlay.free()


## Every level gets a pencil sketch, and no doodle pixel lands on a level pixel or next to Pip's start
## or the save disk, so the sketch never hides anything you need to read.
func _test_sketches() -> void:
	var clean := true
	var drawn := true
	for path in _level_paths():
		var errors: Array[String] = []
		var level := LevelLoader.load_file(path, errors)
		var img := Sketches.make(level.cells, level.world, hash(level.file_name), [level.spawn, level.goal])
		if img == null:
			drawn = false
			continue
		var used := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a == 0.0:
					continue
				used += 1
				var c := Vector2i(x, y) / CanvasModel.CELL
				var near := (c - level.spawn).abs()
				var near_goal := (c - level.goal).abs()
				if level.cells[c.y * CanvasModel.W + c.x] != Mat.PAPER \
						or (near.x <= 1 and near.y <= 1) or (near_goal.x <= 1 and near_goal.y <= 1):
					clean = false
		drawn = drawn and used > 0
	check(drawn, "every level has a pencil sketch")
	check(clean, "sketches stay on open paper, clear of Pip and the save disk")
	check(Sketches.make(PackedByteArray(), 0, 1, []) == null, "menus have no sketch")


func _test_picture_tiles() -> void:
	var seen := {}
	var area := 0
	for i in range(1, Landscape.TILES + 1):
		seen[Landscape.tile_for_level(i)] = true
	for t in Landscape.TILES:
		area += Landscape.tile_rect(t).get_area()
	check(seen.size() == Landscape.TILES, "each level restores its own picture tile")
	check(area == Landscape.W * Landscape.H, "picture tiles cover the whole picture")


func tests() -> Dictionary:
	return {
		"loader_errors": _test_loader_errors,
		"all_levels_valid": _test_all_levels_valid,
		"levels_beatable": _test_levels_beatable,
		"tricks_required": _test_tricks_required,
		"level_text_round_trip": _test_level_text_round_trip,
		"editor_tools": _test_editor_tools,
		"solution_overlay": _test_solution_overlay,
		"sketches": _test_sketches,
		"picture_tiles": _test_picture_tiles,
	}
