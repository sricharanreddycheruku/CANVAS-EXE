extends RefCounted
## Shared by every test area: the check counter and the helpers that play levels.

const DT := 1.0 / 60.0
## How many cells ahead the bot looks for a step to jump at. A spring pad is a one-cell step, and
## jumping only when touching it lands the bot past the pad, so it needs to jump a few cells early.
const BOT_LOOK_AHEAD := 3

static var checks := 0
static var failures := 0
var _trace := false


static func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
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


func _run(player: Player, seconds: float) -> void:
	for i in int(seconds / DT):
		player.step(DT)
		player.jump_pressed = false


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


func _level_paths() -> Array[String]:
	var paths: Array[String] = []
	for f in DirAccess.get_files_at("res://levels"):
		if f.ends_with(".txt"):
			paths.append("res://levels/" + f)
	paths.sort()
	return paths


func _check_fails(file: String, lines: Array[String], what: String) -> void:
	var errors: Array[String] = []
	var level := LevelLoader.load_file("res://levels/" + file, errors)
	level.bot = lines
	check(not _play(level)["won"], what)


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
