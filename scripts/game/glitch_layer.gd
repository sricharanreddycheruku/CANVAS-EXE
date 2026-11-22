class_name GlitchLayer
extends Node2D
## Draws the Glitch on top of the canvas: crawling static over corruption pixels, the core as one
## glitching creature with angry eyes that follow Pip and a chomping mouth, and its health bar. Purely visual: the rules live in
## Corruption.

const EYE_WHITE := Color("#f6f1e4")
const EYE_PUPIL := Color("#ff3df2")
const BAR_BACK := Color("#1a0f24")
const BAR_FILL := Color("#ff3df2")
const SPLIT_A := Color(0.2, 0.95, 1.0, 0.55)
const SPLIT_B := Color(1.0, 0.2, 0.75, 0.55)
const MOUTH := Color("#16101d")
const BODY := Color("#7a2f9a")
## The body gets brighter as the boss gets angrier (phase 2, phase 3).
const BODY_ANGRY := Color("#9a3ab4")
const BODY_RAGE := Color("#c23ab0")
const SPIT_ARC := 70.0
const TEAR_TIME := 0.8
## The bar's label changes once this little of the core is left.
const LOW_HEALTH := 0.35
## The defeat: how long it plays, when the body falls apart, how fast the corruption fades
## (seconds per cell from the core) and when the "not responding" box shows.
const DEATH_TIME := 4.0
const DEATH_SHAKE := 0.35
const FADE_PER_CELL := 0.05
const ERROR_FROM := 0.6
const ERROR_TO := 3.6
const ERROR_BOX := Rect2(146, 40, 220, 58)
## What the Glitch says in its speech bubble: normal taunts, lines when hot red burns it, and
## nervous lines once it is low on health.
const TAUNTS = [
	"This file is MINE now.",
	"Ctrl+Z won't save you.",
	"I'll corrupt every pixel!",
	"Your ink is running out...",
	"404: hope not found.",
	"Cute sprite. Shame if it got deleted.",
]
const HURT_LINES = ["OW! That's HOT!", "Stop that!", "ERROR! ERROR!", "My pixels!"]
## Said when a layer of the core burns away and the boss moves to phase 2 or 3.
const PHASE_LINES = [[], [],
	["Fine. No more Mr. Nice Virus!", "Now you've made me ANGRY.exe!", "Have some spit!"],
	["SYSTEM OVERHEAT!", "I'll take you down with me!", "Spit! Spit! SPIT!"]]
const LOW_LINES = ["Wait... let's talk.", "I'm not responding!", "Don't press End Task...", "s-s-segfault..."]
const SAY_FIRST := 2.5
const SAY_EVERY := 6.0
const SAY_SHOW := 3.0
const SAY_SPEED := 40.0
const NOISE_CHARS := "#%&!?*"

signal spoke

var model: CanvasModel
var player: Player
var core_start := 0
## Seconds of extra flicker after the Glitch is hit or spreads.
var flash := 0.0
## Seconds left of the hurt face after hot red burns the core.
var hurt := 0.0
## Seconds since the core died, or -1 when no defeat is playing.
var dying := -1.0
## The level's rules, for the boss phase and the spit in the air.
var rules: LevelRules
## Seconds left of the screen tear when the boss changes phase.
var tear := 0.0

var _last_glitch: Array[Vector2i] = []
var _last_cores: Array[Vector2i] = []
var _dead_glitch: Array[Vector2i] = []
var _dead_cores: Array[Vector2i] = []
var _dead_center := Vector2.ZERO

var _time := 0.0
var _say := ""
var _say_t := 0.0
var _next_say := SAY_FIRST
var _said := -1
## Share of the core left, 0-1, as of the last frame drawn.
var health := 1.0
var _face_box := Rect2()


func _process(delta: float) -> void:
	if not visible or model == null:
		return
	_time += delta
	flash = maxf(flash - delta, 0.0)
	hurt = maxf(hurt - delta, 0.0)
	tear = maxf(tear - delta, 0.0)
	if dying >= 0.0:
		dying += delta
		if dying > DEATH_TIME:
			dying = -1.0
	_say_t += delta
	if core_start > 0 and dying < 0.0:
		_next_say -= delta
		if _next_say <= 0.0:
			say(LOW_LINES if health <= LOW_HEALTH else TAUNTS)
	queue_redraw()


## Starts a new line in the speech bubble, picked from `lines` (never the same one twice in a row).
func say(lines: Array) -> void:
	var i := randi() % lines.size()
	if lines.size() > 1 and i == _said:
		i = (i + 1) % lines.size()
	_said = i
	_say = lines[i]
	_say_t = 0.0
	_next_say = SAY_EVERY
	spoke.emit()


func since_said() -> float:
	return _say_t


## Clears the bubble and the timer, for a fresh level.
func reset_speech() -> void:
	_say = ""
	_next_say = SAY_FIRST
	_said = -1
	health = 1.0
	_say_t = SAY_SHOW


func _draw() -> void:
	if model == null:
		return
	if dying >= 0.0:
		_draw_death()
		return
	_last_glitch.clear()
	var core_min := Vector2i(CanvasModel.W, CanvasModel.H)
	var core_max := Vector2i(-1, -1)
	var cores: Array[Vector2i] = []
	var frame := int(_time * 12.0)
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			var m := model.get_cell(c)
			if m == Mat.GLITCH:
				_last_glitch.append(c)
				_draw_static(Vector2(c * CanvasModel.CELL), c, frame)
			elif m == Mat.CORE:
				cores.append(c)
				core_min = Vector2i(mini(core_min.x, x), mini(core_min.y, y))
				core_max = Vector2i(maxi(core_max.x, x), maxi(core_max.y, y))
	var core_left := cores.size()
	if core_left > 0:
		_last_cores = cores
	if core_left > 0:
		var shake := Vector2.ZERO
		if hurt > 0.0:
			shake = Vector2(randi_range(-2, 2), randi_range(-1, 1))
		if core_start > 0:
			_draw_aura(core_min, core_max)
		_draw_body(cores, frame, shake)
		_draw_face(core_min, core_max, shake)
		_face_box = Rect2(Vector2(core_min * CanvasModel.CELL), Vector2(core_max - core_min + Vector2i.ONE) * CanvasModel.CELL)
	if core_start > 0:
		health = float(core_left) / core_start
		_draw_health(core_left)
		_draw_poison(frame)
		_draw_spit(frame)
		_draw_speech(frame)
	if tear > 0.0:
		_draw_tear(frame)


func _draw_static(at: Vector2, c: Vector2i, frame: int) -> void:
	var h := hash(Vector3i(c.x, c.y, frame))
	for i in 5:
		var px := (h >> (i * 5)) & 15
		var py := (h >> (i * 5 + 3)) & 15
		var col := Mat.shade(Mat.GLITCH) if i % 2 == 0 else Color("#23222e")
		draw_rect(Rect2(at + Vector2(px & 14, py & 14), Vector2(2, 2)), col)


## Soft light around the boss: stepped rings of pale magenta that pulse slowly, and turn red for a
## moment whenever a layer of the core burns.
func _draw_aura(core_min: Vector2i, core_max: Vector2i) -> void:
	var box := Rect2(Vector2(core_min * CanvasModel.CELL), Vector2(core_max - core_min + Vector2i.ONE) * CanvasModel.CELL)
	var pulse := 0.5 + 0.5 * sin(_time * 2.2)
	var burn := clampf(hurt * 2.0, 0.0, 1.0)
	var col := Color(1.0, 0.24, 0.95).lerp(Color(1.0, 0.15, 0.1), burn)
	for i in 6:
		col.a = (0.035 + 0.03 * pulse + 0.07 * burn) * (1.0 - i / 7.0)
		draw_rect(box.grow(4 + i * 8), col)


## The core cells as one blob: a colour-split ghost when it glitches, then the body with an
## outline only where it meets something else, pulsing light inside and the odd tear line.
func _draw_body(cores: Array[Vector2i], frame: int, shake: Vector2) -> void:
	var cell := float(CanvasModel.CELL)
	var jitter := hash(frame) % 4 == 0 or flash > 0.0 or hurt > 0.0
	if jitter:
		for c in cores:
			var at := Vector2(c) * cell + shake
			draw_rect(Rect2(at + Vector2(-2, 0), Vector2(cell, cell)), SPLIT_A)
			draw_rect(Rect2(at + Vector2(2, 0), Vector2(cell, cell)), SPLIT_B)
	var body := BODY
	if _phase() == 2:
		body = BODY_ANGRY
	elif _phase() == 3:
		body = BODY_RAGE if int(_time * 6.0) % 2 == 0 else BODY_ANGRY
	var edge := MOUTH
	var center := Vector2.ZERO
	for c in cores:
		center += Vector2(c)
	center /= cores.size()
	if hurt > 0.0 and int(hurt * 20.0) % 2 == 0:
		body = Color.WHITE
	for c in cores:
		var at := Vector2(c) * cell + shake
		draw_rect(Rect2(at, Vector2(cell, cell)), body)
		var pulse := 0.5 + 0.5 * sin(_time * 5.0 - Vector2(c).distance_to(center) * 1.6)
		var glow := Mat.shade(Mat.CORE)
		glow.a = 0.08 + 0.3 * pulse
		draw_rect(Rect2(at, Vector2(cell, cell)), glow)
		for side in [[Vector2i.LEFT, Rect2(0, 0, 2, cell)], [Vector2i.RIGHT, Rect2(cell - 2, 0, 2, cell)],
				[Vector2i.UP, Rect2(0, 0, cell, 2)], [Vector2i.DOWN, Rect2(0, cell - 2, cell, 2)]]:
			if model.get_cell(c + side[0]) != Mat.CORE:
				var r: Rect2 = side[1]
				draw_rect(Rect2(at + r.position, r.size), edge)
		if hash(Vector3i(c.x, c.y, frame)) % 7 == 0:
			draw_rect(Rect2(at + Vector2(-3, 6), Vector2(cell + 6, 2)), Mat.shade(Mat.GLITCH))


## Angry slanted eyes that follow Pip and a jagged mouth that chomps. Squints when hurt.
func _draw_face(core_min: Vector2i, core_max: Vector2i, shake: Vector2) -> void:
	var box := Rect2(Vector2(core_min * CanvasModel.CELL), Vector2(core_max - core_min + Vector2i.ONE) * CanvasModel.CELL)
	var mid := (box.get_center() + shake).round()
	var small := box.size.y < 32.0 or box.size.x < 40.0
	var look := Vector2.ZERO
	if player != null and player.visible:
		look = (player.center() - mid).normalized() * 2.0
	var eye_y := -6.0 if small else -10.0
	var blink := fmod(_time, 3.7) < 0.12
	for side in [-1, 1]:
		var eye := (mid + Vector2(side * 10 - 5, eye_y)).round()
		if hurt > 0.0:
			for i in 4:
				draw_rect(Rect2(eye + Vector2(2 + i * 2, 2 + (i if side < 0 else 3 - i)), Vector2(2, 2)), EYE_WHITE)
				draw_rect(Rect2(eye + Vector2(2 + i * 2, 8 - (i if side < 0 else 3 - i)), Vector2(2, 2)), EYE_WHITE)
			continue
		if blink:
			draw_rect(Rect2(eye + Vector2(0, 5), Vector2(10, 2)), EYE_WHITE)
			continue
		draw_rect(Rect2(eye, Vector2(10, 10)), EYE_WHITE)
		draw_rect(Rect2((eye + Vector2(3, 4) + look).round(), Vector2(4, 4)), EYE_PUPIL)
		# An angry brow: the inner top corner of each eye cut away in a slant.
		for i in 4:
			var x := 6.0 + i if side < 0 else 3.0 - i
			draw_rect(Rect2(eye + Vector2(x, -1), Vector2(1, 1 + i)), MOUTH)
	if small:
		return
	var open := 2.0 + roundf((0.5 + 0.5 * sin(_time * 5.0)) * 3.0)
	if hurt > 0.0:
		open = 6.0
	var mouth := Rect2(mid + Vector2(-14, 5), Vector2(28, open + 2))
	draw_rect(mouth, MOUTH)
	for i in 7:
		var x := mouth.position.x + i * 4
		draw_rect(Rect2(x, mouth.position.y, 2, 2), EYE_WHITE)
		draw_rect(Rect2(x + 2, mouth.end.y - 2, 2, 2), EYE_WHITE)


func _phase() -> int:
	return rules.phase if rules != null else 1


## The health bar in three parts, one per layer of the core, with the phase in the label.
func _draw_health(core_left: int) -> void:
	var w := 160.0
	var at := Vector2((CanvasModel.W * CanvasModel.CELL - w) / 2.0, 4)
	var left := float(core_left) / core_start
	var label := "GLITCH.EXE"
	if _phase() == 2:
		label = "GLITCH.EXE - ANGRY"
	elif _phase() == 3 or left <= LOW_HEALTH:
		label = "GLITCH.EXE (Not Responding)"
	PixelFont.draw_centered(self, at.x + w / 2.0, at.y, label, EYE_PUPIL)
	var bar := Rect2(at + Vector2(0, 9), Vector2(w, 5))
	draw_rect(bar, BAR_BACK)
	draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2((w - 2) * left, 3)), BAR_FILL)
	for i in [1, 2]:
		draw_rect(Rect2(bar.position + Vector2(roundf(w * i / 3.0), 0), Vector2(1, 5)), BAR_BACK)


## Corruption spit in the air: a glitching blob on an arc, and a blinking mark where it will land.
func _draw_spit(frame: int) -> void:
	if rules == null:
		return
	for s in rules.spits:
		var k := clampf(float(s["t"]) / LevelRules.SPIT_FLIGHT, 0.0, 1.0)
		var to_cell: Vector2i = s["to"]
		var target := (Vector2(to_cell) + Vector2(0.5, 0.5)) * CanvasModel.CELL
		if frame % 4 < 3:
			var m := Rect2(Vector2(to_cell * CanvasModel.CELL), Vector2(CanvasModel.CELL, CanvasModel.CELL))
			for corner in [m.position, Vector2(m.end.x - 4, m.position.y), Vector2(m.position.x, m.end.y - 4), m.end - Vector2(4, 4)]:
				draw_rect(Rect2(corner, Vector2(4, 4)), EYE_PUPIL, false, 1.0)
		var pos: Vector2 = Vector2(s["from"]).lerp(target, k) - Vector2(0, SPIT_ARC * 4.0 * k * (1.0 - k))
		pos = pos.round()
		draw_rect(Rect2(pos - Vector2(6, 5), Vector2(10, 10)), SPLIT_A)
		draw_rect(Rect2(pos - Vector2(4, 5), Vector2(10, 10)), SPLIT_B)
		draw_rect(Rect2(pos - Vector2(5, 5), Vector2(10, 10)), BODY_RAGE)
		_draw_static(pos - Vector2(8, 8), Vector2i(pos), frame)


## A pool the boss has poisoned flashes red with a countdown above it, until it drains.
func _draw_poison(frame: int) -> void:
	if rules == null:
		return
	for p in rules.poisons:
		var cells: Array[Vector2i] = p["cells"]
		var top := cells[0]
		var left := cells[0].x
		var right := cells[0].x
		for c in cells:
			top = c if c.y < top.y else top
			left = mini(left, c.x)
			right = maxi(right, c.x)
			if (frame / 3) % 2 == 0:
				draw_rect(Rect2(Vector2(c * CanvasModel.CELL), Vector2(CanvasModel.CELL, CanvasModel.CELL)), Color(1.0, 0.2, 0.2, 0.45))
		var mid := (left + right + 1) * CanvasModel.CELL / 2.0
		var label := "POISON %d" % ceili(float(p["t"]))
		var y := top.y * CanvasModel.CELL - 20.0
		var w := PixelFont.width(label, 1) + 6.0
		draw_rect(Rect2(mid - w / 2.0, y - 2, w, 12), Px.ERROR)
		PixelFont.draw_centered(self, mid, y + 1, label, Color.WHITE)


## Colour-split bands across the canvas when the boss changes phase.
func _draw_tear(frame: int) -> void:
	var canvas := Vector2(CanvasModel.W * CanvasModel.CELL, CanvasModel.H * CanvasModel.CELL)
	var strength := tear / TEAR_TIME
	for i in 7:
		var h := absi(hash(Vector2i(frame, i)))
		var y := float(h % int(canvas.y))
		var tall := 2.0 + float((h >> 9) % 9)
		var shift := float((h >> 4) % 17) - 8.0
		var a := SPLIT_A if i % 2 == 0 else SPLIT_B
		a.a *= strength
		draw_rect(Rect2(Vector2(shift, y), Vector2(canvas.x, tall)), a)


## A speech bubble above the face: the line types itself out and a few letters flicker into noise.
func _draw_speech(frame: int) -> void:
	if _say.is_empty() or _say_t > SAY_SHOW or _face_box.size == Vector2.ZERO:
		return
	var shown := mini(int(_say_t * SAY_SPEED) + 1, _say.length())
	var text := ""
	for i in shown:
		var ch := _say[i]
		if ch != " " and hash(Vector2i(i, frame)) % 31 == 0:
			ch = NOISE_CHARS[hash(Vector2i(frame, i)) % NOISE_CHARS.length()]
		text += ch
	var w := PixelFont.width(_say) + 12.0
	var canvas_w := CanvasModel.W * CanvasModel.CELL
	var tail := Vector2(_face_box.get_center().x, _face_box.position.y - 4)
	var box := Rect2(roundf(clampf(tail.x - w / 2.0, 4, canvas_w - w - 4)), maxf(tail.y - 26, 22), w, 17)
	tail.y = box.end.y + 5
	draw_colored_polygon(PackedVector2Array([Vector2(tail.x - 5, box.end.y - 1), Vector2(tail.x + 3, box.end.y - 1), tail]), EYE_PUPIL)
	draw_rect(box.grow(1), EYE_PUPIL)
	draw_rect(box, BAR_BACK)
	PixelFont.draw(self, box.position + Vector2(6, 5), text, EYE_WHITE)


## Starts the defeat from the last frame drawn before the rules cleared the corruption.
func die() -> void:
	_say = ""
	dying = 0.0
	_dead_glitch = _last_glitch.duplicate()
	_dead_cores = _last_cores.duplicate()
	_dead_center = Vector2.ZERO
	for c in _dead_cores:
		_dead_center += Vector2(c)
	if not _dead_cores.is_empty():
		_dead_center /= _dead_cores.size()


## Cell the core died in, for the burst.
func death_center() -> Vector2:
	return _dead_center


func _draw_death() -> void:
	var frame := int(_time * 12.0)
	var cell := float(CanvasModel.CELL)
	for c in _dead_glitch:
		var start := Vector2(c).distance_to(_dead_center) * FADE_PER_CELL
		if dying < start:
			_draw_static(Vector2(c) * cell, c, frame)
		elif dying < start + 0.25 and hash(Vector3i(c.x, c.y, frame)) % 2 == 0:
			draw_rect(Rect2(Vector2(c) * cell + Vector2(6, 6), Vector2(4, 4)), EYE_WHITE)
	var fall := maxf(dying - DEATH_SHAKE, 0.0)
	var alpha := clampf(1.0 - fall / 1.2, 0.0, 1.0)
	if alpha > 0.0:
		var shake := Vector2(randi_range(-2, 2), randi_range(-2, 2)) if dying < DEATH_SHAKE else Vector2.ZERO
		for c in _dead_cores:
			var spin := float(hash(c) % 100) / 100.0 - 0.5
			var drift := Vector2(spin * 140.0 * fall, 40.0 * fall * fall * 10.0 - 60.0 * fall)
			var body := BODY if int(dying * 16.0) % 2 == 0 else Color.WHITE
			body.a = alpha
			draw_rect(Rect2(Vector2(c) * cell + shake + drift, Vector2(cell, cell)), body)
		if dying < DEATH_SHAKE:
			var mid := ((_dead_center + Vector2(0.5, 0.5)) * cell + shake).round()
			for side in [-1, 1]:
				var eye := mid + Vector2(side * 10 - 5, -8)
				for i in 5:
					draw_rect(Rect2(eye + Vector2(i * 2, i * 2), Vector2(2, 2)), EYE_WHITE)
					draw_rect(Rect2(eye + Vector2(8 - i * 2, i * 2), Vector2(2, 2)), EYE_WHITE)
	if dying >= ERROR_FROM and dying < ERROR_TO:
		_draw_error_box()


## The joke that ends the fight: the Glitch crashes like any other program.
func _draw_error_box() -> void:
	var b := ERROR_BOX
	Px.bevel(self, b)
	var bar := Rect2(b.position + Vector2(3, 3), Vector2(b.size.x - 6, 12))
	draw_rect(bar, Px.NAVY)
	PixelFont.draw(self, bar.position + Vector2(4, 3), "GLITCH.EXE", Color.WHITE)
	draw_circle(b.position + Vector2(16, 30), 7.0, DialogBox.ICON_ERROR)
	PixelFont.draw(self, b.position + Vector2(14, 27), "X", Color.WHITE)
	PixelFont.draw(self, b.position + Vector2(30, 22), "This program has stopped", Px.TEXT)
	PixelFont.draw(self, b.position + Vector2(30, 32), "responding.", Px.TEXT)
	var button := Rect2(b.end.x - 70, b.end.y - 18, 62, 13)
	var pushed := dying > ERROR_FROM + 1.4
	Px.bevel(self, button, not pushed)
	PixelFont.draw_centered(self, button.get_center().x, button.position.y + 4, "End Task", Px.TEXT)
