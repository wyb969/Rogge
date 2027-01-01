extends SceneTree
## Render the actual controls in both languages. Set ROGGE_CAPTURE_DIR externally.
const WHEEL := preload("res://script/reversal_coin.gd")
const RULE := preload("res://script/fate_symbols.gd")
const EARLY := [RULE.SWAP, RULE.ORANGE, RULE.TIME, RULE.LAST_STAND, RULE.ALL_IN, RULE.LUCK, RULE.RAGNAROK, RULE.DRAGON, RULE.MUTUAL, RULE.SPEED]
const FULL := [RULE.SWAP, RULE.ORANGE, RULE.TIME, RULE.LAST_STAND, RULE.ALL_IN, RULE.LUCK,
	RULE.RAGNAROK, RULE.DRAGON, RULE.MUTUAL, RULE.SPEED, RULE.SUMMON, RULE.ELEMENT, RULE.CONTROL, RULE.DISTANCE]
var out := OS.get_environment("ROGGE_CAPTURE_DIR")

func _init() -> void: call_deferred("_run")

func _capture(wheel: Node, t: float, name: String) -> void:
	wheel._age = t
	wheel._layout()
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out.path_join(name + ".png")) != OK:
		push_error("Cannot save " + name)
		quit(1)

func _run() -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Set ROGGE_CAPTURE_DIR and run in a graphical session.")
		quit(1)
		return
	var start_locale := TranslationServer.get_locale()
	var settings := root.get_node("SettingsStore")
	var gain: float = settings.sfx_linear
	settings.sfx_linear = 0.0
	var wheel := WHEEL.new()
	root.add_child(wheel)
	wheel.suspended = true
	for size in [Vector2i(900,600),Vector2i(390,844)]:
		root.size = size
		for i in 5: await process_frame
		for lang in ["zh_CN", "en"]:
			TranslationServer.set_locale(lang)
			var prefix := "%s-%d-" % [lang, size.x]
			for deck in [EARLY, FULL]:
				wheel.play(1 if deck.size()==EARLY.size() else 3, RULE.LUCK, 0, deck)
				wheel._end = 0.64
				await _capture(wheel, 1.34, prefix + str(deck.size()) + "-roll")
				await _capture(wheel, 1.53, prefix + str(deck.size()) + "-stop")
			for id in RULE.REWARDS + RULE.RISKS:
				wheel.play(3, id, 0, FULL)
				wheel._end = 0.64
				await _capture(wheel, WHEEL.READY, prefix + "card-" + str(id))
	TranslationServer.set_locale(start_locale)
	wheel.queue_free()
	settings.sfx_linear = gain
	root.get_node("AudioManager").stop_bgm()
	Input.set_custom_mouse_cursor(null)
	for i in 10: await process_frame
	quit()
