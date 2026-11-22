class_name MenuRouter
extends RefCounted
## Menus and dialogs for the game: the pause menu, the controls panel, the File / Edit / Help
## entries and the OK / Yes-No boxes. It works on the game's state, tools and panels through
## `game`, and remembers what to do when a box closes.

## The game node (game.gd).
var game
var after_dialog := Callable()
var after_cancel := Callable()
var after_controls := Callable()


func _init(p_game) -> void:
	game = p_game


## Esc during play: resume, restart, the file list, home, volume bars and game.controls.
func open_pause(keep_index := false) -> void:
	game.state = game.State.PAUSE
	game.tools.enabled = false
	game.tools.cancel()
	game.pause.open(pause_items(), keep_index)


func pause_items() -> Array:
	return [
		{"id": "resume", "label": "Resume"},
		{"id": "restart", "label": "Restart level"},
		{"id": "files", "label": "Open file list"},
		{"id": "home", "label": "Main menu"},
		{"id": "music", "label": "Music", "value": game.progress.music_volume},
		{"id": "sound", "label": "Sound", "value": game.progress.sound_volume},
		{"id": "shake", "label": "Screen shake", "value": game.progress.shake},
		{"id": "game.controls", "label": "Controls"},
	]


func on_pause_chosen(id: String) -> void:
	match id:
		"resume":
			game._resume_play()
		"restart":
			ask_restart(open_pause.bind(true))
		"files":
			game.show_level_select()
		"home":
			game.show_title()
		"game.controls":
			show_controls(open_pause.bind(true))


func on_slider_changed(id: String, value: int) -> void:
	match id:
		"music":
			game.progress.set_music_volume(value)
			Music.set_volume(value)
		"sound":
			game.progress.set_sound_volume(value)
			Sfx.set_volume(value)
			Sfx.play("click")
		"shake":
			game.progress.set_shake(value)
			game._shake(3.0)


## The keycap game.controls panel; `after` runs when it closes.
func show_controls(after: Callable) -> void:
	game.state = game.State.DIALOG
	game.tools.enabled = false
	after_controls = after
	game.controls.open(game.CONTROL_ROWS)


func on_controls_closed() -> void:
	var after := after_controls
	after_controls = Callable()
	if after.is_valid():
		after.call()


## File / Edit / Help entries and the title-bar boxes. They work on every screen; anything that
## opens a panel returns to the screen it came from.
func on_menu_item(id: String) -> void:
	var back := back_to(game.state)
	match id:
		"levels":
			game.show_level_select()
		"restart":
			ask_restart()
		"home":
			game.show_title()
		"quit":
			game.tools.cancel()
			confirm("Exit", ["Close CANVAS.EXE? Saved files stay saved."], "Exit",
					game.get_tree().quit, back)
		"undo":
			game.tools.undo()
		"redo":
			game.tools.redo()
		"game.controls":
			show_controls(back)
		"solution":
			if game.state == game.State.PLAY:
				game.toggle_solution()
			else:
				game.frame.show_message("Open a file first, then Help > Show solution.")
		"howto":
			if game.state == game.State.PLAY:
				game.show_intro()
			elif game.state == game.State.EDIT:
				game.editor.show_help()
		"game.editor":
			game.editor.open_from_menu()
		"trophies":
			game.tools.cancel()
			var lines := []
			for entry in Trophies.LIST:
				lines.append("%s %s - %s" % ["[X]" if game.progress.has_trophy(entry[0]) else "[ ]", entry[1], entry[2]])
			open_dialog("Trophies  %d / %d" % [game.progress.trophy_count(), Trophies.LIST.size()], lines, "info", back)
		"about":
			game.tools.cancel()
			game._award("about")
			var golds: int = game.progress.gold_count()
			open_dialog("About CANVAS.EXE", [
				"CANVAS.EXE  version 1.0",
				"A platformer inside a paint program.",
				"Made for Synergy '26 Game Dev",
				"by team lowfps:",
				"Sricharan Reddy, Kartheek.",
				"Theme: Pixelated Game.",
				"Art, sound and music: all in code.",
				"Files saved: %d of %d   Gold: %d" % [game.progress.cleared_count(), game.level_paths.size(), golds],
			], "pip", back)
		"minimize":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		"fullscreen":
			game._toggle_fullscreen()


## A callable that returns to `previous` after a panel closes.
func back_to(previous: int) -> Callable:
	if previous == game.State.PLAY:
		return game._resume_play
	if previous == game.State.EDIT:
		return game.editor.resume
	return func() -> void: game.state = previous


## R or the Restart button: ask first, so a stray key doesn't throw the level away.
func ask_restart(back := Callable()) -> void:
	if game.state == game.State.EDIT:
		game.tools.cancel()
		confirm("New file?", ["Start again from a blank file? This drawing is lost."], "New",
				game.editor.new_file, game.editor.resume)
		return
	if game.state != game.State.PLAY and game.state != game.State.PAUSE:
		return
	game.tools.cancel()
	confirm("Restart level?", ["Reload this file from the start? Your edits are lost."],
			"Restart", game.go_to_level.bind(game.level_index, 0.35), back if back.is_valid() else game._resume_play)


func open_dialog(title_text: String, lines: Array, icon: String, after: Callable, top_y := -1.0) -> void:
	game.state = game.State.DIALOG
	game.tools.enabled = false
	after_dialog = after
	after_cancel = after
	game.dialog.open(title_text, lines.filter(func(line): return line != ""), icon, ["OK"], top_y)


## A Yes / No question: `on_yes` runs for the first button, `on_no` for the other.
func confirm(title_text: String, lines: Array, yes_label: String, on_yes: Callable, on_no: Callable) -> void:
	game.state = game.State.DIALOG
	game.tools.enabled = false
	after_dialog = on_yes
	after_cancel = on_no
	game.dialog.open(title_text, lines, "ask", [yes_label, "Cancel"])


func on_dialog_closed() -> void:
	var after: Callable = after_dialog if game.dialog.choice == 0 else after_cancel
	after_dialog = Callable()
	after_cancel = Callable()
	if after.is_valid():
		after.call()
