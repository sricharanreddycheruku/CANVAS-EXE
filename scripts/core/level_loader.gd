class_name LevelLoader
extends RefCounted
## Reads the plain-text level format: `key: value` header lines, a `---` line,
## then 18 rows of 32 characters (see README.md for the legend).

const KNOWN_TOOLS = ["pencil", "eraser", "picker", "fill", "select"]


static func load_file(path: String, errors: Array[String]) -> LevelData:
	if not FileAccess.file_exists(path):
		errors.append("Missing level file: %s" % path)
		return LevelData.new()
	return parse(FileAccess.get_file_as_string(path), errors)


static func parse(text: String, errors: Array[String]) -> LevelData:
	var data := LevelData.new()
	var lines := text.replace("\r", "").split("\n")
	var i := 0
	while i < lines.size() and lines[i].strip_edges() != "---":
		_parse_header_line(lines[i].strip_edges(), data, errors)
		i += 1
	if i >= lines.size():
		errors.append("Missing the --- line between header and grid")
		return data

	var rows: Array[String] = []
	for row in lines.slice(i + 1):
		if not row.strip_edges().is_empty():
			rows.append(row.strip_edges())
	_parse_grid(rows, data, errors)
	return data


static func _parse_header_line(line: String, data: LevelData, errors: Array[String]) -> void:
	if line.is_empty() or line.begins_with(";"):
		return
	var colon := line.find(":")
	if colon < 0:
		errors.append("Header line without ':' -> %s" % line)
		return
	var key := line.substr(0, colon).strip_edges()
	var value := line.substr(colon + 1).strip_edges()
	match key:
		"name":
			data.file_name = value
		"ink":
			data.ink = value.to_int()
		"hint":
			data.hint = value
		"bot":
			data.bot.append(value)
		"corrupt":
			data.corrupt = value.to_float()
		"par":
			data.par = value.to_int()
		"world":
			data.world = clampi(value.to_int(), 1, 4)
		"intro_title":
			data.intro_title = value
		"intro":
			data.intro.append(value)
		"tools":
			for tool in _split_list(value):
				if KNOWN_TOOLS.has(tool):
					data.tools.append(tool)
				else:
					errors.append("Unknown tool: %s" % tool)
		"colors":
			for color_name in _split_list(value):
				var m := Mat.from_name(color_name)
				if Mat.is_pickable(m):
					data.colors.append(m)
				else:
					errors.append("Unknown or unpickable colour: %s" % color_name)
		_:
			errors.append("Unknown header key: %s" % key)


static func _parse_grid(rows: Array[String], data: LevelData, errors: Array[String]) -> void:
	if rows.size() != CanvasModel.H:
		errors.append("Grid has %d rows, expected %d" % [rows.size(), CanvasModel.H])
	data.cells.resize(CanvasModel.W * CanvasModel.H)
	var spawns := 0
	var goals := 0
	for y in mini(rows.size(), CanvasModel.H):
		var row := rows[y]
		if row.length() != CanvasModel.W:
			errors.append("Row %d has %d characters, expected %d" % [y, row.length(), CanvasModel.W])
		for x in mini(row.length(), CanvasModel.W):
			var ch := row[x]
			var m := Mat.PAPER
			if ch == "P":
				data.spawn = Vector2i(x, y)
				spawns += 1
			elif ch == "S":
				data.goal = Vector2i(x, y)
				goals += 1
			elif ch == "b" or ch == "q":
				data.bugs.append([Vector2i(x, y), 1 if ch == "b" else -1])
			else:
				m = Mat.from_char(ch)
				if m < 0:
					errors.append("Unknown grid character '%s' at %d,%d" % [ch, x, y])
					m = Mat.PAPER
			# A marker set inside a pool stays water, so it leaves no dry hole behind.
			if m == Mat.PAPER and ch in ["P", "S", "b", "q"] and x > 0 and x + 1 < row.length() \
					and row[x - 1] == "B" and row[x + 1] == "B":
				m = Mat.BLUE
			data.cells[y * CanvasModel.W + x] = m
	if spawns != 1:
		errors.append("Expected exactly one P (spawn), found %d" % spawns)
	if goals != 1:
		errors.append("Expected exactly one S (save goal), found %d" % goals)


static func _split_list(value: String) -> Array[String]:
	var items: Array[String] = []
	for part in value.split(","):
		if not part.strip_edges().is_empty():
			items.append(part.strip_edges())
	return items


## Writes `data` in the same text format `parse` reads (used by the level editor to save
## and share a file). Bugs, intros and the test bot are not written.
static func to_text(data: LevelData) -> String:
	var lines: Array[String] = [
		"name: %s" % data.file_name,
		"world: %d" % data.world,
		"ink: %d" % data.ink,
	]
	if not data.tools.is_empty():
		lines.append("tools: %s" % ", ".join(data.tools))
	if not data.colors.is_empty():
		lines.append("colors: %s" % ", ".join(data.colors.map(func(m: int) -> String: return Mat.NAMES[m])))
	if not data.hint.is_empty():
		lines.append("hint: %s" % data.hint)
	lines.append("---")
	for y in CanvasModel.H:
		var row := ""
		for x in CanvasModel.W:
			var cell := Vector2i(x, y)
			if cell == data.spawn:
				row += "P"
			elif cell == data.goal:
				row += "S"
			else:
				row += Mat.CHARS[data.cells[y * CanvasModel.W + x]]
		lines.append(row)
	return "\n".join(lines) + "\n"
