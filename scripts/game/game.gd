extends Node2D
## Root of CANVAS.EXE. Builds the HUD, canvas and player in code and runs the
## title -> level -> short "Saved!" pop -> next level flow. Cleared levels are remembered in
## Progress, so any saved level can be replayed from the level list.
##
## Screenshot mode, for automated visual checks (arguments after `--`):
##   --level=N  start on level N (0 = title, -1 = level list, -3 = level editor, 99 = ending)   --frames=K  wait K frames
##   --win  show the save toast on the loaded level   --shot=PATH  save a PNG and quit           --hold=ACTION  keep an input action held

enum State { TITLE, SELECT, PLAY, WON, PAUSE, ENDING, EDIT }

## Some levels show a ghost cursor doing the first move if the player waits without acting.
const GHOST_HINT := preload("res://scripts/fx/ghost_hint.gd")
## Levels 1-3, plus the first wire level, whose cut is easy to miss.
const GHOST_LEVELS := [1, 2, 3, 11]
const TOOL_CURSORS := preload("res://scripts/ui/tool_cursors.gd")
const CANVAS_ORIGIN := Vector2(64, 12)
## Menus have no bottom strip, so the canvas drops this far to sit in the middle of the screen.
const MENU_DROP := WindowFrame.MENU_DROP
## Drawing slows the game only a little, and the blend is quick, so sounds still match what moves.
const SLOWMO_SCALE := 0.6
const SLOWMO_BLEND := 12.0
const RESTART_DELAY := 0.3
const JUMP_LOCK_TIME := 0.2
const LEVEL_PATH := "res://levels/%02d.txt"
const PIP_BITS = [Color("#ffffff"), Color("#23222e"), Color("#f2c14e")]
const SHAKE_TIME := 0.25
## The most the canvas ever moves, in pixels, whatever the setting.
const MAX_SHAKE := 2.0
## At most one shake in this many seconds.
const SHAKE_GAP := 0.4
const WORLD_TRACKS = ["hills", "caves", "blocks", "glitch"]
const WORLD_NAMES = LevelSelect.WORLD_NAMES
## The hint shows after this many deaths or restarts in a row on one level, after this many
## seconds with no edit, or after this many ink-short flashes.
const HINT_AFTER_DEATHS := 2
const HINT_IDLE := 25.0
const HINT_AFTER_SHORT := 2

var model := CanvasModel.new()
var history := History.new()
var level: LevelData
var level_paths: Array[String] = []
var level_names: Array[String] = []
var level_pars: Array[int] = []
var level_worlds: Array[int] = []
var level_datas: Array = []
var _seen_ink := 0
## Where refunded ink drops land: the top of the ink meter, in screen space.
const INK_METER_TOP := Vector2(608, 52)
## The win pop: Pip's floppy bounces and the "Saved!" toast shows for this long, then the next
## level loads. Any key or click skips it.
const WIN_TIME := 0.8
var toast: SavedToast
var _win_t := 0.0
var progress := Progress.new()
var level_index := 0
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
var _dust_t := 0.0
## The cursor now showing ("tool@scale"), so it is only swapped when something changes.
var _cursor_key := ""
var pause: PauseMenu
var ending: EndingScreen
var world: Node2D
var glitch_layer: GlitchLayer
var bug_layer: BugLayer
## The current level's moving parts (power, bugs, the Glitch), or null outside play.
var rules: LevelRules

var _jump_lock := 0.0
var _death_token := 0
## Deaths and restarts on the current level; the hint shows after HINT_AFTER_DEATHS of them.
var _fails := 0
## Seconds of play since the last edit, and ink-short flashes, on the way to a hint.
var _idle := 0.0
var _shorts := 0
var _start_level := 0
var _has_level_arg := false
var _shot_path := ""
var _shot_frames := 30
var _win_shot := false
var _held_actions: Array[String] = []
var _frame_count := 0
var _shake_time := 0.0
var _shake_cool := 0.0
var _shake_strength := 0.0
## Seconds of play in the current level (slowed time counts slowed), for the best-time record.
var _level_time := 0.0
var editor := LevelEditor.new(self)
var menu := MenuRouter.new(self)


func _ready() -> void:
	_fit_window()
	InputSetup.register()
	progress.load_from_disk()
	Sfx.set_volume(progress.sound_volume)
	Music.set_volume(progress.music_volume)
	_find_levels()
	_build_scene()
	_parse_args()
	if _start_level == 99:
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
		level_names.append("%s/%s" % [LevelData.WORLD_DIRS[data.world - 1], data.file_name])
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
	toast = SavedToast.new()
	world.add_child(toast)

	pause = PauseMenu.new()
	pause.visible = false
	add_child(pause)
	pause.chosen.connect(menu.on_pause_chosen)
	pause.slider_changed.connect(menu.on_slider_changed)
	player.jumped.connect(_on_jumped)
	player.landed.connect(_on_landed)
	player.bounced.connect(_on_bounced)
	player.swam.connect(Sfx.play.bind("swim"))
	player.splashed.connect(_on_splashed)
	player.died.connect(_on_player_died)
	player.reached_goal.connect(_on_level_saved)
	tools.sfx.connect(Sfx.play)
	tools.message.connect(func(text: String, is_error: bool): if state == State.EDIT: frame.show_message(text, is_error))
	tools.ink_short.connect(_on_ink_short)
	tools.edited.connect(_on_edited)
	tools.state_changed.connect(frame.queue_redraw)
	frame.tool_pressed.connect(tools.select_tool)
	frame.color_pressed.connect(tools.select_color)
	frame.undo_pressed.connect(tools.undo)
	frame.redo_pressed.connect(tools.redo)
	frame.restart_pressed.connect(menu.ask_restart)
	level_select.level_chosen.connect(load_level)
	level_select.locked_clicked.connect(_on_locked_clicked)
	level_select.editor_chosen.connect(editor.open_from_menu)
	tools.marker_placed.connect(editor.on_marker_placed)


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
		elif arg == "--win":
			_win_shot = true
			progress.path = "user://progress_shot.cfg"
		elif arg.begins_with("--hold="):
			_held_actions.append(value)


## Loads a level at once, with no screen transition. Level 0 is the level editor's own file.
## Dying or restarting keeps the count towards the hint; any other load resets it.
func load_level(index: int, keep_fails := false) -> void:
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
	if not keep_fails:
		_fails = 0
	for error in errors:
		push_error(error)
	model.load_cells(level.cells)
	history = History.new(level.ink)
	history.ink_changed.connect(_on_ink_changed)
	player.goal_cell = level.goal
	player.spawn(level.spawn)
	rules = LevelRules.new(level, model)
	view.world = level.world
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
	toast.visible = false
	Music.play("boss" if rules.core_start() > 0 else WORLD_TRACKS[level.world - 1])
	tools.enabled = true
	tools.free_edit = false
	tools.setup(level, model, history, player)
	tools.bugs = rules.bugs
	fx.clear()
	_seen_ink = history.ink
	ghost.setup(level.bot[0] if level_index in GHOST_LEVELS and not level.bot.is_empty() \
			and not progress.is_cleared(level_index) else "")
	frame.editor = false
	frame.set_level(level, level_index, level_paths.size(), history, tools)
	state = State.PLAY
	time_scale = 1.0
	_level_time = 0.0
	_jump_lock = JUMP_LOCK_TIME
	_death_token += 1
	_idle = 0.0
	_shorts = 0
	if _fails >= HINT_AFTER_DEATHS:
		show_hint()


## The level's one-line hint, shown when the player seems stuck or presses H.
func show_hint() -> void:
	if level != null and not level.hint.is_empty():
		frame.show_message(level.hint)


## Starts the level again at once. It counts as a fail towards the hint.
func restart_level() -> void:
	_fails += 1
	load_level(level_index, true)


func show_title() -> void:
	_enter_menu(State.TITLE)
	title.visible = true
	title.crowned = progress.gold_count() >= Progress.STORY
	Music.play("title")
	frame.set_menu()


## The level list: replay any saved level, or continue with the next new one.
func show_level_select() -> void:
	_enter_menu(State.SELECT)
	level_select.setup(level_names, progress, level_pars, level_datas)
	level_select.visible = true
	Music.play("title")
	frame.set_menu()


## Empty canvas, so the title ground does not show under a full-screen picture.
func _load_blank() -> void:
	var blank := PackedByteArray()
	blank.resize(CanvasModel.W * CanvasModel.H)
	model.load_cells(blank)


func _enter_menu(new_state: State) -> void:
	if state == State.EDIT and new_state != State.EDIT:
		editor.save()
	state = new_state
	frame.editor = false
	tools.free_edit = false
	_death_token += 1
	_load_blank()
	title.visible = false
	level_select.visible = false
	ending.visible = false
	toast.visible = false
	pause.close()
	player.visible = false
	goal_icon.visible = false
	rules = null
	view.world = 0
	glitch_layer.visible = false
	bug_layer.bugs = null
	tools.bugs = null
	tools.enabled = false
	tools.cancel()
	fx.clear()
	ghost.setup("")


func _process(delta: float) -> void:
	_jump_lock = maxf(_jump_lock - delta, 0.0)
	_update_shake(delta)
	_update_cursor()
	if state == State.WON:
		_win_t -= delta
		if _win_t <= 0.0:
			_advance()
	ghost.tick(delta, state == State.PLAY,
			history != null and (history.can_undo() or tools.is_stroking()
			or (level != null and tools.palette.size() > level.colors.size())))
	editor.tick(delta)
	if _shot_path.is_empty():
		return
	for action in _held_actions:
		Input.action_press(action)
	_frame_count += 1
	if _win_shot and _frame_count == 5:
		_on_level_saved()
	if _frame_count == _shot_frames:
		_save_screenshot()


func _physics_process(delta: float) -> void:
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
	_idle += delta
	if _idle >= HINT_IDLE:
		_idle = 0.0
		show_hint()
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
		glitch_layer.hurt = 0.5
		if rules.core_start() > 0 and glitch_layer.dying < 0.0 and glitch_layer.since_said() > 1.2:
			var nervous := glitch_layer.health <= GlitchLayer.LOW_HEALTH and randf() < 0.5
			glitch_layer.say(GlitchLayer.LOW_LINES if nervous else GlitchLayer.HURT_LINES)
	if not (events["spread"] as Array).is_empty():
		Sfx.play("glitch", randf_range(0.8, 1.2), -4.0)
	if events["phase"] > 0:
		Sfx.play("glitch", 0.45, 2.0)
		Sfx.play("burn", 0.6)
		_shake(6.0)
		glitch_layer.tear = GlitchLayer.TEAR_TIME
		glitch_layer.say(GlitchLayer.PHASE_LINES[events["phase"]])
		if events["phase"] == 2:
			frame.show_message("Run to the next pool!")
		else:
			frame.show_message("Last layer!")
	if events["spat"]:
		Sfx.play("glitch", 1.8, -6.0)
	if not (events["drained"] as Array).is_empty():
		Sfx.play("swim", 0.5)
		_shake(3.0)
		for cell in events["drained"]:
			fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 8), [Mat.color(Mat.BLUE), Color.WHITE], 4, 70.0)
	for cell in events["landed"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 8), [Mat.shade(Mat.CORE), Mat.color(Mat.GLITCH)], 12, 110.0)
	if not (events["landed"] as Array).is_empty():
		Sfx.play("crunch", 0.7)
	for cell in events["splashed"]:
		fx.burst(Vector2(cell * CanvasModel.CELL) + Vector2(8, 4), [Mat.color(Mat.BLUE), Color.WHITE], 10, 90.0)
		Sfx.play("swim", 1.3, -3.0)
	for cell in events["eaten"]:
		fx.pop(cell, Mat.color(Mat.BLACK))
	if not (events["eaten"] as Array).is_empty():
		Sfx.play("crunch", randf_range(0.9, 1.3), -3.0)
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
		frame.show_message("GLITCH.EXE stopped. Save the file!")
	if events["bitten"]:
		player.kill()


func _unhandled_input(event: InputEvent) -> void:
	match state:
		State.WON:
			var pressed: bool = (event is InputEventKey and event.pressed and not event.is_echo()) \
					or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
			if pressed:
				get_viewport().set_input_as_handled()
				_advance()
		State.TITLE:
			var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
			if event.is_action_pressed("confirm") or clicked:
				get_viewport().set_input_as_handled()
				Sfx.play("click")
				load_level(progress.next_level(Progress.STORY))
		State.SELECT:
			if event.is_action_pressed("confirm"):
				load_level(progress.next_level(Progress.STORY))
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
			if event is InputEventMouseButton and event.pressed:
				var mb := event as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					tools.cycle_tool(1)
					get_viewport().set_input_as_handled()
				elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					tools.cycle_tool(-1)
					get_viewport().set_input_as_handled()
			if InputSetup.is_shift_redo(event) or event.is_action_pressed("redo"):
				tools.redo()
			elif event.is_action_pressed("undo"):
				tools.undo()
			elif event.is_action_pressed("restart"):
				menu.ask_restart()
			elif event.is_action_pressed("help"):
				show_hint()
			elif level_index == 0 and event.is_action_pressed("back"):
				editor.show()
			elif event.is_action_pressed("back"):
				menu.open_pause()
			else:
				for i in ToolController.TOOLS.size():
					if event.is_action_pressed("tool_%d" % (i + 1)):
						tools.select_tool(ToolController.TOOLS[i])


func _on_ink_changed(_ink: int, _max_ink: int) -> void:
	frame.queue_redraw()


func _on_edited(cells: Array, origin: Vector2i) -> void:
	_idle = 0.0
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
	view.pop(cells)
	for cell in cells:
		var m := model.get_cell(cell)
		var color := Mat.color(m) if m != Mat.PAPER else Px.SHADOW
		fx.pop(cell, color, Vector2(cell - origin).length() * 0.012)
	if cells.size() <= 6 and cells.all(func(c): return model.get_cell(c) == Mat.PAPER):
		for cell in cells:
			fx.burst(CanvasModel.cell_rect(cell).get_center(), [Px.SHADOW, Color("#d8d0bc")], 3, 35.0)
	frame.queue_redraw()


func _on_ink_short(_needed: int, _have: int, _is_fill: bool) -> void:
	frame.flash_ink()
	_shorts += 1
	if _shorts == HINT_AFTER_SHORT:
		show_hint()


func _origin() -> Vector2:
	return CANVAS_ORIGIN + (Vector2(0, MENU_DROP) if frame.menu_mode else Vector2.ZERO)


func _shake(strength: float) -> void:
	if _shake_cool > 0.0:
		return
	_shake_cool = SHAKE_GAP
	_shake_strength = minf(strength * progress.shake / 10.0, MAX_SHAKE)
	_shake_time = SHAKE_TIME


## Jolts the canvas, decaying over SHAKE_TIME. The canvas is the World node, so Pip and the pixels move together.
func _update_shake(delta: float) -> void:
	_shake_cool = maxf(_shake_cool - delta, 0.0)
	if _shake_time <= 0.0:
		world.position = _origin()
		return
	_shake_time = maxf(_shake_time - delta, 0.0)
	var amount := _shake_strength * _shake_time / SHAKE_TIME
	var jolt := Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	world.position = _origin() + jolt.round()


func _on_player_died() -> void:
	_fails += 1
	progress.add_death()
	Sfx.play("death")
	fx.word(player.death_cause, player.center())
	_shake(4.0)
	fx.dissolve(player.position, player.current_rows(), Player.COLORS, player.facing < 0)
	fx.burst(player.center(), PIP_BITS, 16)
	tools.cancel()
	tools.enabled = false
	_death_token += 1
	get_tree().create_timer(RESTART_DELAY).timeout.connect(_restart_after_death.bind(_death_token))


func _on_landed() -> void:
	Sfx.play("land", 1.0, -6.0)
	var feet := Vector2(player.center().x, player.rect().end.y)
	fx.burst(feet, [Px.SHADOW, Mat.color(Mat.PAPER)], 6, 50.0)


func _on_jumped() -> void:
	Sfx.play("jump", randf_range(0.96, 1.04))
	var feet := Vector2(player.center().x, player.rect().end.y)
	fx.burst(feet, [Px.SHADOW, Mat.color(Mat.PAPER)], 4, 40.0)


func _on_splashed() -> void:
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


## Pip comes back at the start with the player's edits kept. Levels with moving parts
## (corruption, bugs) start over instead, so they begin fresh.
func _restart_after_death(token: int) -> void:
	if token != _death_token or state != State.PLAY:
		return
	if level.corrupt > 0.0 or not level.bugs.is_empty():
		load_level(level_index, true)
		return
	player.spawn(level.spawn)
	tools.enabled = true
	_jump_lock = JUMP_LOCK_TIME


## A locked file opens anyway, so anyone short on time can still jump ahead.
func _on_locked_clicked(index: int) -> void:
	if index >= 1 and index <= level_paths.size():
		Sfx.play("click")
		load_level(index)


func _on_level_saved() -> void:
	tools.cancel()
	if level_index == 0:
		editor.on_file_saved()
		return
	var used := history.max_ink - history.ink
	var gold := level.par > 0 and used <= level.par
	var record := progress.record_save(level_index, gold, _level_time)
	var sparkle := [Color("#f2c14e"), Color("#fffdf6"), Color("#f2c14e"), Color("#9fb8e8")]
	fx.burst(Vector2(level.goal * CanvasModel.CELL) + Vector2(8, 8), sparkle, 20, 110.0)
	if gold:
		var gold_sparks := [Color("#f2c14e"), Color("#ffe082"), Color("#ffffff"), Color("#d9a21f")]
		fx.burst(player.center(), gold_sparks, 24, 140.0)
		_shake(2.0)
	goal_icon.spin()
	Sfx.play("gold" if gold else "pick", 1.0 if gold else 1.5, -4.0)
	toast.show_text("SAVED  ink %d/%d%s  %.1fs%s" % [used, level.par, " GOLD" if gold else "",
			_level_time, "  NEW BEST" if record else ""])
	state = State.WON
	_win_t = WIN_TIME


## Ends the win pop: on to the next level, or the ending after the last one.
func _advance() -> void:
	state = State.PLAY
	toast.visible = false
	if level_index < Progress.STORY:
		load_level(level_index + 1)
	else:
		_show_ending()


func _show_ending() -> void:
	_enter_menu(State.ENDING)
	_load_blank()
	ending.visible = true
	ending.crowned = progress.gold_count() >= Progress.STORY
	ending.start()
	ending.gold = progress.gold_levels()
	ending.saved = progress.cleared_levels()
	ending.total_time = progress.total_best_time()
	ending.deaths = progress.deaths
	var golds := progress.gold_count()
	ending.all_saved = progress.cleared_count() >= Progress.STORY
	ending.stats = "%d of %d files saved, %d gold %s" % [progress.cleared_count(), Progress.STORY, golds,
			"floppy" if golds == 1 else "floppies"]
	Music.play("ending")
	frame.set_menu()


func _resume_play() -> void:
	state = State.PLAY
	if not player.alive:
		_restart_after_death(_death_token)
	tools.enabled = true
	_jump_lock = JUMP_LOCK_TIME


## Drop the custom cursor before the tree closes so its texture is freed cleanly.
func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)


func _save_screenshot() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot_path)
	print("SHOT ", _shot_path)
	get_tree().quit()


## Leaving fullscreen: the window takes the largest whole-number scale that fits (3x on 1440p,
## 5x on 4K), and never less than 2x.
func _fit_window() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or Engine.get_write_movie_path() != "":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var scale := maxi(2, mini((room.size.x - 16) / 640, (room.size.y - 48) / 360))
	var size := Vector2i(640, 360) * scale
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(room.position + (room.size - size) / 2)


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if full:
		_fit_window()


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
	if (state == State.PLAY or state == State.EDIT) and tools.enabled:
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
