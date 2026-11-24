class_name ToolController
extends Node2D
## Turns mouse input on the canvas into edits using the current tool and colour.
## Every edit follows the rules in EditOps and is recorded in History, so it can be undone and
## redone. Clicking a pixel that already has the Pencil's colour erases it instead.

signal sfx(sound: String, pitch: float)
signal message(text: String, is_error: bool)
signal ink_short(needed: int, have: int, is_fill: bool)
signal edited(cells: Array, origin: Vector2i)
signal state_changed
## Level editor only: the Pip or Disk brush was clicked on `cell`.
## Emitted after an undo with the ink it gave back.
signal undone(refund: int)
signal squashed
signal marker_placed(kind: int, cell: Vector2i)

const TOOLS = ["pencil", "eraser", "picker", "fill", "select"]
const HOVER_FRAME := Color("#1c2f7a")
const SELECTION_FRAME := Color("#2f63d6")
const MOVE_OK := Color(0.2, 0.75, 0.3, 0.9)
const MOVE_BAD := Color(0.77, 0.17, 0.17, 0.9)
## Level editor brushes that place Pip's start or the floppy disk instead of a material.
const STROKE_SOUND_GAP := 0.07
## How long the soft red outline stays on a cell that refused an edit.
const NOPE_TIME := 0.2
const MARK_PIP := 100
const MARK_DISK := 101
## Everything the level editor can paint, in palette order.
const EDITOR_PALETTE = [Mat.BLACK, Mat.LOCKED, Mat.RED, Mat.GREEN, Mat.BLUE, Mat.YELLOW,
	Mat.BATTERY, Mat.DOOR, Mat.GLITCH, MARK_PIP, MARK_DISK]

var model: CanvasModel
var history: History
var player: Player
## The level's pixel bugs (or null): the Eraser squashes one for 1 ink.
var bugs: Bugs
var goal := Vector2i(-1, -1)
var enabled := false
var tool := ""
var color := -1
var allowed_tools: Array[String] = []
var palette: Array[int] = []
## Level editor mode: every material can be painted anywhere, nothing costs ink, Pip never blocks.
var free_edit := false

var _stroke: EditCommand
## How the level started, so erasing your own pixels gives their ink back.
var _original := PackedByteArray()
var _stroke_tool := ""
var _last_cell := Vector2i.ZERO
var _stroke_origin := Vector2i.ZERO
var _last_stroke_sound := 0.0
var _hover := Vector2i(-1, -1)
var _fill_preview: EditCommand
var _warned_ink := false
var _warned_locked := false
var _nope_cell := Vector2i(-1, -1)
var _nope_t := 0.0

# Select & Move: drag a marquee, then click somewhere to move what it holds.
var _selecting := false
var _marquee_from := Vector2i.ZERO
var _marquee_to := Vector2i.ZERO
var _has_selection := false
var _sel_rect := Rect2i()
var _move_preview: EditCommand
## Set while a press inside the selection is held: where in the selection it grabbed.
var _grabbing := false
var _grab := Vector2i.ZERO


func setup(level: LevelData, p_model: CanvasModel, p_history: History, p_player: Player) -> void:
	model = p_model
	history = p_history
	player = p_player
	goal = level.goal
	_original = level.cells.duplicate()
	if not model.changed.is_connected(_on_model_changed):
		model.changed.connect(_on_model_changed)
	allowed_tools = level.tools.duplicate()
	palette = level.colors.duplicate()
	color = palette[0] if not palette.is_empty() else -1
	tool = ""
	for t in TOOLS:
		if allowed_tools.has(t):
			tool = t
			break
	if color < 0 and allowed_tools.has("picker"):
		tool = "picker"
	_stroke = null
	_clear_selection()
	_fill_preview = null
	_hover = Vector2i(-1, -1)
	state_changed.emit()
	queue_redraw()


## True while a stroke or a marquee drag is in progress: the game slows down to let you plan.
func is_stroking() -> bool:
	return _stroke != null or _selecting


## Stops an unfinished stroke or selection (used when a menu opens or the level ends). The
## pixels a stroke already painted stay recorded, so they can still be undone.
func cancel() -> void:
	if _stroke != null:
		history.record(_stroke)
		_stroke = null
	_clear_selection()


func select_tool(tool_name: String) -> void:
	if not enabled:
		return
	if not allowed_tools.has(tool_name):
		_fail("That tool unlocks in a later level.")
		return
	if tool_name != tool:
		_clear_selection()
	tool = tool_name
	sfx.emit("click", 1.0)
	_changed()


## Cycles through available tools in order (step: +1 next, -1 previous).
func cycle_tool(step: int) -> void:
	if not enabled or allowed_tools.size() <= 1:
		return
	var available: Array[String] = []
	for t in TOOLS:
		if allowed_tools.has(t):
			available.append(t)
	if available.is_empty():
		return
	var idx := available.find(tool)
	if idx < 0:
		select_tool(available[0])
	else:
		var next_idx := posmod(idx + step, available.size())
		select_tool(available[next_idx])


func select_color(m: int) -> void:
	if not enabled:
		return
	if not palette.has(m):
		_fail("Not in your palette yet: right-click that colour on the canvas.")
		return
	color = m
	if tool != "fill" and allowed_tools.has("pencil"):
		_clear_selection()
		tool = "pencil"
	sfx.emit("click", 1.0)
	_changed()


## Ends a stroke or marquee drag whose mouse release never reached the canvas: released over the
## menu bar, outside the window, or while a dialog or the pause menu was opening.
func _process(delta: float) -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		finish_drag()
	if _nope_t > 0.0:
		_nope_t = maxf(_nope_t - delta, 0.0)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		finish_drag()


## Commits an unfinished stroke (so it can be undone) and closes an open marquee.
func finish_drag() -> void:
	if _stroke != null:
		_end_stroke()
	elif _selecting:
		_finish_marquee()
	elif _grabbing:
		_drop_grab()


func undo() -> void:
	if not enabled:
		return
	finish_drag()
	var cmd := history.peek()
	if cmd == null:
		_fail("Nothing to undo.")
		return
	if not history.can_afford_undo():
		_fail("Not enough ink to undo that: it gave ink back when you made it.")
		return
	if EditOps.revert_blocked(cmd, player.rect()):
		_fail("Can't undo: Pip is in the way!", true)
		return
	history.undo(model)
	_warned_ink = false
	_clear_selection()
	sfx.emit("undo", 1.0)
	edited.emit(cmd.cells, cmd.cells[0])
	if not free_edit:
		undone.emit(cmd.cost)
	if free_edit:
		message.emit("Undone. Y redoes it.", false)
	elif cmd.cost >= 0:
		message.emit("Undone. You got %d ink back. Y redoes it." % cmd.cost, false)
	else:
		message.emit("Undone. That took %d ink. Y redoes it." % -cmd.cost, false)


## Y: apply the last undone edit again (it costs its ink again).
func redo() -> void:
	if not enabled:
		return
	finish_drag()
	var cmd := history.peek_redo()
	if cmd == null:
		_fail("Nothing to redo.")
		return
	if not history.can_afford(cmd.cost):
		sfx.emit("error", 1.0)
		ink_short.emit(cmd.cost, history.ink, false)
		return
	if EditOps.apply_blocked(cmd, player.rect()):
		_fail("Can't redo: Pip is in the way!", true)
		return
	history.redo(model)
	_clear_selection()
	sfx.emit("draw", 1.2)
	edited.emit(cmd.cells, cmd.cells[0])
	message.emit("Redone.", false)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	# Use the event's own position, so the cell matches the event even if the cursor moved since.
	var at := get_local_mouse_position()
	if event is InputEventMouse:
		at = (make_input_local(event) as InputEventMouse).position
	var cell := CanvasModel.cell_at(at)
	if event is InputEventMouseMotion:
		if cell != _hover:
			_hover = cell
			_refresh_preview()
		if _stroke != null:
			if Input.is_key_pressed(KEY_SHIFT):
				# Shift keeps the stroke on a straight horizontal or vertical line from where it began.
				var d := cell - _stroke_origin
				cell = _stroke_origin + (Vector2i(d.x, 0) if absi(d.x) >= absi(d.y) else Vector2i(0, d.y))
			for c in EditOps.line_cells(_last_cell, cell):
				_paint(c)
			_last_cell = cell
		elif _selecting:
			_marquee_to = _clamped(cell)
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and model.in_bounds(cell):
				_press(cell)
				get_viewport().set_input_as_handled()
			elif not button.pressed and _stroke != null:
				_end_stroke()
			elif not button.pressed and _selecting:
				_finish_marquee()
			elif not button.pressed and _grabbing:
				_hover = cell
				_drop_grab()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed and model.in_bounds(cell):
			if tool == "select":
				_clear_selection()
			elif allowed_tools.has("picker"):
				_pick(cell)
			else:
				_fail("The Eyedropper unlocks in a later level.")
			get_viewport().set_input_as_handled()


func _press(cell: Vector2i) -> void:
	if free_edit and color >= MARK_PIP and tool != "picker" and tool != "eraser":
		marker_placed.emit(color, cell)
		return
	match tool:
		"pencil", "eraser":
			if tool == "eraser" and _squash(cell):
				return
			if tool == "pencil" and color < 0:
				_fail("Pick a colour first: right-click a coloured pixel.")
				return
			_stroke = EditCommand.new()
			_stroke_tool = tool
			# Clicking a pixel that already has your colour takes it away.
			if tool == "pencil" and model.get_cell(cell) == color:
				_stroke_tool = "eraser"
			_last_cell = cell
			_stroke_origin = cell
			_warned_ink = false
			_warned_locked = false
			_paint(cell)
		"picker":
			_pick(cell)
		"fill":
			_fill(cell)
		"select":
			_select_press(cell)
		_:
			message.emit("No tools in this level. Just reach the floppy disk!", false)


## Erasing a pixel bug squashes it for 1 ink. Returns true if there was a bug there.
func _squash(cell: Vector2i) -> bool:
	if bugs == null or bugs.index_at(cell) < 0:
		return false
	if not history.can_afford(EditOps.PENCIL_COST):
		sfx.emit("error", 1.0)
		ink_short.emit(EditOps.PENCIL_COST, history.ink, false)
		return true
	bugs.remove(bugs.index_at(cell))
	history.spend(EditOps.PENCIL_COST)
	sfx.emit("crunch", 1.0)
	message.emit("Bug squashed! That cost 1 ink.", false)
	squashed.emit()
	edited.emit([cell], cell)
	return true


func _paint(cell: Vector2i) -> void:
	var target := color if _stroke_tool == "pencil" else Mat.PAPER
	if free_edit:
		_paint_free(cell, target)
		return
	if model.get_cell(cell) == Mat.LOCKED and model.in_bounds(cell) and not _warned_locked:
		_warned_locked = true
		_nope(cell)
		sfx.emit("error", 1.0)
		message.emit("Locked pixels can't be changed.", false)
	if not EditOps.can_paint(model, cell, target, goal, player.rect()):
		return
	var original: int = _original[cell.y * CanvasModel.W + cell.x] if not _original.is_empty() else model.get_cell(cell)
	var credit := model.get_credit(cell)
	var cost := EditOps.stroke_cost(model.get_cell(cell), target, original, credit)
	var new_credit := EditOps.stroke_credit(model.get_cell(cell), target, original, credit)
	if cost > 0 and not history.can_afford(cost):
		if not _warned_ink:
			_warned_ink = true
			sfx.emit("error", 1.0)
			ink_short.emit(cost, history.ink, false)
		return
	_stroke.add(cell, model.get_cell(cell), target, credit, new_credit)
	_stroke.cost += cost
	model.set_cells([cell] as Array[Vector2i], [target] as Array[int], [new_credit] as Array[int])
	history.spend(cost)
	_stroke_sound()
	edited.emit([cell], cell)


## The scribble sound while dragging, at most every STROKE_SOUND_GAP seconds.
func _stroke_sound() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_stroke_sound < STROKE_SOUND_GAP:
		return
	_last_stroke_sound = now
	sfx.emit("draw" if _stroke_tool == "pencil" else "erase", 0.9 + minf(_stroke.size() * 0.05, 0.6))


func _paint_free(cell: Vector2i, target: int) -> void:
	if not model.in_bounds(cell) or model.get_cell(cell) == target:
		return
	_stroke.add(cell, model.get_cell(cell), target, 0, 0)
	model.set_cells([cell] as Array[Vector2i], [target] as Array[int], [0] as Array[int])
	_stroke_sound()
	edited.emit([cell], cell)


func _end_stroke() -> void:
	history.record(_stroke)
	_stroke = null
	_changed()


## First click drags out a marquee. Once something is selected, a press inside it grabs it there
## and it lands where the mouse is released; a click outside it puts its top-left there.
func _select_press(cell: Vector2i) -> void:
	if _has_selection:
		if _sel_rect.has_point(cell):
			_grabbing = true
			_grab = cell - _sel_rect.position
		else:
			_place_selection(cell)
		return
	_selecting = true
	_marquee_from = cell
	_marquee_to = cell
	queue_redraw()


func _finish_marquee() -> void:
	_selecting = false
	var rect := _marquee_rect()
	if not _has_pixels(rect):
		_clear_selection()
		_fail("Nothing to select here. Drag over some pixels.")
		return
	_sel_rect = rect
	_has_selection = true
	_changed()


func _drop_grab() -> void:
	_grabbing = false
	_place_selection(_hover - _grab)
	_refresh_preview()


func _place_selection(cell: Vector2i) -> void:
	_grabbing = false
	var dest := _clamp_dest(cell)
	if dest == _sel_rect.position:
		return
	var cmd := EditOps.build_move(model, _sel_rect, dest, goal, player.rect())
	if cmd.is_empty():
		_nope(_hover)
		_fail("Can't move the selection there.")
		return
	if not history.can_afford(cmd.cost):
		sfx.emit("error", 1.0)
		ink_short.emit(cmd.cost, history.ink, false)
		return
	cmd.apply(model)
	history.spend(cmd.cost)
	history.record(cmd)
	_sel_rect.position = dest
	sfx.emit("fill", 1.3)
	edited.emit(cmd.cells, dest)
	_changed()


func _clear_selection() -> void:
	_selecting = false
	_grabbing = false
	_has_selection = false
	_move_preview = null
	queue_redraw()


func _marquee_rect() -> Rect2i:
	var a := _marquee_from
	var b := _marquee_to
	return Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), Vector2i(absi(a.x - b.x) + 1, absi(a.y - b.y) + 1))


func _has_pixels(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if model.get_cell(Vector2i(x, y)) != Mat.PAPER:
				return true
	return false


## Where a move would land for the hovered cell, keeping the grab offset if the press was inside.
func _move_dest() -> Vector2i:
	return _clamp_dest(_hover - _grab if _grabbing else _hover)


## A cell clamped onto the canvas.
func _clamped(cell: Vector2i) -> Vector2i:
	return Vector2i(clampi(cell.x, 0, CanvasModel.W - 1), clampi(cell.y, 0, CanvasModel.H - 1))


## Where the selection's top-left would land for a click at `cell`, kept fully on the canvas.
func _clamp_dest(cell: Vector2i) -> Vector2i:
	return Vector2i(clampi(cell.x, 0, CanvasModel.W - _sel_rect.size.x),
			clampi(cell.y, 0, CanvasModel.H - _sel_rect.size.y))


func _pick(cell: Vector2i) -> void:
	var m := model.get_cell(cell)
	if free_edit and palette.has(m):
		color = m
		if tool == "picker":
			tool = "pencil"
		sfx.emit("pick", 1.0)
		message.emit("Colour: %s" % Mat.label(m), false)
		_changed()
		return
	if not Mat.is_pickable(m):
		_fail("Nothing to pick here. Try a coloured pixel.")
		return
	var is_new := not palette.has(m)
	if is_new:
		palette.append(m)
	color = m
	# After picking, switch to a tool that uses the colour, so the next click doesn't pick again.
	if tool == "picker":
		if allowed_tools.has("pencil"):
			tool = "pencil"
		elif allowed_tools.has("fill"):
			tool = "fill"
	sfx.emit("pick", 1.0)
	message.emit(("New colour: %s!" if is_new else "Colour: %s") % Mat.label(m), false)
	_changed()


func _fill(cell: Vector2i) -> void:
	if color < 0:
		_fail("Pick a colour first: right-click a coloured pixel.")
		return
	var cmd := _free_fill(cell) if free_edit else EditOps.build_fill(model, cell, color, goal, player.rect())
	if cmd.is_empty():
		_fail("Nothing to fill here.")
		return
	if not history.can_afford(cmd.cost):
		sfx.emit("error", 1.0)
		ink_short.emit(cmd.cost, history.ink, true)
		return
	cmd.apply(model)
	history.spend(cmd.cost)
	history.record(cmd)
	sfx.emit("fill", 1.0)
	edited.emit(cmd.cells, cell)


## Editor fill: every connected pixel of the same material, locked ones included, for free.
func _free_fill(start: Vector2i) -> EditCommand:
	var cmd := EditCommand.new()
	var from := model.get_cell(start)
	if from == color:
		return cmd
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		cmd.add(c, from, color, 0, 0)
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + dir
			if model.in_bounds(n) and not seen.has(n) and model.get_cell(n) == from:
				seen[n] = true
				queue.append(n)
	return cmd


## A short red outline on `cell`: the edit was refused.
func _nope(cell: Vector2i) -> void:
	_nope_cell = cell
	_nope_t = NOPE_TIME
	queue_redraw()


func _fail(text: String, is_error := false) -> void:
	sfx.emit("error", 1.0)
	message.emit(text, is_error)


func _changed() -> void:
	_refresh_preview()
	state_changed.emit()


func _on_model_changed(_cells: Array) -> void:
	_refresh_preview()


func _refresh_preview() -> void:
	_fill_preview = null
	_move_preview = null
	if enabled and model != null and model.in_bounds(_hover):
		if tool == "fill" and color >= 0 and color < MARK_PIP and _stroke == null and not free_edit:
			_fill_preview = EditOps.build_fill(model, _hover, color, goal, player.rect())
		if tool == "select" and _has_selection and not _selecting:
			_move_preview = EditOps.build_move(model, _sel_rect, _move_dest(), goal, player.rect())
	queue_redraw()


func _draw() -> void:
	if not enabled or model == null:
		return
	if _selecting:
		Px.outline(self, _rect_px(_marquee_rect()), SELECTION_FRAME)
	elif _has_selection:
		Px.outline(self, _rect_px(_sel_rect), SELECTION_FRAME)
	if _nope_t > 0.0 and model.in_bounds(_nope_cell):
		Px.outline(self, CanvasModel.cell_rect(_nope_cell).grow(1), Color(Px.ERROR, 0.8 * _nope_t / NOPE_TIME), 2.0)
	if not model.in_bounds(_hover):
		return
	var r := CanvasModel.cell_rect(_hover)
	if _fill_preview != null and not _fill_preview.is_empty():
		var tint := Color(Mat.color(color), 0.45)
		for c in _fill_preview.cells:
			draw_rect(CanvasModel.cell_rect(c), tint)
	elif color == MARK_PIP and tool == "pencil":
		Player.draw_pip(self, r.position + Vector2(3, 2), "idle", 1.0)
	elif color == MARK_DISK and tool == "pencil":
		GoalIcon.draw_icon(self, r.position + Vector2(1, 1), 1.0, false)
	elif tool == "pencil" and color >= 0:
		draw_rect(r, Color(Mat.color(color), 0.55))
	elif tool == "eraser":
		draw_rect(r, Color(Mat.color(Mat.PAPER), 0.7))
	elif _move_preview != null:
		_draw_move_preview()
	Px.outline(self, r.grow(1), Color.WHITE)
	Px.outline(self, r, _hover_color())


## The cell outline takes the tool's colour: the paint for the pencil and fill, grey for the eraser.
func _hover_color() -> Color:
	if (tool == "pencil" or tool == "fill") and color >= 0 and color < MARK_PIP and color != Mat.PAPER:
		return Mat.color(color).darkened(0.25)
	if tool == "eraser":
		return Px.SHADOW
	return HOVER_FRAME


## Ghost of the selection at the hover spot: the moved pixels in colour, or a red tint if not allowed.
func _draw_move_preview() -> void:
	if _move_dest() == _sel_rect.position:
		return
	if _move_preview.is_empty():
		draw_rect(CanvasModel.cell_rect(_hover), Color(MOVE_BAD, 0.35))
		return
	for i in _move_preview.size():
		var after: int = _move_preview.after[i]
		if after != Mat.PAPER:
			draw_rect(CanvasModel.cell_rect(_move_preview.cells[i]), Color(Mat.color(after), 0.5))
	Px.outline(self, _rect_px(Rect2i(_move_dest(), _sel_rect.size)), MOVE_OK)


func _rect_px(rect: Rect2i) -> Rect2:
	return Rect2(Vector2(rect.position * CanvasModel.CELL), Vector2(rect.size * CanvasModel.CELL))
