class_name Px
extends RefCounted
## Small pixel-art drawing helpers and the window colours, shared by every hand-drawn node.

const FACE := Color("#c3c3c3")
const LIGHT := Color("#ffffff")
const SHADOW := Color("#808080")
const DARK := Color("#3a3a3a")
const NAVY := Color("#1c2f7a")
const NAVY_LIGHT := Color("#4a74d9")
const TEXT := Color("#111111")
const TEXT_DIM := Color("#5a5a66")
const ERROR := Color("#c42b2b")


## A 1-pixel (or `thickness`) outline drawn with filled rects, so it stays crisp when scaled.
static func outline(ci: CanvasItem, r: Rect2, color: Color, thickness := 1.0) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, thickness), color)
	ci.draw_rect(Rect2(r.position.x, r.end.y - thickness, r.size.x, thickness), color)
	ci.draw_rect(Rect2(r.position.x, r.position.y, thickness, r.size.y), color)
	ci.draw_rect(Rect2(r.end.x - thickness, r.position.y, thickness, r.size.y), color)


## A retro 3D box: raised for buttons and windows, sunken for fields and the canvas.
static func bevel(ci: CanvasItem, r: Rect2, raised := true, face := FACE) -> void:
	ci.draw_rect(r, face)
	if raised:
		_edges(ci, r, LIGHT, DARK)
		_edges(ci, r.grow(-1), face, SHADOW)
	else:
		_edges(ci, r, SHADOW, LIGHT)
		_edges(ci, r.grow(-1), DARK, face)


## Draws a sprite given as rows of characters; each character maps to a colour, "." is clear.
static func sprite(ci: CanvasItem, pos: Vector2, rows: Array, colors: Dictionary, scale := 1.0,
		flip := false) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var col = colors.get(row[x])
			if col == null:
				continue
			var dx := (row.length() - 1 - x) if flip else x
			ci.draw_rect(Rect2(pos.x + dx * scale, pos.y + y * scale, scale, scale), col)


static func sprite_size(rows: Array, scale := 1.0) -> Vector2:
	var row: String = rows[0]
	return Vector2(row.length(), rows.size()) * scale


static func _edges(ci: CanvasItem, r: Rect2, top_left: Color, bottom_right: Color) -> void:
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), top_left)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), top_left)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), bottom_right)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), bottom_right)


## A keyboard key drawn as a little raised button with its label, e.g. "A", "Space", "Esc".
## Arrow keys are "LEFT", "RIGHT", "UP", "DOWN"; mouse buttons are "LMB", "RMB". Returns the width.
static func keycap(ci: CanvasItem, pos: Vector2, key: String) -> float:
	if key == "LMB" or key == "RMB":
		_mouse(ci, pos, key == "LMB")
		return 11.0
	var arrows := {"LEFT": Vector2.LEFT, "RIGHT": Vector2.RIGHT, "UP": Vector2.UP, "DOWN": Vector2.DOWN}
	var w := 13.0 if arrows.has(key) or key.length() == 1 else PixelFont.width(key) + 8.0
	var r := Rect2(pos, Vector2(w, 13))
	bevel(ci, r, true, Color("#f0f0f0"))
	ci.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 2), Vector2(r.size.x - 2, 1)), Color("#9a9a9a"))
	if arrows.has(key):
		var d: Vector2 = arrows[key]
		var c := r.get_center() - Vector2(0.5, 1)
		var side := Vector2(-d.y, d.x)
		ci.draw_colored_polygon(PackedVector2Array([c + d * 3.0, c - d * 2.0 + side * 3.0, c - d * 2.0 - side * 3.0]), Color("#202028"))
	else:
		PixelFont.draw(ci, Vector2(roundf(r.get_center().x - PixelFont.width(key) / 2.0), r.position.y + 3), key, Color("#202028"))
	return w


## A small mouse with its left or right button highlighted.
static func _mouse(ci: CanvasItem, pos: Vector2, left: bool) -> void:
	var body := Rect2(pos + Vector2(0, 0), Vector2(11, 14))
	ci.draw_rect(body, Color("#202028"))
	ci.draw_rect(body.grow(-1), Color("#f0f0f0"))
	ci.draw_rect(Rect2(pos + Vector2(1 if left else 6, 1), Vector2(4, 5)), Color("#e8413b"))
	ci.draw_rect(Rect2(pos + Vector2(5, 1), Vector2(1, 5)), Color("#202028"))
	ci.draw_rect(Rect2(pos + Vector2(1, 6), Vector2(9, 1)), Color("#202028"))


## A row of keycaps separated by small gaps ("/" between alternatives). Returns the width.
static func keycaps(ci: CanvasItem, pos: Vector2, keys: Array) -> float:
	var x := 0.0
	for i in keys.size():
		if i > 0:
			x += 3.0
		x += keycap(ci, pos + Vector2(x, 0), keys[i])
	return x
