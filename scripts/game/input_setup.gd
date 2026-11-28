class_name InputSetup
extends RefCounted
## Registers the game's input actions in code, so project.godot stays short and readable.
## Physical key codes keep WASD in the same place on every keyboard layout.

const ACTIONS = {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_W, KEY_UP, KEY_SPACE],
	"undo": [KEY_Z],
	"redo": [KEY_Y],
	"restart": [KEY_R],
	"tool_1": [KEY_1],
	"tool_2": [KEY_2],
	"tool_3": [KEY_3],
	"tool_4": [KEY_4],
	"tool_5": [KEY_5],
	"help": [KEY_H, KEY_F1],
	"menu_up": [KEY_UP, KEY_W],
	"menu_down": [KEY_DOWN, KEY_S],
	"confirm": [KEY_ENTER, KEY_KP_ENTER],
	"back": [KEY_ESCAPE],
}

## Gamepad button mappings for handheld and controller play.
const JOYPAD_BUTTONS = {
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"jump": [JOY_BUTTON_A],
	"undo": [JOY_BUTTON_B, JOY_BUTTON_X],
	"redo": [JOY_BUTTON_Y],
	"restart": [JOY_BUTTON_BACK, JOY_BUTTON_LEFT_SHOULDER],
	"help": [JOY_BUTTON_RIGHT_SHOULDER],
	"menu_up": [JOY_BUTTON_DPAD_UP],
	"menu_down": [JOY_BUTTON_DPAD_DOWN],
	"confirm": [JOY_BUTTON_A],
	"back": [JOY_BUTTON_START],
}

## Analog stick axes: [axis_index, axis_value_sign].
const JOYPAD_AXES = {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
}


static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		if JOYPAD_BUTTONS.has(action):
			for btn in JOYPAD_BUTTONS[action]:
				var j_event := InputEventJoypadButton.new()
				j_event.button_index = btn
				InputMap.action_add_event(action, j_event)
		if JOYPAD_AXES.has(action):
			var axis_info: Array = JOYPAD_AXES[action]
			var a_event := InputEventJoypadMotion.new()
			a_event.axis = axis_info[0]
			a_event.axis_value = axis_info[1]
			InputMap.action_add_event(action, a_event)


## Ctrl+Shift+Z is a common redo shortcut; checked before undo, since Z alone matches undo.
static func is_shift_redo(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and key.ctrl_pressed and key.shift_pressed \
			and key.physical_keycode == KEY_Z
