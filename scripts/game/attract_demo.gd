extends Node2D
## Attract mode: when the title sits idle, the game plays a couple of files by itself with a drawn
## mouse pointer, like an arcade cabinet. Any key or click hands control back. Nothing is saved.

const DEMO_LEVELS := [
	[3, ["pick 4 5", "pencil 12 12 green", "until 12", "auto 8"]],
	[8, ["pick 4 4", "fill 12 13 blue", "auto 9"]],
	[10, ["line 12 12 17 12 black", "squash", "auto 6"]],
	[13, ["move 4 12 8 1 8 1", "auto 6"]],
	[16, ["move 2 13 2 1 9 0", "pick 27 4", "pencil 19 12 yellow", "until 12", "auto 8"]],
]
## Files played per demo before going back to the title.
const PER_RUN := 2
const CELL := 16
const CURSOR_SPEED := 520.0
const BADGE := Rect2(526, 36, 36, 13)

var game: Node
var running := false
var _next := 0
var _token := 0
var cursor := Vector2(320, 180)
var _intros_had := {}


func _ready() -> void:
	z_index = 200


func start() -> void:
	running = true
	_token += 1
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_run(_token)


func stop() -> void:
	if not running:
		return
	running = false
	_token += 1
	_release()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for index in _intros_had:
		if not _intros_had[index]:
			game._intros_seen.erase(index)
	_intros_had.clear()
	queue_redraw()


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed)
	if not running:
		if pressed or event is InputEventMouseMotion:
			game.title_idle = 0.0
		return
	if pressed:
		get_viewport().set_input_as_handled()
		game.end_demo()


func _process(_delta: float) -> void:
	if running:
		queue_redraw()


func _alive(token: int) -> bool:
	return running and token == _token


func _run(token: int) -> void:
	for n in PER_RUN:
		var entry: Array = DEMO_LEVELS[_next % DEMO_LEVELS.size()]
		_next += 1
		var index: int = entry[0]
		if not _intros_had.has(index):
			_intros_had[index] = game._intros_seen.has(index)
		game._intros_seen[index] = true
		game.go_to_level(index, 0.9)
		for i in 400:
			if not _alive(token):
				return
			if game.level_index == index and not game.transition.is_busy() and game.state == game.State.PLAY:
				break
			await get_tree().process_frame
		if game.dialog.is_open:
			game.dialog.close(0)
		await _wait(0.6, token)
		for step in entry[1]:
			if not _alive(token):
				return
			await _do(step.split(" ", false), token)
			if not game.player.alive or game.player.won:
				break
		_release()
		await _wait(2.2, token)
		if not _alive(token):
			return
	game.end_demo()
	game._award("hands_off")


func _wait(seconds: float, token: int) -> void:
	var t := 0.0
	while t < seconds and _alive(token):
		await get_tree().process_frame
		t += get_process_delta_time()


func _do(a: PackedStringArray, token: int) -> void:
	var tools = game.tools
	var n := func(i: int) -> int: return a[i].to_int()
	match a[0]:
		"pencil", "line":
			var from := Vector2i(n.call(1), n.call(2))
			var to := from if a[0] == "pencil" else Vector2i(n.call(3), n.call(4))
			await _move_to(_cell_pos(from), token)
			await _tool("pencil", token)
			tools.select_color(Mat.from_name(a[a.size() - 1]))
			await _move_to(_cell_pos(from), token)
			if not _alive(token):
				return
			tools._press(from)
			for c in EditOps.line_cells(from, to):
				await _move_to(_cell_pos(c), token, 200.0)
				if not _alive(token) or tools._stroke == null:
					break
				tools._paint(c)
			tools.finish_drag()
			await _wait(0.3, token)
		"erase":
			await _tool("eraser", token)
			await _move_to(_cell_pos(Vector2i(n.call(1), n.call(2))), token)
			if _alive(token):
				tools._press(Vector2i(n.call(1), n.call(2)))
				tools.finish_drag()
			await _wait(0.3, token)
		"squash":
			await _tool("eraser", token)
			if game.rules.bugs == null or game.rules.bugs.count() == 0:
				return
			# Bugs crawl, so keep chasing the first one until the pointer is on it.
			for i in 60:
				var bug: Vector2i = game.rules.bugs.cells[0]
				await _move_to(_cell_pos(bug), token)
				if not _alive(token):
					return
				if game.rules.bugs.count() > 0 and tools._squash(game.rules.bugs.cells[0]):
					break
			await _wait(0.4, token)
		"fill":
			await _tool("fill", token)
			tools.select_color(Mat.from_name(a[3]))
			await _move_to(_cell_pos(Vector2i(n.call(1), n.call(2))), token)
			await _wait(0.25, token)
			if _alive(token):
				tools._fill(Vector2i(n.call(1), n.call(2)))
			await _wait(0.5, token)
		"pick":
			await _tool("picker", token)
			await _move_to(_cell_pos(Vector2i(n.call(1), n.call(2))), token)
			await _wait(0.2, token)
			if _alive(token):
				tools._pick(Vector2i(n.call(1), n.call(2)))
			await _wait(0.4, token)
		"move":
			await _tool("select", token)
			var from := Vector2i(n.call(1), n.call(2))
			var corner := from + Vector2i(n.call(3) - 1, n.call(4) - 1)
			await _move_to(_cell_pos(from), token)
			if not _alive(token):
				return
			tools._clear_selection()
			tools._select_press(from)
			await _move_to(_cell_pos(corner), token, 200.0)
			tools._marquee_to = corner
			tools._finish_marquee()
			await _wait(0.3, token)
			var dest := from + Vector2i(n.call(5), n.call(6))
			await _move_to(_cell_pos(dest), token, 200.0)
			if _alive(token):
				tools._place_selection(dest)
				tools._clear_selection()
			await _wait(0.3, token)
		"auto", "until":
			await _walk(a, token)


func _tool(tool: String, token: int) -> void:
	if _alive(token) and game.tools.tool != tool:
		game.tools.select_tool(tool)
		await _wait(0.2, token)


## Runs Pip right, jumping at edges and walls and swimming in water.
func _walk(a: PackedStringArray, token: int) -> void:
	var until_x := a[1].to_int() if a[0] == "until" else -1
	var seconds := 20.0 if a[0] == "until" else a[1].to_float()
	var model: CanvasModel = game.model
	var player = game.player
	Input.action_press("move_right")
	var t := 0.0
	var i := 0
	while t < seconds and _alive(token):
		var jump := false
		if a[0] == "auto":
			var r: Rect2 = player.rect()
			var ahead := floori((r.end.x + 3.0) / CELL)
			var feet := floori((r.end.y + 1.0) / CELL)
			var body := floori((r.end.y - 2.0) / CELL)
			var edge := not model.is_solid_at(Vector2i(ahead, feet))
			var look := Vector2i(ahead + 3, body)
			var wall: bool = (model.in_bounds(look) and model.is_solid_at(look)) or model.is_solid_at(Vector2i(ahead, body))
			jump = (player.on_floor and (edge or wall)) or (player.in_water and i % 6 == 0)
		if jump:
			Input.action_press("jump")
		elif a[0] != "auto" or not player.in_water:
			if Input.is_action_pressed("jump") and player.velocity.y > 0.0:
				Input.action_release("jump")
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		i += 1
		if not player.alive or player.won:
			break
		if until_x >= 0 and player.center().x >= (until_x + 0.5) * CELL:
			break
	_release()


func _release() -> void:
	for action in ["move_right", "move_left", "jump"]:
		Input.action_release(action)


func _cell_pos(cell: Vector2i) -> Vector2:
	return game.world.position + Vector2(cell * CELL) + Vector2(8, 8)


func _move_to(target: Vector2, token: int, speed := CURSOR_SPEED) -> void:
	while cursor.distance_to(target) > 1.0 and _alive(token):
		cursor = cursor.move_toward(target, speed * get_process_delta_time())
		await get_tree().process_frame


func _draw() -> void:
	if not running:
		return
	var p := cursor.round()
	var arrow := PackedVector2Array([p, p + Vector2(0, 11), p + Vector2(3, 8), p + Vector2(5, 12),
			p + Vector2(7, 11), p + Vector2(5, 7), p + Vector2(9, 7)])
	draw_colored_polygon(arrow, Color.WHITE)
	draw_polyline(arrow + PackedVector2Array([p]), Color.BLACK, 1.0)
	if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.65:
		draw_rect(BADGE, Color("#23222e", 0.85))
		PixelFont.draw(self, BADGE.position + Vector2(5, 3), "DEMO", Color.WHITE)
