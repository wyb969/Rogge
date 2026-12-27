extends SceneTree
## Run against --main-pack from the Web preset. There is no JS engine here.
var errors := []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5: await process_frame
	var page: Control = main.menu_page
	check(not page.lantern_button.visible, "native builds hide the browser-only trial")
	var layer := load("res://script/lantern_trial.gd")
	var payload: Dictionary = layer.payload(true)
	for name in layer.MODULES:
		check(not payload.modules[name].is_empty(), name)
	check(payload.html.contains("game.mjs") and payload.css.contains("title.woff"), "page and style")
	check(payload.font.length() > 10000 and payload.lamp.length() > 128, "packaged font and lantern")
	check(payload.sprites.left.length() > 512 and payload.sprites.right.length() > 512, "both hero directions")
	check(FileAccess.get_file_as_string(layer.ROOT + "host.js").contains("RoggeLantern"), "local host")
	check(not main.lantern.open(false), "no bridge on native")
	page.lantern_button.show()
	for lang in ["en", "zh_CN"]:
		root.get_node("SettingsStore").set_language(lang)
		for extent in [Vector2i(390,844), Vector2i(844,390), Vector2i(900,600)]:
			root.size = extent
			for i in 3: await process_frame
			page._layout()
			var used := []
			for node in [page.practice_button, page.shuo_button, page.demon_button, page.lantern_button, page.box.get_node("CodexButton"), page.box.get_node("SettingButton"), page.controls]:
				var bounds: Rect2 = node.get_global_rect()
				check(root.get_visible_rect().encloses(bounds), "on screen "+node.name)
				for other in used:
					check(not bounds.intersects(other), "overlap "+node.name)
				used.append(bounds)
	page.shuo_button.pressed.emit()
	for i in 4: await process_frame
	var game: Node = main.game
	check(paused and game.current_level == 27 and game.player.effective_move_speed() == 306, "pursuit shortcut")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"", {"cards":["speed_up"]})
	game = main.game
	check(game.current_level < 27 and not game.forge.training, "no equipment leak")
	await _check_results(game, "demon")
	await main._launch_run(&"trial_shuo")
	await _check_results(main.game, "shuo")
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for problem in errors: push_error(problem)
	print("LANTERN OK " if errors.is_empty() else "LANTERN FAIL ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)

func _check_results(game: Node, kind: String) -> void:
	var trial: Node = game.trials
	var requests := []
	trial.lantern_requested.connect(func(): requests.append(true))
	if kind == "demon": trial.begin(kind)
	check(trial.kind == kind and paused, "expected trial intro")
	trial.start_attempt()
	trial.fail("test")
	check(trial.retry_button != null and trial.lantern_button == null, "loss keeps rematch")
	trial.retry_button.pressed.emit()
	if kind == "demon":
		check(preload("res://tools/demon_trial_fixture.gd").win(trial), "demon victory after a fresh draw")
	else:
		trial._finish(true, "")
	check(trial.lantern_button != null, "optional after victory")
	if trial.lantern_button != null:
		trial.lantern_button.pressed.emit()
		check(requests.size() == 1 and paused and trial.results.is_empty(), "request does not settle the run")
		for extent in [Vector2i(390,844), Vector2i(844,390)]:
			root.size = extent
			for i in 5: await process_frame
			for button in [trial.lantern_button, trial.continue_button, trial.settle_button]:
				check(root.get_visible_rect().encloses(button.get_global_rect()), "result controls fit")
		trial.settle_button.pressed.emit()
		check(trial.results[kind].passed, "settlement remains available")
