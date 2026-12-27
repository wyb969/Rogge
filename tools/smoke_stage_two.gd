extends SceneTree
## Exercise the real warning, rematch, reward and rest paths in normal runs.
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
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for entry in errors: push_error(entry)
	print("STAGE TWO ",checks," checks, failures=",errors.size())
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
	check(hub._subtitle.text==hub._duel_preview(""),"preview at first rest")
	hub._buttons[0].pressed.emit()
	hub.next_button.pressed.emit()
	await create_timer(1.25).timeout
	check(s.stage==2 and s.stage_boss_countdown>41 and not paused,"enter stage two with original countdown")
	s.set_process(false)
	s.timer.stop()
	s.get_node("Elite").stop()
	g.weather.set_hazard(g.weather.Hazard.ELECTRIC)
	s._process(s.stage_boss_countdown+0.01)
	check(s._boss_fight_active and s._active_bosses.is_empty(),"warning before spawn")
	await create_timer(2.35).timeout
	s.spawn_boss()
	var b: Node = s.stage_duelist
	check(is_instance_valid(b) and s._active_bosses==[b],"exactly one duelist")
	if not is_instance_valid(b): return
	check(b.fight_stage==2 and b.get_script()==load("res://shuo/encounter.gd") and not b.is_in_group("trial_enemy"),"stage actor, no trial")
	check(not t.blocks_rewards() and t.enemy==null and not g.weather.hazard_enabled(g.weather.hazard_kind),"stage progression stays live without conflicting lightning")
	check(b.board.attached and not g.weather._caption.visible and b.health_bar.is_visible_in_tree(),"duel HUD replaces weather caption")
	var hp: float = b.duel.health * [0.5,1.0,1.5][difficulty]
	b.apply_difficulty_health(1.5)
	check(b.health_max_value==hp and b.health_bar.max_value==hp,"difficulty applied once")
	b.set_physics_process(false)
	b.streak = 0
	b.rig.begin(b.rig.IDLE)
	b.rest = 0
	b.feet = Vector2(400,0)
	b._layout_pose()
	b.set_poison_exposure(true,0.75,Color.WHITE)
	var previous: Vector2 = b.feet
	b._physics_process(1.0/60.0)
	check(is_equal_approx(previous.distance_to(b.feet),0.75*b._chase_step(400)),"poison slows pursuit before lock")
	b.set_poison_exposure(false,1.0,Color.WHITE)
	b._cast(b.rig.MOVE_SCAR)
	b.rig.frame = b.rig.clip.locks[0]
	check(b.rig.warned_group()==0,"cut initially locked")
	b.apply_electric_stun(0.1)
	check(b.rig.ability==b.rig.IDLE and b.rig.warned_group()<0,"control clears locked warning")
	b._physics_process(0.1)
	b.apply_terrain_impulse(Vector2(200,0))
	b._physics_process(0.1)
	b._process(0.1)
	check(b.rig.lift>0 and b.board.to_world(b.feet).is_equal_approx(b.global_position),"displacement reconciles feet")
	b.clear_terrain_impulse()
	b._process(0.1)
	check(b.rig.lift==0,"interrupted launch lands")
	for i in 4: b.apply_hit({"damage":1.0,"source":g.draw_slash})
	check(b.break_hits==12 and b.breaks==1,"four draw slashes break posture")
	for i in 12: b._physics_process(1.0/60.0)
	check(b.exposed(),"vulnerability after buckle")
	g._spawn_xp_coin_now(p.global_position+Vector2(1000,0),1)
	var cards: Array = g.forge.cards.duplicate(true)
	var kills: int = s.enemy_killed_num
	var wallet: int = g.forge.wallet
	for attempt in 2:
		b.boss_current_health = hp*0.25
		b.phase = 1
		b.board.clock = 2550
		p.hurt_lock = 0
		p.receive_attack(1000000.0,b)
		check(paused and t.flow==t.TrialFlow.STAGE_REMATCH and not g._death_presented,"stage defeat offers retry")
		check(t.retry_button.has_focus() and t.continue_button==null and t._body.text.contains("25%") and t._body.text.contains("42.5"),"no skip or free trial")
		check(s.stage_duelist==null and s._active_bosses.is_empty() and not b.board.attached,"failure closes the old HUD")
		check(t.results.is_empty() and results.is_empty() and not s._bosses_cleared.has(2),"failure gives no progression")
		root.size = Vector2i(390,844) if attempt==0 else Vector2i(844,390)
		await settle()
		for control in [t._panel,t.retry_button,t.settle_button]:
			check(root.get_visible_rect().grow(2).encloses(control.get_global_rect()),"rematch fits viewport")
		if difficulty==0 and attempt==1:
			t.settle_button.pressed.emit()
			check(results.size()==1 and not results[0].victory and results[0].stage==2,"ending a failed attempt is a loss")
			return
		t.retry_button.pressed.emit()
		t.retry_button.pressed.emit()
		b = s.stage_duelist
		check(not paused and p.can_dash and p.player_health==p.max_player_health and not p.movement_locked,"full health and dash")
		check(s._active_bosses==[b] and b.phase==0 and b.breaks==0 and b.boss_current_health==hp and b.duel.pressure==0,"one new boss with fresh guard")
		check(g.forge.cards==cards and g.forge.wallet==wallet and s.enemy_killed_num==kills and get_nodes_in_group("xp_coin").size()==1,"unclaimed drops and inventory survive")
		b.set_physics_process(false)
	b.apply_hit({"damage":10000000.0})
	for frame in 44: b._physics_process(1.0/60.0)
	s._on_boss_defeated(b)
	check(s.stage_duelist==null and s._bosses_cleared.has(2) and s.enemy_killed_num==kills+1,"one kill and cleanup")
	check(g.weather._caption.visible and not b.board.attached and not b.is_in_group("EnemyGroup"),"world HUD restored")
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
	check(not paused and s.stage==3 and s.stage_duelist==null and not t.blocks_rewards() and g.weather.hazard_enabled(g.weather.hazard_kind),"stage three resumes hazards")
