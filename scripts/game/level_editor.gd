class_name LevelEditor
extends RefCounted
## The level editor: paint any material, place Pip and the disk, Enter plays the file.
## It works on the game's canvas, tools and dialogs through `game`, and owns the editor's
## own file (saved automatically, copied and pasted as text).

## The level editor's file, saved automatically. While it is being tested, level_index is 0.
const MY_FILE := "user://my_level.txt"
const HINT := "Paint a level, place Pip and the floppy disk, then press Enter to play it."
const HELP = [
	"Paint your own level with every material. Nothing costs ink here.",
	"Pick Pip or the floppy disk in the palette, then click to place it.",
	"Enter plays your file. Tab changes the world, - and + set Pip's ink.",
	"Ctrl+C copies the file as text to share. Ctrl+V opens a shared one.",
]
const SAVE_DELAY := 0.5

## The game node (game.gd) that owns the canvas, tools, frame and dialogs.
var game
## The file open in the editor (null until the editor is first opened).
var current: LevelData
var dirty := false
var _save_in := 0.0
var _help_seen := false


func _init(p_game) -> void:
	game = p_game


func open_from_menu() -> void:
	if game.transition.is_busy():
		return
	Sfx.play("click")
	show()


## Opens the editor on the current file, loading it from disk the first time.
func show() -> void:
	game._enter_menu(game.State.EDIT)
	if current == null:
		current = _load_my_file()
	game.level = current
	game.level_index = 0
	game.model.load_cells(current.cells)
	game.history = History.new(0)
	game.history.ink_changed.connect(game._on_ink_changed)
	var brushes := LevelData.new()
	brushes.tools.assign(["pencil", "eraser", "picker", "fill"])
	brushes.colors.assign(ToolController.EDITOR_PALETTE)
	brushes.goal = Vector2i(-1, -1)
	brushes.cells = current.cells
	game.tools.setup(brushes, game.model, game.history, game.player)
	game.tools.free_edit = true
	game.tools.enabled = true
	game.player.spawn(current.spawn)
	game.player.visible = true
	game.goal_icon.cell = current.goal
	game.goal_icon.sealed = false
	game.goal_icon.visible = true
	game.view.world = current.world
	game.frame.set_level(current, 0, game.level_paths.size(), game.history, game.tools)
	game.frame.editor = true
	game.frame.editor_ink = current.ink
	Music.play(game.WORLD_TRACKS[current.world - 1])
	if not _help_seen:
		_help_seen = true
		show_help()


func show_help() -> void:
	game.menu.open_dialog("Level editor", HELP, "info", resume)


func resume() -> void:
	game.state = game.State.EDIT
	game.tools.enabled = true


## Autosaves a moment after the last change.
func tick(delta: float) -> void:
	if dirty and game.state == game.State.EDIT:
		_save_in -= delta
		if _save_in <= 0.0:
			save()


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("confirm"):
		_play_file()
	elif event.is_action_pressed("back"):
		game.show_level_select()
	elif event.is_action_pressed("undo"):
		game.tools.undo()
	elif event.is_action_pressed("redo"):
		game.tools.redo()
	elif event.is_action_pressed("restart"):
		game.menu.ask_restart()
	elif event.is_action_pressed("help"):
		show_help()
	elif event is InputEventKey and event.pressed and not event.is_echo():
		var key := event as InputEventKey
		match key.physical_keycode:
			KEY_TAB:
				current.world = current.world % 4 + 1
				game.view.world = current.world
				Music.play(game.WORLD_TRACKS[current.world - 1])
				game.frame.show_message("World: %s" % game.WORLD_NAMES[current.world - 1])
				mark_dirty()
			KEY_MINUS, KEY_KP_SUBTRACT:
				_set_ink(current.ink - 1)
			KEY_EQUAL, KEY_KP_ADD:
				_set_ink(current.ink + 1)
			KEY_C:
				if key.ctrl_pressed:
					_copy_file()
			KEY_V:
				if key.ctrl_pressed:
					_paste_file()
			_:
				for i in 4:
					if event.is_action_pressed("tool_%d" % (i + 1)):
						game.tools.select_tool(ToolController.TOOLS[i])
	if event is InputEventKey:
		game.get_viewport().set_input_as_handled()


func _set_ink(ink: int) -> void:
	current.ink = clampi(ink, 0, WindowFrame.EDITOR_INK_MAX)
	game.frame.editor_ink = current.ink
	game.frame.show_message("Pip gets %d ink in this file." % current.ink)
	Sfx.play("click", 1.0 + current.ink * 0.01)
	mark_dirty()


func on_marker_placed(kind: int, cell: Vector2i) -> void:
	var other := current.goal if kind == ToolController.MARK_PIP else current.spawn
	if cell == other:
		Sfx.play("error")
		game.frame.show_message("Pip and the floppy disk need their own pixels.")
		return
	if kind == ToolController.MARK_PIP:
		current.spawn = cell
		game.player.spawn(cell)
	else:
		current.goal = cell
		game.goal_icon.cell = cell
	if game.model.get_cell(cell) != Mat.PAPER:
		game.model.set_cells([cell] as Array[Vector2i], [Mat.PAPER] as Array[int], [0] as Array[int])
	game.fx.pop(cell, Color("#f2c14e"))
	Sfx.play("pick")
	mark_dirty()


func mark_dirty() -> void:
	if not dirty:
		_save_in = SAVE_DELAY
	dirty = true


func _play_file() -> void:
	save()
	game.tools.cancel()
	game.go_to_level(0, 0.4)


## The player beat their own file: confetti, the "File saved" box, back to the editor on OK.
func on_file_saved() -> void:
	game._award("maker")
	Sfx.play("gold")
	game._shake(2.0)
	var confetti := [Mat.color(Mat.RED), Mat.color(Mat.GREEN), Mat.color(Mat.BLUE), Color("#f2c14e")]
	game.fx.burst(Vector2(game.level.goal * CanvasModel.CELL) + Vector2(8, 8), confetti, 40, 180.0)
	var used: int = game.history.max_ink - game.history.ink
	game.menu.open_dialog("File saved", [
		"Your file can be beaten!",
		"Ink used: %d of %d   Time: %s" % [used, game.history.max_ink, LevelSelect._clock(game._level_time)],
		"Ctrl+C in the editor copies it, so friends can play it.",
		"Click OK to keep editing.",
	], "save", show)


func _copy_file() -> void:
	save()
	DisplayServer.clipboard_set(LevelLoader.to_text(current))
	Sfx.play("save")
	game.frame.show_message("Copied! Send the text to a friend: Ctrl+V in their editor opens it.")


func _paste_file() -> void:
	var errors: Array[String] = []
	var data := LevelLoader.parse(DisplayServer.clipboard_get(), errors)
	if not errors.is_empty():
		Sfx.play("error")
		game.frame.show_message("The clipboard doesn't hold a CANVAS.EXE file.", true)
		return
	_use_defaults(data)
	current = data
	game.model.load_cells(data.cells)
	show()
	game.frame.show_message("Opened %s from the clipboard." % data.file_name)


func new_file() -> void:
	current = _blank_file()
	game.model.load_cells(current.cells)
	show()


## Tools, colours and the hint a file needs to be played, when it doesn't set them itself.
func _use_defaults(data: LevelData) -> void:
	if data.tools.is_empty():
		data.tools.assign(ToolController.TOOLS)
	if data.colors.is_empty():
		data.colors.assign([Mat.BLACK])
	data.hint = HINT
	data.file_name = "my_level.pxl"
	data.bugs = []


func _load_my_file() -> LevelData:
	if FileAccess.file_exists(MY_FILE):
		var errors: Array[String] = []
		var data := LevelLoader.load_file(MY_FILE, errors)
		if errors.is_empty():
			_use_defaults(data)
			return data
	return _blank_file()


## A starter file: a floor of locked pixels, Pip on the left and the disk on the right.
func _blank_file() -> LevelData:
	var data := LevelData.new()
	data.ink = 10
	data.cells.resize(CanvasModel.W * CanvasModel.H)
	for x in CanvasModel.W:
		for y in [16, 17]:
			data.cells[y * CanvasModel.W + x] = Mat.LOCKED
	data.spawn = Vector2i(2, 15)
	data.goal = Vector2i(29, 15)
	_use_defaults(data)
	return data


func save() -> void:
	dirty = false
	if current == null:
		return
	if game.state == game.State.EDIT:
		current.cells = game.model.cells_copy()
	var file := FileAccess.open(MY_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string(LevelLoader.to_text(current))
