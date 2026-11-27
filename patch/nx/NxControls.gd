extends Node
# Controller additions. The game has its own controller mode (ControllerManager): D-pad moves the focus, A = ui_accept,
# B = ui_cancel, X = reset, + = exit game, ZL = free look. It swaps to it on any joypad button and back to mouse mode on
# mouse input (the engine's virtual mouse: right stick, ZR / ZL clicks, touch). The game leaves the left stick unbound,
# so here it acts as a second D-pad: it sends D-pad presses (hold to repeat), which also switch the game to controller mode.
# Loaded by NxMenu.gd, so it ships in nx_patch.pck as well. Idle while the Minus menu is open.

var menu: Node # NxMenu, set by the menu; its panel being visible disables this node
var stick_nav := true

const PRESS := 0.6 # stick deflection that counts as a direction
const RELEASE := 0.4 # must drop below this before the direction is released (hysteresis)
const REPEAT_DELAY := 0.4
const REPEAT_RATE := 0.15

var dir := -1 # JoyButton currently held through the stick, or -1
var stick := Vector2.ZERO # left stick, tracked from the input events (works for real and injected input alike)
var repeat_t := 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

func _menu_open() -> bool:
	return menu != null and menu.panel != null and menu.panel.visible

func _input(event):
	if event is InputEventJoypadButton and event.pressed and !_menu_open():
		# After the game has handled it (it switches to controller mode on joypad buttons).
		_ensure_focus.call_deferred()
	if event is InputEventJoypadMotion and event.device == 0:
		if event.axis == JOY_AXIS_LEFT_X:
			stick.x = event.axis_value
		elif event.axis == JOY_AXIS_LEFT_Y:
			stick.y = event.axis_value

func _process(delta):
	if !stick_nav or _menu_open() or get_tree().paused:
		_set_dir(-1)
		return
	var v := stick
	var want := dir
	if v.length() < RELEASE:
		want = -1
	elif v.length() >= PRESS:
		# Dominant axis picks the direction.
		if abs(v.x) > abs(v.y):
			want = JOY_BUTTON_DPAD_RIGHT if v.x > 0 else JOY_BUTTON_DPAD_LEFT
		else:
			want = JOY_BUTTON_DPAD_DOWN if v.y > 0 else JOY_BUTTON_DPAD_UP
	if want != dir:
		_set_dir(want)
		repeat_t = -REPEAT_DELAY
	elif dir != -1:
		# Repeat with real time, not game time (the cheat menu can speed the game up).
		repeat_t += delta / max(Engine.time_scale, 0.01)
		if repeat_t >= REPEAT_RATE:
			repeat_t -= REPEAT_RATE
			_send(dir, false)
			_send(dir, true)

# The game puts the controller selection on a phase's first button only when controller mode is already on as the phase
# starts (waiver, items, shotgun...). After a touch it is off, and the game's way back (its previous focus) points at a
# button of an earlier phase that is gone: nothing gets selected. Then select the first visible button of this phase.
func _ensure_focus():
	var cursor := _find_script("CursorManager.gd")
	if OS.get_environment("NX_DEBUG_FOCUS") == "1":
		var fo := get_viewport().gui_get_focus_owner()
		print("[nx focus] cursor=%s active=%s focus=%s visible=%s" % [cursor, cursor.controller_active if cursor else "-", fo, fo.is_visible_in_tree() if fo else "-"])
	if cursor == null or !cursor.controller_active:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		return
	for cm in _find_scripts("ControllerManager.gd"):
		for b in cm.buttons:
			if _selectable(b):
				b.grab_focus()
				return
	# not in the game's lists (e.g. the credits' return button): any selectable control on screen
	for c in get_tree().current_scene.find_children("*", "Control", true, false):
		if _selectable(c):
			c.grab_focus()
			if OS.get_environment("NX_DEBUG_FOCUS") == "1":
				print("[nx focus] grabbed %s, owner now %s" % [c, get_viewport().gui_get_focus_owner()])
			return
	if OS.get_environment("NX_DEBUG_FOCUS") == "1":
		for c in get_tree().current_scene.find_children("*", "Control", true, false):
			if c.focus_mode != Control.FOCUS_NONE:
				print("[nx focus] candidate %s visible=%s mode=%d" % [c.name, c.is_visible_in_tree(), c.focus_mode])

func _selectable(c) -> bool:
	if !(c is Control) or !c.is_visible_in_tree() or c.focus_mode == Control.FOCUS_NONE:
		return false
	return !(c is BaseButton and c.disabled)

# Nodes with a given script in the current scene, looked up once per scene (searching the whole scene, about 2000
# nodes, on every button press cost frames on the Switch).
var found_cache := {} # script name -> [scene instance id, [nodes]]

func _find_scripts(script_name: String) -> Array:
	var scene := get_tree().current_scene
	if scene == null:
		return []
	var c = found_cache.get(script_name)
	if c and c[0] == scene.get_instance_id():
		return c[1].filter(func(n): return is_instance_valid(n))
	var found := []
	for n in scene.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc and sc.resource_path.ends_with("/" + script_name):
			found.append(n)
	found_cache[script_name] = [scene.get_instance_id(), found]
	return found

func _find_script(script_name: String) -> Node:
	var all := _find_scripts(script_name)
	return all[0] if all.size() > 0 else null

func _set_dir(b: int):
	if b == dir:
		return
	if dir != -1:
		_send(dir, false)
	dir = b
	if dir != -1:
		_send(dir, true)

func _send(b: int, pressed: bool):
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = b
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
