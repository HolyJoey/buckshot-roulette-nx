extends CanvasLayer
# Background scene loading + a "Loading..." indicator.
#
# The game switches scenes with get_tree().change_scene_to_file(), which loads the whole next scene on the main thread:
# on the Switch (SD card) that is a long black screen, e.g. after "Start" in the menu. While a scene runs, the scenes it
# can switch to next are loaded on a worker thread (ResourceLoader.load_threaded_request) and kept in memory, so the
# game's own load finds them ready (if a load is still running, the game simply waits for it).
# The indicator shows during the remaining wait: it is drawn on the last frame before the main thread blocks.
# Loaded by NxMenu.gd, after the shader warm-up (which reads the same scenes).

# Where the game can go next from each scene (from the game's change_scene_to_file calls).
const NEXT := {
	"menu": ["res://scenes/main.tscn"],
	"main": ["res://scenes/death.tscn", "res://scenes/heaven.tscn", "res://scenes/win.tscn"],
	"death": ["res://scenes/main.tscn", "res://scenes/menu.tscn"],
	"heaven": ["res://scenes/death.tscn"],
	"win": ["res://scenes/menu.tscn"],
}
var verbose := false
var loaded := {} # path -> PackedScene, kept so the cache holds it until the game uses it
var pending: Array = [] # paths requested on the worker thread
var adopted := {} # path -> PackedScene the shader warm-up already read (set before this node enters the tree)
var scene_name := ""
var lbl: Label

func _ready():
	layer = 126
	process_mode = Node.PROCESS_MODE_ALWAYS
	lbl = Label.new()
	lbl.text = "Loading..."
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.anchor_left = 1.0
	lbl.anchor_top = 1.0
	lbl.anchor_right = 1.0
	lbl.anchor_bottom = 1.0
	lbl.offset_left = -130
	lbl.offset_top = -36
	lbl.offset_right = -14
	lbl.offset_bottom = -10
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.visible = false
	add_child(lbl)
	# The game's Start button: after its 4 s "snap" animation the scene change begins; show the indicator then.
	get_tree().node_added.connect(_on_node_added)
	_on_scene(get_tree().current_scene)

func _on_node_added(n: Node):
	if n == get_tree().current_scene:
		_on_scene(n)

# A new scene is running: hide the indicator, drop what it no longer needs, start loading what may come next.
func _on_scene(scene: Node):
	if scene == null:
		return
	scene_name = scene.name
	lbl.visible = false
	var next: Array = NEXT.get(scene_name, [])
	for path in loaded.keys():
		if !(path in next):
			loaded.erase(path) # the cache frees it once nothing uses it
	for path in next:
		if adopted.has(path):
			loaded[path] = adopted[path] # already in memory: nothing to read
			if verbose:
				print("[nx preload] %s taken over from the warm-up" % path)
		if !loaded.has(path) and !(path in pending) and ResourceLoader.exists(path):
			# One worker thread: with sub-threads, Godot 4.1 starts a system thread per sub-resource, more than the Switch
			# allows an app, and the load then waits forever.
			if ResourceLoader.load_threaded_request(path, "PackedScene", false) == OK:
				pending.append(path)
	adopted.clear() # what is not needed next is released
	if scene_name == "menu":
		_watch_start(scene)

func _watch_start(scene: Node):
	for n in scene.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc and sc.resource_path == "res://scripts/MenuManager.gd" and "buttons" in n and n.buttons.size() > 0:
			var b = n.buttons[0] # buttons[0] is Start (MenuManager connects it to Start())
			if b and b.has_signal("is_pressed") and !b.is_connected("is_pressed", _on_start):
				b.is_pressed.connect(_on_start)
			return

func _on_start():
	# MenuManager.Start() waits 4 s (its animation), then changes scene.
	await get_tree().create_timer(3.8, false).timeout
	show_loading()

func show_loading():
	lbl.visible = true

func _process(_delta):
	for path in pending.duplicate():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			loaded[path] = ResourceLoader.load_threaded_get(path)
			pending.erase(path)
			if verbose:
				print("[nx preload] %s ready" % path)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending.erase(path)
