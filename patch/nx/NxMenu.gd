extends CanvasLayer
# "Buckshot Roulette NX" menu, toggled with + (or - with "Swap + and -" off; the engine swaps the buttons, the menu
# always listens to JOY_BUTTON_BACK). Pauses the game. L/R switch tabs.
# GRAPHICS: 30 fps lock, 3D render scale (manual or dynamic), fps overlay.
# CONTROLS: left stick navigation, controls help.  SOUND: one volume slider per audio bus.
# CHEATS: shell reveal, item spawn, health and shell tweaks.
# Settings are saved to sdmc:/switch/buckshot_roulette/nx_settings.cfg when the menu closes.

const CFG_PATH := "sdmc:/switch/buckshot_roulette/nx_settings.cfg"
const SCALE_MIN := 0.5
const SCALE_MAX := 1.0
const SCALE_STEP := 0.05
const DEBUG_FILE := "sdmc:/switch/buckshot_roulette/nx_debug.txt"

var lock30 := true
# 3D render scale. The game renders into a 960x540 viewport (stretch mode "viewport") that is scaled to the screen,
# so the 3D cost is the same docked (1080p) and handheld (720p): one setting covers both.
var rscale := 0.7
var dynamic := false
var sharpness := 0.5
var dyn_min := 0.6 # lowest 3D scale dynamic resolution may use (Switch: 0.8 cannot hold 30 in the corridor; saved as dyn_min_v2)
var overlay := false
var show_shells := false
var bus_volume := {} # bus name -> linear volume (only buses the user changed)
var item_pick := 0
var game_speed := 1.0
var cheats: Node # NxCheats.gd
var stick_nav := true
var swap_plus_minus := true # + opens this menu, - is the game's pause/exit (engine swaps the two buttons)
var lbl_controls_help: Label
var lights_per_object := 6 # read by the engine at startup (brightest lights per object are kept)
var low_lighting := true
var compat: Node
var verbose := false # extra [nx] log lines; on when nx_debug.txt exists
var controls: Node

var panel: PanelContainer
var tabs: TabContainer
var slider: HSlider
var lbl_scale: Label
var lbl_info: Label
var lbl_overlay: Label
var lbl_shells: Label
var lbl_cheat: Label
var first_focus := {} # tab index -> Control
var was_paused := false

# dynamic resolution state
var dyn_scale := 0.7
var miss_times: Array = []
var ok_time := 0.0
var cooldown := 0.0
var block_up_until := 0.0
var last_up_at := -100.0
var now := 0.0
var fps_acc := 0.0
var fps_frames := 0
var fps_value := 0.0
var ms_value := 0.0
var worst_ms := 0.0 # slowest frame in the last 0.5 s window (shows stutter that the average hides)
var win_worst := 0.0
var last_usec := 0
var spike_ms := 0.0 # a slow frame: the next frame logs what Godot measured for it
# DEV tab (live switches for A/B performance tests; saved like the other settings)
const ANISO_NAMES := ["off", "2x", "4x", "8x", "16x"]
var dev_light_threshold := 0.0 # drop lights fainter than this fraction of the object's brightest
var dev_depth_prepass := true # on: faster since the dkgl barrier work (DEV test 2026-11: table 48 -> 60 fps, corridor 25.8 -> 28.6); saved as depth_prepass_v3
var dev_anisotropy := 2 # the game's own setting (4x)
var dev_screen_filters := true
var dev_merge_filters := true # one pass instead of the game's two post-processing passes (same picture)
var warmup_key := "" # NxWarmup key of the last completed shader warm-up ("" = run it on the next start)
var warmup_keys := {} # every renderer's warm-up key (the deko3d test build shares this settings file)
var warmup: Node # running warm-up, or null
var preload_node: Node
var bench: Node # running performance test, or null

func _ready():
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	verbose = FileAccess.file_exists(DEBUG_FILE)
	if _is_deko():
		# deko3d is about three times faster: a steady 30 at full 3D resolution. Dynamic resolution is off by default (for
		# players who turn the 30 lock off); its floor stays at 75 %.
		lock30 = true
		rscale = 1.0
		dynamic = false
		dyn_min = 0.75
	_load()
	if OS.has_environment("NX_LOW_LIGHTING"): # test aid (PC reference renders)
		low_lighting = OS.get_environment("NX_LOW_LIGHTING") == "1"
	if ResourceLoader.exists("res://nx/NxControls.gd"):
		controls = load("res://nx/NxControls.gd").new()
		controls.name = "NxControls"
		controls.menu = self
		add_child(controls)
	cheats = load("res://nx/NxCheats.gd").new()
	cheats.name = "NxCheats"
	add_child(cheats)
	_build_ui()
	_apply_all()
	# Per-object fade (GeometryInstance3D.transparency) emulation for the OpenGL renderer; script lives in the patch pack.
	if ResourceLoader.exists("res://nx/NxCompat.gd"):
		var nc = load("res://nx/NxCompat.gd").new()
		nc.name = "NxCompat"
		nc.verbose = verbose
		nc.low_lighting = low_lighting
		nc.screen_filters = dev_screen_filters
		nc.merge_filters = dev_merge_filters
		compat = nc
		add_child(nc)
	_maybe_warmup.call_deferred()

# Every scene change of the game comes here (tools/make_switch_pck.py points the game's change_scene_to_file calls at
# it): "Loading..." is drawn first, then the next scene loads (which blocks the main thread until it is in memory).
func nx_change_scene(path: String) -> void:
	if preload_node:
		preload_node.show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(path)

# Background loading of the next scenes (after the warm-up, which reads the same scenes itself and hands them over).
func _start_preload(adopt: Dictionary = {}):
	if preload_node or !ResourceLoader.exists("res://nx/NxPreload.gd") or OS.get_environment("NX_NO_PRELOAD") == "1":
		return
	var script = load("res://nx/NxPreload.gd")
	if script == null or !script.can_instantiate():
		return
	preload_node = script.new()
	preload_node.adopted = adopt
	preload_node.name = "NxPreload"
	preload_node.verbose = verbose
	add_child(preload_node)

# Shader warm-up on the first start, and again when the engine, the light cap or low lighting changed.
func _maybe_warmup():
	if !ResourceLoader.exists("res://nx/NxWarmup.gd") or OS.get_environment("NX_SKIP_WARMUP") == "1":
		_start_preload()
		return
	var script = load("res://nx/NxWarmup.gd")
	if script == null or !script.can_instantiate():
		_start_preload() # never let a broken warm-up take background loading down with it
		return
	var k: String = script.key(lights_per_object, low_lighting)
	if k == warmup_key and OS.get_environment("NX_FORCE_WARMUP") != "1":
		_start_preload()
		return
	warmup = script.new()
	if warmup == null:
		_start_preload()
		return
	warmup.name = "NxWarmup"
	add_child(warmup)
	warmup.finished.connect(func():
		var scenes: Dictionary = warmup.scenes
		warmup = null
		warmup_key = k
		_save()
		_start_preload(scenes))
	warmup.start()
	await get_tree().process_frame
	await get_tree().process_frame # let the "Preparing shaders" screen show before collecting
	warmup.begin()
# ---------------- settings ----------------
static func _is_deko() -> bool:
	return RenderingServer.get_video_adapter_name().contains("deko3d")

# The deko3d test build keeps its own graphics settings (it shares this file with the Zink build, which needs others).
static func _gfx_section() -> String:
	return "nx_deko" if _is_deko() else "nx"

# Where this renderer's warm-up key is kept: the deko3d build compiles its own shaders (uam), so it warms up separately.
static func _warmup_slot() -> String:
	return "key_dkgl" if _is_deko() else "key"

func _load():
	var c := ConfigFile.new()
	var gfx := _gfx_section()
	if c.load(CFG_PATH) == OK:
		lock30 = c.get_value(gfx, "lock30", lock30)
		rscale = clamp(float(c.get_value(gfx, "scale", rscale)), SCALE_MIN, SCALE_MAX)
		dynamic = c.get_value(gfx, "dynamic", dynamic)
		overlay = c.get_value("nx", "overlay", overlay)
		sharpness = clamp(float(c.get_value("nx", "sharpness", sharpness)), 0.0, 1.0)
		dyn_min = clamp(float(c.get_value(gfx, "dyn_min_v2", dyn_min)), SCALE_MIN, SCALE_MAX)
		show_shells = c.get_value("nx", "show_shells", show_shells)
		bus_volume = c.get_value("nx", "bus_volume", {})
		stick_nav = c.get_value("nx", "stick_nav", stick_nav)
		swap_plus_minus = c.get_value("nx", "swap_plus_minus", swap_plus_minus)
		low_lighting = c.get_value(gfx, "low_lighting", low_lighting)
		dev_light_threshold = clamp(float(c.get_value("dev", "light_threshold", dev_light_threshold)), 0.0, 0.5)
		dev_depth_prepass = c.get_value("dev", "depth_prepass_v3", dev_depth_prepass)
		dev_anisotropy = clamp(int(c.get_value("dev", "anisotropy", dev_anisotropy)), 0, 4)
		dev_screen_filters = c.get_value("dev", "screen_filters", dev_screen_filters)
		dev_merge_filters = c.get_value("dev", "merge_filters", dev_merge_filters)
		for slot in (c.get_section_keys("warmup") if c.has_section("warmup") else []):
			warmup_keys[slot] = c.get_value("warmup", slot, "")
		warmup_key = warmup_keys.get(_warmup_slot(), "")
		lights_per_object = clamp(int(c.get_value("nx", "lights_per_object", lights_per_object)), 4, 8)
	dyn_scale = rscale # dynamic resolution starts from the chosen 3D scale

func _save():
	var c := ConfigFile.new()
	c.load(CFG_PATH) # keep what the other build saved (its graphics section, its warm-up key)
	var gfx := _gfx_section()
	c.set_value(gfx, "lock30", lock30)
	c.set_value(gfx, "scale", rscale)
	c.set_value(gfx, "dynamic", dynamic)
	c.set_value("nx", "overlay", overlay)
	c.set_value("nx", "sharpness", sharpness)
	c.set_value(gfx, "dyn_min_v2", dyn_min)
	c.set_value("nx", "show_shells", show_shells)
	c.set_value("nx", "bus_volume", bus_volume)
	c.set_value("nx", "stick_nav", stick_nav)
	c.set_value("nx", "swap_plus_minus", swap_plus_minus)
	c.set_value("nx", "lights_per_object", lights_per_object)
	c.set_value(gfx, "low_lighting", low_lighting)
	c.set_value("dev", "light_threshold", dev_light_threshold)
	c.set_value("dev", "depth_prepass_v3", dev_depth_prepass)
	c.set_value("dev", "anisotropy", dev_anisotropy)
	c.set_value("dev", "screen_filters", dev_screen_filters)
	c.set_value("dev", "merge_filters", dev_merge_filters)
	warmup_keys[_warmup_slot()] = warmup_key
	for slot in warmup_keys:
		c.set_value("warmup", slot, warmup_keys[slot])
	var err := c.save(CFG_PATH)
	if err != OK or verbose:
		print("[nx menu] saved settings: ", err)
	return err

func _apply_all():
	ProjectSettings.set_setting("nx/sharpness", sharpness)
	_apply_lock()
	_set_scale(dyn_scale if dynamic else rscale)
	lbl_overlay.visible = overlay
	lbl_shells.visible = show_shells
	_apply_controls()
	_apply_dev()
	for bus in bus_volume:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(max(float(bus_volume[bus]), 0.0001)))

func _apply_lock():
	ProjectSettings.set_setting("nx/swap_interval", 2 if lock30 else 1)
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	_reset_dynamic()

# Engine-side DEV switches are polled by the GLES3 renderer every frame (rasterizer_scene_gles3.cpp _nx_poll_settings).
func _apply_dev():
	ProjectSettings.set_setting("nx/light_threshold", dev_light_threshold)
	ProjectSettings.set_setting("nx/depth_prepass", dev_depth_prepass)
	ProjectSettings.set_setting("nx/anisotropy", dev_anisotropy)
	if compat:
		compat.set_screen_filters(dev_screen_filters)
		compat.set_merge_filters(dev_merge_filters)

func _set_overlay(on: bool):
	overlay = on
	lbl_overlay.visible = on

# Button names for the hints: the menu opens with + when swapped, - otherwise; the game's pause/exit is the other one.
func _menu_btn() -> String:
	return "+" if swap_plus_minus else "-"

func _game_btn() -> String:
	return "-" if swap_plus_minus else "+"

func _controls_help() -> String:
	return ("Controller: D-pad / left stick select, A confirm, B back, X reset, %s pause/exit.\n" % _game_btn()
		+ "Mouse: right stick moves the cursor, ZR click. Or tap the screen.\n"
		+ "The game switches between the two by itself. %s opens this menu." % _menu_btn())

func _apply_controls():
	ProjectSettings.set_setting("nx/swap_plus_minus", swap_plus_minus)
	if lbl_controls_help:
		lbl_controls_help.text = _controls_help()
	if controls:
		controls.stick_nav = stick_nav

func _set_scale(s: float):
	var root := get_tree().root
	if not is_equal_approx(root.scaling_3d_scale, s):
		print("[nx scale] 3D scale %.2f -> %.2f at frame %d" % [root.scaling_3d_scale, s, Engine.get_frames_drawn()])
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = s

# ---------------- UI helpers ----------------
func _check(parent: Control, text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(cb)
	parent.add_child(c)
	return c

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _slider_row(parent: Control, label: Label, lo: float, hi: float, step: float, value: float, cb: Callable) -> HSlider:
	var h := HBoxContainer.new()
	label.custom_minimum_size = Vector2(250, 0)
	h.add_child(label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(220, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	_style_slider(s)
	s.value_changed.connect(cb)
	h.add_child(s)
	parent.add_child(h)
	return s

# The game's theme draws the slider track almost invisibly: at the lowest value only the knob shows and the slider
# looks like a broken checkbox. Explicit track (grey, light border) and fill (white, up to the knob).
var slider_track: StyleBoxFlat
var slider_fill: StyleBoxFlat
func _style_slider(s: HSlider):
	if slider_track == null:
		slider_track = StyleBoxFlat.new()
		slider_track.bg_color = Color(0.15, 0.15, 0.15)
		slider_track.border_color = Color(0.55, 0.55, 0.55)
		slider_track.set_border_width_all(1)
		slider_track.set_corner_radius_all(3)
		slider_track.content_margin_top = 3
		slider_track.content_margin_bottom = 3
		slider_fill = StyleBoxFlat.new()
		slider_fill.bg_color = Color(0.85, 0.85, 0.85)
		slider_fill.set_corner_radius_all(3)
		slider_fill.content_margin_top = 3
		slider_fill.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", slider_track)
	s.add_theme_stylebox_override("grabber_area", slider_fill)
	s.add_theme_stylebox_override("grabber_area_highlight", slider_fill)

func _page(name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = name
	v.add_theme_constant_override("separation", 6)
	tabs.add_child(v)
	return v

# ---------------- UI ----------------
func _build_ui():
	panel = PanelContainer.new()
	panel.position = Vector2(40, 30)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.88)
	sb.border_color = Color(0.8, 0.8, 0.8)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var title := Label.new()
	title.text = "BUCKSHOT ROULETTE NX"
	title.add_theme_font_size_override("font_size", 22)
	v.add_child(title)

	tabs = TabContainer.new()
	tabs.focus_mode = Control.FOCUS_NONE
	tabs.custom_minimum_size = Vector2(640, 280) # fixed size: the panel was laid out wrong the first time it opened
	tabs.tab_changed.connect(func(_t): call_deferred("_focus_tab")) # the new page is visible only after this signal
	v.add_child(tabs)

	_build_graphics_tab()
	_build_controls_tab()
	_build_sound_tab()
	_build_cheats_tab()
	_build_dev_tab()
	_build_online_tab()
	_build_footer(v)
	_build_overlays()
	_refresh()

func _build_graphics_tab():
	var g := _page("GRAPHICS")
	first_focus[0] = _check(g, "Lock 30 fps", lock30, func(on): lock30 = on; _apply_lock())
	_check(g, "Dynamic resolution", dynamic, func(on):
		dynamic = on
		dyn_scale = rscale
		_reset_dynamic()
		_set_scale(dyn_scale if dynamic else rscale)
		_refresh())
	lbl_scale = Label.new()
	slider = _slider_row(g, lbl_scale, SCALE_MIN, SCALE_MAX, SCALE_STEP, rscale, func(val):
		rscale = val
		dyn_scale = val
		_reset_dynamic()
		_set_scale(rscale)
		_refresh())
	var lbl_min := Label.new()
	lbl_min.text = "Dynamic: lowest 3D scale %d%%" % round(dyn_min * 100)
	_slider_row(g, lbl_min, SCALE_MIN, SCALE_MAX, SCALE_STEP, dyn_min, func(val):
		dyn_min = val
		if dyn_scale < dyn_min:
			dyn_scale = dyn_min
			if dynamic:
				_set_scale(dyn_scale)
		lbl_min.text = "Dynamic: lowest 3D scale %d%%" % round(val * 100)
		_refresh())
	var lbl_sharp := Label.new()
	lbl_sharp.text = "Sharpening %d%%" % round(sharpness * 100)
	_slider_row(g, lbl_sharp, 0.0, 1.0, 0.1, sharpness, func(val):
		sharpness = val
		ProjectSettings.set_setting("nx/sharpness", val)
		lbl_sharp.text = "Sharpening %d%%" % round(val * 100))
	var lbl_lights := Label.new()
	lbl_lights.text = "Lights per object %d (restart)" % lights_per_object
	_slider_row(g, lbl_lights, 4, 8, 1, lights_per_object, func(val):
		lights_per_object = int(val)
		lbl_lights.text = "Lights per object %d (restart)" % lights_per_object
		lbl_info.text = "Fewer = faster in busy rooms. Applies after a restart.")
	_check(g, "Low lighting quality (no shine, faster)", low_lighting, func(on):
		low_lighting = on
		if compat:
			compat.set_low_lighting(on))
	_check(g, "Show fps and resolution", overlay, _set_overlay)

func _build_controls_tab():
	var k := _page("CONTROLS")
	first_focus[1] = _check(k, "Left stick moves the selection (like the D-pad)", stick_nav, func(on): stick_nav = on; _apply_controls())
	_check(k, "Swap + and - (+ opens this menu, - is the game's pause/exit)", swap_plus_minus, func(on): swap_plus_minus = on; _apply_controls())
	var help := Label.new()
	help.text = _controls_help()
	help.modulate = Color(0.7, 0.7, 0.7)
	lbl_controls_help = help
	k.add_child(help)

# A slider per audio bus.
func _build_sound_tab():
	var s := _page("SOUND")
	for i in AudioServer.bus_count:
		var bus := AudioServer.get_bus_name(i)
		var lbl := Label.new()
		var vol := db_to_linear(AudioServer.get_bus_volume_db(i))
		lbl.text = "%s  %d%%" % [bus, round(vol * 100)]
		var sl := _slider_row(s, lbl, 0.0, 1.0, 0.05, clamp(vol, 0.0, 1.0), func(val):
			AudioServer.set_bus_volume_db(i, linear_to_db(max(val, 0.0001)))
			bus_volume[bus] = val
			lbl.text = "%s  %d%%" % [bus, round(val * 100)])
		if i == 0:
			first_focus[2] = sl
	var note := Label.new()
	note.text = "The game's own volume option also sets Master."
	note.modulate = Color(0.7, 0.7, 0.7)
	s.add_child(note)

func _build_cheats_tab():
	var c := _page("CHEATS")
	first_focus[3] = _check(c, "Show the shells in the shotgun", show_shells, func(on): show_shells = on; lbl_shells.visible = on)
	var lbl_item := Label.new()
	var item_slider := _slider_row(c, lbl_item, 0, cheats.ITEMS.size() - 1, 1, 0, func(val):
		item_pick = int(val)
		lbl_item.text = "Item: %s" % cheats.ITEMS[item_pick].capitalize())
	lbl_item.text = "Item: %s" % cheats.ITEMS[0].capitalize()
	item_slider.custom_minimum_size = Vector2(160, 24)
	var lbl_speed := Label.new()
	lbl_speed.text = "Game speed x%.1f" % game_speed
	_slider_row(c, lbl_speed, 1.0, 3.0, 0.5, game_speed, func(val):
		game_speed = val
		Engine.time_scale = val
		lbl_speed.text = "Game speed x%.1f" % val)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	c.add_child(grid)
	_button(grid, "Spawn the item on my side", func(): lbl_cheat.text = cheats.spawn(cheats.ITEMS[item_pick], 1))
	_button(grid, "Fill my side with random items", func(): lbl_cheat.text = cheats.spawn("", 8))
	_button(grid, "Restore my health", func(): lbl_cheat.text = cheats.health(true))
	_button(grid, "Dealer down to 1 charge", func(): lbl_cheat.text = cheats.health(false))
	_button(grid, "Make the next shell blank", func(): lbl_cheat.text = cheats.next_shell("blank"))
	_button(grid, "Make the next shell live", func(): lbl_cheat.text = cheats.next_shell("live"))
	_button(grid, "Make every shell live", func(): lbl_cheat.text = cheats.all_shells("live"))
	_button(grid, "Double damage (sawed-off)", func(): lbl_cheat.text = cheats.double_damage())
	_button(grid, "Handcuff the dealer", func(): lbl_cheat.text = cheats.cuff_dealer())
	lbl_cheat = Label.new()
	lbl_cheat.modulate = Color(0.75, 0.75, 0.75)
	c.add_child(lbl_cheat)

# Live switches for measuring (watch the fps overlay while toggling).
func _build_dev_tab():
	var dv := _page("DEV")
	var lbl_thr := Label.new()
	var thr_text := func(v): return "Skip faint lights: %s" % ("off" if v <= 0.0 else "< %d%% of brightest" % round(v * 100))
	lbl_thr.text = thr_text.call(dev_light_threshold)
	first_focus[4] = _slider_row(dv, lbl_thr, 0.0, 0.2, 0.05, dev_light_threshold, func(val):
		dev_light_threshold = val
		lbl_thr.text = thr_text.call(val)
		_apply_dev())
	_check(dv, "Depth prepass (draw depth first, then shade)", dev_depth_prepass, func(on): dev_depth_prepass = on; _apply_dev())
	var lbl_aniso := Label.new()
	lbl_aniso.text = "Anisotropic filtering %s" % ANISO_NAMES[dev_anisotropy]
	_slider_row(dv, lbl_aniso, 0, 4, 1, dev_anisotropy, func(val):
		dev_anisotropy = int(val)
		lbl_aniso.text = "Anisotropic filtering %s" % ANISO_NAMES[dev_anisotropy]
		_apply_dev())
	_check(dv, "Retro screen filters (game's post-processing)", dev_screen_filters, func(on): dev_screen_filters = on; _apply_dev())
	_check(dv, "Merge screen filters into one pass (same look)", dev_merge_filters, func(on): dev_merge_filters = on; _apply_dev())
	_button(dv, "Run performance test here (about 1 minute)", _run_bench)
	_button(dv, "Blood splatter test (saves 2 screenshots)", _splatter_test)
	_button(dv, "Shot smoke test at the table (about 20 s)", _smoke_test)
	_button(dv, "Spot test: what costs time here (about 30 s)", _spot_test)
	_button(dv, "Prepare shaders again on next start", func():
		warmup_key = ""
		lbl_info.text = "Shaders will be prepared on the next start." if _save() == OK else "Could not save.")
	var dnote := Label.new()
	dnote.text = "Live switches for measuring. Lights per object is under GRAPHICS (restart)."
	dnote.modulate = Color(0.7, 0.7, 0.7)
	dv.add_child(dnote)

# Test aid: shows the game's blood splatter plane (as after killing the dealer) and saves the screen without and with it
# next to the log, with the plane's state, to see whether the renderer draws it.
func _splatter_test():
	var shooter: Node = null
	for n in get_tree().root.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc and str(sc.resource_path).ends_with("ShotgunShooting.gd"):
			shooter = n
			break
	if shooter == null:
		lbl_info.text = "Start a game first (table)."
		return
	_toggle_menu()
	var g: GeometryInstance3D = shooter.mat_splatter
	var dir := "sdmc:/switch/buckshot_roulette" if DirAccess.dir_exists_absolute("sdmc:/switch/buckshot_roulette") else OS.get_user_data_dir()
	for i in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dir + "/splat_before.png")
	# The game's own kill-shot sequence (slow motion, the four layers, the fade animation), screenshots at set times.
	shooter.timescale.BeginTimeScaleLerp(.2, 1.0)
	shooter.BloodSplatter()
	var t0 := Time.get_ticks_msec()
	for at in [500, 1000, 1500, 2500]:
		while Time.get_ticks_msec() - t0 < at:
			await get_tree().process_frame
		var m = g.material_override
		var ap: AnimationPlayer = shooter.anim_splatter
		print("[nx splat] %d ms: time %.2fx transparency %.2f | %s mode %d alpha %.2f | anim '%s' at %.2f playing %s | visible %s" % [at, Engine.time_scale,
				g.transparency, m.albedo_texture.resource_path.get_file() if m.albedo_texture else "none", m.transparency, m.albedo_color.a,
				ap.current_animation, ap.current_animation_position if ap.is_playing() else -1.0, ap.is_playing(), g.is_visible_in_tree()])
		get_viewport().get_texture().get_image().save_png(dir + "/splat_flow_%d.png" % at)
	print("[nx splat] saved splat_before.png and splat_flow_*.png")

# Test aid: the shotgun's muzzle smoke (82 lit, transparent quads ~14 m wide, 10 s life) and what it costs the GPU.
# Fires it and measures the next 3 s: none, as is, unlit with a tint for the lamps' light; results in the log and on
# the info line.
func _smoke_test():
	var smoke: GPUParticles3D = null
	for n in get_tree().root.find_children("particle_smoke muzzle", "GPUParticles3D", true, false):
		if String(n.get_path()).contains("shotgun main parent"):
			smoke = n
	if smoke == null:
		lbl_info.text = "Sit at the table first."
		return
	_toggle_menu()
	var mat: BaseMaterial3D = smoke.material_override if smoke.material_override else smoke.draw_pass_1.surface_get_material(0)
	var shading := mat.shading_mode
	var amount := smoke.amount
	# uncapped and at a fixed resolution while measuring, as the performance test does
	var saved_vsync := DisplayServer.window_get_vsync_mode()
	var saved_dynamic := dynamic
	dynamic = false
	_set_scale(rscale)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var results := []
	var albedo := mat.albedo_color
	var tint := _smoke_tint(smoke)
	for variant in ["none", "as is", "unlit tinted"]:
		var undo := []
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if variant == "unlit tinted" else shading
		mat.albedo_color = Color(albedo.r * tint.r, albedo.g * tint.g, albedo.b * tint.b, albedo.a) if variant == "unlit tinted" else albedo
		for f in 20:
			await get_tree().process_frame
		if variant != "none":
			smoke.restart()
			smoke.emitting = true
		var t0 := Time.get_ticks_usec()
		var last := t0
		var frames := 0
		var worst := 0
		while Time.get_ticks_usec() - t0 < 3000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = max(worst, now - last)
			last = now
			frames += 1
		var avg := (last - t0) / 1000.0 / frames
		results.append("%s %.1f ms (worst %d)" % [variant, avg, worst / 1000])
		print("[nx smoke] %-12s avg %.1f ms (%.1f fps), worst %d ms" % [variant, avg, 1000.0 / avg, worst / 1000])
		smoke.emitting = false
		_undo_limit_lights(smoke, undo)
		for f in 4:
			await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(saved_vsync)
	dynamic = saved_dynamic
	mat.albedo_color = albedo
	mat.shading_mode = shading
	smoke.amount = amount
	smoke.restart()
	smoke.emitting = false
	lbl_info.text = "Smoke: " + ", ".join(results)

# The light a lit smoke quad gets at the emitter, as a colour to multiply its albedo with when drawn unshaded: the
# lamps in reach (Godot's omni/spot attenuation, an average facing of 0.5) plus a colour ambient light.
var smoke_tint_scale := 1.0
func _smoke_tint(g: Node3D) -> Color:
	var pos := g.global_position
	var e := Color(0, 0, 0)
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or !l.is_visible_in_tree() or l.light_energy <= 0.001:
			continue
		var r: float = l.omni_range if l is OmniLight3D else l.spot_range
		var decay: float = l.omni_attenuation if l is OmniLight3D else l.spot_attenuation
		var d: float = l.global_position.distance_to(pos)
		if d >= r:
			continue
		var nd := pow(d / r, 4.0)
		var att := pow(max(1.0 - nd, 0.0), 2.0) * pow(max(d, 0.0001), -decay)
		# as the renderer feeds it (rasterizer_scene_gles3.cpp): linear colour, lamps that cast shadows on PC dimmed by
		# their own factor or 0.4; Lambert's 1/PI cancels the renderer's PI
		var k: float = l.light_energy * att * 0.5
		if l.shadow_enabled:
			k *= l.light_indirect_energy if l.light_indirect_energy != 1.0 else 0.4
		e += l.light_color.srgb_to_linear() * k
	var env: Environment = get_viewport().find_world_3d().environment if get_viewport().find_world_3d() else null
	if env and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		e += env.ambient_light_color * env.ambient_light_energy
	e = Color(e.r * smoke_tint_scale, e.g * smoke_tint_scale, e.b * smoke_tint_scale)
	print("[nx smoke] tint for unlit smoke: %.3f %.3f %.3f (scale %.2f)" % [e.r, e.g, e.b, smoke_tint_scale])
	return e

# Lights only the given object with its n strongest lamps (by brightness at its position): the object moves to render
# layer 20 alone, which the other lamps leave out of their cull mask. Returns what to undo.
const SMOKE_LAYER := 1 << 19
func _limit_lights(g: GeometryInstance3D, n: int) -> Array:
	var pos := g.global_position
	var lamps := []
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or !l.is_visible_in_tree() or l.light_energy <= 0.001:
			continue
		var r: float = l.omni_range if l is OmniLight3D else l.spot_range
		var d: float = l.global_position.distance_to(pos)
		if d >= r:
			continue
		lamps.append([l.light_energy * pow(1.0 - d / r, 2.0), l])
	lamps.sort_custom(func(a, b): return a[0] > b[0])
	var undo := [g.layers]
	g.layers = SMOKE_LAYER
	var names := []
	for i in lamps.size():
		var l: Light3D = lamps[i][1]
		if i < n:
			names.append("%s %.2f" % [l.name, lamps[i][0]])
			continue
		undo.append([l, l.light_cull_mask])
		l.light_cull_mask = l.light_cull_mask & ~SMOKE_LAYER
	print("[nx smoke] %d lamps reach the smoke; kept: %s" % [lamps.size(), ", ".join(names)])
	return undo

func _undo_limit_lights(g: GeometryInstance3D, undo: Array):
	if undo.is_empty():
		return
	g.layers = undo[0]
	for i in range(1, undo.size()):
		undo[i][0].light_cull_mask = undo[i][1]

# Test aid: what costs GPU/CPU time at the current spot. Frame time with everything, then with one thing left out at a
# time: all 2D, all 3D, sharpening, each lamp in view (hidden), each listed in the log with the time it saves.
var spot_run := 0
func _spot_test():
	_toggle_menu()
	spot_run += 1
	var shot_dir := "sdmc:/switch/buckshot_roulette" if DirAccess.dir_exists_absolute("sdmc:/switch/buckshot_roulette") else OS.get_user_data_dir()
	var saved_vsync := DisplayServer.window_get_vsync_mode()
	var saved_dynamic := dynamic
	dynamic = false
	_set_scale(rscale)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	var tests := [["everything", Callable(), Callable()]]
	tests.append(["no 2D", func(): vp.canvas_cull_mask = 0, func(): vp.canvas_cull_mask = 0xffffffff])
	tests.append(["no 3D", func(): get_tree().root.disable_3d = true, func(): get_tree().root.disable_3d = false])
	var sharp_saved = ProjectSettings.get_setting("nx/sharpness", 0.0)
	tests.append(["no sharpening", func(): ProjectSettings.set_setting("nx/sharpness", 0.0), func(): ProjectSettings.set_setting("nx/sharpness", sharp_saved)])
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if !l.is_visible_in_tree() or l.light_energy <= 0.001 or l is DirectionalLight3D:
			continue
		var r: float = l.omni_range if l is OmniLight3D else l.spot_range
		if cam and l.global_position.distance_to(cam.global_position) > r + 30.0:
			continue
		var lamp: Light3D = l
		tests.append(["lamp " + String(l.name), func(): lamp.visible = false, func(): lamp.visible = true])
	var base := 0.0
	var lines := []
	for t in tests:
		if t[1].is_valid():
			t[1].call()
		for f in 15:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var frames := 0
		while Time.get_ticks_usec() - t0 < 1200000:
			await get_tree().process_frame
			frames += 1
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
		# the picture without it, next to its cost (after measuring: saving the file takes a moment)
		var shot := "spot_%d_%s.png" % [spot_run, String(t[0]).replace(" ", "_").replace("/", "_")]
		get_viewport().get_texture().get_image().save_png(shot_dir.path_join(shot))
		if t[2].is_valid():
			t[2].call()
		if t[0] == "everything":
			base = ms
		lines.append([base - ms, "%-40s %5.1f ms (saves %4.1f ms)" % [t[0], ms, base - ms]])
	lines.sort_custom(func(a, b): return a[0] > b[0])
	print("[nx spot] at %s, looking %s, everything %.1f ms (%.1f fps):" % [str(cam.global_position.snapped(Vector3(0.1, 0.1, 0.1))) if cam else "?",
			str(cam.global_rotation_degrees.snapped(Vector3(1, 1, 1))) if cam else "?", base, 1000.0 / base])
	for l in lines:
		print("[nx spot]   " + l[1])
	DisplayServer.window_set_vsync_mode(saved_vsync)
	dynamic = saved_dynamic
	print("[nx spot] screenshots: spot_%d_*.png" % spot_run)
	lbl_info.text = "Spot test done: %.1f ms here; biggest: %s" % [base, lines[0][1].strip_edges() if lines.size() > 0 else "-"]

func _run_bench():
	if bench != null or !ResourceLoader.exists("res://nx/NxBench.gd"):
		return
	_toggle_menu() # close: the game keeps running while it measures
	bench = load("res://nx/NxBench.gd").new()
	bench.name = "NxBench"
	bench.menu = self
	add_child(bench)
	bench.finished.connect(func(): bench = null)
	await get_tree().process_frame
	bench.run()

# Multiplayer over codes (the Steam stand-in, res://nx/SteamNet.gd): the host's code comes from the game's own lobby
# screen ("copy lobby ID" shows it). A player whose host cannot be reached reads their own code here, and the host
# lets them in with it (their router then accepts the connection).
var lbl_mycode: Label
var lbl_mp_status: Label

func _build_online_tab():
	var o := _page("ONLINE")
	var help := Label.new()
	help.text = "Multiplayer: MULTIPLAYER in the main menu.\nHost: create a lobby, then COPY LOBBY ID shows your code.\nOthers: JOIN WITH PASTED ID and type that code."
	help.modulate = Color(0.8, 0.8, 0.8)
	o.add_child(help)
	lbl_mycode = Label.new()
	o.add_child(lbl_mycode)
	first_focus[5] = _button(o, "Show my code", func():
		var st = get_node_or_null("/root/Steam")
		if st and st.has_method("nx_open"):
			st.nx_open()
		lbl_mp_status.text = "Looking up your internet address..."
		for i in 12:
			await get_tree().create_timer(0.5, true, false, true).timeout
			if st and st.nx_my_code() > 0:
				break
		_refresh_online()
		var code: int = st.nx_my_code() if st else 0
		lbl_mp_status.text = "Give this code to the host." if code > 0 else "No internet address found (no connection, or the network blocks it).")
	_button(o, "Host: let a player in with their code", func():
		var st = get_node_or_null("/root/Steam")
		var code := DisplayServer.clipboard_get().strip_edges()
		if code.is_empty():
			return
		if st and st.has_method("nx_add_player_code") and code.length() == 18 and code.is_valid_int() and st.nx_add_player_code(int(code)):
			lbl_mp_status.text = "Letting in %s for a minute: they can join now." % code
		else:
			lbl_mp_status.text = "That is not a valid code (18 digits).")
	var note := Label.new()
	note.text = "Only needed when a player cannot join: they tap Show my code,\nthe host enters it here, then they join again."
	note.modulate = Color(0.7, 0.7, 0.7)
	o.add_child(note)
	var st0 = get_node_or_null("/root/Steam")
	if st0 and st0.has_method("nx_forced_port"):
		_check(o, "My router forwards port 41950 to this Switch", st0.nx_forced_port(), func(on: bool):
			st0.nx_set_forced_port(on)
			_refresh_online())
		var fnote := Label.new()
		fnote.text = "Only for a port forward set up by hand in the router (UDP 41950):\nyour code then always uses that port. Host again after changing it."
		fnote.modulate = Color(0.7, 0.7, 0.7)
		o.add_child(fnote)
	lbl_mp_status = Label.new()
	o.add_child(lbl_mp_status)
	_refresh_online()

func _refresh_online():
	if lbl_mycode == null:
		return
	var st = get_node_or_null("/root/Steam")
	var code: int = st.nx_my_code() if st and st.has_method("nx_my_code") else 0
	lbl_mycode.text = "Your code: %s" % (str(code) if code > 0 else "(tap Show my code)")

func _build_footer(v: VBoxContainer):
	var foot := HBoxContainer.new()
	lbl_info = Label.new()
	lbl_info.modulate = Color(0.75, 0.75, 0.75)
	foot.add_child(lbl_info)
	v.add_child(foot)

# The fps overlay and the shell reveal, drawn outside the menu panel.
func _build_overlays():
	lbl_overlay = Label.new()
	lbl_overlay.position = Vector2(8, 4)
	lbl_overlay.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_overlay.add_theme_constant_override("outline_size", 4)
	add_child(lbl_overlay)

	lbl_shells = Label.new()
	lbl_shells.position = Vector2(8, 24)
	lbl_shells.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_shells.add_theme_constant_override("outline_size", 4)
	add_child(lbl_shells)

func _refresh():
	var sc: float = dyn_scale if dynamic else rscale
	var vp := get_tree().root.get_visible_rect().size
	lbl_scale.text = "3D scale %d%%  (%dx%d)%s" % [round(sc * 100), round(vp.x * sc), round(vp.y * sc), " auto" if dynamic else ""]
	slider.editable = !dynamic

func _relayout():
	panel.reset_size()

func _focus_tab():
	if !panel.visible:
		return # never take focus from the game while the menu is closed (the D-pad would go to a hidden control)
	var f = first_focus.get(tabs.current_tab)
	if f:
		f.grab_focus()

func _toggle_menu():
	panel.visible = !panel.visible
	var tree := get_tree()
	if panel.visible:
		was_paused = tree.paused
		tree.paused = true
		_refresh()
		_refresh_online()
		lbl_info.text = "D-pad: move   Left/Right: change slider   A: select   L/R: tab   %s: close" % _menu_btn()
		panel.reset_size()
		_relayout.call_deferred()
		_focus_tab()
	else:
		tree.paused = was_paused
		_save()
		var f := panel.get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()

func _input(event):
	if not (event is InputEventJoypadButton):
		return
	if event.button_index == JOY_BUTTON_BACK:
		if warmup != null or bench != null:
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			_toggle_menu()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.pressed and (event.button_index == JOY_BUTTON_LEFT_SHOULDER or event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		var d := -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
		tabs.current_tab = (tabs.current_tab + d + tabs.get_tab_count()) % tabs.get_tab_count()
		get_viewport().set_input_as_handled()

# ---------------- dynamic resolution + overlay ----------------
var settle_until := 0.0

func _reset_dynamic():
	miss_times.clear()
	ok_time = 0.0
	cooldown = 1.0
	block_up_until = 0.0
	last_up_at = -100.0

func _process(delta):
	now += delta
	# fps from real time: delta is scaled by Engine.time_scale (the game speed cheat).
	var usec := Time.get_ticks_usec()
	var real: float = (usec - last_usec) / 1000000.0 if last_usec > 0 else delta
	last_usec = usec
	if spike_ms > 0.0:
		# Godot's timings now describe the slow frame
		print("[nx spike] %.0f ms at frame %d: scripts %.1f ms, physics %.1f ms, nodes %d, scene %s" % [spike_ms,
				Engine.get_frames_drawn() - 1, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				get_tree().current_scene.name if get_tree().current_scene else "-"])
		spike_ms = 0.0
	# At most one line a second: each log line is an SD write, and near 45 ms frames a line per frame kept the game slow.
	if real > 0.045 and now > 5.0 and now - spike_logged_at >= 1.0:
		spike_ms = real * 1000.0
		spike_logged_at = now
	fps_acc += real
	fps_frames += 1
	win_script += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	win_worst = max(win_worst, real)
	if fps_acc >= 0.5:
		fps_value = fps_frames / fps_acc
		ms_value = fps_acc * 1000.0 / fps_frames
		worst_ms = win_worst * 1000.0
		script_ms = win_script * 1000.0 / fps_frames
		win_script = 0.0
		win_worst = 0.0
		fps_acc = 0.0
		fps_frames = 0
		if overlay:
			var sc: float = dyn_scale if dynamic else rscale
			var vp := get_tree().root.get_visible_rect().size
			lbl_overlay.text = "%.0f fps  %.1f ms  worst %.0f ms  3D %dx%d%s" % [fps_value, ms_value, worst_ms, round(vp.x * sc), round(vp.y * sc), " auto" if dynamic else ""]
		if show_shells:
			lbl_shells.text = cheats.shells_text()
		_log_slow()
	if !dynamic or get_tree().paused:
		return
	if preload_node and preload_node.busy():
		_reset_dynamic() # background loading uploads textures on this thread: its slow frames say nothing about the scale
		return
	var target := 1.0 / 30.0 if lock30 else 1.0 / 60.0
	cooldown -= delta
	if now < settle_until:
		return # a scale change itself costs a slow frame or two (new 3D buffers): not a sign the new scale is too heavy
	if delta > target * 1.25:
		miss_times.append(now)
		ok_time = 0.0
		# A miss right after stepping up: go back and stop trying for a while.
		if now - last_up_at < 2.0:
			_step(-1)
			block_up_until = now + 20.0
			last_up_at = -100.0
			return
	else:
		ok_time += delta
	while miss_times.size() > 0 and now - miss_times[0] > 2.0:
		miss_times.pop_front()
	if cooldown <= 0.0 and miss_times.size() >= 3:
		_step(-1)
		miss_times.clear()
	elif cooldown <= 0.0 and ok_time > 6.0 and now > block_up_until and dyn_scale < SCALE_MAX:
		_step(1)
		last_up_at = now
		ok_time = 0.0

# Logs where the game runs slowly (camera and position), to find the heavy scenes. At most every 2 s.
var slow_logged_at := -100.0
var spike_logged_at := -100.0
var win_script := 0.0
var script_ms := 0.0 # game logic (process + physics) per frame, averaged over the same 0.5 s as fps_value
func _log_slow():
	var tree := get_tree()
	if !verbose or tree.paused or fps_value >= 27.0 or now - slow_logged_at < 2.0 or now < 15.0:
		return
	slow_logged_at = now
	var cam := tree.root.get_camera_3d()
	var sc: float = dyn_scale if dynamic else rscale
	var scene = tree.current_scene
	print("[nx slow] fps=%.1f ms=%.1f (game logic %.1f, rest = rendering/GPU) time %.2fx scale=%.2f scene=%s cam=%s pos=%s rot=%s draws=%d objs=%d prims=%dk" % [fps_value, ms_value, script_ms, Engine.time_scale, sc,
		scene.name if scene else "?", String(cam.get_path()) if cam else "none",
		str(cam.global_position.snapped(Vector3(0.1, 0.1, 0.1))) if cam else "", str(cam.global_rotation_degrees.snapped(Vector3(1, 1, 1))) if cam else "",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])

func _step(dir: int):
	var sc: float = clamp(dyn_scale + dir * SCALE_STEP, dyn_min, SCALE_MAX)
	if sc == dyn_scale:
		return
	dyn_scale = sc
	_set_scale(sc)
	cooldown = 1.0
	settle_until = now + 0.5
	if verbose:
		print("[nx menu] dynamic 3D scale -> %.2f" % sc)
	if panel.visible:
		_refresh()
