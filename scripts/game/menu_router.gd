class_name MenuRouter
extends RefCounted
## Menus for the game: the pause menu and the editor's restart check. It works on the
## game's state, tools and panels through `game`.

## The game node (game.gd).
var game
var _new_armed_until := 0


func _init(p_game) -> void:
	game = p_game


## Esc during play: resume, restart, the level list, quit and the volume bars.
func open_pause() -> void:
	game.state = game.State.PAUSE
	game.tools.enabled = false
	game.tools.cancel()
	var items: Array = [
		{"id": "resume", "label": "Resume"},
		{"id": "restart", "label": "Restart"},
		{"id": "files", "label": "Level select"},
		{"id": "controls", "label": "Controls"},
		{"id": "music", "label": "Music", "value": game.progress.music_volume},
		{"id": "sound", "label": "Sound", "value": game.progress.sound_volume},
	]
	if not OS.has_feature("web"):
		items.append({"id": "quit", "label": "Quit"})
	game.pause.open(items)


func on_pause_chosen(id: String) -> void:
	match id:
		"resume":
			game._resume_play()
		"restart":
			game.restart_level()
		"files":
			game.show_level_select()
		"quit":
			game.get_tree().quit()


func on_slider_changed(id: String, value: int) -> void:
	match id:
		"music":
			game.progress.set_music_volume(value)
			Music.set_volume(value)
		"sound":
			game.progress.set_sound_volume(value)
			Sfx.set_volume(value)
			Sfx.play("click")


## R in the editor asks for a second press before it throws the drawing away; in play it restarts at once.
func ask_restart() -> void:
	if game.state == game.State.EDIT:
		game.tools.cancel()
		var now := Time.get_ticks_msec()
		if now < _new_armed_until:
			_new_armed_until = 0
			game.editor.new_file()
		else:
			_new_armed_until = now + 3000
			game.frame.show_message("Press R again to start a blank file.")
	elif game.state == game.State.PLAY:
		game.restart_level()
