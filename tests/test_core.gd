extends "res://tests/test_base.gd"
## Tests: core.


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


## Pressing inside the selection grabs it where it was touched, so it does not jump to the mouse.
func _test_select_grab() -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/10.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var player := Player.new()
	player.model = model
	player.spawn(level.spawn)
	var history := History.new(level.ink)
	var tools := ToolController.new()
	tools.enabled = true
	tools.setup(level, model, history, player)
	tools._select_press(Vector2i(4, 12))
	tools._marquee_to = Vector2i(8, 12)
	tools._finish_marquee()
	tools._select_press(Vector2i(6, 12))
	check(tools._grabbing, "pressing inside the selection grabs it")
	tools._hover = Vector2i(10, 12)
	tools._drop_grab()
	check(model.get_cell(Vector2i(8, 12)) == Mat.BLACK and model.get_cell(Vector2i(12, 12)) == Mat.BLACK
			and model.get_cell(Vector2i(4, 12)) == Mat.PAPER and not tools._grabbing,
			"the bar lands 4 cells over, keeping the grab offset")
	tools.free()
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


func tests() -> Dictionary:
	return {
		"region": _test_region,
		"line_cells": _test_line_cells,
		"paint_rules": _test_paint_rules,
		"history_refunds_ink": _test_history_refunds_ink,
		"fill": _test_fill,
		"undo_blocked_by_player": _test_undo_blocked_by_player,
		"pencil_toggle_and_redo": _test_pencil_toggle_and_redo,
		"undo_fuzz": _test_undo_fuzz,
		"no_ink_farming": _test_no_ink_farming,
		"stuck_stroke": _test_stuck_stroke,
		"move_rules": _test_move_rules,
		"select_grab": _test_select_grab,
		"picker_switches_to_fill": _test_picker_switches_to_fill,
	}
