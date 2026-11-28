extends "res://tests/test_base.gd"
## Tests: player.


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


func tests() -> Dictionary:
	return {
		"player_physics": _test_player_physics,
		"jump_on_spring_keeps_bounce": _test_jump_on_spring_keeps_bounce,
		"death_cause": _test_death_cause,
	}


func _test_death_cause() -> void:
	var model := CanvasModel.new()
	for x in CanvasModel.W:
		model.set_cell(Vector2i(x, 10), Mat.BLACK)
	model.set_cell(Vector2i(8, 10), Mat.RED)
	var player := Player.new()
	player.model = model
	player.spawn(Vector2i(8, 9))
	_run(player, 0.5)
	check(not player.alive and player.death_cause == "HOT", "red kills with the cause HOT")
	var hole := CanvasModel.new()
	var faller := Player.new()
	faller.model = hole
	faller.spawn(Vector2i(8, 9))
	_run(faller, 3.0)
	check(not faller.alive and faller.death_cause == "FELL", "falling off the bottom is FELL")
	var biter := Player.new()
	biter.model = model
	biter.spawn(Vector2i(3, 9))
	biter.kill()
	check(biter.death_cause == "BITTEN", "kill() records BITTEN")
	model.set_cell(Vector2i(12, 10), Mat.GLITCH)
	var glitched := Player.new()
	glitched.model = model
	glitched.spawn(Vector2i(12, 9))
	_run(glitched, 0.5)
	check(glitched.death_cause == "CORRUPTED", "corruption kills with the cause CORRUPTED")
