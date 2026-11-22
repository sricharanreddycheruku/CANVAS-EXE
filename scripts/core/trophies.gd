class_name Trophies
extends RefCounted
## The trophies: [id, name, how to earn it].

const LIST := [
	["first_save", "Ctrl+S", "Save your first file."],
	["gold", "Gold Rush", "Earn a gold floppy."],
	["refund", "Take It Back", "Undo to get ink back."],
	["squash", "Exterminator", "Squash a pixel bug."],
	["splash", "Making Waves", "Jump into water."],
	["speedy", "Speed Save", "Save in under 10 seconds."],
	["timelapse", "Director's Cut", "Watch a timelapse."],
	["about", "Read the Manual", "Open Help > About."],
	["maker", "Level Designer", "Beat your own file."],
	["hands_off", "Hands Off", "Watch the whole title demo."],
	["boss", "Antivirus", "Delete GLITCH.EXE."],
	["perfect", "Pixel Perfect", "Earn every gold floppy."],
]


static func name_of(id: String) -> String:
	for entry in LIST:
		if entry[0] == id:
			return entry[1]
	return id
