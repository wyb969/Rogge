extends SceneTree
## Exercise the adventure and practice entry points against the same wheel.
const RULE := preload("res://script/fate_symbols.gd")
var main: Node
var errors: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok: errors.append(why)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _select(stage: int, kind: int) -> Node:
	if not is_instance_valid(main.reversal_practice) or not main.reversal_practice.is_visible_in_tree():
		main._on_debug_button_pressed()
		main.debug_page.box.get_node("DebugReversalButton").pressed.emit()
	var menu: Node = main.reversal_practice
	for i in menu.PICKS.size():
		if menu.practice_rule == kind: break
		menu.loadout.pressed.emit()
	check(menu.practice_rule == kind and menu.visible, "selector")
	check(menu.cards[0].disabled == (kind >= 0 and kind < RULE.SWAP), "counter requires guardian")
	menu.cards[stage - 1].pressed.emit()
	await _frames(3)
	var g: Node = main.game
	var r: Node = g.reversal
	check(r.flipping() and paused and r.reel.visible, "picker starts on wheel")
	check(r.current_rule == r.reel._rule and (kind == -1 or kind == r.current_rule), "UI choice and winner agree")
	check(r.reel._deck.size() == (14 if stage >= 3 else 10), "eligible wheel sectors")
	var rng_before: int = r.rng.state
	g.spawner.boss_show_up()
	g.spawner.spawn_boss()
	main.session_menu.open_menu()
	var at: float = r.reel._age
	r.reel._process(4.0)
	check(r.reel._age == at and r.rng.state == rng_before, "no reroll or skipped landing on pause")
	check(g.spawner._active_bosses.is_empty(), "nothing spawned while wheel spins")
	main.session_menu.close_menu()

	var reel: Node = r.reel
	var run_time: float = g.spawner.run_seconds
	reel._process(3.0)
	check(reel._waiting and paused and reel.visible, "rule waits for explicit confirmation")
	main.session_menu.open_menu()
	reel.confirm()
	reel._process(4.0)
	main.session_menu.close_menu()
	var settings := root.get_node("SettingsStore")
	var language: String = settings.language
	settings.set_language("en" if language == "zh_CN" else "zh_CN")
	await _frames(2)
	settings.set_language(language)
	reel._process(90.0)
	g.spawner.spawn_boss()
	g.spawner._process(5)
	check(reel._waiting and paused and g.spawner.run_seconds == run_time, "reading freezes battle time")
	check(g.spawner._active_bosses.is_empty() and not g.has_node("BossOverdrive") and not r.wager.active(), "no early branch while reading")
	check(reel._rule == r.current_rule and r.rng.state == rng_before, "language change keeps the roll")
	reel.confirm()
	check(paused and g.spawner._active_bosses.is_empty(), "dismissal still blocks spawning")
	reel._process(0.2)
	return g

func _home() -> void:
	await main._on_game_end_ui_main_menu_pressed()
	await _frames(3)
	var g: Node = main.game
	check(not g.reversal.busy() and not g.reversal.wager.active() and not g.has_node("BossOverdrive"), "fresh game after home")

func _fusion() -> void:
	var g := await _select(5, RULE.ALL_IN)
	var w: Node = g.reversal.wager
	var sp: Node = g.spawner
	var saved: Array = g.forge.cards.duplicate(true)
	var total := 0
	for c in saved: total += int(c.level)
	check(w.visible and w.active() and paused and sp._active_bosses.is_empty(), "must pick before spawn")
	w._pick(w.ids.find("speed_up"))
	w._claim()
	check(not w._finished and w.confirm.disabled, "avoid unwinnable support")
	w._pick(w.ids.find("gun_up"))
	w.confirm.pressed.emit()
	w._process(0.5)
	main.session_menu.open_menu()
	w._process(3.0)
	sp.spawn_boss()
	check(w.visible and g.forge.cards == saved and sp._active_bosses.is_empty(), "freeze fusion and hold boss gate")
	main.session_menu.close_menu()
	w._process(2)
	check(not paused and sp._active_bosses.size() == 2 and w.active(), "one fusion starts both falcons")
	check(g.forge.cards.size() == 1 and g.gun_weapon.level == total, "only player-selected gun inherits all ranks")
	check(not g.counter_ui.visible and not g.has_node("BossOverdrive"), "no additional modifier")
	g.on_level_up(g.current_level + 1)
	check(not g.pause_menu.visible and not g._level_reward_queue.is_empty(), "keep upgrade for later")
	sp._on_boss_defeated(sp._active_bosses[0])
	check(g.forge.cards.size() == 1 and w.active(), "first wing cannot restore cards")
	sp._on_boss_defeated(sp._active_bosses[0])
	check(g.forge.cards == saved and not w.active(), "restore before rewards")
	await _home()
	g = await _select(2, RULE.ALL_IN)
	w = g.reversal.wager
	w._pick(w.ids.find("gun_up"))
	w._claim()
	w._process(0.2)
	await _home()

func _time() -> void:
	var g := await _select(5, RULE.TIME)
	var timer: Node = g.get_node("BossOverdrive")
	var twins: Array = g.spawner._active_bosses
	check(timer.elapsed == 0 and twins.size() == 2 and not g.counter_ui.visible, "start timer on spawn")
	timer._physics_process(9.99)
	check(twins[0].overdrive_multiplier == 1, "grace period")
	main.session_menu.open_menu()
	timer._physics_process(50.0)
	check(timer.elapsed < 10, "paused timer")
	main.session_menu.close_menu()
	timer._physics_process(0.01)
	check(twins[0].overdrive_multiplier == 2 and twins[1].overdrive_multiplier == 2, "boost at 10 seconds")
	g.spawner._on_boss_defeated(twins[0])
	timer._physics_process(10)
	check(twins[0].overdrive_multiplier == 4, "20 seconds same clock on survivor")
	timer._physics_process(10)
	check(twins[0].overdrive_multiplier == 8, "30 seconds")
	g.spawner._on_boss_defeated(twins[0])
	check(not g.has_node("BossOverdrive"), "clean timer at fight end")
	await _home()

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	await _fusion()
	await _time()
	for kind in 4:
		var g := await _select(3 + kind, kind)
		check(g.counter_ui.visible and g.counter_ui._kind == kind, "exact counter HUD")
		check(g.spawner._active_bosses[0].counter_kind == kind and not g.has_node("BossOverdrive") and not g.reversal.fighting(), "single rule applies")
		await _home()
	# Use repeatable legal draws to cover each result in a real campaign.
	main.reversal_practice.exit_button.pressed.emit()
	for kind in RULE.NAMES.size():
		await main._launch_run(&"", {"cards": ["gun_up", "speed_up"]})
		var g: Node = main.game
		g.forge.training = true
		var r: Node = g.reversal
		g.spawner.stage = 4
		var options: Array = r.choices(4)
		check(options.size() == 14 and r.choices(1).size() == 10 and not r.practice, "campaign pool")
		var rng := RandomNumberGenerator.new()
		for seed_value in 256:
			rng.seed = seed_value
			if options[rng.randi_range(0, options.size() - 1)] == kind:
				r.rng.seed = seed_value
				break
		g.spawner.boss_show_up()
		check(r.current_rule == kind and r.reel._rule == kind, "campaign draw %d" % kind)
		r.reel._process(3.0)
		for down in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = down
			mouse.position = r.reel._panel.size * 0.5
			mouse.global_position = mouse.position
			root.push_input(mouse, true)
		check(r.flipping() and paused and not r.wager.active(), "no immediate click-through")
		r.reel._process(0.2)
		if kind == RULE.SWAP: check(r.exchange != null, "swap animation")
		elif kind == RULE.ALL_IN: check(r.wager.visible and paused and r.wager.selected.is_empty(), "draft opens without preselection")
		elif kind == RULE.LUCK: check(paused and g.spawner._rest_open and g.spawner._active_bosses.is_empty(), "lucky skip")
		else:
			check(not paused and g.spawner._active_bosses.size() == 1, "direct fight")
			check(r.blessing.rule == (kind if kind in RULE.REWARDS or kind in RULE.RISKS else -1), "exact reward applied")
		await _home()
	await main._launch_run(&"", {"cards": []})
	check(RULE.ALL_IN not in main.game.reversal.choices(4), "no sacrifice without material")
	main.game.spawner.boss_show_up()
	var abandoned: Node = main.game.reversal.reel
	abandoned._process(3.0)
	check(abandoned._waiting and abandoned._deck.size() == 7 and RULE.RAGNAROK not in abandoned._deck and RULE.MUTUAL in abandoned._deck and RULE.ORANGE in abandoned._deck and RULE.SPEED not in abandoned._deck, "starting pickup can awaken, no move rank or attack available")
	var starts := [0]
	abandoned.landed.connect(func(): starts[0] += 1)
	main.session_menu.open_menu()
	await _home()
	check(not is_instance_valid(abandoned) and starts[0] == 0, "returning home discards the pending rule")
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	await _frames(8)
	if not errors.is_empty(): push_error(str(errors))
	else: print("FATE WHEEL OK: %d checks" % checks)
	quit(0 if errors.is_empty() else 1)
