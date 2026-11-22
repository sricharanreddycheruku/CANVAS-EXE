class_name WindowFrame
extends Node2D
## The retro paint-program window around the canvas: title bar, tool bar, ink meter,
## palette and status bar. Draws everything in code and reports clicks as signals.

signal tool_pressed(tool: String)
signal color_pressed(material: int)
signal undo_pressed
signal redo_pressed
signal restart_pressed
signal file_menu_pressed
signal help_pressed
## A menu entry or a title-bar button was clicked: levels, restart, home, quit, undo, redo,
## controls, howto, minimize, fullscreen.
signal menu_item(id: String)

const SCREEN := Vector2(640, 360)
const CANVAS_RECT := Rect2(56, 30, 512, 288)
## Menu bar items: label and click area. Each opens a dropdown (MENU_ITEMS) on every screen.
const MENUS = {
	"file": ["File", Rect2(3, 15, 32, 11)],
	"edit": ["Edit", Rect2(45, 15, 32, 11)],
	"help": ["Help", Rect2(87, 15, 32, 11)],
}
## Dropdown entries per menu: [id, label, hotkey].
const MENU_ITEMS = {
	"file": [["levels", "Open file list", ""], ["editor", "Level editor", ""], ["restart", "Restart level", "R"], ["home", "Main menu", ""],
		["quit", "Exit", ""]],
	"edit": [["undo", "Undo", "Z"], ["redo", "Redo", "Y"]],
	"help": [["controls", "Controls", ""], ["howto", "Level how-to", "H"], ["solution", "Show solution", "G"], ["trophies", "Trophies", ""], ["about", "About CANVAS.EXE", ""]],
}
const DROP_W := 132
const DROP_ROW := 14
## The minimise, fullscreen and close boxes at the right of the title bar.
const WINDOW_BUTTONS = ["minimize", "fullscreen", "quit"]
const SIDE_CENTER := 606.0
const BUTTONS = {
	"pencil": Rect2(8, 34, 40, 28),
	"eraser": Rect2(8, 66, 40, 28),
	"picker": Rect2(8, 98, 40, 28),
	"fill": Rect2(8, 130, 40, 28),
	"select": Rect2(8, 162, 40, 28),
	"undo": Rect2(8, 202, 40, 28),
	"redo": Rect2(8, 234, 40, 28),
	"restart": Rect2(8, 266, 40, 28),
}
const TOOL_NAMES = {"pencil": "Pencil", "eraser": "Eraser", "picker": "Eyedropper", "fill": "Fill", "select": "Select"}
const TOOLTIPS = {
	"pencil": "Pencil (1): draw pixels, 1 ink each. Click your own pixel again to erase it.",
	"eraser": "Eraser (2): remove pixels, 1 ink each. Erasing your own pixels gives ink back.",
	"picker": "Eyedropper (3): pick up a colour from the canvas. Right-click works too.",
	"fill": "Fill Bucket (4): recolour a whole area. 1 ink per 4 pixels.",
	"select": "Select & Move (5): drag a box over pixels, then click to move them. 3 ink per move.",
	"undo": "Undo (Z): take back your last edit and get its ink back.",
	"redo": "Redo (Y): put back the edit you just undid.",
	"restart": "Restart (R): reload this level.",
	"file": "File: open the level list to replay any saved level.",
	"edit": "Edit: undo your last edit and get its ink back (Z).",
	"help": "Help: show the controls. H shows this level's how-to.",
}
## Most ink the level editor lets a file give the player.
const EDITOR_INK_MAX := 60
## Tool bar tooltips that read differently in the level editor.
const EDITOR_TIPS = {
	"pencil": "Pencil (1): paint any material. Nothing costs ink while you edit.",
	"eraser": "Eraser (2): clear pixels back to paper, locked ones too.",
	"picker": "Eyedropper (3): pick a material from the canvas. Right-click works too.",
	"fill": "Fill Bucket (4): fill a whole connected area with one material.",
	"restart": "New (R): start again from a blank file.",
}
const HOTKEYS = {"pencil": "1", "eraser": "2", "picker": "3", "fill": "4", "select": "5", "undo": "Z", "redo": "Y", "restart": "R"}
const ICON_SCALE := 2.0

const ICON_COLORS = {
	"k": Color("#23222e"),
	"y": Color("#f2c14e"),
	"p": Color("#f08ca8"),
	"s": Color("#aab2bd"),
	"t": Color("#e8c9a0"),
	"w": Color("#ffffff"),
	"b": Color("#3e8ede"),
	"d": Color("#5a5a66"),
}
const ICONS = {
	"pencil": [
		"..........k.",
		".........kpk",
		"........kpk.",
		".......sss..",
		"......kyk...",
		".....kyk....",
		"....kyk.....",
		"...kyk......",
		"..ktk.......",
		".kk.........",
		"k...........",
	],
	"eraser": [
		"kkkkkkkkkkkk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kkkkkkkkkkkk",
	],
	"picker": [
		"..kkk..",
		".kdddk.",
		".kdddk.",
		".kkkkk.",
		"..kwk..",
		"..kwk..",
		"..kbk..",
		"..kbk..",
		"..kbk..",
		"...k...",
		".......",
		"...b...",
	],
	"fill": [
		"...kkkkk...",
		"..k.....k..",
		".kkkkkkkkk.",
		".kbbbbbbbkb",
		".kwwwwwwwkb",
		".kwwwwwwwk.",
		".kwwwwwwwkb",
		"..kwwwwwk..",
		"..kkkkkkk..",
	],
	"select": [
		"....k....",
		"...kkk...",
		"..k.k.k..",
		".kk.k.kk.",
		"kkkkbkkkk",
		".kk.k.kk.",
		"..k.k.k..",
		"...kkk...",
		"....k....",
	],
	"undo": [
		"...k.......",
		"..kk.......",
		".kkkkkkkk..",
		"..kk.....k.",
		"...k......k",
		"..........k",
		"..........k",
		".........k.",
		"....kkkkk..",
	],
	"redo": [
		".......k...",
		".......kk..",
		"..kkkkkkkk.",
		".k.....kk..",
		"k......k...",
		"k..........",
		"k..........",
		".k.........",
		"..kkkkk....",
	],
	"restart": [
		"...kkkk.k.",
		"..k....kk.",
		".k....kkk.",
		".k........",
		".k........",
		".k......k.",
		".k......k.",
		"..k....k..",
		"...kkkk...",
	],
}

var level: LevelData
var level_index := 0
var level_count := 0
var history: History
var tools: ToolController
## True on the title and level-list screens, where no level is loaded.
var menu_mode := true
## Level editor layout: every material in the palette, and the ink the player will get.
var editor := false
var editor_ink := 0

var _menu_file := "welcome.pxl"
var _menu_status := ""
var _message := ""
var _message_is_error := false
var _message_time := 0.0
var _hover_info := ""
var _hovered := ""
var _ink_flash := 0.0
var _ink_pulse := 0.0
## Time for the slow red pulse on the meter while ink is low (a fifth or less left).
var _low_t := 0.0
## The open dropdown ("file", "edit", "help") or "".
var open_menu := ""
var _drop_hover := -1
var _dropdown: Node2D


func set_level(p_level: LevelData, index: int, count: int, p_history: History,
		p_tools: ToolController) -> void:
	level = p_level
	level_index = index
	level_count = count
	history = p_history
	tools = p_tools
	menu_mode = false
	_message = ""
	_hover_info = ""
	queue_redraw()


## Shows a screen with no level loaded (title or level list) with its own title and status text.
func set_menu(file_label: String, status_text: String) -> void:
	menu_mode = true
	_menu_file = file_label
	_menu_status = status_text
	_message = ""
	_hover_info = ""
	_hovered = ""
	queue_redraw()


func show_message(text: String, is_error := false) -> void:
	_message = text
	_message_is_error = is_error
	_message_time = 3.0
	queue_redraw()


func set_hover_info(text: String) -> void:
	_hover_info = text
	queue_redraw()


func flash_ink() -> void:
	_ink_flash = 1.0


## Refunded ink is on its way: the meter glows as the drops arrive.
func pulse_ink() -> void:
	_ink_pulse = 0.95


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message = ""
			queue_redraw()
	if _ink_pulse > 0.0:
		_ink_pulse -= delta
		queue_redraw()
	if _ink_flash > 0.0:
		_ink_flash -= delta
		queue_redraw()
	if _ink_low():
		_low_t += delta
		queue_redraw()


func _ink_low() -> bool:
	return not editor and not menu_mode and history != null and history.max_ink >= 4 \
			and history.ink * 5 <= history.max_ink


func _ready() -> void:
	_dropdown = Node2D.new()
	_dropdown.z_index = 100
	_dropdown.draw.connect(_draw_dropdown)
	add_child(_dropdown)


## Menus are handled before anything else, so a click on a dropdown over the canvas never paints.
func _input(event: InputEvent) -> void:
	if _menu_input(event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if menu_mode:
		return
	var hit := _hit_test(get_global_mouse_position())
	if event is InputEventMouseMotion:
		if hit != _hovered:
			_hovered = hit
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or hit.is_empty():
			return
		get_viewport().set_input_as_handled()
		if hit == "undo":
			undo_pressed.emit()
		elif hit == "redo":
			redo_pressed.emit()
		elif hit == "restart":
			restart_pressed.emit()
		elif hit == "file":
			file_menu_pressed.emit()
		elif hit == "edit":
			undo_pressed.emit()
		elif hit == "help":
			help_pressed.emit()
		elif hit.begins_with("color:"):
			color_pressed.emit(hit.substr(6).to_int())
		else:
			tool_pressed.emit(hit)


## The menu bar, its dropdowns and the title-bar boxes work on every screen. Returns true if
## the event was used.
func _menu_input(event: InputEvent) -> bool:
	var p := get_global_mouse_position()
	if event is InputEventMouseMotion:
		if open_menu.is_empty():
			return false
		var over := _menu_title_at(p)
		if not over.is_empty() and over != open_menu:
			open_menu = over
			_drop_hover = -1
			queue_redraw()
		else:
			var row := _drop_row_at(p)
			if row != _drop_hover:
				_drop_hover = row
		_dropdown.queue_redraw()
		return false
	if event is InputEventKey and event.is_action_pressed("back") and not open_menu.is_empty():
		_close_menu()
		return true
	if not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed:
		return false
	if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		if not open_menu.is_empty():
			_close_menu()
			return true
		return false
	var title := _menu_title_at(p)
	if not title.is_empty():
		open_menu = "" if open_menu == title else title
		_drop_hover = -1
		Sfx.play("click")
		_dropdown.queue_redraw()
		queue_redraw()
		return true
	if not open_menu.is_empty():
		var row := _drop_row_at(p)
		var items: Array = MENU_ITEMS[open_menu]
		if row >= 0 and _item_enabled(items[row][0]):
			var id: String = items[row][0]
			_close_menu()
			Sfx.play("click")
			menu_item.emit(id)
		else:
			_close_menu()
		return true
	for i in WINDOW_BUTTONS.size():
		if _window_box(i).has_point(p):
			Sfx.play("click")
			menu_item.emit(WINDOW_BUTTONS[i])
			return true
	return false


func _close_menu() -> void:
	open_menu = ""
	_drop_hover = -1
	_dropdown.queue_redraw()
	queue_redraw()


func _menu_title_at(p: Vector2) -> String:
	for key in MENUS:
		if (MENUS[key][1] as Rect2).has_point(p):
			return key
	return ""


func _drop_rect() -> Rect2:
	var title: Rect2 = MENUS[open_menu][1]
	var items: Array = MENU_ITEMS[open_menu]
	return Rect2(title.position.x, title.end.y + 1, DROP_W, items.size() * DROP_ROW + 4)


func _drop_row_at(p: Vector2) -> int:
	if open_menu.is_empty() or not _drop_rect().has_point(p):
		return -1
	var row := floori((p.y - _drop_rect().position.y - 2) / DROP_ROW)
	return clampi(row, 0, (MENU_ITEMS[open_menu] as Array).size() - 1)


func _window_box(i: int) -> Rect2:
	return Rect2(598 + i * 13, 2, 11, 10)


## Entries that need a level (restart, undo, redo, how-to) are greyed out on menu screens.
func _item_enabled(id: String) -> bool:
	match id:
		"restart", "howto":
			return not menu_mode
		"undo":
			return not menu_mode and history.can_undo()
		"redo":
			return not menu_mode and history.can_redo()
	return true


func _draw_dropdown() -> void:
	if open_menu.is_empty():
		return
	var r := _drop_rect()
	Px.bevel(_dropdown, r)
	var items: Array = MENU_ITEMS[open_menu]
	for i in items.size():
		var row := Rect2(r.position + Vector2(2, 2 + i * DROP_ROW), Vector2(r.size.x - 4, DROP_ROW))
		var enabled := _item_enabled(items[i][0])
		var hovered := i == _drop_hover and enabled
		if hovered:
			_dropdown.draw_rect(row, Px.NAVY)
		var color := Color.WHITE if hovered else (Px.TEXT if enabled else Px.SHADOW)
		PixelFont.draw(_dropdown, row.position + Vector2(6, 4), items[i][1], color)
		if not (items[i][2] as String).is_empty():
			PixelFont.draw(_dropdown, Vector2(row.end.x - 6 - PixelFont.width(items[i][2]), row.position.y + 4), items[i][2], color)


func _hit_test(p: Vector2) -> String:
	for key in BUTTONS:
		if BUTTONS[key].has_point(p):
			return key
	var swatches := _swatches()
	for i in swatches.size():
		if _swatch_rect(i).has_point(p):
			return "color:%d" % swatches[i]
	return ""


func _swatches() -> Array:
	return ToolController.EDITOR_PALETTE if editor else Mat.PICKABLE


## A palette swatch or colour well: the material, or a small Pip or floppy for the editor markers.
func _draw_swatch(at: Vector2, m: int) -> void:
	if m == ToolController.MARK_PIP:
		draw_rect(Rect2(at, Vector2(16, 16)), Mat.color(Mat.PAPER))
		Player.draw_pip(self, at + Vector2(3, 1), "idle", 1.0)
	elif m == ToolController.MARK_DISK:
		draw_rect(Rect2(at, Vector2(16, 16)), Mat.color(Mat.PAPER))
		GoalIcon.draw_icon(self, at + Vector2(1, 1), 1.0, false)
	else:
		CanvasView.draw_cell(self, at, m)


func _swatch_rect(i: int) -> Rect2:
	return Rect2(62 + i * 24, 325, 18, 18)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Px.FACE)
	_draw_title_bar()
	_draw_menu_bar()
	_draw_tool_bar()
	Px.bevel(self, CANVAS_RECT.grow(2), false)
	_draw_side_panel()
	_draw_palette_bar()
	_draw_status_bar()


func _draw_title_bar() -> void:
	var steps := 32
	for i in steps:
		var color := Px.NAVY.lerp(Px.NAVY_LIGHT, i / float(steps - 1))
		draw_rect(Rect2(i * SCREEN.x / steps, 0, SCREEN.x / steps + 1, 14), color)
	var file := _menu_file if menu_mode else level.file_name
	# Like a real paint program, an asterisk marks a file with unsaved changes.
	if not menu_mode and history != null and history.can_undo():
		file = "*" + file
	PixelFont.draw(self, Vector2(6, 4), "%s - CANVAS.EXE" % file, Color.WHITE)
	for i in 3:
		var box := Rect2(598 + i * 13, 2, 11, 10)
		Px.bevel(self, box)
		var glyph := ["_", "o", "x"][i] as String
		PixelFont.draw(self, box.position + Vector2(3, 1 if i == 0 else 2), glyph, Px.TEXT)


func _draw_menu_bar() -> void:
	for key in MENUS:
		var rect: Rect2 = MENUS[key][1]
		var hovered: bool = open_menu == key
		if hovered:
			draw_rect(rect, Px.NAVY)
		PixelFont.draw(self, rect.position + Vector2(5, 2), MENUS[key][0], Color.WHITE if hovered else Px.TEXT)
	if not menu_mode:
		var text := "Level %d of %d" % [level_index, level_count]
		if editor:
			text = "Level editor"
		elif level_index == 0:
			text = "Testing your file"
		PixelFont.draw(self, Vector2(SCREEN.x - 8 - PixelFont.width(text), 17), text, Px.TEXT)
	draw_rect(Rect2(0, 26, SCREEN.x, 1), Px.SHADOW)
	draw_rect(Rect2(0, 27, SCREEN.x, 1), Px.LIGHT)


func _draw_tool_bar() -> void:
	for key in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		var enabled := _button_enabled(key)
		var selected: bool = not menu_mode and TOOL_NAMES.has(key) and tools.tool == key
		Px.bevel(self, r, not selected, Color("#e4e4e4") if selected else Px.FACE)
		var rows: Array = ICONS[key]
		var size := Px.sprite_size(rows, ICON_SCALE)
		Px.sprite(self, (r.get_center() - size / 2.0 + Vector2(3, 0)).floor(), rows, ICON_COLORS, ICON_SCALE)
		PixelFont.draw(self, r.position + Vector2(3, 3), HOTKEYS[key], Px.TEXT_DIM)
		if not enabled:
			draw_rect(r.grow(-2), Color(Px.FACE, 0.75))
		if _hovered == key and enabled:
			Px.outline(self, r.grow(1), Px.NAVY)
	draw_rect(Rect2(6, 196, 44, 1), Px.SHADOW)
	draw_rect(Rect2(6, 197, 44, 1), Px.LIGHT)


func _button_enabled(key: String) -> bool:
	if menu_mode:
		return false
	match key:
		"undo":
			return history.can_undo()
		"redo":
			return history.can_redo()
		"restart":
			return true
		_:
			return tools.allowed_tools.has(key)


func _draw_side_panel() -> void:
	PixelFont.draw_centered(self, SIDE_CENTER, 34, "INK", Px.TEXT)
	var bar := Rect2(592, 46, 28, 116)
	var flashing := _ink_flash > 0.0 and fmod(_ink_flash, 0.2) < 0.1
	Px.bevel(self, bar, false, Color("#fffdf6"))
	if editor:
		var inner := bar.grow(-2)
		var h := roundf(inner.size.y * minf(editor_ink / float(EDITOR_INK_MAX), 1.0))
		draw_rect(Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), Mat.color(Mat.BLACK))
	elif not menu_mode and history.max_ink > 0:
		var inner := bar.grow(-2)
		var h := roundf(inner.size.y * history.ink / float(history.max_ink))
		var fill := Px.ERROR if flashing else Mat.color(Mat.BLACK)
		draw_rect(Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), fill)
		# Gold line: keep the ink at or above it to save the file with a gold floppy.
		if level != null and level.par > 0 and level.par < history.max_ink:
			var keep := history.max_ink - level.par
			var gy := inner.end.y - roundf(inner.size.y * keep / float(history.max_ink))
			var gold := Color("#f2c14e") if history.ink >= keep else Px.SHADOW
			draw_rect(Rect2(inner.position.x - 4, gy - 1, inner.size.x + 8, 2), gold)
	if flashing:
		Px.outline(self, bar.grow(1), Px.ERROR, 2.0)
	elif _ink_pulse > 0.0 and _ink_pulse < 0.4:
		Px.outline(self, bar.grow(1), Color(Color("#3df0ff"), _ink_pulse / 0.4), 2.0)
	elif _ink_low():
		Px.outline(self, bar.grow(1), Color(Px.ERROR, 0.3 + 0.7 * (0.5 + 0.5 * sin(_low_t * 7.0))), 2.0)
	var ink_text := "-" if menu_mode else str(history.ink)
	if editor:
		ink_text = str(editor_ink)
	PixelFont.draw_centered(self, SIDE_CENTER, 168, ink_text, Px.ERROR if flashing or _ink_low() else Px.TEXT, 2)
	if editor:
		PixelFont.draw_centered(self, SIDE_CENTER, 186, "-/+ ink", Px.TEXT_DIM)
	elif not menu_mode:
		PixelFont.draw_centered(self, SIDE_CENTER, 186, "of %d" % history.max_ink, Px.TEXT_DIM)

	PixelFont.draw_centered(self, SIDE_CENTER, 204, "COLOUR", Px.TEXT)
	var well := Rect2(596, 215, 20, 20)
	Px.bevel(self, well, false)
	if not menu_mode and tools.color >= 0:
		_draw_swatch(well.position + Vector2(2, 2), tools.color)
	else:
		PixelFont.draw_centered(self, SIDE_CENTER, 222, "?", Px.TEXT_DIM)

	PixelFont.draw_centered(self, SIDE_CENTER, 246, "TOOL", Px.TEXT)
	var tool_name: String = "-" if menu_mode else TOOL_NAMES.get(tools.tool, "-")
	PixelFont.draw_centered(self, SIDE_CENTER, 258, tool_name, Px.NAVY)

	var keys := ["Enter test", "Tab world", "Esc  files"] if editor else ["Z  undo", "R  restart", "H  help"]
	for i in keys.size():
		PixelFont.draw_centered(self, SIDE_CENTER, 280 + i * 12, keys[i], Px.TEXT_DIM)


func _draw_palette_bar() -> void:
	PixelFont.draw(self, Vector2(8, 331), "Colours", Px.TEXT)
	var swatches := _swatches()
	for i in swatches.size():
		var m: int = swatches[i]
		var r := _swatch_rect(i)
		Px.bevel(self, r, false)
		var owned := not menu_mode and tools.palette.has(m)
		if owned:
			_draw_swatch(r.position + Vector2(1, 1), m)
		else:
			PixelFont.draw_centered(self, r.get_center().x, r.position.y + 6, "?", Px.TEXT_DIM)
		if owned and tools.color == m:
			Px.outline(self, r.grow(2), Px.NAVY, 2.0)
		elif _hovered == "color:%d" % m:
			Px.outline(self, r.grow(1), Px.NAVY)
	if editor:
		PixelFont.draw(self, Vector2(334, 331), "Ctrl+C copy   Ctrl+V paste", Px.TEXT_DIM)
	elif not menu_mode and tools.allowed_tools.has("picker"):
		PixelFont.draw(self, Vector2(190, 331), "Right-click a coloured pixel to add it here.", Px.TEXT_DIM)


func _draw_status_bar() -> void:
	var main_field := Rect2(2, 346, 500, 13)
	var info_field := Rect2(504, 346, 134, 13)
	Px.bevel(self, main_field, false)
	Px.bevel(self, info_field, false)
	var text := ""
	var color := Px.TEXT
	if not _message.is_empty():
		text = _message
		color = Px.ERROR if _message_is_error else Px.NAVY
	elif menu_mode:
		text = _menu_status
	elif editor and EDITOR_TIPS.has(_hovered):
		text = EDITOR_TIPS[_hovered]
	elif TOOLTIPS.has(_hovered):
		text = TOOLTIPS[_hovered]
	elif _hovered.begins_with("color:"):
		var m := _hovered.substr(6).to_int()
		if m == ToolController.MARK_PIP:
			text = "Pip: click where Pip starts."
		elif m == ToolController.MARK_DISK:
			text = "Floppy disk: click where the file is saved (the goal)."
		else:
			text = Mat.tip(m) if tools.palette.has(m) else "Not in your palette yet. Pick it up from the canvas."
	else:
		text = level.hint
	PixelFont.draw(self, main_field.position + Vector2(4, 3), text, color)
	PixelFont.draw(self, info_field.position + Vector2(4, 3), _hover_info, Px.TEXT_DIM)
