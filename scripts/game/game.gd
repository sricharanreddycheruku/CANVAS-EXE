extends Node2D
## Root of CANVAS.EXE. Builds the window, canvas and player in code and runs the
## title -> level list -> level -> "File saved!" flow. Cleared levels are remembered in
## Progress, so any saved level can be replayed from the list.
##
## Screenshot mode, for automated visual checks (arguments after `--`):
##   --level=N  start on level N (0 = title, -1 = level list, -2 = opening scene, -3 = level editor, 99 = ending)   --frames=K  wait K frames
##   --shot=PATH  save a PNG and quit           --hold=ACTION  keep an input action held

enum State { TITLE, SELECT, PLAY, DIALOG, PAUSE, ENDING, INTRO, EDIT }

## The first levels show a ghost cursor doing the first move if the player waits without acting.
const GHOST_HINT := preload("res://scripts/fx/ghost_hint.gd")
const GHOST_LEVELS := 3
const SOLUTION_OVERLAY := preload("res://scripts/fx/solution_overlay.gd")
## After this many deaths in a row, the status bar points at Help > Show solution.
const SOLUTION_AFTER_DEATHS := 4
const TOOL_CURSORS := preload("res://scripts/ui/tool_cursors.gd")
## A newly opened file loads like a low-resolution picture: big blocks that sharpen to pixels.
const MOSAIC_SHADER := preload("res://scripts/fx/mosaic.gdshader")
const MOSAIC_BLOCKS = [16, 8, 4, 2]
const MOSAIC_STEP := 0.08
const CANVAS_ORIGIN := Vector2(56, 30)
const SLOWMO_SCALE := 0.25
const SLOWMO_BLEND := 6.0
const RESTART_DELAY := 0.7
const REWIND_START := 0.18
const REWIND_STEP := 0.06
const JUMP_LOCK_TIME := 0.2
const LEVEL_PATH := "res://levels/%02d.txt"
const PIP_BITS = [Color("#ffffff"), Color("#23222e"), Color("#f2c14e")]
const SHAKE_TIME := 0.25
const WORLD_TRACKS = ["hills", "caves", "blocks", "glitch"]
## Folder shown before each file name in the file list and title card, one per world.
const WORLD_DIRS = ["hills", "caves", "blocks", "glitch"]
const WORLD_NAMES = ["Hills", "Caves", "Blocks", "Glitch"]
## After this many deaths in a row on one level, the status bar shows its hint.
const HINT_AFTER_DEATHS := 2
## The controls as keycaps (see Px.keycap): [keys, label].
const CONTROL_ROWS := [
	[["A", "D", "LEFT", "RIGHT"], "move"],
	[["W", "Space", "UP"], "jump"],
	[["LMB"], "use tool (click own pixel: erase)"],
	[["RMB"], "pick a colour"],
	[["1", "2", "3", "4", "5"], "tools"],
	[["Z"], "undo"],
	[["Y"], "redo"],
	[["R"], "restart the level"],
	[["H"], "level how-to"],
	[["G"], "show the solution (when stuck)"],
	[["F11"], "fullscreen (or Alt+Enter)"],
	[["N", "P"], "next / previous file"],
	[["Esc"], "pause"],
]

var model := CanvasModel.new()
var history := History.new()
var level: LevelData
var level_paths: Array[String] = []
var level_names: Array[String] = []
var level_pars: Array[int] = []
var level_worlds: Array[int] = []
var level_datas: Array = []
var _seen_ink := 0
## Attract mode: after this long idle on the title, the game plays a demo by itself.
const ATTRACT_AFTER := 25.0
const ATTRACT_DEMO := preload("res://scripts/game/attract_demo.gd")
const TROPHY_TOAST := preload("res://scripts/ui/trophy_toast.gd")
var demo: Node2D
var toast: Node2D
var title_idle := 0.0
## Where refunded ink drops land: the top of the ink meter, in screen space.
const INK_METER_TOP := Vector2(606, 60)
var progress := Progress.new()
var level_index := 0
## --nointro (screenshots): never open the how-to box.
var _no_intro := false
const SAVE_BEAT := 0.45
## The picture tile the last save brought back (-1: none new), and the picture itself, made once.
var _restored_tile := -1
var _landscape_tex: ImageTexture
var state := State.TITLE
var time_scale := 1.0

var frame: WindowFrame
var view: CanvasView
var title: TitleScreen
var level_select: LevelSelect
var goal_icon: GoalIcon
var player: Player
var tools: ToolController
var fx: FxLayer
var ghost: Node2D
var solution: Node2D
## The level whose solution was shown: no gold floppy for it until another level is loaded.
var _solution_level := -1
var _dust_t := 0.0
## Counts down to the next step of the rewind that undoes the player's strokes after a death.
var _rewind_in := INF
var _rewind_pitch := 0.0
## The cursor now showing ("tool@scale"), so it is only swapped when something changes.
var _cursor_key := ""
var mosaic: ColorRect
var _mosaic_pending := false
var _mosaic_t := INF
var dialog: DialogBox
var pause: PauseMenu
var transition: Transition
var controls: ControlsPanel
var ending: EndingScreen
var cold_open: ColdOpen
var world: Node2D
var glitch_layer: GlitchLayer
var bug_layer: BugLayer
## The current level's moving parts (power, bugs, the Glitch), or null outside play.
var rules: LevelRules

var _jump_lock := 0.0
var _death_token := 0
var _deaths := 0
var _intros_seen := {}
var _after_dialog := Callable()
var _after_cancel := Callable()
var _after_controls := Callable()
var _start_level := 0
var _has_level_arg := false
var _shot_path := ""
var _shot_frames := 30
var _held_actions: Array[String] = []
var _frame_count := 0
var _shake_time := 0.0
var _shake_strength := 0.0
## Seconds of play in the current level (slowed time counts slowed), for the best-time record.
var _level_time := 0.0
var editor := LevelEditor.new(self)
var timelapse := Timelapse.new(self)


func _ready() -> void:
	_fit_window()
	InputSetup.register()
	progress.load_from_disk()
	Sfx.set_volume(progress.sound_volume)
	Music.set_volume(progress.music_volume)
	_find_levels()
	_build_scene()
	_parse_args()
	if _start_level == -2 or (not _has_level_arg and not progress.intro_seen):
		show_cold_open()
	elif _start_level == 99:
		_show_ending()
	elif _start_level == -3:
		editor.show()
	elif _start_level > 0:
		load_level(_start_level)
	elif _start_level < 0:
		show_level_select()
	else:
		show_title()


func _find_levels() -> void:
	for i in range(1, 100):
		var path := LEVEL_PATH % i
		if not FileAccess.file_exists(path):
			break
		level_paths.append(path)
		var errors: Array[String] = []
		var data := LevelLoader.load_file(path, errors)
		level_names.append("%s/%s" % [WORLD_DIRS[data.world - 1], data.file_name])
		level_pars.append(data.par)
		level_worlds.append(data.world)
		level_datas.append(data)


func _build_scene() -> void:
	frame = WindowFrame.new()
	add_child(frame)

	world = Node2D.new()
	world.name = "World"
	world.position = CANVAS_ORIGIN
	add_child(world)
	view = CanvasView.new()
	view.model = model
	world.add_child(view)
	glitch_layer = GlitchLayer.new()
	glitch_layer.model = model
	glitch_layer.spoke.connect(func(): Sfx.play("glitch", 1.7, -12.0))
	world.add_child(glitch_layer)
	title = TitleScreen.new()
	world.add_child(title)
	cold_open = ColdOpen.new()
	cold_open.visible = false
	world.add_child(cold_open)
	cold_open.finished.connect(_on_cold_open_finished)
	ending = EndingScreen.new()
	ending.visible = false
	world.add_child(ending)
	level_select = LevelSelect.new()
	level_select.visible = false
	world.add_child(level_select)
	bug_layer = BugLayer.new()
	world.add_child(bug_layer)
	goal_icon = GoalIcon.new()
	world.add_child(goal_icon)
	player = Player.new()
	player.model = model
	world.add_child(player)
	tools = ToolController.new()
	world.add_child(tools)
	fx = FxLayer.new()
	world.add_child(fx)
	ghost = GHOST_HINT.new()
	world.add_child(ghost)
	solution = SOLUTION_OVERLAY.new()
	world.add_child(solution)
	mosaic = ColorRect.new()
	mosaic.size = Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL
	mosaic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = MOSAIC_SHADER
	mosaic.material = mat
	mosaic.visible = false
	world.add_child(mosaic)
	world.add_child(timelapse.badge)

	dialog = DialogBox.new()
	dialog.visible = false
	add_child(dialog)
	pause = PauseMenu.new()
	pause.visible = false
	add_child(pause)
	pause.chosen.connect(_on_pause_chosen)
	pause.slider_changed.connect(_on_slider_changed)
	controls = ControlsPanel.new()
	controls.visible = false
	add_child(controls)
	controls.closed.connect(_on_controls_closed)
	transition = Transition.new()
	transition.visible = false
	transition.bg = Px.FACE
	transition.checker = Color("#b4b4b4")
	transition.fg = Px.TEXT
	transition.accent = Px.NAVY
	add_child(transition)
	toast = TROPHY_TOAST.new()
	add_child(toast)
	# Last child, so it sees input before the dialog and the transition and can end the demo.
	demo = ATTRACT_DEMO.new()
	demo.game = self
	add_child(demo)

	player.jumped.connect(_on_jumped)
	player.landed.connect(_on_landed)
	player.bounced.connect(_on_bounced)
	player.swam.connect(Sfx.play.bind("swim"))
	player.splashed.connect(_on_splashed)
	player.died.connect(_on_player_died)
	player.reached_goal.connect(_on_level_saved)
	tools.sfx.connect(Sfx.play)
	tools.message.connect(frame.show_message)
	tools.ink_short.connect(_on_ink_short)
	tools.edited.connect(_on_edited)
	tools.undone.connect(func(refund: int): if refund > 0: _award("refund"))
	tools.squashed.connect(_award.bind("squash"))
	tools.state_changed.connect(frame.queue_redraw)
	tools.hover_info.connect(frame.set_hover_info)
	frame.tool_pressed.connect(tools.select_tool)
	frame.color_pressed.connect(tools.select_color)
	frame.undo_pressed.connect(tools.undo)
	frame.redo_pressed.connect(tools.redo)
	frame.restart_pressed.connect(_ask_restart)
	frame.menu_item.connect(_on_menu_item)
	level_select.level_chosen.connect(go_to_level)
	level_select.locked_clicked.connect(_on_locked_clicked)
	level_select.editor_chosen.connect(editor.open_from_menu)
	tools.marker_placed.connect(editor.on_marker_placed)
	dialog.closed.connect(_on_dialog_closed)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--level="):
			_start_level = value.to_int()
			_has_level_arg = true
		elif arg.begins_with("--frames="):
			_shot_frames = value.to_int()
		elif arg.begins_with("--shot="):
			_shot_path = value
		elif arg.begins_with("--hold="):
			_held_actions.append(value)
		elif arg == "--nointro":
			_no_intro = true


## Changes level with the screen transition: blocks wipe in, a title card, then the level.
func go_to_level(index: int, hold := 0.8) -> void:
	if transition.is_busy():
		return
	var label := ""
	var title := "Opening file"
	if index == 0 and editor.current != null:
		label = "my_drawings/" + editor.current.file_name
	else:
		if level_paths.is_empty():
			return
		index = clampi(index, 1, level_paths.size())
		label = level_names[index - 1]
		# The first file of each world gets a world card and a longer hold.
		var world := level_worlds[index - 1]
		if index == 1 or level_worlds[index - 2] != world:
			title = "World %d - %s" % [world, WORLD_NAMES[world - 1]]
			if hold > 0.0:
				hold = maxf(hold, 1.4)
	state = State.DIALOG
	Sfx.play("click")
	_mosaic_pending = true
	transition.play(title, label, load_level.bind(index), hold)


## Level 0 is the level editor's own file.
func load_level(index: int) -> void:
	var errors: Array[String] = []
	if index == 0 and editor.current != null:
		level_index = 0
		level = LevelLoader.parse(LevelLoader.to_text(editor.current), errors)
		level.hint = "Your own file! Esc goes back to the level editor."
	else:
		if level_paths.is_empty():
			return
		level_index = clampi(index, 1, level_paths.size())
		level = LevelLoader.load_file(level_paths[level_index - 1], errors)
	_deaths = 0
	if level_index != _solution_level or index == 0:
		_solution_level = -1
	for error in errors:
		push_error(error)
	model.load_cells(level.cells)
	history = History.new(level.ink)
	history.ink_changed.connect(_on_ink_changed)
	player.goal_cell = level.goal
	player.spawn(level.spawn)
	rules = LevelRules.new(level, model)
	view.world = level.world
	view.sketch = Sketches.build(level.cells, level.world, hash(level.file_name), [level.spawn, level.goal])
	rules.step(model, player.rect(), 0.0)
	bug_layer.bugs = rules.bugs
	bug_layer.visible = true
	glitch_layer.core_start = rules.core_start()
	glitch_layer.dying = -1.0
	glitch_layer.reset_speech()
	glitch_layer.player = player
	glitch_layer.rules = rules
	glitch_layer.tear = 0.0
	glitch_layer.visible = true
	player.goal_open = rules.goal_open
	goal_icon.sealed = not rules.goal_open
	goal_icon.cell = level.goal
	goal_icon.visible = true
	title.visible = false
	level_select.visible = false
	ending.visible = false
	cold_open.visible = false
	Music.play("boss" if rules.core_start() > 0 else WORLD_TRACKS[level.world - 1])
	tools.enabled = true
	tools.free_edit = false
	tools.setup(level, model, history, player)
	tools.bugs = rules.bugs
	fx.clear()
	_seen_ink = history.ink
	timelapse.begin(model.cells_copy())
	solution.setup(level.bot if level_index >= 1 else [])
	solution.visible = _solution_level == level_index
	ghost.setup(level.bot[0] if level_index >= 1 and level_index <= GHOST_LEVELS and not level.bot.is_empty() \
			and not progress.is_cleared(level_index) else "")
	frame.editor = false
	frame.set_level(level, level_index, level_paths.size(), history, tools)
	state = State.PLAY
	time_scale = 1.0
	_level_time = 0.0
	_jump_lock = JUMP_LOCK_TIME
	_death_token += 1
	if level_index > 0 and not _no_intro and not _intros_seen.has(level_index) and not progress.is_cleared(level_index):
		_intros_seen[level_index] = true
		show_intro()


## Opens the level's how-to dialog, if it has one.
func show_intro() -> void:
	if level.intro.is_empty():
		frame.show_message(level.hint)
		return
	var title_text := level.intro_title if not level.intro_title.is_empty() else "How to play"
	_open_dialog(title_text, level.intro, "info", _resume_play)


func restart_level() -> void:
	load_level(level_index)


func show_title() -> void:
	_enter_menu(State.TITLE)
	title.visible = true
	title.crowned = progress.gold_count() >= level_paths.size()
	Music.play("title")
	frame.set_menu("welcome.pxl", "Welcome to CANVAS.EXE! Click anywhere or press Enter to start.")


## First launch only: the drawing gets eaten, then the logo drops onto the title screen.
## A soft pad and glitch crackles play until the title music starts.
func show_cold_open() -> void:
	_enter_menu(State.INTRO)
	Music.play("intro")
	_load_blank()
	cold_open.start()
	frame.set_menu("landscape.pxl", "Press any key to skip.")


func _on_cold_open_finished() -> void:
	if state != State.INTRO:
		return
	progress.mark_intro_seen()
	show_title()


## The "Open file" list: replay any saved level, or continue with the next new one.
func show_level_select() -> void:
	_enter_menu(State.SELECT)
	level_select.setup(level_names, progress, level_pars, level_datas)
	level_select.visible = true
	Music.play("title")
	frame.set_menu("Open file", "Click a file to open it. Saved files can be replayed any time.")


## Empty canvas, so the title ground does not show under a full-screen picture.
func _load_blank() -> void:
	var blank := PackedByteArray()
	blank.resize(CanvasModel.W * CanvasModel.H)
	model.load_cells(blank)


func _enter_menu(new_state: State) -> void:
	if state == State.EDIT and new_state != State.EDIT:
		editor.save()
	state = new_state
	timelapse.step_index = -1
	frame.editor = false
	tools.free_edit = false
	_death_token += 1
	model.load_cells(_title_cells())
	title.visible = false
	level_select.visible = false
	ending.visible = false
	cold_open.visible = false
	pause.close()
	controls.visible = false
	player.visible = false
	goal_icon.visible = false
	rules = null
	view.world = 0
	view.sketch = null
	glitch_layer.visible = false
	bug_layer.bugs = null
	tools.bugs = null
	tools.enabled = false
	tools.cancel()
	fx.clear()
	ghost.setup("")
	solution.visible = false


## A little decorative scene under the title: ground with a spring, hot pixels and water.
func _title_cells() -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(CanvasModel.W * CanvasModel.H)
	for x in CanvasModel.W:
		for y in [16, 17]:
			cells[y * CanvasModel.W + x] = Mat.BLACK
	for x in range(3, 7):
		cells[16 * CanvasModel.W + x] = Mat.RED
	for x in range(24, 29):
		cells[16 * CanvasModel.W + x] = Mat.BLUE
	cells[15 * CanvasModel.W + 13] = Mat.GREEN
	cells[15 * CanvasModel.W + 18] = Mat.LOCKED
	return cells


func _process(delta: float) -> void:
	_jump_lock = maxf(_jump_lock - delta, 0.0)
	_update_shake(delta)
	_rewind(delta)
	_update_cursor()
	_update_mosaic(delta)
	timelapse.update(delta)
	if state == State.TITLE and not demo.running and not transition.is_busy() and not dialog.is_open:
		title_idle += delta
		if title_idle >= ATTRACT_AFTER:
			title_idle = 0.0
			demo.start()
	elif not demo.running:
		title_idle = 0.0
	ghost.tick(delta, state == State.PLAY and not transition.is_busy(),
			history != null and (history.can_undo() or tools.is_stroking()
			or (level != null and tools.palette.size() > level.colors.size())))
	editor.tick(delta)
	if _shot_path.is_empty():
		return
	for action in _held_actions:
		Input.action_press(action)
	_frame_count += 1
	if _frame_count == _shot_frames:
		_save_screenshot()


func _physics_process(delta: float) -> void:
	if transition.is_busy():
		return
	if state != State.PLAY:
		return
	var target := SLOWMO_SCALE if tools.is_stroking() else 1.0
	time_scale = move_toward(time_scale, target, delta * SLOWMO_BLEND)
	player.move_axis = Input.get_axis("move_left", "move_right")
	player.jump_pressed = Input.is_action_just_pressed("jump") and _jump_lock <= 0.0
	player.jump_held = Input.is_action_pressed("jump")
	player.looking_up = tools.is_stroking()
	player.step(delta * time_scale)
	_run_dust(delta * time_scale)
	_level_time += delta
	if rules != null and player.alive:
		_show_events(rules.step(model, player.rect(), delta * time_scale))


## Sound, shake and particles for what the level's moving parts did this frame.
func _show_events(events: Dictionary) -> void:
	if events["door"] != 0:
		Sfx.play("power" if events["door"] > 0 else "door")
	for cell in events["burnt"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 8), [Mat.shade(Mat.CORE), Mat.color(Mat.GLITCH), Mat.color(Mat.RED)], 8, 120.0)
	if not (events["burnt"] as Array).is_empty():
		Sfx.play("burn", randf_range(0.9, 1.2))
		_shake(3.0)
		glitch_layer.flash = 0.15
		glitch_layer.hurt = 0.5
		if rules.core_start() > 0 and glitch_layer.dying < 0.0 and glitch_layer.since_said() > 1.2:
			var nervous := glitch_layer.health <= GlitchLayer.LOW_HEALTH and randf() < 0.5
			glitch_layer.say(GlitchLayer.LOW_LINES if nervous else GlitchLayer.HURT_LINES)
	if not (events["spread"] as Array).is_empty():
		Sfx.play("glitch", randf_range(0.8, 1.2), -4.0)
		glitch_layer.flash = 0.08
		if rules.core_start() > 0:
			_shake(1.0)
	if events["phase"] > 0:
		Sfx.play("glitch", 0.45, 2.0)
		Sfx.play("burn", 0.6)
		_shake(6.0)
		glitch_layer.tear = GlitchLayer.TEAR_TIME
		glitch_layer.say(GlitchLayer.PHASE_LINES[events["phase"]])
		if events["phase"] == 2:
			frame.show_message("GLITCH.EXE spits corruption now! Stay under water, then burn the next layer.")
		else:
			frame.show_message("Last layer! It spits and spreads faster now. Burn it!")
	if events["spat"]:
		Sfx.play("glitch", 1.8, -6.0)
	for cell in events["landed"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 8), [Mat.shade(Mat.CORE), Mat.color(Mat.GLITCH)], 12, 110.0)
		Sfx.play("crunch", 0.7)
	for cell in events["splashed"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 4), [Mat.color(Mat.BLUE), Color.WHITE], 10, 90.0)
		Sfx.play("swim", 1.3, -3.0)
	for cell in events["eaten"]:
		Sfx.play("crunch", randf_range(0.9, 1.3), -3.0)
		fx.pop(cell, Mat.color(Mat.BLACK))
	for cell in events["bug_died"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 8), [BugLayer.COLORS["g"], BugLayer.COLORS["G"]], 10, 90.0)
	if events["defeated"]:
		player.goal_open = true
		goal_icon.sealed = false
		glitch_layer.die()
		glitch_layer.core_start = 0
		Sfx.play("boss_dead")
		_shake(6.0)
		var core_at := (glitch_layer.death_center() + Vector2(0.5, 0.5)) * CanvasModel.CELL
		fx.burst(core_at, [Mat.shade(Mat.CORE), Mat.color(Mat.GLITCH), Color("#f2c14e")], 60, 220.0)
		frame.show_message("GLITCH.EXE has stopped responding. The floppy disk is free: save the file!")
	if events["bitten"]:
		player.kill()


func _unhandled_input(event: InputEvent) -> void:
	if timelapse.is_playing():
		var pressed: bool = (event is InputEventKey and event.pressed and not event.is_echo()) \
				or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		if pressed:
			get_viewport().set_input_as_handled()
			timelapse.end()
		return
	match state:
		State.INTRO:
			var key: bool = event is InputEventKey and event.pressed and not event.is_echo()
			var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
			if key or click:
				get_viewport().set_input_as_handled()
				cold_open.skip()
		State.TITLE:
			var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
			if event.is_action_pressed("confirm") or clicked:
				get_viewport().set_input_as_handled()
				Sfx.play("click")
				show_level_select()
			elif event.is_action_pressed("back"):
				get_tree().quit()
		State.SELECT:
			if event.is_action_pressed("confirm"):
				go_to_level(progress.next_level(level_paths.size()))
			elif event.is_action_pressed("back"):
				show_title()
			elif event is InputEventKey and event.pressed and not event.is_echo() \
					and (event as InputEventKey).physical_keycode == KEY_E:
				editor.open_from_menu()
		State.EDIT:
			editor.handle_input(event)
		State.ENDING:
			if event.is_action_pressed("confirm") or event.is_action_pressed("back") \
					or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
				get_viewport().set_input_as_handled()
				show_level_select()
		State.PLAY:
			if event.is_action_pressed("undo"):
				tools.undo()
			elif event.is_action_pressed("redo"):
				tools.redo()
			elif event.is_action_pressed("restart"):
				_ask_restart()
			elif event.is_action_pressed("help"):
				show_intro()
			elif event.is_action_pressed("solution"):
				toggle_solution()
			elif level_index == 0 and (event.is_action_pressed("back") or event.is_action_pressed("next_level") \
					or event.is_action_pressed("prev_level")):
				if event.is_action_pressed("back"):
					editor.show()
			elif event.is_action_pressed("next_level"):
				if level_index < level_paths.size() and progress.is_unlocked(level_index + 1):
					go_to_level(level_index + 1, 0.5)
				elif level_index < level_paths.size():
					_on_locked_clicked(level_index + 1)
				else:
					Sfx.play("error")
			elif event.is_action_pressed("prev_level"):
				go_to_level(level_index - 1, 0.5)
			elif event.is_action_pressed("back"):
				_open_pause()
			else:
				for i in ToolController.TOOLS.size():
					if event.is_action_pressed("tool_%d" % (i + 1)):
						tools.select_tool(ToolController.TOOLS[i])


func _on_ink_changed(_ink: int, _max_ink: int) -> void:
	frame.queue_redraw()


func _on_edited(cells: Array, origin: Vector2i) -> void:
	if state == State.PLAY:
		var mats: Array[int] = []
		for cell in cells:
			mats.append(model.get_cell(cell))
		timelapse.record(cells, mats)
	if state == State.EDIT:
		editor.mark_dirty()
	elif history.ink > _seen_ink and not cells.is_empty():
		var center := Vector2.ZERO
		for cell in cells:
			center += CanvasModel.cell_rect(cell).get_center()
		center /= cells.size()
		var meter := INK_METER_TOP - world.position
		fx.ink_drops(center, meter, clampi((history.ink - _seen_ink) * 2, 3, 10), 0.05)
		frame.pulse_ink()
	_seen_ink = history.ink
	for cell in cells:
		var m := model.get_cell(cell)
		var color := Mat.color(m) if m != Mat.PAPER else Px.SHADOW
		fx.pop(cell, color, Vector2(cell - origin).length() * 0.012)
	frame.queue_redraw()


func _on_ink_short(needed: int, have: int, is_fill: bool) -> void:
	frame.flash_ink()
	if not is_fill:
		frame.show_message("Out of ink! Press Z to undo an edit and get its ink back.", true)
		return
	_open_dialog("Error", [
		"Out of ink!",
		"This fill needs %d ink, you have %d." % [needed, have],
		"Fills spread to every connected pixel. Close the area off first?",
	], "error", _resume_play)


func _shake(strength: float) -> void:
	_shake_strength = strength * progress.shake / 10.0
	_shake_time = SHAKE_TIME


## Jolts the canvas, decaying over SHAKE_TIME. The canvas is the World node, so Pip and the pixels move together.
func _update_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		world.position = CANVAS_ORIGIN
		return
	_shake_time = maxf(_shake_time - delta, 0.0)
	var amount := _shake_strength * _shake_time / SHAKE_TIME
	var jolt := Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	world.position = CANVAS_ORIGIN + jolt.round()


func _on_player_died() -> void:
	_deaths += 1
	Sfx.play("death")
	_shake(4.0)
	fx.dissolve(player.position, player.current_rows(), Player.COLORS, player.facing < 0)
	fx.burst(player.center(), PIP_BITS, 16)
	tools.cancel()
	tools.enabled = false
	_death_token += 1
	_rewind_in = REWIND_START
	_rewind_pitch = 0.0
	get_tree().create_timer(RESTART_DELAY).timeout.connect(_restart_after_death.bind(_death_token))


## While Pip is gone, the strokes come off the canvas one by one, newest first, like holding Undo.
func _rewind(delta: float) -> void:
	if state != State.PLAY or player.alive or history == null or not history.can_undo():
		_rewind_in = INF
		return
	_rewind_in -= delta
	if _rewind_in > 0.0:
		return
	_rewind_in = REWIND_STEP
	var cmd := history.undo(model)
	_rewind_pitch += 0.08
	Sfx.play("click", 1.0 + _rewind_pitch, -4.0)
	for i in cmd.cells.size():
		var id: int = cmd.after[i]
		fx.pop(cmd.cells[i], Mat.color(id) if id != Mat.PAPER else Mat.color(cmd.before[i]), i * 0.01)


func _on_landed() -> void:
	Sfx.play("land", 1.0, -6.0)
	var feet := Vector2(player.center().x, player.rect().end.y)
	fx.burst(feet, [Px.SHADOW, Mat.color(Mat.PAPER)], 6, 50.0)


func _on_jumped() -> void:
	Sfx.play("jump")
	var feet := Vector2(player.center().x, player.rect().end.y)
	fx.burst(feet, [Px.SHADOW, Mat.color(Mat.PAPER)], 4, 40.0)


func _on_splashed() -> void:
	_award("splash")
	Sfx.play("swim", 0.7)
	var at := Vector2(player.center().x, player.rect().end.y - 2)
	fx.burst(at, [Mat.color(Mat.BLUE), Mat.shade(Mat.BLUE), Color.WHITE], 14, 110.0)


## Small puffs kick up behind Pip's feet while running on the ground.
func _run_dust(dt: float) -> void:
	if not player.on_floor or not player.alive or absf(player.velocity.x) < 40.0:
		_dust_t = 0.0
		return
	_dust_t -= dt
	if _dust_t <= 0.0:
		_dust_t = 0.18
		var back := player.rect().position.x if player.velocity.x > 0 else player.rect().end.x
		fx.burst(Vector2(back, player.rect().end.y - 1), [Px.SHADOW], 2, 25.0)


func _on_bounced() -> void:
	Sfx.play("spring")
	var feet := Vector2(player.center().x, player.rect().end.y)
	fx.burst(feet, [Mat.color(Mat.GREEN), Mat.shade(Mat.GREEN), Color.WHITE], 14, 130.0)
	_shake(1.5)


func _restart_after_death(token: int) -> void:
	if token == _death_token and state == State.PLAY:
		var deaths := _deaths
		restart_level()
		_deaths = deaths
		if _deaths >= SOLUTION_AFTER_DEATHS and solution.has_solution() and not solution.visible:
			frame.show_message("Stuck? Press G to see the solution (no gold floppy then).")
		elif _deaths >= HINT_AFTER_DEATHS and not level.hint.is_empty():
			frame.show_message("Hint: " + level.hint)


## A locked file asks before opening, so anyone short on time can still jump ahead.
func _on_locked_clicked(index: int) -> void:
	Sfx.play("error")
	if index < 1 or index > level_paths.size():
		return
	tools.cancel()
	_confirm("Locked file", ["%s is locked until the file before it is saved." % level_names[index - 1].get_file(),
			"Open it anyway?"], "Open", go_to_level.bind(index, 0.5), _back_to(state))


## G: shows or hides the level's solution. Seeing it costs the gold floppy for this file.
func toggle_solution() -> void:
	if not solution.has_solution():
		Sfx.play("error")
		frame.show_message("No solution for this file. You're on your own!")
		return
	solution.visible = not solution.visible
	Sfx.play("click")
	if solution.visible:
		_solution_level = level_index
		frame.show_message("Solution: follow the numbered pixels. G hides it.")


## Unlocks a trophy and shows the toast. The title demo plays by itself, so only "hands_off" counts there.
func _award(id: String) -> void:
	if demo.running and id != "hands_off":
		return
	if progress.unlock_trophy(id):
		toast.push(Trophies.name_of(id))


## Leaves attract mode and goes back to the title.
func end_demo() -> void:
	demo.stop()
	transition.cancel_pending()
	title_idle = 0.0
	show_title()


func _on_level_saved() -> void:
	tools.cancel()
	if demo.running:
		_shake(2.0)
		fx.burst(Vector2(level.goal * CanvasModel.CELL) + Vector2(8, 8),
				[Mat.color(Mat.RED), Mat.color(Mat.GREEN), Mat.color(Mat.BLUE), Color("#f2c14e")], 40, 180.0)
		Sfx.play("save")
		return
	if level_index == 0:
		editor.on_file_saved()
		return
	var used := history.max_ink - history.ink
	var gold := level.par > 0 and used <= level.par and _solution_level != level_index
	var had_gold := progress.has_gold(level_index)
	_restored_tile = -1 if progress.is_cleared(level_index) else Landscape.tile_for_level(level_index)
	var record := progress.record_save(level_index, gold, _level_time)
	_award("first_save")
	if gold:
		_award("gold")
	if _level_time < 10.0:
		_award("speedy")
	if level_index == level_paths.size():
		_award("boss")
	if progress.gold_count() >= level_paths.size():
		_award("perfect")
	_shake(3.0)
	var confetti := [Mat.color(Mat.RED), Mat.color(Mat.GREEN), Mat.color(Mat.BLUE), Color("#f2c14e")]
	fx.burst(Vector2(level.goal * CanvasModel.CELL) + Vector2(8, 8), confetti, 70, 220.0)
	fx.rain(confetti, 90)
	fx.flash(Color.WHITE, 0.25)
	goal_icon.spin()
	Sfx.play("pick", 1.5, -4.0)
	# A short beat to enjoy the save before the box opens.
	var saved_index := level_index
	await get_tree().create_timer(SAVE_BEAT).timeout
	if state != State.PLAY or level_index != saved_index or not player.won:
		return
	var last := level_index >= level_paths.size()
	timelapse.finish(model.cells_copy(), [
		"%s was saved!" % level.file_name,
		"Ink used: %d of %d   Time: %s%s" % [used, history.max_ink, LevelSelect._clock(_level_time), "  (best!)" if record else ""],
		_gold_line(gold, had_gold),
		"That was the last file!" if last else "Click OK for the next file.",
	])
	dialog.start_save(level.file_name, gold, gold and not had_gold)


## Puts the drawing on the open "File saved" box: one tile back for every saved file. The tile this
## save brought back wipes in the first time the box opens.
func attach_restored_picture() -> void:
	if level_index < 1 or level_paths.size() != Landscape.TILES:
		return
	if _landscape_tex == null:
		_landscape_tex = ImageTexture.create_from_image(Landscape.make())
	var back: Array[bool] = []
	back.resize(Landscape.TILES)
	for i in range(1, level_paths.size() + 1):
		if progress.is_cleared(i):
			back[Landscape.tile_for_level(i)] = true
	dialog.attach_picture(_landscape_tex, back, _restored_tile)
	_restored_tile = -1


func _gold_line(gold: bool, had_gold: bool) -> String:
	if level.par <= 0:
		return ""
	if _solution_level == level_index and not had_gold:
		return "No gold this time: you looked at the solution."
	if gold:
		return "Gold floppy kept!" if had_gold else "GOLD FLOPPY! You saved it with %d ink or less." % level.par
	return "Gold floppy: save it using %d ink or less." % level.par


func _on_saved_ok() -> void:
	if level_index < level_paths.size():
		go_to_level(level_index + 1)
		return
	_show_ending()


func _show_ending() -> void:
	_enter_menu(State.ENDING)
	_load_blank()
	ending.visible = true
	ending.crowned = progress.gold_count() >= level_paths.size()
	ending.start()
	var golds := progress.gold_count()
	ending.stats = "%d of %d files saved, %d gold %s" % [progress.cleared_count(), level_paths.size(), golds,
			"floppy" if golds == 1 else "floppies"]
	Music.play("ending")
	frame.set_menu("THE END", "Every file is saved. Press Enter to open the file list.")


## Esc during play: resume, restart, the file list, home, volume bars and controls.
func _open_pause(keep_index := false) -> void:
	state = State.PAUSE
	tools.enabled = false
	tools.cancel()
	pause.open(_pause_items(), keep_index)


func _pause_items() -> Array:
	return [
		{"id": "resume", "label": "Resume"},
		{"id": "restart", "label": "Restart level"},
		{"id": "files", "label": "Open file list"},
		{"id": "home", "label": "Main menu"},
		{"id": "music", "label": "Music", "value": progress.music_volume},
		{"id": "sound", "label": "Sound", "value": progress.sound_volume},
		{"id": "shake", "label": "Screen shake", "value": progress.shake},
		{"id": "controls", "label": "Controls"},
	]


func _on_pause_chosen(id: String) -> void:
	match id:
		"resume":
			_resume_play()
		"restart":
			_ask_restart(_open_pause.bind(true))
		"files":
			show_level_select()
		"home":
			show_title()
		"controls":
			show_controls(_open_pause.bind(true))


func _on_slider_changed(id: String, value: int) -> void:
	match id:
		"music":
			progress.set_music_volume(value)
			Music.set_volume(value)
		"sound":
			progress.set_sound_volume(value)
			Sfx.set_volume(value)
			Sfx.play("click")
		"shake":
			progress.set_shake(value)
			_shake(3.0)


## The keycap controls panel; `after` runs when it closes.
func show_controls(after: Callable) -> void:
	state = State.DIALOG
	tools.enabled = false
	_after_controls = after
	controls.open(CONTROL_ROWS)


func _on_controls_closed() -> void:
	var after := _after_controls
	_after_controls = Callable()
	if after.is_valid():
		after.call()


## File / Edit / Help entries and the title-bar boxes. They work on every screen; anything that
## opens a panel returns to the screen it came from.
func _on_menu_item(id: String) -> void:
	var back := _back_to(state)
	match id:
		"levels":
			show_level_select()
		"restart":
			_ask_restart()
		"home":
			show_title()
		"quit":
			tools.cancel()
			_confirm("Exit", ["Close CANVAS.EXE? Saved files stay saved."], "Exit",
					get_tree().quit, back)
		"undo":
			tools.undo()
		"redo":
			tools.redo()
		"controls":
			show_controls(back)
		"solution":
			if state == State.PLAY:
				toggle_solution()
			else:
				frame.show_message("Open a file first, then Help > Show solution.")
		"howto":
			if state == State.PLAY:
				show_intro()
			elif state == State.EDIT:
				editor.show_help()
		"editor":
			editor.open_from_menu()
		"trophies":
			tools.cancel()
			var lines := []
			for entry in Trophies.LIST:
				lines.append("%s %s - %s" % ["[X]" if progress.has_trophy(entry[0]) else "[ ]", entry[1], entry[2]])
			_open_dialog("Trophies  %d / %d" % [progress.trophy_count(), Trophies.LIST.size()], lines, "info", back)
		"about":
			tools.cancel()
			_award("about")
			var golds := progress.gold_count()
			_open_dialog("About CANVAS.EXE", [
				"CANVAS.EXE  version 1.0",
				"A platformer inside a paint program.",
				"Made for Synergy '26 Game Dev",
				"by team lowfps:",
				"Sricharan Reddy, Kartheek.",
				"Theme: Pixelated Game.",
				"Art, sound and music: all in code.",
				"Files saved: %d of %d   Gold: %d" % [progress.cleared_count(), level_paths.size(), golds],
			], "pip", back)
		"minimize":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		"fullscreen":
			_toggle_fullscreen()


## A callable that returns to `previous` after a panel closes.
func _back_to(previous: State) -> Callable:
	if previous == State.PLAY:
		return _resume_play
	if previous == State.EDIT:
		return editor.resume
	return func() -> void: state = previous


## R or the Restart button: ask first, so a stray key doesn't throw the level away.
func _ask_restart(back := Callable()) -> void:
	if state == State.EDIT:
		tools.cancel()
		_confirm("New file?", ["Start again from a blank file? This drawing is lost."], "New",
				editor.new_file, editor.resume)
		return
	if state != State.PLAY and state != State.PAUSE:
		return
	tools.cancel()
	_confirm("Restart level?", ["Reload this file from the start? Your edits are lost."],
			"Restart", go_to_level.bind(level_index, 0.35), back if back.is_valid() else _resume_play)


func _open_dialog(title_text: String, lines: Array, icon: String, after: Callable) -> void:
	state = State.DIALOG
	tools.enabled = false
	_after_dialog = after
	_after_cancel = after
	dialog.open(title_text, lines.filter(func(line): return line != ""), icon)


## A Yes / No question: `on_yes` runs for the first button, `on_no` for the other.
func _confirm(title_text: String, lines: Array, yes_label: String, on_yes: Callable, on_no: Callable) -> void:
	state = State.DIALOG
	tools.enabled = false
	_after_dialog = on_yes
	_after_cancel = on_no
	dialog.open(title_text, lines, "ask", [yes_label, "Cancel"])


func _on_dialog_closed() -> void:
	var after := _after_dialog if dialog.choice == 0 else _after_cancel
	_after_dialog = Callable()
	_after_cancel = Callable()
	if after.is_valid():
		after.call()


func _resume_play() -> void:
	state = State.PLAY
	tools.enabled = true
	_jump_lock = JUMP_LOCK_TIME


func _save_screenshot() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot_path)
	print("SHOT ", _shot_path)
	get_tree().quit()


## On big screens the window opens at the largest whole-number scale that fits (3x on 1440p,
## 5x on 4K) instead of the default 2x. It never shrinks below the project size.
func _fit_window() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or Engine.get_write_movie_path() != "":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var scale := mini((room.size.x - 16) / 640, (room.size.y - 48) / 360)
	if scale <= 2:
		return
	var size := Vector2i(640, 360) * scale
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(room.position + (room.size - size) / 2)


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


## F11 or Alt+Enter switches fullscreen from anywhere.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_F11
			or (key.alt_pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER])):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()


## Over the canvas, the mouse turns into the current tool; everywhere else it is the normal arrow.
func _update_cursor() -> void:
	var tool := ""
	if (state == State.PLAY or state == State.EDIT) and tools.enabled and not transition.is_busy():
		var at := world.get_local_mouse_position()
		if Rect2(Vector2.ZERO, Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL).has_point(at):
			tool = tools.tool
	var win := get_window().size
	var scale := maxi(1, mini(win.x / 640, win.y / 360))
	var key := "%s@%d" % [tool, scale]
	if key == _cursor_key:
		return
	_cursor_key = key
	var c: Dictionary = TOOL_CURSORS.make(tool, scale)
	if c.is_empty():
		Input.set_custom_mouse_cursor(null)
	else:
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(c.image), Input.CURSOR_ARROW, c.hotspot)


## Starts when the transition begins to uncover a new file, then steps down to full sharpness.
func _update_mosaic(delta: float) -> void:
	# Paused: the file behind the menu is shown pixelated, as if out of focus.
	if state == State.PAUSE and _mosaic_t == INF:
		mosaic.visible = true
		(mosaic.material as ShaderMaterial).set_shader_parameter("block", 8.0)
		(mosaic.material as ShaderMaterial).set_shader_parameter("origin", world.global_position)
		return
	if _mosaic_t == INF and mosaic.visible:
		mosaic.visible = false
	if _mosaic_pending and transition.phase != Transition.Phase.IN and transition.phase != Transition.Phase.HOLD:
		_mosaic_pending = false
		_mosaic_t = 0.0
	if _mosaic_t == INF:
		return
	# Big blocks while the wipe uncovers the file, then they sharpen step by step.
	var step := int(_mosaic_t / MOSAIC_STEP)
	if transition.is_busy():
		step = 0
	else:
		_mosaic_t += delta
	if step >= MOSAIC_BLOCKS.size() or state != State.PLAY and state != State.DIALOG:
		_mosaic_t = INF
		mosaic.visible = false
		return
	mosaic.visible = true
	var mat := mosaic.material as ShaderMaterial
	mat.set_shader_parameter("block", float(MOSAIC_BLOCKS[step]))
	mat.set_shader_parameter("origin", world.global_position)
