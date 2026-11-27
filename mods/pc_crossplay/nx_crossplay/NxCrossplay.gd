extends Node
## Buckshot Roulette NX crossplay mod for the PC (Steam) version: multiplayer with the Switch port over 18-digit codes.
## At start-up the game's multiplayer scripts (res://multiplayer) are pointed at "NxSteam" (this mod's SteamStub.gd +
## SteamNet.gd) instead of Steam's lobbies and P2P networking. Everything else stays real Steam (achievements,
## leaderboards, your name and ID). Remove override.cfg and the nx_crossplay folder to undo it.

const ROOT := "res://multiplayer"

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
