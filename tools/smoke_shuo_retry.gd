extends SceneTree
## Campaign and standalone duels share the boss but lead to different trials.
var main: Node
var errors: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: errors.append(label)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for campaign in [true, false]:
		for win in [true, false]:
			await _duel(campaign, win)
			await main._on_game_end_ui_main_menu_pressed()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for failure in errors: push_error(failure)
	print("SHUO RETRY OK " if errors.is_empty() else "SHUO RETRY FAIL ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)

func _duel(campaign: bool, win: bool) -> void:
	root.get_node("SettingsStore").set_language("zh_CN" if win else "en")
	if campaign:
		await main._launch_run(&"", {"cards":["draw_slash","draw_slash","gun_up","critical_glasses"]})
	else:
		await main._launch_run(&"trial_shuo")
	var g: Node = main.game
	var t: Node = g.trials
	var p: Node = g.player
	var powers: Node = g.beast_powers
	var results := []
	g.game_over.connect(func(stats: Dictionary): results.append(stats))
	t.set_process(false)
	var stats_script = load("res://shuo/duel_stats.gd")
	var baseline = stats_script.new()
	if campaign:
		g.spawner.stage = 6
		g.current_level = 27
		g.level_manager.level = 27
		p.apply_level_growth(27)
		baseline.configure(g)
		p.apply_rest_max_hp(300.0)
		p.apply_rest_defense(0.30)
		for i in 4: powers.unlock(i)
		for i in 8:
			g._on_upgrade_selected("gun_up")
			g._on_upgrade_selected("drone_up")
			g._on_upgrade_selected("draw_slash")
		t.begin("wooden")
		t.start_button.pressed.emit()
		t._process(60.0)
		t.continue_button.pressed.emit()
		for i in 3: await process_frame
		check(t.results.wooden.passed and g.diagnostic_mode=="normal" and not g.forge.training,"wooden victory carries the campaign loadout")
	else:
		check(t.results.is_empty(), "practice starts with no campaign results")
	var level: int = g.current_level
	var gun_rank: int = g.equipment_panel.get_level("gun_up")
	var cards: Array = g.forge.cards.duplicate(true)
	var materials: int = g.forge.materials
	var recorded: Dictionary = t.results.duplicate(true)
	check(t.kind=="shuo" and t.flow==t.TrialFlow.INTRO and paused, "Shuo waits for confirmation")
	powers.cooldowns[0] = 15.0
	t.start_button.pressed.emit()
	check(powers.cooldowns[0]==15.0,"first entry carries prior cooldown")
	var hp: float = t.enemy.health_max_value
	var killed: int = g.spawner.enemy_killed_num
	var stats = stats_script.new()
	stats.configure(g)
	check(is_equal_approx(hp,stats.health*g.run_difficulty.health_scale) and is_equal_approx(t.enemy.duel.force,stats.force), "one difficulty multiplier and full duel scaling")
	if campaign:
		check(stats.health>baseline.health and t.enemy.duel.guard>0 and stats.force>baseline.force,"late gear raises HP and guard, permanent defense and life raise attack")
		check(t.enemy.BREAK_HITS==24 and t.demon_loadout.stolen.is_empty(),"full duel before any gear is stolen")
	for attempt in 2:
		var boss: Node = t.enemy
		boss.set_physics_process(false)
		boss.boss_current_health = hp * 0.25
		boss.phase = 1
		boss.breaks = 2
		t.elapsed = 42.5
		check(powers.cast(3) and powers.barrier_left>0, "earned guardian usable")
		p.receive_attack(1000000.0,boss)
		await preload("res://tools/smoke_trials.gd").wait_for_fall(t)
		check(paused and t.flow==t.TrialFlow.RESULT and t.enemy==null and not g._death_presented, "lethal damage pauses the run")
		check(not t.results.has("shuo") and results.is_empty() and not g.spawner._endless_trial, "no premature run result or advance")
		check(t._body.text.contains("25%") and t._body.text.contains("42.5"), "last attempt details survive arena cleanup")
		check(t.retry_button.has_focus() and t.retry_button.text==("继续挑战朔" if win else "Challenge Shuo Again"), "rematch is the primary localized choice")
		root.size = Vector2i(390,844) if attempt==0 else Vector2i(844,390)
		for i in 5: await process_frame
		check(t.lantern_button==null and (t.settle_button==null)==campaign, "only standalone duels may settle before the mirror")
		var controls := [t._panel,t.retry_button,t.continue_button]
		if not campaign: controls.append(t.settle_button)
		for control in controls:
			check(root.get_visible_rect().grow(2).encloses(control.get_global_rect()), "visible action "+str(root.size))
		if not win and attempt==1:
			t.continue_button.pressed.emit()
			if campaign:
				await process_frame
				await process_frame
				check(t.kind=="demon" and not t.results.shuo.passed and not g.spawner._endless_trial and t.results.wooden.passed, "skipping Shuo opens the mirror and preserves the loss")
				t.start_attempt()
				t.fail("test")
				check(t.settle_button!=null and t.continue_button!=null and t.lantern_button==null, "losing the mirror offers the existing escape routes")
				t.continue_button.pressed.emit()
				check(g.spawner._endless_trial and not t.results.demon.passed and g.forge.cards==cards,"free trials restore all equipment after both losses")
			else:
				check(g.spawner._endless_trial and not t.results.shuo.passed and p.player_health>0, "standalone skip to free trials still available")
			return
		t.retry_button.pressed.emit()
		t.retry_button.pressed.emit()
		check(t.active_fight() and not paused and t.elapsed==0 and get_nodes_in_group("trial_enemy").size()==1, "double tap creates a single duel")
		check(t.enemy!=boss and t.enemy.phase==0 and t.enemy.boss_current_health==hp and t.enemy.breaks==0 and t.enemy.duel.pressure==0, "Shuo resets completely")
		check(p.player_health==p.max_player_health and p.can_dash and not p.movement_locked and p.electric_stun_left==0, "healthy mobile player")
		check(powers.unlocked.size()==4 and powers.cooldowns.max()==0.0 and powers.barrier_left==0 and p.beast_damage_scale==1.0 and powers._canvas.visible, "guardian reset without leftover mitigation")
		check(g.current_level==level and g.equipment_panel.get_level("gun_up")==gun_rank and g.forge.cards==cards and g.forge.materials==materials and t.results==recorded and t.demon_loadout.stolen.is_empty() and g.spawner.enemy_killed_num==killed, "same build and progress, no extra rewards")
	var final_boss: Node = t.enemy
	final_boss.set_physics_process(false)
	final_boss.boss_current_health = 1
	final_boss.apply_hit({"damage":1000.0})
	for frame in 44: final_boss._physics_process(1.0/60.0)
	check(t._passed and t.retry_button==null and g.spawner.enemy_killed_num==killed+1, "actual win awards one kill")
	if campaign:
		check(t.settle_button==null and t.lantern_button==null and t.continue_button.text=="进入心魔" and t._body.text.contains("下一战，直面心魔"),"Shuo hands off to the mirror")
		t.continue_button.pressed.emit()
		await process_frame
		await process_frame
		check(t.kind=="demon" and t.results.shuo.passed and t.demon_loadout.stolen.size()==ceili(cards.size()/2.0), "one post-duel split from the complete run")
		check(preload("res://tools/demon_trial_fixture.gd").win(t), "win after campaign rematches")
		check(g.forge.cards==cards and g.spawner.enemy_killed_num==killed+2, "one kill per victory and all cards restored")
	t.settle_button.pressed.emit()
	check(results.size()==1 and results[0].trials.shuo.passed and results[0].trials.has("wooden")==campaign and results[0].trials.has("demon")==campaign, "one final settlement after retry")
