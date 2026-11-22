class_name Timelapse
extends RefCounted
## The "Timelapse" button on the File saved box: this level's edits replayed on the canvas,
## sped up. It records each edit while the level is played and drives the canvas through `game`.

const LENGTH := 4.0
const BAR_BACK := Color("#23222e")

## The game node (game.gd) that owns the canvas, effects and dialogs.
var game
## The small "TIMELAPSE" badge drawn over the canvas while it plays; the game adds it to the world.
var badge := Node2D.new()
## Where the replay is: the index of the next step, or -1 when it is not playing.
var step_index := -1
var _start := PackedByteArray()
## [cells, materials] per edit.
var _steps: Array = []
var _end := PackedByteArray()
var _time := 0.0
var _step_time := 0.1
## The lines of the File saved box.
var lines: Array = []


func _init(p_game) -> void:
	game = p_game
	badge.draw.connect(_draw_badge)


func is_playing() -> bool:
	return step_index >= 0


## Starts recording a level from its starting cells.
func begin(cells: PackedByteArray) -> void:
	_start = cells
	_steps.clear()
	step_index = -1


func record(cells: Array, mats: Array[int]) -> void:
	_steps.append([cells.duplicate(), mats])


## Remembers the finished canvas and the box text, and opens the File saved box.
func finish(final_cells: PackedByteArray, box_lines: Array) -> void:
	_end = final_cells
	lines = box_lines
	open_saved_dialog()


## The "File saved" box. With edits to show it also offers a timelapse of them.
func open_saved_dialog() -> void:
	if _steps.is_empty():
		game.menu.open_dialog("File saved", lines, "save", game._on_saved_ok)
		game.attach_restored_picture()
		return
	game.state = game.State.DIALOG
	game.tools.enabled = false
	game.menu.after_dialog = game._on_saved_ok
	game.menu.after_cancel = start
	game.dialog.open("File saved", lines.filter(func(line): return line != ""), "save", ["OK", "Timelapse"])
	game.dialog.cancel_index = 0
	game.attach_restored_picture()


## Replays this level's edits on the canvas, sped up, then brings the save box back.
func start() -> void:
	game._award("timelapse")
	game.state = game.State.DIALOG
	game.model.load_cells(_start)
	game.fx.clear()
	step_index = 0
	_time = -0.5
	_step_time = clampf(LENGTH / _steps.size(), 0.03, 0.18)
	game.frame.show_message("Timelapse... press any key to skip.")
	game.frame.queue_redraw()


func update(delta: float) -> void:
	if step_index < 0:
		return
	badge.queue_redraw()
	_time += delta
	while step_index < _steps.size() and _time >= _step_time:
		_time -= _step_time
		var step: Array = _steps[step_index]
		var cells: Array[Vector2i] = []
		cells.assign(step[0])
		var mats: Array[int] = step[1]
		game.model.set_cells(cells, mats)
		for cell in cells:
			var m: int = game.model.get_cell(cell)
			game.fx.pop(cell, Mat.color(m) if m != Mat.PAPER else Px.SHADOW)
		Sfx.play("draw", 0.9 + 0.6 * step_index / float(_steps.size()), -10.0)
		step_index += 1
		game.frame.queue_redraw()
	if step_index >= _steps.size() and _time >= 0.8:
		end()


func _draw_badge() -> void:
	if step_index < 0:
		return
	var box := Rect2(6, 6, 92, 22)
	badge.draw_rect(box, Color(BAR_BACK, 0.85))
	if fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5:
		badge.draw_circle(box.position + Vector2(9, 8), 3.5, Color("#e8413c"))
	PixelFont.draw(badge, box.position + Vector2(17, 4), "TIMELAPSE", Color.WHITE)
	var k := clampf(float(step_index) / _steps.size(), 0.0, 1.0)
	badge.draw_rect(Rect2(box.position + Vector2(4, 16), Vector2(box.size.x - 8, 2)), Color(1, 1, 1, 0.25))
	badge.draw_rect(Rect2(box.position + Vector2(4, 16), Vector2((box.size.x - 8) * k, 2)), Color("#e8413c"))


func end() -> void:
	step_index = -1
	badge.queue_redraw()
	game.model.load_cells(_end)
	game.frame.queue_redraw()
	Sfx.play("save")
	open_saved_dialog()
