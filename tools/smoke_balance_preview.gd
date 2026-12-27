extends SceneTree
## Pass -- --zh --practice-shuo-{sword,drone,gun,mid,mixed}, one preset per run.
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(value: bool, msg: String) -> void:
	checks += 1
	if not value: failures.append(msg)

func _run() -> void:
	if "--zh" in OS.get_cmdline_user_args(): root.get_node("SettingsStore").set_language("zh_CN")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 6: await process_frame
	var g: Node = main.game
	var p: Node = g.player
	var t: Node = g.trials
	var mode := StringName("balance_" + OS.get_cmdline_user_args()[-1].trim_prefix("--practice-shuo-"))
	check(t.kind == "shuo" and t.enemy == null and paused, "trial intro")
	check(g.diagnostic_mode == str(mode) and g.forge.training and g.forge.enabled, "training forge")
	check(g.current_level == 20 and p.player_health == 1000, "natural health")
	for id in g.BALANCE_BUILDS[mode]:
		check(g.equipment_panel.get_level(id) == g.BALANCE_BUILDS[mode][id], id)
	t.start_button.pressed.emit()
	var b: Node = t.enemy
	check(not paused and p.hurt_lock <= 0 and not p.movement_locked, "ready for combat")
	b.set_physics_process(false)
	p.set_physics_process(false)
	p.receive_attack(984.0,b)
	check(p.player_health == 16.0, "unprotected first cut")
	p.full_heal()
	p.reset_critical_glasses()
	p.global_position = b.board.to_world(b.feet - Vector2(40,0))
	check(b.duel.guard>0 and b.health_max_value>5800.0, "forged offensive gear scales the encounter")
	var hp: float = b.boss_current_health
	b.apply_hit({"damage":100.0,"effect":"drone_laser","first_laser_tick":true})
	b.apply_hit({"damage":100.0,"effect":"drone_laser","first_laser_tick":false})
	check(b.streak == 1 and is_equal_approx(b.duel.pressure,34.0) and hp-b.boss_current_health>0 and hp-b.boss_current_health<34.0*1.65, "one beam, two ranged ticks")
	b.apply_hit({"damage":1.0,"source":g.draw_slash})
	check(b.streak == 4, "slash adds three")
	p.global_position = b.board.to_world(b.feet - Vector2(126,0))
	var before_mark: float = b.duel.pressure
	b.apply_hit({"source":g.ghost_dash,"from_status":true,"damage":100.0})
	check(b.streak == 4 and is_equal_approx(b.duel.pressure-before_mark,72.0), "delayed melee")
	b.streak = 23
	b.apply_hit({"damage":1.0,"source":g.draw_slash})
	for i in 12: b._physics_process(1.0/60.0)
	check(b.exposed() and b.ranged_bonus_available(), "weak phase")
	hp = b.boss_current_health
	b.ranged_bonus_used = b.health_max_value*b.RANGED_BONUS_SHARE-5.0
	var before_bonus: float = b.ranged_bonus_used
	var previous: float = b.duel.pressure
	b.apply_hit({"damage":2000.0,"effect":"gun"})
	check(is_equal_approx(b.duel.pressure-previous,1440.0) and not b.ranged_bonus_available(), "full crossing shot")
	check(is_equal_approx(b.ranged_bonus_used-before_bonus,(hp-b.boss_current_health)*0.55/0.72), "only actual extra damage counts")
	b.apply_hit({"damage":100.0,"effect":"gun"})
	check(is_equal_approx(b.duel.pressure-previous,1457.0), "ranged base after threshold")
	b.apply_hit({"source":g.ghost_dash,"from_status":true,"damage":100.0})
	check(is_equal_approx(b.duel.pressure-previous,1707.0), "melee unaffected by threshold")
	await main._on_game_end_ui_main_menu_pressed()
	for i in 4: await process_frame
	await main._launch_run(&"",{"cards":["gun_up"]})
	g = main.game
	check(not g.forge.training and g.forge.enabled and g.equipment_panel.get_level("critical_glasses") == 0, "fresh run")
	g.spawner.stage = 1
	g.player.max_player_health = 700
	g._open_rest_hub()
	var preview := str(TranslationServer.translate("当前满血 · 朔二阶段不死斩首刀后剩 %d"))
	check(g.rest_hub._duel_preview("defense")==preview % 582 and g.rest_hub._duel_preview("max_hp")==preview % 682, "scaled first cut after projected reward")
	print("BALANCE ",mode," checks=",checks," failures=",failures)
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
