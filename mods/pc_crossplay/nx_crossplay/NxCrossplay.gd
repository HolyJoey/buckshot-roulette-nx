extends Node
## Buckshot Roulette NX crossplay mod for the PC (Steam) version: multiplayer with the Switch port over 18-digit codes.
## At start-up the game's multiplayer scripts (res://multiplayer) are pointed at "NxSteam" (this mod's SteamStub.gd +
## SteamNet.gd) instead of Steam's lobbies and P2P networking. Everything else stays real Steam (achievements,
## leaderboards, your name and ID). Remove override.cfg and the nx_crossplay folder to undo it.
## The main menu gets a "MULTIPLAYER: CROSSPLAY / STEAM" line: in STEAM mode (applied at the next start) nothing is
## patched and the game's normal Steam lobbies work as before.

const ROOT := "res://multiplayer"
const SETTINGS := "user://nx_crossplay/settings.cfg"
const MENU_SCENE := "res://scenes/menu.tscn"

var crossplay := true        # the mode this run started with
var crossplay_saved := true  # the mode for the next start
var menu_label: Label
var menu_button_class: Node
var menu_button: Button
var last_scene: Node

# Keys (the Switch has these in its + menu, ONLINE tab):
#   F7  show (and copy) this player's own code: for a host that cannot be reached, the joining player's code
#   F8  host: let in the player whose code is on the clipboard (both routers then open toward each other)
#   F9  "my router forwards port 41950" on/off (a port forward set up by hand: codes then always use that port)
var toast: Label
var toast_until := 0

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		crossplay = String(cfg.get_value("mode", "multiplayer", "crossplay")) != "steam"
	crossplay_saved = crossplay
	if not crossplay:
		print("[nx crossplay] multiplayer mode STEAM: the game's own Steam lobbies, nothing patched")
		return
	var patched := 0
	for path in _scripts(ROOT):
		var s = load(path)
		if not s is GDScript or not s.has_source_code():
			continue
		var re := RegEx.new()
		re.compile("(?<![A-Za-z0-9_])Steam\\.")
		var code: String = s.source_code
		var out := re.sub(code, "NxSteam.", true)
		# COPY LOBBY ID also shows the code on screen (to type it on a Switch), besides copying it
		out = out.replace('Console_Copypaste(tr("MP_UI LOBBY ID MESSAGE COPIED"))', 'Console_Copypaste(str(GlobalSteam.LOBBY_ID))')
		if out != code:
			s.source_code = out
			if s.reload() == OK:
				patched += 1
			else:
				push_warning("[nx crossplay] could not reload " + path)
	print("[nx crossplay] multiplayer mode CROSSPLAY: %d scripts use NxSteam" % patched)

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	toast = Label.new()
	toast.position = Vector2(24, 24)
	toast.add_theme_font_size_override("font_size", 22)
	toast.add_theme_color_override("font_outline_color", Color.BLACK)
	toast.add_theme_constant_override("outline_size", 6)
	layer.add_child(toast)

func _process(_delta: float) -> void:
	if toast and toast.text != "" and Time.get_ticks_msec() > toast_until:
		toast.text = ""
	var scene := get_tree().current_scene
	if scene != last_scene:
		last_scene = scene
		if scene and scene.scene_file_path == MENU_SCENE:
			_add_menu_line(scene)

# One more line under EXIT, made from the game's own EXIT entry (same font, hover sound, mouse and controller focus).
func _add_menu_line(scene: Node) -> void:
	var screen := scene.find_child("main screen", true, false)
	var manager = scene.find_child("menu manager", true, false)
	if screen == null or manager == null:
		return
	var src_label := screen.get_node_or_null("button_exit") as Label
	var src_button := screen.get_node_or_null("true button_exit") as Button
	var above := screen.get_node_or_null("true button_credits") as Button
	if src_label == null or src_button == null or above == null or screen.get_node_or_null("button_credits") == null:
		return
	var label := src_label.duplicate() as Label
	label.name = "button_nx crossplay"
	label.position += src_label.position - (screen.get_node("button_credits") as Label).position
	screen.add_child(label)
	var button := src_button.duplicate() as Button
	button.name = "true button_nx crossplay"
	button.position.y += src_button.position.y - above.position.y
	screen.add_child(button)
	menu_button = button
	var bc = button.get_child(0)
	if bc and "isActive" in bc:
		bc.alias = "nx crossplay"
		if bc.ui == src_label:
			bc.ui = label
		if bc.t == src_label:
			bc.t = label
		bc.is_pressed.connect(_toggle_mode)
		manager.buttons.append(bc)  # the menu switches it off with the others during scene changes
		menu_button_class = bc
	# controller: EXIT <-> this line
	src_button.focus_neighbor_bottom = src_button.get_path_to(button)
	button.focus_neighbor_top = button.get_path_to(src_button)
	button.focus_neighbor_bottom = NodePath()
	menu_label = label
	_update_menu_label()

func _update_menu_label() -> void:
	if menu_label == null or not is_instance_valid(menu_label):
		return
	var text := "MULTIPLAYER: " + ("CROSSPLAY" if crossplay_saved else "STEAM")
	if crossplay_saved != crossplay:
		text += " (AFTER RESTART)"
	menu_label.text = text
	if menu_button_class and is_instance_valid(menu_button_class) and menu_button_class.adding_cursor:
		menu_button_class.orig = text
	# the game's menu buttons are invisible boxes over their (centred) text: size this one to the new text
	if menu_button and is_instance_valid(menu_button):
		var font := menu_label.get_theme_font("font")
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, menu_label.get_theme_font_size("font_size")).x * menu_label.scale.x
		var h := menu_button.size.y * menu_button.scale.y
		var centre := menu_label.get_global_rect().get_center().x
		menu_button.scale = Vector2.ONE
		menu_button.size = Vector2(w, h)
		menu_button.global_position.x = centre - w / 2.0

func _toggle_mode() -> void:
	crossplay_saved = not crossplay_saved
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("mode", "multiplayer", "crossplay" if crossplay_saved else "steam")
	cfg.save(SETTINGS)
	_update_menu_label()
	if crossplay_saved != crossplay:
		_say("Multiplayer will use %s after you restart the game." % ("crossplay codes (Switch + PC)" if crossplay_saved else "normal Steam lobbies"))
	else:
		toast.text = ""

func _say(text: String, seconds := 8.0) -> void:
	print("[nx crossplay] ", text)
	if toast:
		toast.text = text
		toast_until = Time.get_ticks_msec() + int(seconds * 1000)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var st = get_node_or_null("/root/NxSteam")
	if st == null or not crossplay:
		return
	if k.keycode == KEY_F7:
		st.nx_open()
		_say("Finding your code...", 3.0)
		await get_tree().create_timer(2.5, true, false, true).timeout
		var code: int = st.nx_my_code()
		if code > 0:
			DisplayServer.clipboard_set(str(code))
			_say("Your code: %d (copied)" % code, 20.0)
		else:
			_say("No internet address found (no connection, or the network blocks it).")
	elif k.keycode == KEY_F9 and st.has_method("nx_set_forced_port"):
		st.nx_set_forced_port(not st.nx_forced_port())
		if st.nx_forced_port():
			_say("Port forward ON: codes use port 41950. Host again.", 8.0)
		else:
			_say("Port forward OFF: codes use the port the router reports.", 6.0)
	elif k.keycode == KEY_F8:
		var code := DisplayServer.clipboard_get().strip_edges()
		if code.length() == 18 and code.is_valid_int() and st.nx_add_player_code(int(code)):
			_say("Letting in %s for a minute: they can join now." % code)
		else:
			_say("F8: copy the player's 18-digit code first.")

func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var p := dir.path_join(f)
		if d.current_is_dir():
			out.append_array(_scripts(p))
		elif f.ends_with(".gd"):
			out.append(p)
		elif f.ends_with(".gd.remap"):
			out.append(p.trim_suffix(".remap"))
		f = d.get_next()
	return out
