extends SceneTree
## Play through the actual menu, split, defeat, different draws and settlement.
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5: await process_frame
	root.get_node("SettingsStore").set_language("zh_CN")
	if not OS.get_cmdline_user_args().has("--practice-demon"):
		main.menu_page.demon_button.pressed.emit()
	for i in 5: await process_frame
	var game: Node = main.game
	var trial: Node = game.trials
	check(game.forge.training and game.current_level == 27 and trial.kind=="demon" and paused,"27-level isolated shortcut")
	var num: int = game.forge.cards.size() + trial.demon_loadout.stolen.size()
	check(num>=5 and trial.demon_loadout.stolen.size()==ceili(num/2.0),"short route draws from a full random set")
	var cutscene: Node = trial.demon_prologue
	cutscene._process(4.5)
	check(cutscene._taunt.text=="拿走一半我们也不是五五开" and cutscene._taunt.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER, "single centered opening taunt")
	check(cutscene._done and cutscene.action_button.text=="开战" and paused, "automatic opening stops at fight confirmation")
	check(cutscene._slots.size()==trial.demon_loadout.stolen.size(),"visible list corresponds to the real draw")
	var inventory: RefCounted = game.forge
	var split: RefCounted = trial.demon_loadout
	await main._on_game_end_ui_main_menu_pressed()
	check(inventory.cards.size()==num and split.stolen.is_empty() and main.menu_page.visible and paused,"leaving the opening restores the full inventory")

	main.hero_index=3
	await main._launch_run(&"",{"cards":["speed_up","gun_up","gun_up","shield_up","ghost_dash"]})
	game=main.game
	trial=game.trials
	var gear: Array = game.forge.cards.duplicate(true)
	var materials: int = game.forge.materials
	var original_speed: float = game.player.SPEED
	check(gear.size()==5 and not game.forge.training,"normal hero and odd loadout")
	trial.begin("wooden")
	trial.start_attempt()
	trial.fail("test")
	check(trial.continue_button.text == "放弃本次试炼 · 进入月桥决斗", "wooden skip still reaches Shuo")
	trial.continue_button.pressed.emit()
	await process_frame
	await process_frame
	check(trial.kind=="shuo" and trial.flow==trial.TrialFlow.INTRO and game.forge.cards==gear,"Shuo intro retains every card")
	trial.start_button.pressed.emit()
	game.player.receive_attack(1000000.0)
	await preload("res://tools/smoke_trials.gd").wait_for_fall(trial)
	check(trial.retry_button.has_focus() and trial.settle_button==null and trial.continue_button.text=="放弃本次试炼 · 进入心魔", "Shuo loss offers retry or advance to the mirror")
	check(trial.demon_loadout.stolen.is_empty() and game.forge.cards==gear,"no early split before leaving Moonbridge")
	trial.continue_button.pressed.emit()
	await process_frame
	await process_frame
	var previous := []
	for attempt in 4:
		check(trial.kind=="demon" and trial.flow==trial.TrialFlow.INTRO and paused,"one paused prologue per draw")
		var stolen: Array = trial.demon_loadout.stolen.duplicate(true)
		var ids := []
		for card in stolen:
			ids.append(card.id)
			check(game.equipment_panel.get_level(card.id)==0,"borrowed rank is no longer active")
			check(gear.any(func(c):return c.id==card.id and c.level==card.level),"exact rank transferred")
		ids.sort()
		check(ids!=previous and ids.size()==3 and game.forge.cards.size()==2,"redraw from the original five")
		previous=ids
		check(trial.enemy==null and not game.player.movement_locked,"no live boss or movement lock during the opening")
		cutscene=trial.demon_prologue
		cutscene.action_button.pressed.emit()
		check(paused and cutscene._done and trial.demon_loadout.stolen==stolen,"skip reveals the same draw")
		cutscene.action_button.pressed.emit()
		cutscene.action_button.pressed.emit()
		var boss: Node = trial.enemy
		check(trial.active_fight() and not paused and get_nodes_in_group("trial_enemy").size()==1,"double press creates only one boss")
		check(boss.mirror.sprite_frames == preload("res://script/hero_roster.gd").FRAMES[3],"campaign mirrors chosen hero")
		check(game.player.player_health==game.player.max_player_health and game.player.can_dash,"rematch resets damage and dash")
		for index in stolen.size():
			check(boss.arsenal.equipment_panel.get_level(stolen[index].id)==stolen[index].level,"boss uses each borrowed card and its rank")
		# Let the scene run, including deferred collision and sprite updates.
		for frame in 5: await physics_frame
		var old_token: int = trial._token
		if attempt < 3:
			game.player.receive_attack(10000000.0)
			check(not paused and not trial._modal.visible and trial.demon_loadout.stolen==stolen and not boss.vulnerable(), "fall closes attacks before returning borrowed gear")
			await preload("res://tools/smoke_trials.gd").wait_for_fall(trial)
			check(trial.retry_button.text=="再战心魔" and trial._body.text.contains("这次，我先看清你"),"death gives dialogue and retry")
		else:
			boss.apply_hit({"damage":10000000.0,"damage_is_final":true})
			for frame in 75:
				if trial.flow==trial.TrialFlow.RESULT: break
				await physics_frame
			check(trial._passed and trial._body.text=="你赢了，不吃电脑屏幕了这次\n\n装备已归还。","defeat animation reaches victory dialogue")
		check(trial.flow==trial.TrialFlow.RESULT and paused and trial.enemy==null and get_nodes_in_group("trial_enemy").is_empty(),"finish clears combat and pauses")
		check(game.forge.cards==gear and game.forge.materials==materials and is_equal_approx(game.player.SPEED,original_speed),"gear, order, wallet and stats restored")
		check(not trial.results.has("demon") and trial.demon_loadout.stolen.is_empty(),"retry never records a final result")
		for card in gear: check(game.equipment_panel.get_level(card.id)==card.level,"complete restored ranks")
		if attempt < 3:
			var retry: Button = trial.retry_button
			retry.pressed.emit()
			var opening: Node = trial.demon_prologue
			retry.pressed.emit()
			trial._on_enemy_defeated(old_token)
			check(trial.demon_prologue==opening and trial.flow==trial.TrialFlow.INTRO,"stale signals do not change the draw")
			await process_frame
	trial.continue_button.pressed.emit()
	check(trial.results.demon.passed and not trial.results.wooden.passed and not trial.results.shuo.passed and game.spawner._endless_trial and not paused,"free play records exactly the completed attempts")
	check(game.forge.cards==gear and game.forge.materials==materials,"free play uses the original build")
	game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 3: await process_frame
	for problem in failures: push_error(problem)
	if failures.is_empty(): print("INNER DEMON OK: %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
