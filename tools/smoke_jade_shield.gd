extends SceneTree
## The practice link and main game use the same Player, shield, health bar and stage code.
var checks := 0
var failures: Array[String] = []
var player: Node
var bar: ProgressBar
var fill: ColorRect
var glow: ColorRect

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func layout(ratio: float, full: bool, context: String) -> void:
	var width := bar.size.x
	check(fill.visible == (ratio > 0.0), context + " visibility")
	check(absf(fill.size.x - width * ratio) < 0.0001, context + " width " + str(fill.size))
	check(absf(fill.position.x + fill.size.x - width) < 0.0001, context + " right edge")
	check(fill.position.x >= -0.0001 and fill.size.y == bar.size.y, context + " inside track")
	check(glow.visible == full and bar.is_processing() == full, context + " glow and animation")
	check(player.shield_gem.visible == (ratio > 0.0), context + " gem")

func hit(points: float) -> void:
	player.hurt_lock = 0.0
	player.receive_attack(points, null)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 6: await process_frame
	if not OS.get_cmdline_user_args().has("--practice-jade"): await main._launch_run(&"jade")
	var game: Node = main.game
	player = game.player
	bar = player.health_bar
	fill = bar.get_node_or_null("ShieldFill")
	if fill == null or not fill.has_node("FullGlow"):
		push_error("No jade shield on the practice player")
		quit(1)
		return
	glow = fill.get_node("FullGlow")
	var track := bar.size
	var hp: float = player.max_player_health
	check(game.diagnostic_mode == "jade" and player.shield_level == 1, "practice grants one amulet")
	check(is_equal_approx(player.shield, hp * 1.12), "practice has real overflow")
	layout(1.0, true, "spawn")
	var before := fill.color
	bar._process(0.3)
	check(before != fill.color and bar.size == track, "glow pulses without growing")
	player.clear_jade_shield()
	for i in 300: game.spawner._grant_kill_shield()
	check(player.shield == 600 and hp == 500, "300 kills retain every point")
	layout(1.0, true, "600")
	hit(70.0)
	check(player.shield == 530 and player.player_health == hp, "overflow absorbs first")
	layout(1.0, true, "530")
	hit(30.0)
	layout(1.0, true, "500")
	hit(125.0)
	check(player.shield == 375 and player.player_health == hp, "below cap shows actual value")
	layout(0.75, false, "375")
	hit(400.0)
	check(player.shield == 0 and player.player_health == hp - 25, "only spillover hits health")
	layout(0.0, false, "empty")
	player.gain_jade_shield(125.0)
	layout(0.25, false, "wounded")
	player.full_heal()
	layout(0.25, false, "healed")
	for size in [Vector2(37, 5), Vector2(15, 3), track]:
		bar.size = size
		layout(0.25, false, "resized")
	for hz in [30, 60, 120]:
		player.clear_jade_shield()
		player.gain_jade_shield(520.0)
		for i in hz: player._tick_shield(1.0 / hz)
		player.notify_enemy_killed()
		player._tick_shield(0.25)
		check(is_equal_approx(player.shield, 522.0), "initial grace at %d Hz" % hz)
		for i in hz: player._tick_shield(1.0 / hz)
		check(is_equal_approx(player.shield, 495.9), "retention through extra kill at %d Hz" % hz)
		layout(495.9 / hp, false, "decayed below max")
	paused = true
	var frozen: float = player.shield
	for i in 6: await process_frame
	check(player.shield == frozen, "pause freezes shield decay")
	paused = false
	player.clear_jade_shield()
	player.notify_enemy_killed()
	player._tick_shield(1.25 + 0.25)
	check(is_equal_approx(player.shield, 1.0), "only time past the grace boundary decays")
	player._tick_shield(0.3)
	layout(0.0, false, "small remainder drains")
	player.notify_enemy_killed()
	for i in 10:
		player._tick_shield(0.5)
		player.notify_enemy_killed()
	check(player.shield < 10.0, "kills every half second cannot postpone all decay")
	player.gain_jade_shield(500.0 - player.shield)
	player.apply_level_growth(1)
	check(player.shield == 500.0 and player.max_player_health == 525, "level-up retains shield")
	layout(500.0 / 525.0, false, "new maximum")
	check(bar.size == track, "fixed original size after all gains, hits, decay and growth")
	game.spawner._rest_open = true
	game._on_rest_next_stage()
	check(game.spawner.stage == 2 and player.shield == 0.0 and player.shield_level == 1, "next stage clears points only")
	layout(0.0, false, "stage two")
	player.notify_enemy_killed()
	check(player.shield == 2.0 and player._shield_grace_left == player.shield_idle_for(1), "fresh stage grants a new delay")
	var trials: Node = game.trials
	trials.begin("wooden")
	layout(0.0, false, "trial intro")
	trials.start_attempt()
	player.gain_jade_shield(900.0)
	player._tick_shield(2.25)
	check(is_equal_approx(player.shield, 855.0) and player.movement_locked, "wooden survival still drains")
	trials.fail("retry")
	trials.start_attempt()
	layout(0.0, false, "retry")
	hit(100000.0)
	check(not bar.visible and not paused and trials.flow == trials.TrialFlow.FALLING, "the health bar hides at impact")
	await preload("res://tools/smoke_trials.gd").wait_for_fall(trials)
	check(not bar.visible and paused, "death hides the bar")
	trials.retry_button.pressed.emit()
	player.notify_enemy_killed()
	check(bar.visible and fill.is_visible_in_tree(), "death retry restores the bar and new shield")
	layout(2.0 / player.max_player_health, false, "first kill after death")
	player.gain_jade_shield(900.0)
	trials.elapsed = 59.98
	trials._process(0.05)
	check(trials.kind == "wooden" and trials._passed and paused, "wooden success unlocks Shuo")
	layout(0.0, false, "wooden victory")
	check(player.shield_level == 1, "trial victory retains equipment")
	trials.continue_button.pressed.emit()
	await process_frame
	await process_frame
	check(trials.kind=="shuo" and player.shield == 0.0 and player.shield_level == 1, "Shuo starts without horde shield")
	check(await preload("res://tools/demon_trial_fixture.gd").through_shuo(trials), "Shuo victory leads to the equipment split")
	check(preload("res://tools/demon_trial_fixture.gd").win(trials), "mirror duel ends with gear restored")
	check(player.shield_level == 1, "the borrowed gear has returned")
	trials.continue_button.pressed.emit()
	check(game.spawner._endless_trial and player.shield == 0.0, "free trial has no carried shield")
	player.notify_enemy_killed()
	check(player.shield == 2.0, "free trial still grants shield")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"")
	check(main.game.player.shield == 0 and main.game.player.shield_level == 0, "practice does not leak into normal runs")
	main.game.end_game()
	main.queue_free()
	for i in 3: await process_frame
	for message in failures: push_error(message)
	if failures.is_empty(): print("JADE SHIELD OK: %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
