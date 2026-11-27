extends Node
## Buckshot Roulette NX crossplay mod for the PC (Steam) version: multiplayer with the Switch port over 18-digit codes.
## At start-up the game's multiplayer scripts (res://multiplayer) are pointed at "NxSteam" (this mod's SteamStub.gd +
## SteamNet.gd) instead of Steam's lobbies and P2P networking. Everything else stays real Steam (achievements,
## leaderboards, your name and ID). Remove override.cfg and the nx_crossplay folder to undo it.

const ROOT := "res://multiplayer"

# Keys (the Switch has these in its + menu, ONLINE tab):
#   F7  show (and copy) this player's own code: for a host that cannot be reached, the joining player's code
#   F8  host: let in the player whose code is on the clipboard (both routers then open toward each other)
var toast: Label
var toast_until := 0

func _init() -> void:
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
	print("[nx crossplay] multiplayer over codes: %d scripts use NxSteam" % patched)
	process_mode = Node.PROCESS_MODE_ALWAYS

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
	if st == null:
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
