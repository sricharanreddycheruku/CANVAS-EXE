class_name GoalIcon
extends Node2D
## The floppy disk you reach to save the level. Bobs gently so it reads as the goal.

const ROWS = [
	"kkkkkkkkkkkkk.",
	"kbbsssssssbbbk",
	"kbbsddssssbbbk",
	"kbbsddssssbbbk",
	"kbbsssssssbbbk",
	"kbbbbbbbbbbbbk",
	"kbwwwwwwwwwwbk",
	"kbwkkkkkkkkwbk",
	"kbwwwwwwwwwwbk",
	"kbwkkkkkkkwwbk",
	"kbwwwwwwwwwwbk",
	"kbwwwwwwwwwwbk",
	"kbbbbbbbbbbbbk",
	"kkkkkkkkkkkkkk",
]
const COLORS = {
	"k": Color("#23222e"),
	"b": Color("#3b5bdb"),
	"s": Color("#c9ced6"),
	"d": Color("#23222e"),
	"w": Color("#ffffff"),
}

const LOCK_ROWS = [
	"..kkkk..",
	".k....k.",
	".k....k.",
	"kkkkkkkk",
	"kyyyyyyk",
	"kyyk.yyk",
	"kyyyyyyk",
	"kkkkkkkk",
]
const LOCK_COLORS = {"k": Color("#23222e"), "y": Color("#f2c14e")}

var cell := Vector2i(-1, -1):
	set(value):
		cell = value
		_spin = -1.0
## Seconds into the save spin (the disk flips and rises), or -1.
var _spin := -1.0
const SPIN_TIME := 0.6
const SPIN_RISE := 14.0
## Sealed by the Glitch: drawn behind static with a padlock until the core is gone.
var sealed := false
var _time := 0.0


const GOLD_COLORS = {
	"k": Color("#5a3d0a"),
	"b": Color("#f2c14e"),
	"s": Color("#fff3c4"),
	"d": Color("#5a3d0a"),
	"w": Color("#ffffff"),
}


static func draw_icon(ci: CanvasItem, pos: Vector2, scale := 1.0, gold := false) -> void:
	Px.sprite(ci, pos, ROWS, GOLD_COLORS if gold else COLORS, scale)


## The file was saved: the disk spins and rises with a few sparkles.
func spin() -> void:
	_spin = 0.0


func _process(delta: float) -> void:
	_time += delta
	if _spin >= 0.0:
		_spin += delta
	queue_redraw()


func _draw() -> void:
	if cell.x < 0:
		return
	var bob := roundf(sin(_time * 3.0) * 1.5)
	var at := Vector2(cell * CanvasModel.CELL)
	if sealed:
		draw_icon(self, at + Vector2(1, 1))
		for i in 14:
			var h := absi(hash(Vector2i(i, int(_time * 3.0))))
			var p := Vector2(h % 14, (h >> 4) % 14)
			draw_rect(Rect2(at + Vector2(1, 1) + p, Vector2(2, 1)), Mat.shade(Mat.GLITCH))
		Px.sprite(self, at + Vector2(4, 4), LOCK_ROWS, LOCK_COLORS)
		return
	if _spin >= 0.0:
		_draw_spin(at)
		return
	# A soft halo, so the goal stands out against every world.
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(20, 20)), Color(1, 0.95, 0.7, 0.35))
	draw_icon(self, at + Vector2(1, 1 + bob))


func _draw_spin(at: Vector2) -> void:
	var k := minf(_spin / SPIN_TIME, 1.0)
	var ease := 1.0 - (1.0 - k) * (1.0 - k)
	var center := at + Vector2(8, 8 - SPIN_RISE * ease)
	var grow := 1.0 + 0.5 * ease
	var flip := cos(minf(_spin, SPIN_TIME) * 6.0 * PI) if k < 1.0 else 1.0
	for i in 4:
		var a := _spin * 4.0 + i * PI / 2.0
		var p := (center + Vector2.from_angle(a) * (10.0 + 6.0 * ease)).round()
		draw_rect(Rect2(p - Vector2(2, 0), Vector2(5, 1)), Color("#f2c14e"))
		draw_rect(Rect2(p - Vector2(0, 2), Vector2(1, 5)), Color("#f2c14e"))
	draw_set_transform(center, 0.0, Vector2(grow * (flip if absf(flip) > 0.15 else 0.15 * signf(flip + 0.0001)), grow))
	draw_icon(self, Vector2(-7, -7))
	draw_set_transform(Vector2.ZERO)
