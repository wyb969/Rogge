extends SceneTree
## Exercise whole-card loans, real controls and the shared twin-boss clock.
const RULE := preload("res://script/fate_symbols.gd")
var main: Node
var game: Node
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _add(id: String, rank := 1) -> void:
	for i in rank: game._on_upgrade_selected(id)

func _inventory() -> void:
	var event := load("res://script/fate_ragnarok.gd").new() as RefCounted
	var forge: RefCounted = game.forge
	var gear: Node = game.equipment_panel
	var p: Node = game.player
	_add("speed_up", 2)
	_add("regen_up", 2)
	check(not event.eligible(game), "no attack, no roll")
	_add("gun_up", 2)
	check(event.eligible(game), "one weapon and multiple passives")
	var original: Array = forge.cards.duplicate(true)
	var speed: float = p.SPEED
	event.begin(game)
	event.tick(game, 2.999)
	event.begin(game)
	check(forge.cards == original and event.damage_scale() == 1.0, "no early loss or restarted clock")
	event.tick(game, 0.001)
	check(forge.cards.size() == original.size()-1 and gear.get_level(event.last_card) == 0, "one whole card at three seconds")
	check(is_equal_approx(event.damage_scale(), 1 + event.last_rank * 0.1), "actual sacrificed rank")
	event.tick(game, 3.0)
	check(forge.cards.size() == 1 and gear._slots.keys() == ["gun_up"] and game.gun_weapon.level == 2, "last weapon still usable")
	check(p.regen_level == 0 and is_equal_approx(p.SPEED, speed-5*p.SPEED_CARD_BONUS), "real passive effects gone")
	check(is_equal_approx(event.damage_scale(), 1.5), "add ranks, not quality or forge power")
	event.tick(game, 90.0)
	check(event.seconds_left() == 0 and event.damage_scale() == 1.5 and forge.cards.size() == 1, "clock stops at one")
	p.player_health = 27
	event.restore(game)
	event.restore(game)
	check(not event.active() and event.damage_scale() == 1.0 and forge.cards == original, "idempotent restore")
	check(p.player_health == 27 and p.SPEED == speed and p.regen_level == 2, "restore stats, not lost HP")

	# Include combos and a permanent awakening. Restore while the fight is
	# partially stripped as well as after a long, multi-interval frame.
	for id in ["drone_up", "bomb", "pickup_up", "summon_halo", "summon_lance", "summon_bastion"]:
		_add(id)
	_add("critical_glasses", 9)
	original = forge.cards.duplicate(true)
	var slots: Array = gear.slot_list.get_children()
	var progression := [forge._next_uid, forge.wallet, game.spawner._offense_cards, p.pickup_range]
	for dt in [0.0, 6.25, 120.0]:
		p.awakened_crits = 4
		game._growth_xp_tenths = 7
		event.begin(game)
		event.tick(game, dt)
		if dt == 6.25:
			check(forge.cards.size() == original.size()-2 and is_equal_approx(event.seconds_left(), 2.75), "clock keeps overshoot")
		if dt == 120:
			check(not game.arsenal_combo.unlocked and not game.growth_combo_active and not game.summons.rank, "sets broken")
			check(not p.awakened.has("critical_glasses") and p.critical_glasses_level == 0, "awakening gone")
			check(forge.cards.size() == 1 and forge.STARTER.has_auto_attack(forge.cards[0].id), "reserve autonomous weapon")
		event.restore(game)
		check(forge.cards == original and gear.slot_list.get_children() == slots, "UID, tier, order, HUD nodes")
		check(game.arsenal_combo.unlocked and game.growth_combo_active and game.summons.rank == 1, "sets restored")
		check(p.awakened_crits == 4 and game._growth_xp_tenths == 7, "partial progress restored")
		check(progression == [forge._next_uid, forge.wallet, game.spawner._offense_cards, p.pickup_range], "no economic or stat drift")

	# Use a known legal order to remove Atlas during boarding, then drones
	# during the Arsenal shield. Other controllers must keep running.
	paused = false
	var squad: Node = game.summons
	var drones: Node = game.drone_controller
	squad.request_board()
	squad._physics_process(0.01)
	game.arsenal_combo._physics_process(3.01)
	check(squad.piloting and p.atlas == squad and p.arsenal_shield_active, "boarded and shielded")
	event.begin(game)
	event._order.assign(["drone_up", "summon_lance"])
	event.tick(game, 3)
	check(not squad.rank and not squad.piloting and p.atlas == null and not squad._hud.visible, "forced disembark")
	check(squad.bots[1].hp == 0 and squad.bots[0].hp > 0 and p.arsenal_shield_active, "only lost summon retires")
	var old_wave: Array = drones.active_drones.duplicate()
	event.tick(game, 3)
	check(not old_wave.is_empty() and old_wave.all(func(d): return d.is_queued_for_deletion()), "drones retire")
	check(not drones.level and not p.arsenal_shield_active, "drone and set bonus gone")
	event.restore(game)
	check(drones.level == 1 and drones.active_drones.size() == 1 and squad.rank == 1, "restored controllers")
	check(not p.arsenal_shield_active and not squad.piloting, "no free shield or forced boarding")

func _fight() -> void:
	await main._launch_run(&"", {"cards":["regen_up", "regen_up", "regen_up", "gun_up"]})
	game = main.game
	var sp: Node = game.spawner
	var r: Node = game.reversal
	var b: Node = r.blessing
	var original: Array = game.forge.cards.duplicate(true)
	sp.stage = 5
	r.practice = true
	r.practice_rule = RULE.RAGNAROK
	sp.boss_show_up()
	check(paused and r.current_rule == RULE.RAGNAROK and not b.ragnarok.active(), "wheel before battle")
	r.reel._process(3.0)
	r.reel.confirm()
	r.reel._process(0.2)
	check(not paused and b.ragnarok.active() and b._hud.visible and sp._active_bosses.size() == 2, "one event for twin falcons")
	# A hit can start a freeze after the current combat delta was issued.
	var prior_scale := Engine.time_scale
	Engine.time_scale = 0.05
	b._physics_process(0.2)
	Engine.time_scale = prior_scale
	check(is_equal_approx(b.ragnarok.seconds_left(), 2.8) and game.forge.cards == original, "mid-tick hitstop cannot accelerate sacrifices")
	b._physics_process(2.3)
	paused = true
	b._physics_process(5)
	check(game.forge.cards == original and is_equal_approx(b.ragnarok.seconds_left(), 0.5), "pause freezes clock")
	paused = false
	var wings: Array = sp._active_bosses.duplicate()
	sp._on_boss_defeated(wings[0])
	b._physics_process(0.5)
	check(game.forge.cards.size() == 2 and b._amount == b.ragnarok.last_rank * 10, "first falcon does not reset progress")
	game.level_manager.grant_bonus_levels(1)
	game._show_next_reward()
	check(game._level_reward_queue.size() == 1 and not game.pause_menu.visible, "new draft held until restoration")
	b._physics_process(3.0)
	check(b._amount == 40 and b._tenth == 0 and game.forge.cards.size() == 1, "HUD and remaining weapon")
	var mob: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	sp.prepare_mob(mob, load("res://resource/Enemy_1.tres"))
	game.add_child(mob)
	mob.health = 1000
	mob.defense = 0.25
	mob.apply_hit({"damage":40.0, "can_crit":false, "hitstop":false})
	check(is_equal_approx(mob.health, 958), "one additive multiplier on mitigated damage")
	mob.apply_burn({"burn_stacks":1, "burn_dps":20.0})
	mob.apply_hit({"damage":mob.get_status_echo_damage(0.0), "damage_is_final":true, "effect":"fan_status_bonus", "from_status":true})
	check(is_equal_approx(mob.health, 958-9*0.75*1.4), "echo counted once")
	sp._on_boss_defeated(wings[1])
	check(not b.ragnarok.active() and not b._hud.visible and b.damage_scale() == 1.0 and game.forge.cards == original, "duel ends with exact inventory")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	main.hero_index = 1
	await main._launch_run(&"", {"cards":[]})
	paused = true
	game = main.game
	_inventory()
	main.show_main_menu()
	await _fight()
	for i in 6: await process_frame
	main.show_main_menu()
	main.queue_free()
	paused = false
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	var end := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < end: await process_frame
	for error in failures: push_error(error)
	if failures.is_empty(): print("FATE RAGNAROK OK: ", checks, " checks")
	quit(0 if failures.is_empty() else 1)
