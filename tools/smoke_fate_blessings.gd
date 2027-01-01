extends SceneTree
## Real selection buttons, difficulty-independent grants, encounter cleanup.
const RULE := preload("res://script/fate_symbols.gd")
var main: Node
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func frames(n := 3) -> void:
	for i in n: await process_frame

func home() -> void:
	await main._on_game_end_ui_main_menu_pressed()
	await frames()
	check(not main.game.reversal.busy() and main.game.reversal.blessing.rule == -1, "no blessing after home")

func open_stage(kind: int, stage: int) -> Node:
	var menu: Node = main.reversal_practice
	if menu.practice_rule != kind:
		menu.rewards[menu.QUICK_PICKS.find(kind)].pressed.emit()
	check(menu.practice_rule == kind and not menu.cards[stage-1].disabled, "reward enabled on stage %d" % stage)
	menu.cards[stage-1].pressed.emit()
	await frames()
	var game: Node = main.game
	var r: Node = game.reversal
	check(paused and r.reel._rule == kind and r.current_rule == kind, "forced reward matches")
	check(r.blessing.rule == -1 and not game.equipment_panel._orange_loan, "no reward before click")
	r.reel._process(3.0)
	return game

func confirm(r: Node) -> void:
	r.reel.confirm()
	r.reel._process(0.2)

func lucky(stage: int) -> void:
	var game := await open_stage(RULE.LUCK,stage)
	var sp: Node = game.spawner
	var r: Node = game.reversal
	var level: int = game.current_level
	var kills: int = sp.enemy_killed_num
	var hp: float = game.player.max_player_health
	game.level_manager.coin_number = 3
	confirm(r)
	check(paused and r.mode == r.Mode.LUCK and r.blessing._hud.visible, "pass celebration before drafts")
	check(game.current_level == level + 6 and game.level_manager.level == level + 6 and sp.current_level == level+6, "six real ranks")
	check(game.player.max_player_health == hp + 6*game.player.HEALTH_PER_LEVEL, "growth six times")
	check(sp._active_bosses.is_empty() and sp._rest_open and sp._bosses_cleared.has(stage), "no boss on pass")
	check(sp.enemy_killed_num == kills and not sp.clear_lucky_stage(), "no synthetic kill or duplicate")
	check(game._level_reward_queue.size() == 6 and game.level_manager.coin_number==3, "preserve XP, exactly six drafts")
	check(game.forge.wallet == 0 and not game.pause_menu.visible, "no gold minted")
	check((game._blessing_pending==stage) if stage>=3 else game._rest_pending, "stage-specific post boss flow")
	main.session_menu.open_menu()
	var left: float = r._beat
	r._process(4.0)
	check(r._beat == left and r.busy(), "menu suspends reward animation")
	main.session_menu.close_menu()
	await frames()
	r._process(1.5)
	await frames()
	check(not r.busy() and game._forge_due and game.forge._sealed_stage==stage, "single settlement")
	for i in 6:
		if not game.pause_menu.visible:
			check(false, "missing draft %d on stage %d" % [i,stage])
			break
		check(game._level_reward_queue.size()==5-i and paused, "correct remaining offers")
		var card: Node = game.pause_menu.h_box_container.get_child(0)
		card.selected.emit(card.upgrade_id)
		await frames()
	check(game.current_level == level + 6 and game.level_manager.coin_number == 3, "no extra guaranteed rank")
	check(game._level_reward_queue.is_empty() and not game.pause_menu.visible and is_instance_valid(game.forge_screen) and game.forge_screen.visible, "forge follows six drafts")
	await home()

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await frames()
	main._open_fate()
	var menu: Node = main.reversal_practice
	check(menu.practice_rule == -1 and menu.rewards.size()==7, "start random with five rewards and two risks")
	for size in [Vector2i(390,844),Vector2i(900,600),Vector2i(320,568),Vector2i(667,375)]:
		root.size = size
		await frames()
		for button in menu.rewards:
			check(menu.get_global_rect().encloses(button.get_global_rect()) and not button.get_global_rect().intersects(menu.cards[0].get_global_rect()),"reward fits")
			for other in menu.rewards:
				if other != button: check(not button.get_global_rect().intersects(other.get_global_rect()), "separate quick picks")
	for button in menu.rewards:
		button.pressed.emit()
		button.pressed.emit()
		check(menu.practice_rule == -1, "second tap returns to random")
	for stage in [1,5,6]: await lucky(stage)
	var game := await open_stage(RULE.ORANGE,5)
	var original: Array = game.forge.cards.duplicate(true)
	confirm(game.reversal)
	check(game.reversal.blessing.orange.active() and game.player.awakened.has("speed_up"), "actual orange proc")
	game.level_manager.grant_bonus_levels(1)
	check(not game.pause_menu.visible and game._level_reward_queue.size() == 1,"defer draft while orange")
	var actors: Array = game.spawner._active_bosses.duplicate()
	game.spawner._on_boss_defeated(actors[0])
	check(game.reversal.blessing.orange.active(),"first falcon keeps orange")
	game.spawner._on_boss_defeated(actors[1])
	check(not game.reversal.blessing.orange.active() and game.forge.cards==original,"exact inventory restored")
	check(not game.player.awakened.has("speed_up") and not game.reversal.blessing._hud.visible,"awakening and HUD cleared")
	await home()
	for kind in [RULE.SPEED,RULE.LAST_STAND,RULE.DRAGON,RULE.RAGNAROK,RULE.MUTUAL]:
		game = await open_stage(kind,1)
		confirm(game.reversal)
		var buff: Node = game.reversal.blessing
		check(buff.rule==kind and buff._hud.visible and not paused,"fight reward active")
		if kind==RULE.SPEED: check(is_equal_approx(buff.damage_scale(),1.6), "speed demo 60%")
		if kind==RULE.LAST_STAND: check(is_equal_approx(buff.damage_scale(),1.5), "half HP demo")
		if kind==RULE.DRAGON:
			for i in 100: buff.execution(Vector2(i,0))
			check(buff._marks.size()==buff.MAX_MARKS, "bounded execution effects")
		var before: Array = game.forge.cards.duplicate(true)
		if kind == RULE.RAGNAROK:
			buff._physics_process(3.0)
			check(game.forge.cards.size() == before.size() - 1 and buff.locks_loadout(), "practice sacrifices a real card")
			await frames(2)
		game.spawner.stop_run()
		check(game.forge.cards == before and not buff.locks_loadout(), "abandon restores each card")
		check(buff.rule == -1 and not buff._hud.visible and buff.damage_scale()==1.0,"stop clears modifiers")
		await home()
	# In a campaign, resolve a real randomly selected pass and leave the
	# subsequent guardian reward intact. No permanent materials are written.
	menu.exit_button.pressed.emit()
	await main._launch_run(&"", {"cards":["gun_up"]})
	game = main.game
	game.forge.training = true
	game.spawner.stage = 3
	var r: Node = game.reversal
	check(RULE.SPEED not in r.choices(3), "no dead speed reward")
	game._ensure_rest_hub()
	game._on_rest_reward("move_speed")
	check(RULE.SPEED in r.choices(3), "permanent rest upgrades count")
	var deck: Array = r.choices(3)
	var rng := RandomNumberGenerator.new()
	for n in 256:
		rng.seed = n
		if deck[rng.randi_range(0,deck.size()-1)] == RULE.LUCK:
			r.rng.seed = n
			break
	game.spawner.boss_show_up()
	r.reel._process(3.0)
	check(r.current_rule == RULE.LUCK and not r.practice,"campaign luck")
	confirm(r)
	await frames()
	r._process(1.5)
	for i in 6:
		if not game.pause_menu.visible: break
		var card: Node = game.pause_menu.h_box_container.get_child(0)
		card.selected.emit(card.upgrade_id)
		await frames()
	check(game._blessing_pending == 3 and game.forge_screen.visible,"guardian reward pending through forge")
	game.forge.training = false
	# Test the campaign path without touching a player's persistent profile.
	game._forge_due = false
	game.forge_screen.hide()
	game._show_next_reward()
	check(game.beast_powers._pending_reward >= 0 and game._blessing_pending < 0,"guardian reward delivered once")
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	await frames(12)
	if failures.is_empty(): print("FATE BLESSINGS OK: ",checks," checks")
	else: push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
