extends Node
# Renderer comparison (test aid): when sdmc:/switch/buckshot_roulette/nx_refshot.txt exists (or NX_REFSHOT_DIR is set on
# a PC), captures the same frames as the PC reference script (main menu; the corridor at a frozen camera moment) as
# refshot_<menu|corridor>_<renderer>.png next to that file, then quits. Does nothing otherwise.
const TRIGGER := "sdmc:/switch/buckshot_roulette/nx_refshot.txt"

var out_dir := ""
var tag := ""
var state := "menu"
var t := 0.0
var wait := 0
var bathroom_done := false
var logged_cam := false
var bath_extra := 0

func _ready():
	out_dir = OS.get_environment("NX_REFSHOT_DIR")
	if out_dir.is_empty() and FileAccess.file_exists(TRIGGER):
		out_dir = TRIGGER.get_base_dir()
	if out_dir.is_empty():
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10000 # after the game's own scripts: its camera code would undo a fixed camera
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	tag = "deko" if adapter.contains("deko") else ("zink" if adapter.contains("zink") else adapter.get_slice(" ", 0))
	# the compiler settings (dkgl GL_VERSION "... uam-o3-d1") in the name, for runs that compare them
	var api := RenderingServer.get_video_adapter_api_version()
	if api.contains("uam-"):
		tag += "_" + api.get_slice("uam-", 1).get_slice(" ", 0)
	print("[nx refshot] capturing as '%s' into %s" % [tag, out_dir])

func _node(script_name: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc and sc.resource_path.ends_with("/" + script_name):
			return n
	return null

# Variants of the frozen corridor frame (no screen filters), each switching one thing off, to find where two renderers
# differ: textures only, no ambient/sky light, no lamps.
var variants: Array = Array(OS.get_environment("NX_REFSHOT_VARIANTS").split(",", false)) if OS.has_environment("NX_REFSHOT_VARIANTS") else ["flatwhite"]
var variant_index := 0
var env: Environment
var saved_ambient := {}

func _variant(i: int):
	variant_index = i
	if env == null:
		var we = get_tree().root.find_children("*", "WorldEnvironment", true, false)
		env = we[0].environment if we.size() > 0 else null
	# undo the previous variant
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mi.get_meta("nx_override") if mi.has_meta("nx_override") else mi.material_override
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l.has_meta("nx_color"):
			l.light_color = l.get_meta("nx_color")
		if l.has_meta("nx_shadow"):
			l.shadow_enabled = l.get_meta("nx_shadow")
	if env:
		env.adjustment_enabled = true
	if env and saved_ambient.size() > 0:
		env.ambient_light_source = saved_ambient.source
		env.ambient_light_energy = saved_ambient.energy
		env.ambient_light_sky_contribution = saved_ambient.sky
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l.has_meta("nx_hidden"):
			l.visible = true
	if i > variants.size():
		_close_ups()
		return
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("nx_override"):
			mi.set_meta("nx_override", mi.material_override)
	match variants[i - 1]:
		"albedo":
			# every mesh unlit with its own albedo texture and colour: only the textures show
			for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var src: Material = mi.get_active_material(0)
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				if src is BaseMaterial3D:
					m.albedo_texture = src.albedo_texture
					m.albedo_color = src.albedo_color
				mi.material_override = m
		"whitelights":
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				l.set_meta("nx_color", l.light_color)
				l.light_color = Color.WHITE
		"litstandard":
			# white lights and Godot's standard lit material with each mesh's own texture: the game's own shaders out
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				l.set_meta("nx_color", l.light_color)
				l.light_color = Color.WHITE
			for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var src: Material = mi.get_active_material(0)
				var m := StandardMaterial3D.new()
				if src is BaseMaterial3D:
					m.albedo_texture = src.albedo_texture
					m.albedo_color = src.albedo_color
				mi.material_override = m
		"diffuseonly", "lambert", "flatwhite", "flatwhite_noadjust", "onelight":
			var name: String = variants[i - 1]
			var first := true
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				l.set_meta("nx_color", l.light_color)
				l.light_color = Color.WHITE
				if name == "onelight" and l.is_visible_in_tree():
					if first:
						first = false
					else:
						l.visible = false
						l.set_meta("nx_hidden", true)
			for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var src: Material = mi.get_active_material(0)
				var m := StandardMaterial3D.new()
				m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				m.metallic = 0.0
				if name == "lambert":
					m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
				if name.begins_with("flatwhite") or name == "onelight":
					m.albedo_color = Color(0.7, 0.7, 0.7)
				elif src is BaseMaterial3D:
					m.albedo_texture = src.albedo_texture
					m.albedo_color = src.albedo_color
				mi.material_override = m
			if name == "flatwhite_noadjust" and env:
				saved_ambient = {"source": env.ambient_light_source, "energy": env.ambient_light_energy, "sky": env.ambient_light_sky_contribution}
				env.adjustment_enabled = false
	state = "variant"
	wait = 30

# The table as the player sees it on sitting down: the end of the game's own "camera enter backroom" animation (the
# lives display and the shotgun are in view).
var close_ups := [["table", 5.5], ["table_noshadows", 5.5]]
var close_up_index := 0

func _close_ups():
	if close_up_index >= close_ups.size():
		print("[nx refshot] done")
		get_tree().quit()
		return
	var ac: AnimationPlayer = _node("IntroManager.gd").animator_camera
	ac.play("camera enter backroom")
	ac.seek(close_ups[close_up_index][1], true)
	ac.speed_scale = 0.0
	if close_ups[close_up_index][0].ends_with("noshadows"):
		for l in get_tree().root.find_children("*", "Light3D", true, false):
			l.shadow_enabled = false
	# the lives display is only lit during a round: show all its elements
	for parent in get_tree().root.find_children("health counter ui parent", "Node3D", true, false):
		parent.visible = true
		for n in parent.find_children("*", "Node3D", true, false):
			n.visible = true
	state = "close_up"
	wait = 45

# "albedo": every mesh unlit with its own texture; "flat": every mesh light grey and lit; "": the game's materials again
func _bath_materials(mode: String):
	var cam := get_viewport().get_camera_3d()
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if cam and cam.is_ancestor_of(mi):
			continue # planes on the camera (blood splatter): replacing their material would cover the view
		if not mi.has_meta("nx_override"):
			mi.set_meta("nx_override", mi.material_override)
		if mode == "":
			mi.material_override = mi.get_meta("nx_override")
			continue
		var src: Material = mi.get_active_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
		var m := StandardMaterial3D.new()
		if mode == "albedo":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if src is BaseMaterial3D:
				m.albedo_texture = src.albedo_texture
				m.albedo_color = src.albedo_color
		else:
			m.albedo_color = Color(0.7, 0.7, 0.7)
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mi.material_override = m

func _fix_bathroom_camera():
	var cam := get_viewport().get_camera_3d()
	if cam:
		if not logged_cam:
			logged_cam = true
			print("[nx refshot] bathroom camera %s was at %s %s" % [cam.get_path(), cam.global_position, cam.global_rotation_degrees])
		cam.global_position = Vector3(-171.6, 7.3, 6.4)
		cam.global_rotation_degrees = Vector3(-7, -64, -1)

func _save(name: String):
	var path := out_dir.path_join("refshot_%s_%s.png" % [name, tag])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[nx refshot] %s: %s" % [path, error_string(err)])

func _process(delta):
	t += delta
	if t > 600.0:
		print("[nx refshot] timeout in state ", state)
		get_tree().quit()
		return
	if get_node_or_null("/root/NxMenu/NxWarmup"):
		return # shaders first
	match state:
		"menu":
			var mm = _node("MenuManager.gd")
			if mm and t > 3.0 and !mm.viewing_intro:
				state = "menu_shot"
				wait = 60
		"menu_shot":
			wait -= 1
			if wait == 0:
				_save("menu")
				_node("MenuManager.gd").buttons[0].emit_signal("is_pressed")
				state = "loading"
		"loading":
			if get_tree().current_scene and get_tree().current_scene.name == "main":
				# the normal start (not the revival after a death in the player's save): the same scene as a fresh PC run
				var rm = _node("RoundManager.gd")
				if rm and rm.playerData:
					rm.playerData.playerEnteringFromDeath = false
					rm.playerData.enteringFromTrueDeath = false
				state = "settle"
				t = 0.0
		"settle":
			if t > 5.0 and not bathroom_done:
				# the start of the game: the player in the bathroom (before the corridor moment below)
				bathroom_done = true
				# a fixed moment: the idle bathroom camera at its start, the start-of-game brightness fade-in finished
				var im = _node("IntroManager.gd")
				if im:
					im.animator_camera.play("camera idle bathroom")
					im.animator_camera.seek(0.0, true)
					im.animator_camera.speed_scale = 0.0
					if im.animator_pp.has_animation("brightness fade in"):
						im.animator_pp.play("brightness fade in")
						im.animator_pp.seek(im.animator_pp.current_animation_length, true)
				# and a fixed camera: the player's start spot, looking at the sinks and the door (set every frame below: the
				# game turns the camera toward the cursor), with the cursor in the middle of the screen
				get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)
				_fix_bathroom_camera()
				RenderingServer.frame_pre_draw.connect(_fix_bathroom_camera) # also right before drawing, after every script
				get_tree().paused = true
				state = "bathroom_shot"
				wait = 60
			elif t > 6.0:
				var ac: AnimationPlayer = _node("IntroManager.gd").animator_camera
				ac.play("camera enter backroom")
				ac.seek(2.29, true)
				ac.speed_scale = 0.0
				get_tree().paused = true
				state = "game_shot"
				wait = 60
		"bathroom_shot":
			_fix_bathroom_camera()
			wait -= 1
			if wait == 0:
				_save("bathroom")
				for l in get_tree().root.find_children("*", "Light3D", true, false):
					var d: float = l.global_position.distance_to(Vector3(-171.6, 7.3, 6.4))
					if d < 80.0:
						print("[nx refshot] light %s d=%.0f visible=%s energy=%.2f indirect=%.2f shadow=%s range=%.1f color=%s" % [l.name, d, l.is_visible_in_tree(), l.light_energy, l.light_indirect_energy, l.shadow_enabled, l.get("omni_range") if l.get("omni_range") != null else -1.0, l.light_color])
				# diagnosis frames: textures only (no lighting), then flat grey materials (lighting only)
				bath_extra = 1
				_bath_materials("albedo")
				state = "bathroom_extra"
				wait = 30
		"bathroom_extra":
			_fix_bathroom_camera()
			wait -= 1
			if wait == 0:
				if bath_extra == 1:
					_save("bathroom_albedo")
					_bath_materials("flat")
					bath_extra = 2
					wait = 30
				else:
					_save("bathroom_flat")
					_bath_materials("")
					RenderingServer.frame_pre_draw.disconnect(_fix_bathroom_camera)
					get_tree().paused = false
					state = "settle"
		"game_shot":
			wait -= 1
			if wait == 0:
				_save("corridor")
				# the same frame without the game's screen filters (live toggle; the setting is not saved)
				var compat = get_node_or_null("/root/NxMenu/NxCompat")
				if compat and compat.has_method("set_screen_filters"):
					compat.set_screen_filters(false)
				state = "nofilter_shot"
				wait = 30
		"nofilter_shot":
			wait -= 1
			if wait == 0:
				_save("corridor_nofilter")
				_variant(1)
		"close_up":
			wait -= 1
			if wait == 0:
				_save("closeup_" + close_ups[close_up_index][0])
				close_up_index += 1
				_close_ups()
		"variant":
			wait -= 1
			if wait == 0:
				_save("corridor_" + variants[variant_index - 1])
				_variant(variant_index + 1)
