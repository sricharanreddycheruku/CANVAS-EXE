class_name LevelData
extends RefCounted
## Everything one level file describes.

var file_name := "untitled.pxl"
var ink := 0
var tools: Array[String] = []
var colors: Array[int] = []
var hint := ""
## Short how-to shown in a dialog the first time the level is entered (and on H).
var intro_title := ""
var intro: Array[String] = []
var spawn := Vector2i.ZERO
var goal := Vector2i.ZERO
var cells := PackedByteArray()
## Seconds between corruption spreads (0 = Corruption.DEFAULT_EVERY).
var corrupt := 0.0
## Ink for a gold floppy: save the file spending at most this much (0 = no gold for this level).
var par := 0
## Which world the level belongs to (1 Hills, 2 Caves, 3 Blocks, 4 Glitch): sets the backdrop and music.
var world := 1
## Pixel bugs at the start: [cell, direction] pairs (`b` walks right, `q` walks left in the grid).
var bugs: Array = []
## The test bot's solution, one step per `bot:` line (the game ignores it; see tests/run_tests.gd).
var bot: Array[String] = []
