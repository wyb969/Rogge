extends RefCounted

# The title and the Inner Demon result are already paused. This layer never owns the
# run, changes the tree's pause state, or awards progress for practice/demo.
signal closed(cleared: bool)
const ROOT := "res://lantern/"
const MODULES := ["score", "trial", "night", "dance", "bells", "game"]
var _host: Object
var _callback: Object

static func supported() -> bool:
	return OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge")

static func _data(path: String, mime: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(ROOT + path)
	return "data:" + mime + ";base64," + Marshalls.raw_to_base64(bytes)

static func payload(after_demon: bool) -> Dictionary:
	var data := {
		"lang": SettingsStore.language,
		"master": SettingsStore.master_linear,
		"music": SettingsStore.music_linear,
		"sfx": SettingsStore.sfx_linear,
		"afterDemon": after_demon,
		"html": FileAccess.get_file_as_string(ROOT + "index.html"),
		"css": FileAccess.get_file_as_string(ROOT + "style.css"),
		"font": _data("title.woff.bin", "font/woff"),
		"lamp": _data("lantern.svg.txt", "image/svg+xml"),
		"modules": {},
		"sprites": {},
	}
	for module in MODULES:
		data.modules[module] = FileAccess.get_file_as_string(ROOT + module + ".mjs")
	for side in ["left", "right"]:
		var sprite := load("res://rogge_art/players/A/" + side + ".png") as Texture2D
		var png := sprite.get_image().save_png_to_buffer()
		data.sprites[side] = "data:image/png;base64," + Marshalls.raw_to_base64(png)
	return data

func open(after_demon: bool) -> bool:
	if not supported() or _callback != null: return false
	var js := Engine.get_singleton("JavaScriptBridge")
	if _host == null:
		js.call("eval", FileAccess.get_file_as_string(ROOT + "host.js"), true)
		_host = js.call("get_interface", "RoggeLantern")
	if _host == null: return false
	_callback = js.call("create_callback", _on_close)
	if not _host.open(JSON.stringify(payload(after_demon)), _callback):
		_callback = null
		return false
	_release_movement()
	return true

func _on_close(args: Array) -> void:
	# Keep the JS callback alive until the browser returns from the call.
	_restore.call_deferred(not args.is_empty() and args[0] == true)

func _restore(cleared: bool) -> void:
	if _callback == null: return
	_callback = null
	_release_movement()
	closed.emit(cleared)

func dispose() -> void:
	if _callback != null: _host.dispose()
	_callback = null
	_host = null

func _release_movement() -> void:
	for action in [&"left", &"right", &"up", &"down", &"roll"]:
		Input.action_release(action)
