extends SceneTree
## Exercise the real knight warning, progression, reward and rest paths in normal runs.
var errors: Array[String] = []
var checks := 0
var main: Node

func _init() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: errors.append(message)

func settle(frames := 4) -> void:
	for i in frames: await process_frame

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await settle()
	for difficulty in 3:
		await _campaign(difficulty)
		await main._on_game_end_ui_main_menu_pressed()
		await settle()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	await settle(8)
	for entry in errors: push_error(entry)
	print("STAGE TWO OK " if errors.is_empty() else "STAGE TWO FAIL ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)

func _campaign(difficulty: int) -> void:
	var settings := root.get_node("SettingsStore")
	settings.set_difficulty(difficulty)
	settings.set_language("en" if difficulty == 0 else "zh_CN")
	await main._launch_run(&"",{"cards":["gun_up","draw_slash","drone_up","shield_up"]})
	var g: Node = main.game
	var s: Node = g.spawner
	var t: Node = g.trials
	var p: Node = g.player
	var results := []
	g.game_over.connect(func(stats): results.append(stats))
	s._rest_open = true
	g._open_rest_hub()
	var hub: Node = g.rest_hub
	check(hub._subtitle.text!=hub._duel_preview(""),"first rest does not preview a finale duel")
	hub._buttons[0].pressed.emit()
	hub.next_button.pressed.emit()
	await create_timer(1.25).timeout
	check(s.stage==2 and s.stage_boss_countdown>41 and not paused,"enter stage two with original countdown")
	s.set_process(false)
	s.timer.stop()
	s.get_node("Elite").stop()
	g.weather.set_hazard(g.weather.Hazard.SPIKES)
	# Choose an AI knight without drafting a temporary single card.
	var rng := RandomNumberGenerator.new()
	var deck: Array = g.reversal.choices(2)
	for seed_value in 128:
		rng.seed = seed_value
		if deck[rng.randi_range(0, deck.size() - 1)] == g.reversal.RULE.TIME:
			g.reversal.rng.seed = seed_value
			break
	s._process(s.stage_boss_countdown+0.01)
	check(s._boss_fight_active and s._active_bosses.is_empty(),"warning before spawn")
	var wheel: Node = g.reversal.reel
	wheel._process(3.0)
	s.spawn_boss()
	check(wheel._waiting and s._active_bosses.is_empty() and paused, "rule card holds knight spawn")
	wheel.confirm()
	wheel._process(0.2)
	s.spawn_boss()
	check(s._active_bosses.size()==1,"warning and a duplicate spawn produce only one boss")
	if s._active_bosses.is_empty(): return
	var b: Node = s._active_bosses[0]
	check(b.reversal == null and not g.reversal.busy(), "time rule preserves the AI knight")
	check(b.fight_stage==2 and b.get_script()==load("res://script/knight_boss.gd"),"normal run spawns Iron Knight")
	check(b.is_in_group("EnemyGroup") and not b.is_in_group("trial_enemy"),"stage guardian, not a trial")
	check(not t.blocks_rewards() and t.enemy==null and t.results.is_empty(),"no finale trial opened")
	check(g.weather.hazard_enabled(g.weather.hazard_kind),"the stage hazard remains active")
	check(b.health_bar.is_visible_in_tree() and b.sprite_2d.is_visible_in_tree(),"knight body and health are visible")
	check(s.timer.is_stopped() and s.get_node("Elite").is_stopped(),"new spawns suspended")
	var hp: float = b.MAX_HEALTH * [0.5,1.0,1.5][difficulty]
	b.apply_difficulty_health(1.5)
	check(b.health_max_value==hp and b.health_bar.max_value==hp,"difficulty applied once")
	g._spawn_xp_coin_now(p.global_position+Vector2(1000,0),1)
	var kills: int = s.enemy_killed_num
	var wallet: int = g.forge.wallet
	b.apply_hit({"damage":10000000.0})
	check(b.is_dying and not s._bosses_cleared.has(2),"knight falls before progression resumes")
	await create_timer(1.1,true,false,true).timeout
	s._on_boss_defeated()
	check(s._active_bosses.is_empty() and s._bosses_cleared.has(2) and s.enemy_killed_num==kills+1,"one kill and cleanup")
	check(t.results.is_empty() and not t.blocks_rewards(),"no trial result recorded for the knight")
	await settle(30)
	check(g.pause_menu.visible and g.forge.wallet>wallet,"drops swept before real draft")
	if not g.pause_menu.visible: return
	var card: Node = g.pause_menu.h_box_container.get_child(0)
	card.selected.emit(card.upgrade_id)
	await settle()
	check(g.forge_screen.visible and g.forge._sealed_stage==2,"one stage-two forge")
	g.forge_screen.quit_button.pressed.emit()
	await settle()
	check(hub.visible and paused and not s._endless_trial and results.is_empty(),"stage two rest, no end credits")
	hub._buttons[0].pressed.emit()
	hub.next_button.pressed.emit()
	await create_timer(1.25).timeout
	check(not paused and s.stage==3 and s._active_bosses.is_empty() and not t.blocks_rewards() and g.weather.hazard_enabled(g.weather.hazard_kind),"stage three resumes hazards")
