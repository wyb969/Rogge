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
	check(payload.afterDemon and not layer.payload(false).afterDemon, "only the result entry carries the campaign flag")
	var callbacks := []
	var bridge: RefCounted = layer.new()
	bridge.closed.connect(func(cleared: bool): callbacks.append(cleared))
	for cleared in [false,true]:
		bridge._callback = RefCounted.new()
		bridge._on_close([cleared])
		bridge._on_close([not cleared])
		await process_frame
		await process_frame
	check(callbacks == [false,true], "bridge preserves the boolean once per visit")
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
	if kind == "demon":
		trial.begin("wooden")
		trial.start_button.pressed.emit()
		trial._process(60.0)
		check(trial._passed and trial.lantern_button == null, "no lantern bypass at wooden victory")
		trial.continue_button.pressed.emit()
		await process_frame
		await process_frame
		check(await preload("res://tools/demon_trial_fixture.gd").through_shuo(trial), "no lantern bypass at Shuo victory")
	check(trial.kind == kind and paused, "expected trial intro")
	trial.start_attempt()
	trial.fail("test")
	check(trial.retry_button != null and trial.lantern_button == null, "loss keeps rematch")
	trial.retry_button.pressed.emit()
	if kind == "demon":
		check(preload("res://tools/demon_trial_fixture.gd").win(trial), "demon victory after a fresh draw")
	else:
		trial._finish(true, "")
		check(trial.lantern_button == null and trial.settle_button != null, "standalone Shuo no longer links to lanterns")
		trial.settle_button.pressed.emit()
		check(requests.is_empty() and trial.results.shuo.passed, "standalone Shuo can still settle")
		return
	check(trial.lantern_button != null, "lantern challenge unlocked only by mirror victory")
	if trial.lantern_button != null:
		check(trial.lantern_button.has_focus() and trial.lantern_button.text == "进入弹幕挑战", "lantern challenge is the default Web choice")
		var recorded: Dictionary = trial.results.duplicate(true)
		trial.lantern_button.pressed.emit()
		check(requests.size() == 1 and paused and trial.results == recorded and not trial.results.has("demon"), "request does not settle the run")
		trial.return_from_lantern(false)
		check(trial.lantern_button.has_focus() and trial.results==recorded and paused, "an incomplete run returns to the challenge")
		trial.lantern_button.pressed.emit()
		trial.return_from_lantern(true)
		check(requests.size()==2 and trial.settle_button.has_focus() and trial._body.text=="弹幕挑战通过！三幕千灯，平安渡过。", "full victory offers settlement")
		check(trial.results==recorded and paused, "only settlement commits the challenge")
		trial.lantern_button.pressed.emit()
		trial.return_from_lantern(false)
		check(trial.settle_button.has_focus() and requests.size()==3, "a replay cannot erase the prior clear")
		for extent in [Vector2i(390,844), Vector2i(844,390)]:
			root.size = extent
			for i in 5: await process_frame
			for button in [trial.lantern_button, trial.continue_button, trial.settle_button]:
				check(root.get_visible_rect().encloses(button.get_global_rect()), "result controls fit")
		var settlements := []
		game.game_over.connect(func(stats: Dictionary): settlements.append(stats))
		trial.settle_button.pressed.emit()
		trial.settle_button.pressed.emit()
		check(trial.results[kind].passed and trial.results.shuo.passed and trial.results.wooden.passed, "all prior results survive")
		check(settlements.size()==1 and settlements[0].trials.get("lantern")=={"passed":true,"seconds":60.0}, "one settlement records all three waves")
		trial.lantern_button.pressed.emit()
		check(requests.size()==3, "stale button cannot restart a settled trial")
