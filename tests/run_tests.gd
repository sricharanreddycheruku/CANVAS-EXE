extends SceneTree
## Headless test suite. Run with:
##   godot --headless --path <project> --script res://tests/run_tests.gd
## Exits with code 1 if any check fails.

const DT := 1.0 / 60.0
## How many cells ahead the bot looks for a step to jump at. A spring pad is a one-cell step, and
## jumping only when touching it lands the bot past the pad, so it needs to jump a few cells early.
const BOT_LOOK_AHEAD := 3

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_test_region()
	_test_boss_text_has_glyphs()
	_test_line_cells()
	_test_paint_rules()
	_test_history_refunds_ink()
	_test_fill()
	_test_undo_blocked_by_player()
	_test_loader_errors()
	_test_all_levels_valid()
	_test_player_physics()
	_test_levels_beatable()
	_test_picker_switches_to_fill()
	_test_progress_is_saved()
	_test_trophies()
	_test_solution_overlay()
	_test_sound_settings_are_saved()
	_test_move_rules()
	_test_jump_on_spring_keeps_bounce()
	_test_pencil_toggle_and_redo()
	_test_volumes_are_saved()
	_test_undo_fuzz()
	_test_no_ink_farming()
	_test_stuck_stroke()
	_test_corruption()
	_test_power()
	_test_bugs()
	_test_tricks_required()
	_test_level_text_round_trip()
	_test_editor_tools()
	_test_sketches()
	_test_picture_tiles()
	_test_boss_phases()
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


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


func check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


func _box_model() -> CanvasModel:
	# A 4x3 paper room walled in black, with one locked pixel in the wall.
	var model := CanvasModel.new()
	for x in range(0, 6):
		model.set_cell(Vector2i(x, 0), Mat.BLACK)
		model.set_cell(Vector2i(x, 4), Mat.BLACK)
	for y in range(0, 5):
		model.set_cell(Vector2i(0, y), Mat.BLACK)
		model.set_cell(Vector2i(5, y), Mat.BLACK)
	model.set_cell(Vector2i(5, 2), Mat.LOCKED)
	return model


func _test_region() -> void:
	var model := _box_model()
	check(model.region_at(Vector2i(2, 2)).size() == 12, "enclosed paper room is 12 pixels")
	check(model.region_at(Vector2i(5, 2)).is_empty(), "locked pixels never form a region")
	check(model.region_at(Vector2i(-1, 0)).is_empty(), "out of bounds has no region")


func _test_line_cells() -> void:
	var line := EditOps.line_cells(Vector2i(0, 0), Vector2i(4, 2))
	check(line.size() == 5 and line[0] == Vector2i(0, 0) and line[-1] == Vector2i(4, 2),
			"line covers both ends with no gaps")


func _test_paint_rules() -> void:
	var model := _box_model()
	var nobody := Rect2(-100, -100, 1, 1)
	var goal := Vector2i(3, 3)
	check(EditOps.can_paint(model, Vector2i(2, 2), Mat.BLACK, goal, nobody), "paper can be painted")
	check(not EditOps.can_paint(model, Vector2i(5, 2), Mat.PAPER, goal, nobody), "locked can't be erased")
	check(not EditOps.can_paint(model, goal, Mat.BLACK, goal, nobody), "the goal cell is protected")
	check(not EditOps.can_paint(model, Vector2i(0, 0), Mat.BLACK, goal, nobody), "same colour is a no-op")
	var on_player := CanvasModel.cell_rect(Vector2i(2, 2)).grow(-2)
	check(not EditOps.can_paint(model, Vector2i(2, 2), Mat.BLACK, goal, on_player),
			"solid is never painted on the player")
	check(EditOps.can_paint(model, Vector2i(2, 2), Mat.BLUE, goal, on_player),
			"water may be painted on the player")


func _test_history_refunds_ink() -> void:
	var model := _box_model()
	var history := History.new(5)
	var cmd := EditCommand.new()
	for x in range(1, 4):
		cmd.add(Vector2i(x, 2), Mat.PAPER, Mat.BLACK)
	cmd.cost = 3
	cmd.apply(model)
	history.spend(cmd.cost)
	history.record(cmd)
	check(history.ink == 2, "drawing 3 pixels costs 3 ink")
	history.undo(model)
	check(history.ink == 5, "undo refunds the ink")
	check(model.get_cell(Vector2i(2, 2)) == Mat.PAPER, "undo restores the pixels")
	check(history.undo(model) == null, "undo with an empty stack does nothing")


func _test_fill() -> void:
	var model := _box_model()
	var nobody := Rect2(-100, -100, 1, 1)
	var cmd := EditOps.build_fill(model, Vector2i(2, 2), Mat.BLUE, Vector2i(-1, -1), nobody)
	check(cmd.size() == 12, "fill covers the whole room")
	check(cmd.cost == 3, "fill costs 1 ink per 4 pixels (12 -> 3)")
	check(EditOps.fill_cost(13) == 4, "fill cost rounds up")
	var with_goal := EditOps.build_fill(model, Vector2i(2, 2), Mat.BLUE, Vector2i(3, 3), nobody)
	check(with_goal.size() == 11, "fill skips the goal cell")
	var open := CanvasModel.new()
	var sky := EditOps.build_fill(open, Vector2i(0, 0), Mat.BLACK, Vector2i(-1, -1), nobody)
	check(sky.cost == 144, "filling an open canvas is very expensive (576 px -> 144 ink)")


func _test_undo_blocked_by_player() -> void:
	var cmd := EditCommand.new()
	cmd.add(Vector2i(2, 2), Mat.BLACK, Mat.PAPER)
	var player_there := CanvasModel.cell_rect(Vector2i(2, 2)).grow(-2)
	check(EditOps.revert_blocked(cmd, player_there), "undoing an erase under the player is blocked")
	check(not EditOps.revert_blocked(cmd, Rect2(-50, -50, 1, 1)), "undo is fine when the player is away")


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


func _run(player: Player, seconds: float) -> void:
	for i in int(seconds / DT):
		player.step(DT)
		player.jump_pressed = false


func _test_player_physics() -> void:
	var model := CanvasModel.new()
	for x in CanvasModel.W:
		model.set_cell(Vector2i(x, 10), Mat.BLACK)
	var player := Player.new()
	player.model = model
	player.spawn(Vector2i(5, 6))
	_run(player, 1.0)
	check(player.on_floor, "player lands on the floor")
	check(is_equal_approx(player.rect().end.y, 10 * CanvasModel.CELL), "player rests exactly on the floor")

	var floor_y := player.position.y
	var top := floor_y
	player.jump_pressed = true
	player.jump_held = true
	for i in 60:
		player.step(DT)
		player.jump_pressed = false
		top = minf(top, player.position.y)
	var height := floor_y - top
	check(height > 48.0 and height < 64.0, "full jump clears 3 pixels but not 4 (%.1f)" % height)
	player.jump_held = false

	model.set_cell(Vector2i(9, 9), Mat.BLACK)
	_run(player, 0.5)
	player.move_axis = 1.0
	_run(player, 1.5)
	player.move_axis = 0.0
	check(is_equal_approx(player.rect().end.x, 9 * CanvasModel.CELL), "a wall stops the player")

	model.set_cell(Vector2i(4, 10), Mat.GREEN)
	player.spawn(Vector2i(4, 8))
	var lowest := 1000.0
	for i in 40:
		player.step(DT)
		lowest = minf(lowest, player.position.y)
	check(lowest < 8 * CanvasModel.CELL - 64, "green springs bounce the player high")

	model.set_cell(Vector2i(2, 9), Mat.RED)
	player.spawn(Vector2i(4, 9))
	model.set_cell(Vector2i(4, 10), Mat.BLACK)
	player.move_axis = -1.0
	_run(player, 1.0)
	player.move_axis = 0.0
	check(not player.alive, "touching red pixels kills the player")

	var corner := CanvasModel.new()
	for x in CanvasModel.W:
		corner.set_cell(Vector2i(x, 10), Mat.BLACK)
	corner.set_cell(Vector2i(6, 7), Mat.BLACK)
	player.model = corner
	player.spawn(Vector2i(3, 9))
	_run(player, 0.5)
	player.position.x = 6 * CanvasModel.CELL - Player.SIZE.x + 2
	var start_x := player.position.x
	var peak := player.position.y
	player.jump_pressed = true
	player.jump_held = true
	for i in 40:
		player.step(DT)
		player.jump_pressed = false
		peak = minf(peak, player.position.y)
	player.jump_held = false
	var pool := CanvasModel.new()
	for x in CanvasModel.W:
		pool.set_cell(Vector2i(x, 10), Mat.BLACK)
		pool.set_cell(Vector2i(x, 9), Mat.BLUE)
	var splash := Player.new()
	splash.model = pool
	var splashes := [0]
	splash.splashed.connect(func(): splashes[0] += 1)
	splash.spawn(Vector2i(4, 9))
	_run(splash, 0.3)
	check(splashes[0] == 0 and splash.in_water, "spawning inside water is not a splash")
	splash.free()
	check(peak < 7 * CanvasModel.CELL and player.position.x < start_x,
		"a jump that clips a ceiling corner by 2 px slides past it (peak %.0f)" % peak)

	player.free()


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


## A level with no Pencil: after picking blue, the next click must fill, not pick red.
func _test_picker_switches_to_fill() -> void:
	var errors: Array[String] = []
	var text := "ink: 10\ntools: picker, fill\n---\n................................\n................................\n................................\n................................\n................................\n....B...R.......................\n................................\n................................\n................................\n................................\n..P.................S...........\n................................\n................................\n................................\n................................\n................................\n................................\n................................\n"
	var level := LevelLoader.parse(text, errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var player := Player.new()
	player.model = model
	player.spawn(level.spawn)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, History.new(level.ink), player)
	check(errors.is_empty() and tools.tool == "picker", "a fill level without colours starts on the Eyedropper")
	tools._pick(Vector2i(4, 5))
	check(tools.tool == "fill" and tools.color == Mat.BLUE, "picking blue switches to the Fill Bucket")
	tools.free()
	player.free()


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


## A jump pressed as Pip lands on a spring must not replace the bounce with a normal jump.
func _test_jump_on_spring_keeps_bounce() -> void:
	var model := CanvasModel.new()
	for x in CanvasModel.W:
		model.set_cell(Vector2i(x, 10), Mat.BLACK)
	model.set_cell(Vector2i(4, 9), Mat.GREEN)
	var player := Player.new()
	player.model = model
	player.spawn(Vector2i(4, 7))
	var standing_y := 9 * CanvasModel.CELL - Player.SIZE.y
	var highest := 1000.0
	for i in 90:
		player.jump_pressed = true
		player.jump_held = true
		player.step(DT)
		highest = minf(highest, player.position.y)
	var height := standing_y - highest
	check(height > 90.0, "a jump pressed on landing keeps the full spring bounce (%.0f px)" % height)
	player.free()


func _test_move_rules() -> void:
	var nobody := Rect2(-100, -100, 1, 1)
	var no_goal := Vector2i(-1, -1)

	var model := CanvasModel.new()
	model.set_cell(Vector2i(1, 1), Mat.BLACK)
	var cmd := EditOps.build_move(model, Rect2i(1, 1, 1, 1), Vector2i(3, 1), no_goal, nobody)
	check(not cmd.is_empty() and cmd.cost == EditOps.MOVE_COST, "moving a pixel costs %d ink" % EditOps.MOVE_COST)
	cmd.apply(model)
	check(model.get_cell(Vector2i(3, 1)) == Mat.BLACK and model.get_cell(Vector2i(1, 1)) == Mat.PAPER,
			"the pixel moves to its new cell")
	cmd.revert(model)
	check(model.get_cell(Vector2i(1, 1)) == Mat.BLACK and model.get_cell(Vector2i(3, 1)) == Mat.PAPER,
			"undoing a move puts everything back")

	# Paper inside the selection is transparent: it never wipes what it lands on.
	model = CanvasModel.new()
	model.set_cell(Vector2i(3, 5), Mat.BLACK)
	model.set_cell(Vector2i(7, 5), Mat.GREEN)
	cmd = EditOps.build_move(model, Rect2i(3, 5, 2, 1), Vector2i(6, 5), no_goal, nobody)
	cmd.apply(model)
	check(model.get_cell(Vector2i(6, 5)) == Mat.BLACK and model.get_cell(Vector2i(7, 5)) == Mat.GREEN,
			"paper in the selection does not wipe a pixel it lands on")

	# A selection may slide over its own pixels, and undo still restores every cell.
	model = CanvasModel.new()
	model.set_cell(Vector2i(1, 1), Mat.BLACK)
	model.set_cell(Vector2i(2, 1), Mat.BLACK)
	cmd = EditOps.build_move(model, Rect2i(1, 1, 2, 1), Vector2i(2, 1), no_goal, nobody)
	cmd.apply(model)
	check(model.get_cell(Vector2i(1, 1)) == Mat.PAPER and model.get_cell(Vector2i(2, 1)) == Mat.BLACK
			and model.get_cell(Vector2i(3, 1)) == Mat.BLACK, "a selection can move over its own pixels")
	cmd.revert(model)
	check(model.get_cell(Vector2i(1, 1)) == Mat.BLACK and model.get_cell(Vector2i(2, 1)) == Mat.BLACK
			and model.get_cell(Vector2i(3, 1)) == Mat.PAPER, "undo restores an overlapping move")

	# Rejected moves: locked pixels, the goal, leaving the canvas, landing on a locked cell,
	# and solid pixels landing on the player.
	model = CanvasModel.new()
	model.set_cell(Vector2i(2, 2), Mat.LOCKED)
	check(EditOps.build_move(model, Rect2i(2, 2, 1, 1), Vector2i(4, 2), no_goal, nobody).is_empty(),
			"locked pixels never move")

	model = CanvasModel.new()
	model.set_cell(Vector2i(8, 8), Mat.BLACK)
	check(EditOps.build_move(model, Rect2i(8, 8, 1, 1), Vector2i(9, 8), Vector2i(8, 8), nobody).is_empty(),
			"the goal cell never moves")

	model = CanvasModel.new()
	model.set_cell(Vector2i(0, 0), Mat.BLACK)
	check(EditOps.build_move(model, Rect2i(0, 0, 1, 1), Vector2i(-1, 0), no_goal, nobody).is_empty(),
			"pixels cannot leave the canvas")

	model = CanvasModel.new()
	model.set_cell(Vector2i(1, 1), Mat.BLACK)
	model.set_cell(Vector2i(4, 1), Mat.LOCKED)
	check(EditOps.build_move(model, Rect2i(1, 1, 1, 1), Vector2i(4, 1), no_goal, nobody).is_empty(),
			"pixels cannot land on a locked cell")

	var on_pip := Rect2(5 * CanvasModel.CELL + 2, 5 * CanvasModel.CELL + 2, 10, 14)
	model = CanvasModel.new()
	model.set_cell(Vector2i(1, 1), Mat.BLACK)
	check(EditOps.build_move(model, Rect2i(1, 1, 1, 1), Vector2i(5, 5), no_goal, on_pip).is_empty(),
			"solid pixels never land on the player")


func _bridge(x0: int, x1: int, y: int) -> Array:
	var edits := []
	for x in range(x0, x1 + 1):
		edits.append(["pencil", x, y, Mat.BLACK])
	return edits


func _apply_solution(model: CanvasModel, level: LevelData, edits: Array) -> int:
	var nobody := Rect2(-100, -100, 1, 1)
	var cost := 0
	for edit in edits:
		var cell := Vector2i(edit[1], edit[2])
		if edit[0] == "move":
			var rect := Rect2i(edit[1], edit[2], edit[3], edit[4])
			var moved := EditOps.build_move(model, rect, rect.position + Vector2i(edit[5], edit[6]), level.goal, nobody)
			moved.apply(model)
			cost += moved.cost
		elif edit[0] == "fill":
			var cmd := EditOps.build_fill(model, cell, edit[3], level.goal, nobody)
			cmd.apply(model)
			cost += cmd.cost
		elif EditOps.can_paint(model, cell, edit[3], level.goal, nobody):
			model.set_cell(cell, edit[3])
			cost += EditOps.PENCIL_COST
	return cost


func _bot_reaches_goal(model: CanvasModel, level: LevelData) -> bool:
	var bot := Player.new()
	bot.model = model
	bot.goal_cell = level.goal
	bot.spawn(level.spawn)
	bot.move_axis = 1.0
	bot.jump_held = true
	for i in int(20.0 / DT):
		var r := bot.rect()
		var ahead := floori((r.end.x + 3.0) / CanvasModel.CELL)
		var feet_row := floori((r.end.y + 1.0) / CanvasModel.CELL)
		var body_row := floori((r.end.y - 2.0) / CanvasModel.CELL)
		var edge := not model.is_solid_at(Vector2i(ahead, feet_row))
		var look := Vector2i(ahead + BOT_LOOK_AHEAD, body_row)
		var wall := model.in_bounds(look) and model.is_solid_at(look)
		bot.jump_pressed = (bot.on_floor and (edge or wall)) or (bot.in_water and i % 12 == 0)
		bot.step(DT)
		if bot.won or not bot.alive:
			break
	var won := bot.won
	bot.free()
	return won


## Clicking your own pixel again with the Pencil erases it and gives its ink back; undo and redo
## move through the edits.
func _test_pencil_toggle_and_redo() -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/02.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var player := Player.new()
	player.model = model
	player.spawn(level.spawn)
	var history := History.new(level.ink)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, history, player)
	var cell := Vector2i(12, 4)
	tools._press(cell)
	tools._end_stroke()
	check(model.get_cell(cell) == tools.color and history.ink == level.ink - 1, "a pencil click paints for 1 ink")
	tools._press(cell)
	tools._end_stroke()
	check(model.get_cell(cell) == Mat.PAPER and history.ink == level.ink,
			"clicking your own pixel again erases it and refunds the ink")
	tools.undo()
	check(model.get_cell(cell) != Mat.PAPER and history.ink == level.ink - 1, "undo brings the pixel back")
	tools.redo()
	check(model.get_cell(cell) == Mat.PAPER and history.ink == level.ink, "redo erases it again")
	tools.redo()
	check(history.ink == level.ink, "redo with nothing undone does nothing")
	tools.undo()
	tools.undo()
	check(history.ink == level.ink and model.get_cell(cell) == Mat.PAPER, "undoing everything restores the start")
	tools._press(Vector2i(13, 4))
	tools._end_stroke()
	check(not history.can_redo(), "a new edit clears the redo stack")
	tools.free()
	player.free()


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


## Random edits, undos and redos on every level never break the ink budget, and undoing
## everything always brings back the level as it started with full ink.
func _test_undo_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	var colors: Array[int] = [Mat.BLACK, Mat.RED, Mat.GREEN, Mat.BLUE]
	var all_tools: Array[String] = ["pencil", "eraser", "picker", "fill", "select"]
	for path in _level_paths():
		var errors: Array[String] = []
		var level := LevelLoader.load_file(path, errors)
		var model := CanvasModel.new()
		model.load_cells(level.cells)
		var start := model.cells_copy()
		var player := Player.new()
		player.model = model
		player.spawn(level.spawn)
		player.position = Vector2(-500, -500)
		var history := History.new(maxi(level.ink, 12))
		var tools := ToolController.new()
		tools.enabled = true
		tools.setup(level, model, history, player)
		tools.allowed_tools = all_tools
		tools.palette = colors.duplicate()
		var broken := ""
		for step in 400:
			var cell := Vector2i(rng.randi_range(0, CanvasModel.W - 1), rng.randi_range(0, CanvasModel.H - 1))
			tools.color = colors[rng.randi_range(0, colors.size() - 1)]
			match rng.randi_range(0, 5):
				0, 1:
					tools.tool = "pencil" if rng.randf() < 0.6 else "eraser"
					tools._press(cell)
					for i in rng.randi_range(0, 4):
						tools._paint(Vector2i(clampi(cell.x + i, 0, CanvasModel.W - 1), cell.y))
					tools._end_stroke()
				2:
					tools.tool = "fill"
					tools._fill(cell)
				3:
					tools.tool = "select"
					tools._clear_selection()
					tools._select_press(cell)
					tools._marquee_to = tools._clamped(cell + Vector2i(rng.randi_range(0, 4), rng.randi_range(0, 3)))
					tools._finish_marquee()
					if tools._has_selection:
						tools._place_selection(Vector2i(rng.randi_range(0, CanvasModel.W - 1), rng.randi_range(0, CanvasModel.H - 1)))
				4:
					tools.undo()
				5:
					tools.redo()
			if history.ink < 0 or history.ink > history.max_ink:
				broken = "ink %d of %d after step %d" % [history.ink, history.max_ink, step]
				break
		var guard := 0
		while history.can_undo() and guard < 2000:
			tools.undo()
			guard += 1
		var name := path.get_file()
		check(broken == "", "%s: random edits keep ink within the budget (%s)" % [name, broken])
		check(not history.can_undo(), "%s: every edit can be undone" % name)
		check(model.cells_copy() == start, "%s: undoing everything restores the level" % name)
		check(history.ink == history.max_ink, "%s: undoing everything refunds all ink (%d of %d)" % [name, history.ink, history.max_ink])
		tools.free()
		player.free()


func _level_paths() -> Array[String]:
	var paths: Array[String] = []
	for f in DirAccess.get_files_at("res://levels"):
		if f.ends_with(".txt"):
			paths.append("res://levels/" + f)
	paths.sort()
	return paths


## Erasing pixels the Fill Bucket made never pays back more ink than the fill cost.
func _test_no_ink_farming() -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/02.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var player := Player.new()
	player.model = model
	player.spawn(level.spawn)
	player.position = Vector2(-500, -500)
	var history := History.new(10)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, history, player)
	tools.allowed_tools = ["pencil", "eraser", "fill"] as Array[String]
	tools.palette = [Mat.BLACK] as Array[int]
	tools.color = Mat.BLACK
	# Wall in a 2x4 pocket of paper at the top-left corner, then fill it (8 px = 2 ink).
	var pocket: Array[Vector2i] = []
	for y in 4:
		for x in 2:
			pocket.append(Vector2i(x, y))
	for y in 5:
		model.set_cell(Vector2i(2, y), Mat.LOCKED)
	for x in 2:
		model.set_cell(Vector2i(x, 4), Mat.LOCKED)
	tools.tool = "fill"
	tools._fill(Vector2i(0, 0))
	check(history.ink == 8, "filling 8 px costs 2 ink")
	tools.tool = "eraser"
	for c in pocket:
		tools._press(c)
		tools._end_stroke()
	check(history.ink <= 10, "erasing filled pixels never gives more ink than the fill cost (ink %d of 10)" % history.ink)
	tools.free()
	player.free()


## A stroke whose mouse release never reached the canvas (released over the menu bar, outside the
## window, or while a dialog opened) still ends, so Z undoes it instead of doing nothing.
func _test_stuck_stroke() -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/02.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var player := Player.new()
	player.model = model
	player.spawn(level.spawn)
	var history := History.new(level.ink)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, history, player)
	tools._press(Vector2i(12, 4))
	tools.undo()
	check(model.get_cell(Vector2i(12, 4)) == Mat.PAPER and history.ink == level.ink,
			"Z during an unfinished stroke ends it and undoes it")
	tools._press(Vector2i(12, 4))
	tools._process(0.0)
	check(not tools.is_stroking() and history.can_undo(), "a stroke ends when the mouse button is no longer held")
	tools.undo()
	tools._press(Vector2i(12, 4))
	tools.cancel()
	check(history.can_undo(), "opening a menu mid-stroke keeps the stroke undoable")
	tools.undo()
	check(model.get_cell(Vector2i(12, 4)) == Mat.PAPER and history.ink == level.ink, "and undoing it refunds its ink")
	tools.free()
	player.free()


## Corruption eats paper, ink, springs and hot pixels, but water, locked pixels and the goal stop
## it; hot red burns the core; undo leaves pixels the Glitch changed alone.
func _test_corruption() -> void:
	var model := CanvasModel.new()
	model.set_cell(Vector2i(5, 5), Mat.GLITCH)
	model.set_cell(Vector2i(6, 5), Mat.BLACK)
	model.set_cell(Vector2i(4, 5), Mat.BLUE)
	model.set_cell(Vector2i(5, 4), Mat.LOCKED)
	var eaten := Corruption.spread(model, Vector2i(5, 6))
	check(eaten.size() == 1 and model.get_cell(Vector2i(6, 5)) == Mat.GLITCH, "corruption eats ink next to it")
	check(model.get_cell(Vector2i(4, 5)) == Mat.BLUE and model.get_cell(Vector2i(5, 4)) == Mat.LOCKED,
			"water and locked pixels stop corruption")
	check(model.get_cell(Vector2i(5, 6)) == Mat.PAPER, "corruption never eats the goal")
	check(Mat.is_hazard(Mat.GLITCH) and not Mat.is_solid(Mat.GLITCH), "corruption is deadly and not solid")

	var boss := CanvasModel.new()
	for x in range(10, 13):
		boss.set_cell(Vector2i(x, 8), Mat.CORE)
	var glitch := Corruption.new(1.0, Corruption.count_core(boss))
	check(glitch.tick(boss, 0.5, Vector2i(-1, -1)).is_empty(), "no spread before the interval")
	check(not glitch.tick(boss, 0.6, Vector2i(-1, -1)).is_empty(), "the core spreads corruption on its timer")
	check(not Mat.is_editable(Mat.CORE), "tools can't change the core")
	boss.set_cell(Vector2i(9, 8), Mat.RED)
	var burnt := Corruption.burn(boss)
	check(burnt.size() == 1 and boss.get_cell(Vector2i(10, 8)) == Mat.PAPER, "hot red burns the core pixel it touches")
	check(glitch.interval(boss) < 1.0, "the Glitch spreads faster as its core shrinks")

	var cmd := EditCommand.new()
	cmd.add(Vector2i(1, 1), Mat.PAPER, Mat.BLACK)
	cmd.add(Vector2i(2, 1), Mat.PAPER, Mat.BLACK)
	cmd.apply(model)
	model.set_cell(Vector2i(2, 1), Mat.GLITCH)
	cmd.revert(model)
	check(model.get_cell(Vector2i(1, 1)) == Mat.PAPER and model.get_cell(Vector2i(2, 1)) == Mat.GLITCH,
			"undo leaves pixels the Glitch has eaten since")
	check(EditOps.stroke_cost(Mat.GLITCH, Mat.PAPER, Mat.PAPER, 0) == 1, "erasing corruption costs 1 ink")


## Power flows from a battery through wire into doors, which open; cutting the wire closes them,
## but never on top of Pip.
func _test_power() -> void:
	var model := CanvasModel.new()
	model.set_cell(Vector2i(2, 5), Mat.BATTERY)
	for x in range(3, 6):
		model.set_cell(Vector2i(x, 5), Mat.YELLOW)
	model.set_cell(Vector2i(7, 5), Mat.DOOR)
	model.set_cell(Vector2i(7, 4), Mat.DOOR)
	var away := Rect2(-100, -100, 1, 1)
	Power.update(model, away)
	check(model.is_solid_at(Vector2i(7, 5)), "a door with a gap in its wire stays shut")
	model.set_cell(Vector2i(6, 5), Mat.YELLOW)
	check(Power.update(model, away) > 0, "closing the gap powers the door")
	check(not model.is_solid_at(Vector2i(7, 5)) and not model.is_solid_at(Vector2i(7, 4)),
			"the whole door opens, through its own pixels")
	model.set_cell(Vector2i(4, 5), Mat.PAPER)
	var on_door := CanvasModel.cell_rect(Vector2i(7, 4)).grow(-2)
	Power.update(model, on_door)
	check(not model.is_solid_at(Vector2i(7, 4)), "a door never closes on Pip")
	check(model.is_solid_at(Vector2i(7, 5)), "the rest of the door closes when the wire is cut")
	check(Corruption.can_eat(Mat.YELLOW), "corruption eats wire")


## Bugs walk, turn at walls and ledges, and eat the ink you drew from under themselves.
func _test_bugs() -> void:
	var model := CanvasModel.new()
	for x in range(0, 10):
		model.set_cell(Vector2i(x, 10), Mat.BLACK)
	model.set_cell(Vector2i(6, 9), Mat.BLACK)
	var original := model.cells_copy()
	var bugs := Bugs.new()
	bugs.add(Vector2i(4, 9), 1)
	var result := {"eaten": [] as Array[Vector2i], "died": [] as Array[Vector2i]}
	bugs.step(model, original, result)
	check(bugs.cells[0] == Vector2i(5, 9), "a bug walks along the ground")
	bugs.step(model, original, result)
	check(bugs.cells[0] == Vector2i(5, 9) and bugs.dirs[0] == -1, "a bug turns at a wall")
	# A bridge you drew over a gap: the bug walks onto it and eats through.
	model.set_cell(Vector2i(10, 10), Mat.BLACK)
	model.set_cell(Vector2i(6, 9), Mat.PAPER)
	original[9 * CanvasModel.W + 6] = Mat.PAPER
	bugs.dirs[0] = 1
	for i in 6:
		bugs.step(model, original, result)
	check(model.get_cell(Vector2i(10, 10)) == Mat.PAPER, "a bug eats the pixel you drew under it")
	check(model.get_cell(Vector2i(9, 10)) == Mat.BLACK, "but never the level's own ink")
	var wet := Bugs.new()
	model.set_cell(Vector2i(2, 9), Mat.BLUE)
	wet.add(Vector2i(1, 9), 1)
	wet.step(model, original, result)
	check(wet.count() == 0, "bugs drown in water")


## Plays a level the way a person would: the bot follows the level's `bot:` lines, using the real
## ToolController (so palette, tools, ink and undo rules all apply) and the real LevelRules (power,
## bugs, the Glitch) every frame. Steps:
##   pencil X Y COLOUR / erase X Y / line X0 Y0 X1 Y1 COLOUR (one stroke) / fill X Y COLOUR /
##   pick X Y / move X Y W H DX DY / undo / squash [X Y] (the first bug if no cell)   (edits, instant)
##   auto S / autol S      run right (left) for S seconds, jumping at edges and walls, swimming
##   walk DIR S / jump DIR S / wait S     hold a direction (-1, 0, 1), with a full jump at the start
##   until X DIR [jump]    walk (and keep jumping) until Pip's centre passes column X
## Returns {"won", "ink_used", "error"}.
## Set BOT_TRACE=<level file, e.g. 06.txt> (with WSLENV=BOT_TRACE from WSL) to print the bot's path.
var _trace := false


func _play(level: LevelData) -> Dictionary:
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var bot := Player.new()
	bot.model = model
	bot.goal_cell = level.goal
	bot.spawn(level.spawn)
	var rules := LevelRules.new(level, model)
	var history := History.new(level.ink)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, history, bot)
	tools.bugs = rules.bugs
	var out := {"won": false, "ink_used": 0, "error": ""}
	var errors_seen: Array[String] = []
	tools.message.connect(func(text: String, is_error: bool) -> void:
		if is_error or text.begins_with("Not ") or text.begins_with("Can't") or text.begins_with("Nothing") \
				or text.begins_with("Locked") or text.begins_with("That tool") or text.begins_with("Pick a"):
			errors_seen.append(text))
	tools.ink_short.connect(func(needed: int, have: int, _f: bool) -> void:
		errors_seen.append("ink short: need %d, have %d" % [needed, have]))
	for line in level.bot:
		var a := line.split(" ", false)
		var cmd := a[0]
		var n := func(i: int) -> int: return a[i].to_int()
		match cmd:
			"pencil", "line":
				var to := Vector2i(n.call(1), n.call(2)) if cmd == "pencil" else Vector2i(n.call(3), n.call(4))
				var m := Mat.from_name(a[a.size() - 1])
				_use_tool(tools, "pencil", m, errors_seen)
				tools._press(Vector2i(n.call(1), n.call(2)))
				for c in EditOps.line_cells(Vector2i(n.call(1), n.call(2)), to):
					if tools._stroke != null:
						tools._paint(c)
				tools.finish_drag()
			"erase":
				_use_tool(tools, "eraser", -1, errors_seen)
				tools._press(Vector2i(n.call(1), n.call(2)))
				tools.finish_drag()
			"squash":
				_use_tool(tools, "eraser", -1, errors_seen)
				var at := Vector2i(n.call(1), n.call(2)) if a.size() > 2 else (rules.bugs.cells[0] if rules.bugs != null and rules.bugs.count() > 0 else Vector2i(-1, -1))
				if not tools._squash(at):
					errors_seen.append("no bug at " + line)
			"fill":
				_use_tool(tools, "fill", Mat.from_name(a[3]), errors_seen)
				tools._fill(Vector2i(n.call(1), n.call(2)))
			"pick":
				if not tools.allowed_tools.has("picker"):
					errors_seen.append("no Eyedropper in this level")
				tools._pick(Vector2i(n.call(1), n.call(2)))
			"move":
				_use_tool(tools, "select", -1, errors_seen)
				tools._clear_selection()
				tools._select_press(Vector2i(n.call(1), n.call(2)))
				tools._marquee_to = Vector2i(n.call(1) + n.call(3) - 1, n.call(2) + n.call(4) - 1)
				tools._finish_marquee()
				tools._place_selection(Vector2i(n.call(1) + n.call(5), n.call(2) + n.call(6)))
				tools._clear_selection()
			"undo":
				tools.undo()
			_:
				_drive(bot, model, rules, a)
		if not errors_seen.is_empty():
			out["error"] = "%s -> %s" % [line, errors_seen[0]]
			break
		if bot.won or not bot.alive:
			break
	out["won"] = bot.won
	out["ink_used"] = history.max_ink - history.ink
	if not bot.alive and out["error"] == "":
		out["error"] = "Pip died at %s" % str(Vector2i(bot.center() / CanvasModel.CELL))
	elif not bot.won and out["error"] == "":
		out["error"] = "Pip stopped at %s" % str(Vector2i(bot.center() / CanvasModel.CELL))
	tools.free()
	bot.free()
	return out


func _use_tool(tools: ToolController, tool: String, color: int, errors_seen: Array[String]) -> void:
	if not tools.allowed_tools.has(tool):
		errors_seen.append("tool not in this level: " + tool)
	tools.tool = tool
	if color >= 0:
		if not tools.palette.has(color):
			errors_seen.append("colour not in the palette: " + Mat.label(color))
		tools.color = color


## Movement steps for _play: advances the bot and the level's moving parts frame by frame.
func _drive(bot: Player, model: CanvasModel, rules: LevelRules, a: PackedStringArray) -> void:
	var cmd := a[0]
	var dir := 1.0
	var seconds := 30.0
	var until_x := -1
	var keep_jumping := false
	match cmd:
		"auto":
			seconds = a[1].to_float()
		"autol":
			dir = -1.0
			seconds = a[1].to_float()
		"walk", "jump":
			dir = a[1].to_float()
			seconds = a[2].to_float()
		"wait":
			dir = 0.0
			seconds = a[1].to_float()
		"until":
			until_x = a[1].to_int()
			dir = a[2].to_float()
			keep_jumping = a.size() > 3
	var auto := cmd == "auto" or cmd == "autol"
	bot.move_axis = dir
	bot.jump_held = cmd == "jump" or auto or keep_jumping
	for i in int(seconds / DT):
		if auto:
			var r := bot.rect()
			var front := r.end.x + 3.0 if dir > 0 else r.position.x - 3.0
			var ahead := floori(front / CanvasModel.CELL)
			var feet_row := floori((r.end.y + 1.0) / CanvasModel.CELL)
			var body_row := floori((r.end.y - 2.0) / CanvasModel.CELL)
			var edge := not model.is_solid_at(Vector2i(ahead, feet_row))
			var look := Vector2i(ahead + int(dir) * BOT_LOOK_AHEAD, body_row)
			var wall := (model.in_bounds(look) and model.is_solid_at(look)) or model.is_solid_at(Vector2i(ahead, body_row))
			bot.jump_pressed = (bot.on_floor and (edge or wall)) or (bot.in_water and i % 12 == 0)
		else:
			bot.jump_pressed = (cmd == "jump" and i == 0) or (keep_jumping and (bot.on_floor or bot.in_water) and i % 6 == 0)
		bot.goal_open = rules.goal_open
		bot.step(DT)
		if _trace and i % 6 == 0:
			print("  %s t=%.2f pos=%s vel=%s floor=%s" % [cmd, i * DT, str((bot.center() / CanvasModel.CELL).snapped(Vector2(0.1, 0.1))), str(bot.velocity.round()) if "velocity" in bot else "", bot.on_floor])
		var events := rules.step(model, bot.rect(), DT)
		if events["bitten"]:
			bot.kill()
		if bot.won or not bot.alive:
			break
		if until_x >= 0 and ((dir > 0 and bot.center().x >= (until_x + 0.5) * CanvasModel.CELL) \
				or (dir < 0 and bot.center().x <= (until_x + 0.5) * CanvasModel.CELL)):
			break
	bot.jump_pressed = false
	bot.move_axis = 0.0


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


func _check_fails(file: String, lines: Array[String], what: String) -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/" + file, errors)
	level.bot = lines
	check(not _play(level)["won"], what)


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


func _test_boss_phases() -> void:
	check(LevelRules.phase_for(30, 30) == 1 and LevelRules.phase_for(20, 30) == 2 \
			and LevelRules.phase_for(10, 30) == 3, "boss phases change at 2/3 and 1/3 of the core")
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/21.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var rules := LevelRules.new(level, model)
	# Burn the outer ring of the core by hand: phase 2 starts and the core begins to spit.
	var ring: Array[Vector2i] = []
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			if model.get_cell(c) == Mat.CORE and (model.get_cell(c + Vector2i.LEFT) != Mat.CORE \
					or model.get_cell(c + Vector2i.RIGHT) != Mat.CORE or model.get_cell(c + Vector2i.UP) != Mat.CORE \
					or model.get_cell(c + Vector2i.DOWN) != Mat.CORE):
				ring.append(c)
	for c in ring:
		model.set_cell(c, Mat.PAPER)
	var dry := Rect2(Vector2(10, 12) * CanvasModel.CELL, Vector2(12, 14))
	var wet := Rect2(Vector2(2, 14) * CanvasModel.CELL, Vector2(12, 14))
	var phase := 0
	var landed := false
	var splashed := false
	for i in 420:
		var events := rules.step(model, dry if i < 200 else wet, 1.0 / 60.0)
		phase = maxi(phase, events["phase"])
		landed = landed or not (events["landed"] as Array).is_empty()
		splashed = splashed or not (events["splashed"] as Array).is_empty()
	check(phase == 2, "burning the outer layer starts boss phase 2")
	check(landed, "boss spit lands as corruption on dry ground")
	check(splashed, "boss spit splashes off water")
