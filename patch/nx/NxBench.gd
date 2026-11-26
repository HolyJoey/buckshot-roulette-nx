extends CanvasLayer
# DEV > "Run performance test here": measures where the frame time goes, at the current spot in the game.
# Vsync/30 lock off while it runs (so frame times are real), each configuration for SETTLE + MEASURE seconds:
#   base         current settings
#   scale_0.5    3D at half the resolution        -> how much is pixel / fill work
#   no_3d        3D not drawn at all              -> CPU + 2D floor (game logic, UI, screen filters)
#   then each DEV switch on its own (filters, lights, prepass, anisotropy, low lighting).
# Frames are capped at 60 (the swapchain is FIFO), so 16.7 ms means "at least 60 fps".
# Results: on screen, in godot_log.txt as "[nx bench]" lines, and appended to sdmc:/switch/buckshot_roulette/nx_bench.txt
# with date/time, place and the settings in effect, so runs (e.g. with/without overclock) can be compared later.
# Restores every setting afterwards.

signal finished

const LOG_PATH := "sdmc:/switch/buckshot_roulette/nx_bench.txt"
var header: Array = [] # lines describing this run (time, place, settings)

const SETTLE := 1.5 # at least; then until no frame took over SPIKE_MS for a full second (switching a setting can
const SPIKE_MS := 200.0 # compile shaders), at most SETTLE_MAX
const SETTLE_MAX := 15.0
const MEASURE := 5.0
var menu: Node
var configs: Array = []
var idx := -1
var t := 0.0
var frames := 0
var sum_ms := 0.0
var worst_ms := 0.0
var draws := 0
var calm := 0.0 # seconds since the last spike (settling)
var measuring := false
var last_usec := 0
var results: Array = []
var saved := {}
var lbl: Label

func _ready():
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	lbl = Label.new()
	lbl.position = Vector2(8, 40)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	add_child(lbl)

func run():
	var m = menu
	saved = {"rscale": m.rscale, "dynamic": m.dynamic, "low_lighting": m.low_lighting, "sharpness": m.sharpness,
		"dev_light_threshold": m.dev_light_threshold, "dev_depth_prepass": m.dev_depth_prepass,
		"dev_anisotropy": m.dev_anisotropy,
		"dev_screen_filters": m.dev_screen_filters, "dev_merge_filters": m.dev_merge_filters,
		"vsync": DisplayServer.window_get_vsync_mode()}
	configs = [
		["base", {}],
		["scale_0.5", {"rscale": 0.5}],
		["scale_0.7", {"rscale": 0.7}],
		["scale_0.7_no_prepass", {"rscale": 0.7, "dev_depth_prepass": false}],
		["no_3d", {"no_3d": true}],
		["filters_separate", {"dev_merge_filters": false}],
		["filters_off", {"dev_screen_filters": false}],
		["low_lighting", {"low_lighting": true}],
		["faint_lights_10%", {"dev_light_threshold": 0.1}],
		["sharpen_off", {"sharpness": 0.0}],
		["prepass_on", {"dev_depth_prepass": true}],
		["prepass_off", {"dev_depth_prepass": false}],
		["aniso_off", {"dev_anisotropy": 0}],
		["base_again", {}],
	]
	m.dynamic = false # fixed resolution while measuring
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cam := get_viewport().get_camera_3d()
	var win := DisplayServer.window_get_size()
	header = [
		"=== %s" % Time.get_datetime_string_from_system(false, true),
		"place: scene=%s  camera=%s  %s %dx%d" % [get_tree().current_scene.name if get_tree().current_scene else "?",
			str(cam.global_position.snapped(Vector3(0.1, 0.1, 0.1))) if cam else "none",
			"docked" if win.y >= 1000 else "handheld", win.x, win.y],
		"settings: 3D scale %.2f, lock30 %s, dynamic %s (off while testing), sharpening %.1f, lights per object %d, low lighting %s" % [
			saved.rscale, m.lock30, saved.dynamic, m.sharpness, m.lights_per_object, saved.low_lighting],
		"dev: faint lights %d%%, depth prepass %s, anisotropy %s, screen filters %s, merged %s" % [
			round(m.dev_light_threshold * 100), m.dev_depth_prepass, m.ANISO_NAMES[m.dev_anisotropy],
			m.dev_screen_filters, m.dev_merge_filters],
		"clocks: not visible to the game; note overclock settings here if any",
	]
	for h in header:
		print("[nx bench] " + h)
	_next()

func _apply(cfg: Dictionary):
	var m = menu
	for k in saved:
		if k != "vsync":
			m.set(k, saved[k])
	m.dynamic = false
	get_tree().root.disable_3d = cfg.get("no_3d", false)
	for k in cfg:
		if k != "no_3d":
			m.set(k, cfg[k])
	m._set_scale(m.rscale)
	ProjectSettings.set_setting("nx/sharpness", m.sharpness)
	m._apply_dev()
	if m.compat:
		m.compat.set_low_lighting(m.low_lighting)

func _next():
	idx += 1
	if idx >= configs.size():
		_finish()
		return
	_apply(configs[idx][1])
	t = 0.0
	frames = 0
	sum_ms = 0.0
	worst_ms = 0.0
	draws = 0
	calm = 0.0
	measuring = false
	last_usec = Time.get_ticks_usec()

func _process(_delta):
	if idx < 0 or idx >= configs.size():
		return
	var now := Time.get_ticks_usec()
	var ms := (now - last_usec) / 1000.0
	last_usec = now
	t += ms / 1000.0
	lbl.text = "Performance test %d / %d: %s" % [idx + 1, configs.size(), configs[idx][0]]
	if !measuring:
		calm = 0.0 if ms > SPIKE_MS else calm + ms / 1000.0
		if (t >= SETTLE and calm >= 1.0) or t >= SETTLE_MAX:
			measuring = true
			t = 0.0
		return
	frames += 1
	sum_ms += ms
	worst_ms = max(worst_ms, ms)
	draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if t >= MEASURE:
		var avg := sum_ms / frames
		results.append("[nx bench] %-22s %5.1f fps  avg %5.1f ms  worst %5.1f ms  draws %d" % [
			configs[idx][0], 1000.0 / avg, avg, worst_ms, draws / frames])
		print(results[-1])
		_next()

var saved_ok := false
func _append_log():
	var path: String = OS.get_environment("NX_BENCH_LOG") if OS.has_environment("NX_BENCH_LOG") else LOG_PATH # env: PC tests
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	for h in header:
		f.store_line(h)
	for r in results:
		f.store_line(r.trim_prefix("[nx bench] "))
	f.store_line("")
	f.close()
	saved_ok = true

func _finish():
	var m = menu
	get_tree().root.disable_3d = false
	for k in saved:
		if k != "vsync":
			m.set(k, saved[k])
	DisplayServer.window_set_vsync_mode(saved.vsync)
	m._apply_all()
	if m.compat:
		m.compat.set_low_lighting(m.low_lighting)
	print("[nx bench] done")
	_append_log()
	var lines := PackedStringArray()
	for r in results:
		lines.append(r.trim_prefix("[nx bench] "))
	lbl.text = "Performance test done (also in godot_log.txt):\n" + "\n".join(lines)
	lbl.text += "\nSaved to nx_bench.txt" if saved_ok else "\n(could not write nx_bench.txt)"
	await get_tree().create_timer(20.0, true).timeout
	finished.emit()
	queue_free()
