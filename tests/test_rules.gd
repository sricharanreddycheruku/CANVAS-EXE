extends "res://tests/test_base.gd"
## Tests: rules.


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


## The boss poisons the pool Pip hides in on phase 2: it flashes, then drains. Other pools stay.
func _test_boss_poison() -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/21.txt", errors)
	var model := CanvasModel.new()
	model.load_cells(level.cells)
	var rules := LevelRules.new(level, model)
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			if model.get_cell(c) == Mat.CORE and (model.get_cell(c + Vector2i.LEFT) != Mat.CORE \
					or model.get_cell(c + Vector2i.RIGHT) != Mat.CORE or model.get_cell(c + Vector2i.UP) != Mat.CORE \
					or model.get_cell(c + Vector2i.DOWN) != Mat.CORE):
				model.set_cell(c, Mat.PAPER)
	var wet := Rect2(Vector2(2, 14) * CanvasModel.CELL, Vector2(12, 14))
	rules.step(model, wet, 1.0 / 60.0)
	check(rules.poisons.size() == 1 and (rules.poisons[0]["cells"] as Array).size() == 12,
			"the pool Pip hides in when the boss changes phase is marked as poisoned")
	check(model.get_cell(Vector2i(2, 14)) == Mat.BLUE, "a poisoned pool still holds water during the warning")
	var drained := 0
	for i in int((LevelRules.POISON_DELAY + 0.5) * 60.0):
		drained += (rules.step(model, wet, 1.0 / 60.0)["drained"] as Array).size()
	check(drained == 12 and model.get_cell(Vector2i(2, 14)) == Mat.PAPER, "the poisoned pool drains after the warning")
	check(model.get_cell(Vector2i(14, 14)) == Mat.BLUE, "the other pools keep their water")


func tests() -> Dictionary:
	return {
		"corruption": _test_corruption,
		"power": _test_power,
		"bugs": _test_bugs,
		"boss_phases": _test_boss_phases,
		"boss_poison": _test_boss_poison,
	}
