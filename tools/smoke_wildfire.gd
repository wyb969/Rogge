extends SceneTree

var mob_scene: PackedScene
var mob_data: Resource
var main: Node
var game: Node
var fire: Node
var failures := 0
var assertions := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		if failures <= 10: push_error(message)

func mob(at: Vector2, hp: float = 200) -> Node2D:
	var a: Node2D = mob_scene.instantiate()
	a.set_player_ref(game.player)
	a.set_enemy_data(mob_data)
	a.add_to_group("EnemyGroup")
	a.health = hp
	a.defense = 0.0
	a.death_signal.connect(game.spawner.on_enemy_killed.bind(a))
	game.add_child(a)
	a.global_position = at
	a.set_physics_process(false)
	return a

func burn(a: Node2D, raw := 10.0, stacks := 1) -> void:
	a.apply_burn({"burn_stacks": stacks, "burn_dps": raw})
	a._update_statuses(0.45)

func _run() -> void:
	mob_scene = load("res://scenes/enemy_shell.tscn")
	mob_data = load("res://resource/Enemy_1.tres")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	game = main.game
	fire = game.variety.wildfire
	game.spawner.stop_run()
	game.clear_enemies()
	game.player.set_physics_process(false)
	game.level_manager.signal_level_up.disconnect(game.on_level_up)
	game.variety._courier_left = 99999
	var origin: Vector2 = game.player.global_position
	var a := mob(origin + Vector2(64, 0))
	var b := mob(origin + Vector2(90, 0))
	game._on_upgrade_selected("echo_ember")
	check(is_equal_approx(fire.multiplier, 1.5), "can rank 1")
	fire._physics_process(0.4)
	check(fire._can.visible and fire._can.landing == a.global_position and a.burn_stacks == 0, "can flies before ignition")
	paused = true
	fire._physics_process(0.5)
	check(fire._can.age == 0 and fire.ignitions == 0, "pause freezes the in-flight can")
	paused = false
	a.global_position += Vector2(0, 30)
	fire._physics_process(0.45)
	check(fire._can.landing == a.global_position and a.burn_stacks == 0, "the marker tracks a moving enemy")
	fire._physics_process(0.02)
	check(a.burn_stacks == 2 and b.burn_stacks == 0, "ignition selects one nearest target")
	a._update_statuses(0.45)
	check(is_equal_approx(a.health, 200.0 - 4.05), "two stacks, 3 raw DPS, +50% exactly once")
	fire._physics_process(1.92)
	check(fire.ignitions == 1 and not fire._can.visible, "ignition cannot repeat early")
	fire._physics_process(0.02)
	check(fire.ignitions == 1 and fire._can.visible, "2.4 seconds between launches")
	fire._physics_process(0.46)
	check(fire.ignitions == 2, "independent ignition cycle")
	fire.clear_combat_effects()
	b.global_position = a.global_position + Vector2.RIGHT * 12
	fire._physics_process(0.33)
	a.free()
	fire._physics_process(0.47)
	check(fire.ignitions == 3 and b.burn_stacks == 2, "a nearby body can occupy a dead target's landing spot")
	fire.clear_combat_effects()
	fire._physics_process(0.33)
	b.queue_free()
	var distant := mob(origin + Vector2(185, 0))
	fire._physics_process(0.47)
	check(fire.ignitions == 3 and distant.burn_stacks == 0, "a miss cannot jump to a remote target")
	fire.clear_combat_effects()
	fire._physics_process(0.33)
	check(fire._can.visible and fire._aim == distant, "new throw after a miss")
	game.variety.clear_combat_effects()
	check(not fire._can.visible and fire._aim == null, "clear cancels a live projectile")
	fire.ignite_left = 1000
	game._on_upgrade_selected("molotov_up")
	burn(mob(origin, 1))
	check(fire.detonations == 0 and not game.equipment_panel.wildfire_active, "two items cannot detonate")
	game._on_upgrade_selected("banana_fan")
	check(fire.complete() and game.equipment_panel.wildfire_active, "third real card unlocks the set")
	game.clear_enemies()
	fire.ignite_left = 1000
	var direct := mob(origin, 1)
	direct.apply_burn({"burn_stacks": 2, "burn_dps": 9.0})
	direct.apply_hit({"damage": 50})
	var poison := mob(origin, 1)
	poison.apply_burn({"burn_stacks": 2, "burn_dps": 9.0})
	poison.apply_hit({"damage": 50, "from_status": true, "effect":"poison_trail"})
	check(fire.detonations == 0, "ordinary and poison kills do not detonate")
	var doomed := mob(origin + Vector2(30,0), 1)
	var survivor := mob(origin + Vector2(70,0), 38)
	var edge := mob(origin + Vector2(-78,0))
	var safe := mob(origin + Vector2(79,0))
	var armored := mob(origin + Vector2(0,27))
	armored.defense = 0.25
	var before: int = game.spawner.enemy_killed_num
	burn(mob(origin, 1))
	check(fire.detonations == 1 and not doomed._death_started, "burn death defers all blasts")
	paused = true
	fire._physics_process(1.0)
	check(fire.hits == 0 and fire._origins.size() == 1, "paused bursts do not advance")
	paused = false
	fire._physics_process(0.01)
	check(doomed._death_started and fire.detonations == 1, "direct blast kill never recurses")
	check(game.spawner.enemy_killed_num == before + 2, "one kill reward for each actual death")
	check(is_equal_approx(survivor.health, 11.0) and survivor.burn_stacks == 2 and survivor.burn_dps == 10.0, "four-stack blast and two unscaled burn stacks")
	check(is_equal_approx(armored.health, 179.75), "mitigation once")
	check(is_equal_approx(edge.health, 173.0) and safe.health == 200.0, "exact 78 radius")
	fire._physics_process(0.45)
	survivor._update_statuses(0.45)
	check(survivor._death_started and fire.detonations == 2, "later burn can produce the next wave")
	fire._physics_process(0.01)
	check(is_equal_approx(safe.health, 173.0) and safe.burn_dps == 10.0, "next wave expands and does not multiply raw DPS")
	game.clear_enemies()
	fire.ignite_left = 1000
	var guard := mob(origin)
	fire.burned_down(origin, 4)
	fire.burned_down(origin, 8)
	fire.burned_down(origin+Vector2(1,0), 10)
	fire._physics_process(0.01)
	check(guard.health == 173.0 and guard.burn_stacks == 2, "overlap resolves strongest single packet")
	fire.burned_down(origin, 10)
	fire._physics_process(0.099)
	check(guard.health == 173.0 and guard.burn_stacks == 2, "no damage or stacking inside 100 ms")
	fire.burned_down(origin, 10)
	fire._physics_process(0.001)
	check(guard.health == 146.0 and guard.burn_stacks == 4, "guard expires at 100 ms")
	fire.burned_down(origin, 10)
	game.variety.clear_combat_effects()
	check(fire._origins.is_empty() and fire._fx.active_count() == 0 and fire._ready_at.is_empty(), "transition removes bursts, cooldowns and effect slots")
	game.clear_enemies()
	_crowd(origin)
	game.clear_enemies()
	var boss: Node = load("res://scenes/boss.tscn").instantiate()
	boss.set_player(game.player)
	game.add_child(boss)
	boss.set_physics_process(false)
	boss.apply_burn({"burn_dps":10, "burn_stacks":2})
	var hp: float = boss.boss_current_health
	boss._tick_burn(0.45)
	check(is_equal_approx(hp - boss.boss_current_health, 13.5), "guarded Boss hit API receives multiplied tick once")
	boss.queue_free()
	for i in 15: game._on_upgrade_selected("echo_ember")
	check(game.variety.echo_level == 11 and fire.multiplier == 3.0, "can capped at +200%")
	fire.ignite_left = 1000
	var capped := mob(origin)
	for i in 80:
		fire.burned_down(origin + Vector2(i % 10, i / 10), 10.0)
	fire._physics_process(0.02)
	check(capped.health == 146.0 and capped.burn_stacks == 2, "max can gives one 3x four-stack hit even at 80 overlapping centers")
	var raw_tick: float = capped._burn_damage()
	check(is_equal_approx(raw_tick, 27.0), "capped blast passes base potency without compounding")
	fire.ignite_left = 0.0
	fire._physics_process(0.01)
	check(fire._can.visible, "a capped can still launches in the full set")
	game.variety.set_forged_stats("echo_ember",0,{})
	check(not fire.complete() and fire.multiplier == 1 and not fire.is_physics_processing() and not fire._can.visible, "removing can cancels autonomous ignition")
	main.show_main_menu()
	await main._launch_run(&"wildfire")
	check(main.game.equipment_panel.wildfire_active and main.game.variety.echo_level == 3, "practice equips all three")
	main.show_main_menu()
	await main._launch_run(&"")
	check(not main.game.equipment_panel.wildfire_active and main.game.variety.echo_level == 0, "no practice loadout in adventure")
	main.show_main_menu()
	paused = false
	main.queue_free()
	await process_frame
	await process_frame
	if failures == 0: print("WILDFIRE OK ", assertions, " assertions")
	root.get_node("AudioManager").stop_bgm()
	for i in 10: await process_frame
	quit(0 if failures == 0 else 1)

func _crowd(origin: Vector2) -> void:
	const N := 192
	var receivers: Array[Node2D] = []
	for i in N:
		receivers.append(mob(origin + Vector2(i%16, i/16)))
	var old_hits: int = fire.hits
	var old_queries: int = root.get_node("CombatTargets").queries
	var old_checks: int = fire.checks
	var old_bursts: int = fire.detonations
	var sources: Array[Node2D] = []
	for i in N:
		sources.append(mob(origin + Vector2(i%16, i/16), 1))
	var start := Time.get_ticks_usec()
	for source in sources: burn(source)
	var death_us := Time.get_ticks_usec() - start
	fire.burned_down(origin + Vector2(600,0), 20.0)
	check(fire.detonations == old_bursts + N + 1, "all burn deaths accounted for")
	var flush_us := 0
	var slices := 0
	while slices < 10:
		var last: int = fire.hits
		start = Time.get_ticks_usec()
		fire._physics_process(1.0/60)
		flush_us = maxi(flush_us, Time.get_ticks_usec()-start)
		slices += 1
		check(fire.hits - last <= fire.HITS_PER_STEP, "bounded hits per slice")
		if fire._pending.is_empty(): break
	for actor in receivers:
		check(actor.health == 173 and actor.burn_stacks == 2, "dense coverage, no missing targets or extra hits")
	check(fire.hits-old_hits == N and slices == 4, "all hits delivered in four steps")
	var blast_queries: int = root.get_node("CombatTargets").queries - old_queries
	check(blast_queries == 1 and fire.checks-old_checks <= N*4, "single registry query with local early out")
	check(fire._fx.active_count() <= 8, "bounded visual pool")
	# A dense simultaneous natural spread must saturate at 10, not keep
	# visiting all full targets per source or bake in a damage multiplier.
	var spread: Node = game.burn_spread
	var old_distances: int = spread.distance_checks
	for actor in receivers: spread.request(actor, 12.0)
	spread.flush()
	check(spread.distance_checks - old_distances <= N * 9, "natural fire retires saturated targets")
	for actor in receivers:
		check(actor.burn_stacks == 10 and actor.burn_dps == 12.0, "natural spread preserves the cap and strongest raw potency")
	print("CROWD sources=",N," survivors=",N," blast_queries=",blast_queries," distance_checks=",fire.checks-old_checks," hits=",fire.hits-old_hits," steps=",slices," max_step_us=",flush_us," death_us=",death_us," fx=",fire._fx.active_count())
