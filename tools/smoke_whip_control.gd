extends SceneTree
## Verify roots against actual actor clocks and the trial vulnerability contract.
var failures: Array[String] = []
var checks := 0
var main: Node

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures.append(note)

func _launch() -> Node:
	await main._launch_run(&"", {"cards":[]})
	var g: Node = main.game
	g.spawner.timer.stop()
	g.spawner.get_node("Elite").stop()
	g.weather.stop()
	g.player.set_physics_process(false)
	g.player.player_health = 100000
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]:
		g.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	return g

func _check_horde(g: Node) -> void:
	var actor: CharacterBody2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(g.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.health = 1000
	actor.defense = 0.25
	actor.add_to_group("EnemyGroup")
	g.add_child(actor)
	actor.global_position = g.player.global_position + Vector2.LEFT * 125
	actor.set_physics_process(false)
	var at := actor.global_position
	actor.archetype = EnemyData.Archetype.DASHER
	actor.dash_windup = 0.1
	check(actor.apply_whip_root(1.0), "root catches a winding dash")
	check(actor.apply_whip_root(0.5) and actor.whip_root_left == 1.0, "shorter roots neither stack nor replace")
	check(actor.dash_windup == 0.0, "old dash cue is retired")
	actor.apply_electric_stun(0.25)
	actor._physics_process(0.25)
	check(actor.electric_stun_left == 0 and actor.whip_root_left == 0.75, "shock and root tick concurrently")
	actor._physics_process(0.75)
	check(actor.global_position == at and actor.velocity.is_zero_approx(), "no dash in last rooted step")
	actor._physics_process(0.1)
	check(actor.global_position != at, "dasher walks again after release")
	actor.apply_freeze({"freeze_duration":4.0, "slow_factor":0.4})
	g.ice_wave._damage = 20
	g.ice_wave._freeze(actor)
	var w: Node = g.arcane_weapons
	w.upgrade("thorn_whip")
	w.set_physics_process(false)
	check(w.cast("thorn_whip"), "real vine attack acquires an encased enemy")
	w.whips.advance(0.62, false)
	check(actor.health == 967, "one hit breaks ice before defense, (32 + 12) x 0.75")
	check(actor.blade_ice == null and g.ice_wave._bursts.size() == 1, "direct strike shatters one shell")
	check(is_equal_approx(actor.whip_root_left, 0.9), "the resulting root survives shatter")
	g.ice_wave._freeze(actor)
	actor._physics_process(1.0)
	check(actor.blade_ice != null and actor.freeze_time > 0 and actor.whip_root_left == 0, "root expires independently inside ice")
	actor.apply_whip_root(1.0)
	actor.apply_hit({"damage":2000, "hitstop":false})
	check(actor._death_started and actor.whip_root_left == 0 and actor.blade_ice == null, "death clears ice and root")
	check(not actor.apply_whip_root(1.0), "dead enemies cannot be rooted again")

func _check_player(p: CharacterBody2D) -> void:
	var start := p.global_position
	p.dash_grace_left = 0.1
	check(not p.apply_whip_root(1.0), "dash grace blocks enemy roots")
	p.dash_grace_left = 0
	p.arsenal_shield_active = true
	check(not p.apply_whip_root(1.0), "shield blocks enemy roots")
	p.arsenal_shield_active = false
	check(p.apply_whip_root(1.0), "unshielded player accepts root")
	p._start_dash(Vector2.RIGHT)
	check(not p.dashing, "player cannot dash while rooted")
	p.cast_pose()
	Input.action_press("right")
	p._physics_process(0.25)
	Input.action_release("right")
	check(p.global_position == start and p.whip_root_left == 0.75 and p._action_left > 0, "player can cast in place")
	p.set_movement_locked(true)
	check(p.whip_root_left == 0 and not p.apply_whip_root(1.0), "trial lock takes priority")
	p.set_movement_locked(false)
	p.apply_whip_root(1.0)
	p.reset_dash()
	check(p.whip_root_left == 0, "stage exit clears player root")

func _check_boss(g: Node, boss: Node2D, stage: int) -> void:
	var origin := boss.global_position
	if stage == 1: boss.start_charge_attack()
	if stage == 2: boss._begin_dash()
	check(boss.apply_whip_root(2.0), "boss accepts root, stage %d" % stage)
	paused = true
	boss._physics_process(0.25)
	paused = false
	check(is_equal_approx(boss.whip_root_left,0.6 if stage>=3 else 2.0), "pause freezes the actual root after tenacity")
	for tick in 12:
		if tick == 1:
			if stage == 1: check(not boss.is_charging and boss.charge_state == boss.ChargeState.RECOVER, "lizard drops warning")
			if stage == 2: check(boss.dash_distance_left == 0 and boss.attack_state == boss.AttackState.RECOVER, "knight drops dash")
			boss.apply_electric_stun(0.5)
		if tick == 4: g.ice_wave._freeze(boss)
		# Overlap shortened roots to test the same three continuous seconds.
		if tick == 6 or (stage>=3 and tick>0 and tick%2==0): boss.apply_whip_root(2.0)
		boss._physics_process(0.25)
		if tick < 11:
			check(boss.global_position == origin and not boss.is_control_immune(), "overlapping effects count only once, stage %d" % stage)
	check(boss.is_control_immune() and boss.whip_root_left == 0 and boss.blade_ice == null, "three seconds release root and ice")
	check(not boss.apply_whip_root(1.0), "immune boss rejects root")
	var hp: float = boss.boss_current_health
	boss.apply_hit({"damage":10, "hitstop":false, "direction":Vector2.RIGHT})
	check(boss.boss_current_health < hp, "immune boss still takes damage")
	boss._tick_environment_control(3.0)
	check(boss.apply_whip_root(1.0), "roots resume after immunity")
	if stage == 2:
		boss._begin_slash()
		boss._physics_process(boss.state_left + 0.01)
		check(boss._armored and boss.whip_root_left == 0 and not boss.apply_whip_root(1.0), "committed knight slash sheds root")
	boss.suspend_feedback()
	check(boss.whip_root_left == 0 and boss.control_time == 0, "boss teardown clears root and guard")

func _check_trial(g: Node, kind: String) -> void:
	g.trials.begin(kind)
	g.trials.start_attempt()
	var boss: Node2D = g.trials.enemy
	boss.set_physics_process(false)
	var at := boss.global_position
	check(boss.apply_whip_root(1.0) == (kind == "demon"), "trial root rules for " + kind)
	if kind == "demon":
		boss._physics_process(0.25)
		check(boss.global_position == at and boss.whip_root_left == 0.75, "demon cannot advance")
		return
	boss.apply_electric_stun(1.0)
	check(boss.electric_stun_left == 0, "trial cannot retain an unticked shock, " + kind)
	if kind == "shuo": return
	var w: Node = g.arcane_weapons
	w.upgrade("thorn_whip")
	w.upgrade("lightning_whip")
	w.set_physics_process(false)
	boss.global_position = g.player.global_position + Vector2.RIGHT * 90
	if kind == "speed":
		check(not w.cast("thorn_whip") and not w.cast("lightning_whip"), "both whips respect speed shield")
		boss.trial_state = boss.TrialState.RECOVER
		boss._exposed = true
	var hp: float = boss.boss_current_health
	check(w.cast("thorn_whip") and w.cast("lightning_whip"), "exposed trial target accepts both whips")
	w.whips.advance(0.65, false)
	check(boss.boss_current_health == hp - 72 and boss.electric_stun_left == 0 and boss.whip_root_left == 0, "trial takes damage without losing its clock")
	if kind == "speed":
		hp = boss.boss_current_health
		check(w.cast("thorn_whip") and w.cast("lightning_whip"), "warning begins in opening")
		boss._exposed = false
		w.whips.advance(0.65, false)
		check(boss.boss_current_health == hp, "opening is checked again at impact")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var game: Node = await _launch()
	_check_horde(game)
	_check_player(game.player)
	main.show_main_menu()
	for stage in range(1,7):
		game = await _launch()
		game.spawner.stage = stage
		game.spawner.spawn_boss()
		for boss in game.spawner._active_bosses: boss.set_physics_process(false)
		await physics_frame
		for boss in game.spawner._active_bosses: _check_boss(game, boss, stage)
		main.show_main_menu()
	for kind in ["power", "speed", "shuo", "demon"]:
		game = await _launch()
		_check_trial(game, kind)
		main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for problem in failures: push_error(problem)
	if failures.is_empty(): print("WHIP CONTROL OK: %d checks; ice, armor, pause, boss control guard, trial windows and teardown" % checks)
	quit(0 if failures.is_empty() else 1)
