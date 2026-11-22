class_name Player
extends Node2D
## Pip, the last sprite left in the file. Moves with simple grid physics against the
## CanvasModel, so collisions always match the pixels exactly.
## The game fills in the input fields every physics frame; tests can set them directly.

signal jumped
signal landed
signal bounced
signal swam
signal splashed
signal died
signal reached_goal

const SIZE := Vector2(10, 14)
const CELL := CanvasModel.CELL
const EPS := 0.001

const RUN_SPEED := 110.0
const ACCEL := 900.0
const FRICTION := 1200.0
const AIR_CONTROL := 0.75
const GRAVITY := 900.0
const MAX_FALL := 320.0
const JUMP_VELOCITY := -320.0
const JUMP_CUT_GRAVITY_MULT := 2.5
const SPRING_VELOCITY := -480.0
const WATER_GRAVITY_MULT := 0.35
const WATER_MAX_FALL := 60.0
const WATER_SPEED_MULT := 0.7
const SWIM_VELOCITY := -240.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const HAZARD_INSET := 2.0
## Rising into a ceiling corner by this many pixels or less slides Pip past it instead of bonking.
const CORNER_NUDGE := 4

## Pip's body, 10 pixels wide: k = ink outline, w = white, y = yellow cap.
const BODY = [
	"..kkkkkk..",
	".kyyyyyyk.",
	"kwwwwwwwwk",
	"kwwwwwwwwk",
	"kwwwwkwkwk",
	"kwwwwkwkwk",
	"kwwwwwwwwk",
	"kwwwwwwwwk",
	".kwwwwwwk.",
	"..kkkkkk..",
]
const BLINK_ROW := "kwwwwwwwwk"
## Eye and mouth rows 3 to 7 for each face.
const FACES = {
	"worried": ["kwwwwkwkwk", "kwwwwkwkwk", "kwwwwkwkwk", "kwwwwwwwwk", "kwwwwwkwwk"],
	"happy": ["kwwwwwwwwk", "kwwwwwwwwk", "kwwwwkwkwk", "kwwwkwwwkk", "kwwwwkkkwk"],
	"up": ["kwwwwkwkwk", "kwwwwkwkwk", "kwwwwwwwwk", "kwwwwwwwwk", "kwwwwwwwwk"],
	"back": ["kwwwwwwwwk", "kwkwkwwwwk", "kwkwkwwwwk", "kwwwwwwwwk", "kwwwwwwwwk"],
}
const SWEAT := Color("#5fb4f0")
const LEGS = {
	"idle": ["...k..k...", "...k..k...", "...k..k...", "..kk..kk.."],
	"run1": ["...k..k...", "..k....k..", ".k.....k..", "kk.....kk."],
	"run2": ["...k..k...", "....kk....", "....kk....", "...kkkk..."],
	"jump": ["..k....k..", ".k......k.", "..........", ".........."],
}
const COLORS = {"k": Color("#23222e"), "w": Color("#ffffff"), "y": Color("#f2c14e")}

## Pip's edge on the dark Glitch paper, a light rim, and the soft shadow under his feet.
const RIM := Color(0.85, 0.8, 1.0, 0.9)
const RIM_COLORS = {"k": RIM, "w": RIM, "y": RIM}
const SHADOW := Color(0.0, 0.0, 0.0, 0.3)
const SHADOW_DARK := Color(1.0, 0.24, 0.95, 0.3)

var model: CanvasModel
## Set by the game for the dark Glitch world, where the rim and a glowing shadow replace the dark ones.
var dark_paper := false
var goal_cell := Vector2i(-1, -1)
var velocity := Vector2.ZERO
var on_floor := false
var in_water := false
var alive := true
var won := false
var facing := 1
## Set by the game while the player is drawing, so Pip looks up at the brush.
var looking_up := false

# Input for this physics frame.
var move_axis := 0.0
## False while the Glitch's core is alive: the floppy disk is sealed until it is burnt away.
var goal_open := true
var jump_pressed := false
var jump_held := false

var _coyote := 0.0
var _buffer := 0.0
var _can_cut_jump := false
var _anim_time := 0.0
## Seconds Pip has stood still; after a while Pip looks around.
var _idle_time := 0.0
var _squash := 0.0
var _worried := false


static func frame_rows(frame: String, blink := false, face := "") -> Array:
	var rows: Array = BODY.duplicate()
	if FACES.has(face):
		for i in 5:
			rows[3 + i] = FACES[face][i]
	elif blink:
		rows[4] = BLINK_ROW
		rows[5] = BLINK_ROW
	rows.append_array(LEGS[frame])
	return rows


## The crown Pip wears once every file has a gold floppy.
const CROWN = ["k.kk.k", "kykkyk", "kyyyyk", "kkkkkk"]
const CROWN_COLORS = {"k": Color("#23222e"), "y": Color("#f2c14e")}


static func draw_crown(ci: CanvasItem, pip_pos: Vector2, scale := 1.0) -> void:
	Px.sprite(ci, pip_pos + Vector2(2, -3) * scale, CROWN, CROWN_COLORS, scale)


static func draw_pip(ci: CanvasItem, pos: Vector2, frame := "idle", scale := 1.0, flip := false) -> void:
	Px.sprite(ci, pos, frame_rows(frame), COLORS, scale, flip)


func spawn(cell: Vector2i) -> void:
	position = Vector2(cell.x * CELL + (CELL - SIZE.x) * 0.5, (cell.y + 1) * CELL - SIZE.y)
	velocity = Vector2.ZERO
	on_floor = false
	# Starting inside water is not a splash.
	in_water = model != null and Mat.is_water(model.get_cell(CanvasModel.cell_at(center())))
	alive = true
	won = false
	facing = 1
	_coyote = 0.0
	_idle_time = 0.0
	_buffer = 0.0
	_can_cut_jump = false
	_squash = 0.0
	_worried = false
	looking_up = false
	visible = true
	queue_redraw()


func rect() -> Rect2:
	return Rect2(position, SIZE)


func center() -> Vector2:
	return position + SIZE * 0.5


func step(dt: float) -> void:
	if not alive or won or dt <= 0.0:
		return
	var was_in_water := in_water
	in_water = Mat.is_water(model.get_cell(CanvasModel.cell_at(center())))
	if in_water and not was_in_water:
		splashed.emit()

	_update_horizontal(dt)
	_update_vertical(dt)
	_move_x(velocity.x * dt)
	var was_on_floor := on_floor
	var fall_speed := velocity.y
	_move_y(velocity.y * dt)
	on_floor = velocity.y >= 0.0 and _rect_hits_solid(Rect2(position + Vector2(0, 1), SIZE))

	if on_floor and not was_on_floor and fall_speed > 60.0:
		_squash = 0.12
		landed.emit()
	if on_floor and _floor_has(Mat.GREEN):
		velocity.y = SPRING_VELOCITY
		on_floor = false
		# A jump pressed on the spring must not replace the bounce with a smaller jump.
		_coyote = 0.0
		_buffer = 0.0
		_can_cut_jump = false
		_squash = -0.12
		bounced.emit()

	_check_hazards()
	if alive:
		_check_goal()
	_worried = false
	for cell in _cells_in(rect().grow(CELL)):
		if Mat.is_hazard(model.get_cell(cell)):
			_worried = true
			break
	_anim_time += dt
	_idle_time = _idle_time + dt if on_floor and move_axis == 0.0 and absf(velocity.x) < 1.0 else 0.0
	_squash = move_toward(_squash, 0.0, dt)
	queue_redraw()


func _update_horizontal(dt: float) -> void:
	var speed := RUN_SPEED * (WATER_SPEED_MULT if in_water else 1.0)
	var moving := absf(move_axis) > 0.01
	var rate := ACCEL if moving else FRICTION
	if not on_floor:
		rate *= AIR_CONTROL
	velocity.x = move_toward(velocity.x, move_axis * speed, rate * dt)
	if moving:
		facing = 1 if move_axis > 0.0 else -1


func _update_vertical(dt: float) -> void:
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - dt, 0.0)
	_buffer = JUMP_BUFFER if jump_pressed else maxf(_buffer - dt, 0.0)

	var gravity := GRAVITY
	var max_fall := MAX_FALL
	if in_water:
		gravity *= WATER_GRAVITY_MULT
		max_fall = WATER_MAX_FALL
	elif velocity.y < 0.0 and _can_cut_jump and not jump_held:
		gravity *= JUMP_CUT_GRAVITY_MULT
	velocity.y = minf(velocity.y + gravity * dt, max_fall)

	if _buffer <= 0.0:
		return
	if in_water:
		velocity.y = SWIM_VELOCITY
		_buffer = 0.0
		_can_cut_jump = false
		swam.emit()
	elif _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_buffer = 0.0
		_coyote = 0.0
		_can_cut_jump = true
		on_floor = false
		_squash = -0.1
		jumped.emit()


func _move_x(dx: float) -> void:
	if dx == 0.0:
		return
	position.x += dx
	var r := rect()
	if not _rect_hits_solid(r):
		return
	if dx > 0.0:
		position.x = floorf((r.end.x - EPS) / CELL) * CELL - SIZE.x
	else:
		position.x = (floorf(r.position.x / CELL) + 1.0) * CELL
	velocity.x = 0.0


func _move_y(dy: float) -> void:
	if dy == 0.0:
		return
	position.y += dy
	var r := rect()
	if not _rect_hits_solid(r):
		return
	if dy < 0.0 and _nudge_past_corner(r):
		return
	if dy > 0.0:
		position.y = floorf((r.end.y - EPS) / CELL) * CELL - SIZE.y
	else:
		position.y = (floorf(r.position.y / CELL) + 1.0) * CELL
	velocity.y = 0.0


func _nudge_past_corner(r: Rect2) -> bool:
	for n in range(1, CORNER_NUDGE + 1):
		for side in [-1, 1]:
			if not _rect_hits_solid(Rect2(r.position + Vector2(n * side, 0), r.size)):
				position.x += n * side
				return true
	return false


func _rect_hits_solid(r: Rect2) -> bool:
	for cell in _cells_in(r):
		if model.is_solid_at(cell):
			return true
	return false


func _cells_in(r: Rect2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(floori(r.position.y / CELL), floori((r.end.y - EPS) / CELL) + 1):
		for x in range(floori(r.position.x / CELL), floori((r.end.x - EPS) / CELL) + 1):
			cells.append(Vector2i(x, y))
	return cells


## True if any pixel directly under Pip's feet is `material`.
func _floor_has(material: int) -> bool:
	var row := floori((position.y + SIZE.y + 0.5) / CELL)
	for x in range(floori(position.x / CELL), floori((position.x + SIZE.x - EPS) / CELL) + 1):
		if model.get_cell(Vector2i(x, row)) == material:
			return true
	return false


func _check_hazards() -> void:
	if position.y > CanvasModel.H * CELL + 4.0:
		_die()
		return
	for cell in _cells_in(rect().grow(-HAZARD_INSET)):
		if Mat.is_hazard(model.get_cell(cell)):
			_die()
			return


func _check_goal() -> void:
	if goal_cell.x < 0 or not goal_open:
		return
	if rect().intersects(CanvasModel.cell_rect(goal_cell).grow(-3.0)):
		won = true
		reached_goal.emit()


## Kills Pip from outside (a bug bite). Does nothing if Pip is already gone.
func kill() -> void:
	if alive and not won:
		_die()


func _die() -> void:
	alive = false
	visible = false
	died.emit()


func _frame() -> String:
	if not on_floor:
		return "jump"
	if absf(velocity.x) > 15.0:
		return "run1" if fmod(_anim_time, 0.24) < 0.12 else "run2"
	return "idle"


func _face() -> String:
	if won:
		return "happy"
	if _worried:
		return "worried"
	if looking_up:
		return "up"
	if _idle_time > 3.0:
		var t := fmod(_idle_time - 3.0, 6.0)
		if t > 1.0 and t < 2.4:
			return "back"
		if t > 4.0 and t < 5.2:
			return "up"
	return ""


## The sprite rows Pip is showing right now (the death effect tears these apart).
func current_rows() -> Array:
	var frame := _frame()
	return frame_rows(frame, frame == "idle" and fmod(_anim_time, 3.2) > 3.05, _face())


func _draw() -> void:
	var k := _squash * 1.5
	draw_set_transform(Vector2(SIZE.x * 0.5, SIZE.y), 0.0, Vector2(1.0 + k, 1.0 - k))
	var rows := current_rows()
	var top_left := Vector2(-SIZE.x * 0.5, -SIZE.y)
	if on_floor and alive:
		draw_rect(Rect2(top_left.x + 1, 0, SIZE.x - 2, 2), SHADOW_DARK if dark_paper else SHADOW)
	if dark_paper:
		for off in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			Px.sprite(self, top_left + off, rows, RIM_COLORS, 1.0, facing < 0)
	else:
		Px.sprite(self, top_left + Vector2(1, 1), rows, {"k": SHADOW, "w": SHADOW, "y": SHADOW}, 1.0, facing < 0)
	Px.sprite(self, top_left, rows, COLORS, 1.0, facing < 0)
	if _worried and alive and not won:
		var drip := fmod(_anim_time * 2.0, 1.0)
		var side := -SIZE.x * 0.5 - 3.0 if facing > 0 else SIZE.x * 0.5 + 1.0
		draw_rect(Rect2(side, -SIZE.y + 2.0 + floorf(drip * 4.0), 2, 3), Color(SWEAT, 1.0 - drip * 0.6))
	draw_set_transform(Vector2.ZERO)
