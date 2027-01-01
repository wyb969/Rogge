extends SceneTree
## Drive the real wheel, combat gates and normal defeat callbacks on both sides.
const RULE := preload("res://script/fate_symbols.gd")
var main: Node
var game: Node
var failures: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _encounter(stage: int) -> void:
	await main._launch_run(&"", {"cards":["shield_up"]})
	game = main.game
	game.forge.training = true
	game.weather.stop()
	game.player.set_physics_process(false)
	game.spawner.stage = stage
	game.reversal.practice = true
	game.reversal.practice_rule = RULE.MUTUAL
	game.spawner.boss_show_up()
	var r: Node = game.reversal
	check(paused and r.reel._rule == RULE.MUTUAL and r.blessing.rule == -1, "not armed during spin")
	r.reel._process(3.0)
	r.reel.confirm()
	r.reel._process(0.2)
	check(not paused and r.blessing.rule == RULE.MUTUAL, "armed on confirm, stage %d" % stage)

func _bosses(stage: int) -> void:
	await _encounter(stage)
	var sp: Node = game.spawner
	var actors: Array = sp._active_bosses.duplicate()
	check(actors.size() == (2 if stage == 5 else 1), "all guardians spawned")
	var before: int = sp.enemy_killed_num
	# Isolate defeat sequences (real time) from the automatic starter weapon.
	paused = true
	for i in actors.size():
		var boss: Node = actors[i]
		boss.apply_hit({"damage":0.0, "hitstop":false})
		check(not boss.is_dying, "zero damage never executes")
		if stage >= 3:
			boss._resolve._span = 1.0
			boss._resolve.pressure = 9999.0
		var hit := {"damage":0.25, "can_crit":false, "hitstop":false}
		boss.apply_hit(hit)
		boss.apply_hit(hit)
		check(boss.is_dying and boss.boss_current_health == 0 and hit.damage == 0.25, "fatal hit, stage %d" % stage)
		await create_timer(1.12, true, false, true).timeout
		check(sp.enemy_killed_num == before + i + 1, "exactly one kill per boss")
		if i + 1 < actors.size():
			check(sp._active_bosses.size() == 1 and game.reversal.blessing.rule == RULE.MUTUAL, "second falcon still lethal")
	check(sp._active_bosses.is_empty() and sp._bosses_cleared.has(stage) and game.reversal.blessing.rule == -1, "normal settlement")
	main.show_main_menu()

func _hero_and_mob() -> void:
	await _encounter(2)
	var mob: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	game.spawner.prepare_mob(mob, load("res://resource/Enemy_1.tres"))
	mob.health = 2000
	mob.defense = 0.75
	mob.add_to_group("EnemyGroup")
	mob.death_signal.connect(game.spawner.on_enemy_killed.bind(mob))
	game.add_child(mob)
	var kills: int = game.spawner.enemy_killed_num
	mob.apply_hit({"damage":0.125, "from_status":true})
	mob.take_damage(1)
	check(mob._death_started and mob.health == 0 and game.spawner.enemy_killed_num == kills + 1, "armored minion dies once")
	var hero: Node = game.player
	var boss: Node = game.spawner._active_bosses[0]
	var hp: float = hero.player_health
	hero.damage_reduction = 0.6
	hero.beast_damage_scale = 0.5
	hero.gain_jade_shield(hp * 5.5)
	var shield: float = hero.shield
	check(shield > hp, "numerical shield active")
	hero.hurt_lock = 0
	hero.receive_attack(0.0, boss)
	hero.dashing = true
	boss._strike_prey(1.0)
	hero.dashing = false
	hero.dash_grace_left = 0.25
	boss._strike_prey(1.0)
	hero.dash_grace_left = 0.0
	hero.arsenal_shield_active = true
	boss._strike_prey(1.0)
	hero.arsenal_shield_active = false
	hero.hurt_lock = 0.25
	boss._strike_prey(1.0)
	check(hero.player_health == hp and hero.shield == shield, "misses and invulnerability preserved")
	hero.hurt_lock = 0.0
	var losses: Array[float] = []
	hero.health_damaged.connect(func(value: float): losses.append(value))
	boss._strike_prey(0.125)
	boss._strike_prey(0.125)
	check(hero.player_health == 0 and hero.shield == 0 and losses == [hp], "one fatal hit through jade and armor")
	check(game._death_presented and game.reversal.blessing.rule == -1, "real loss clears rule")
	game.end_game()
	main.show_main_menu()
	await main._launch_run(&"", {"cards":[]})
	hero = main.game.player
	hp = hero.player_health
	hero.receive_attack(1)
	check(hero.player_health == hp - 1, "no fatal hit in a fresh run")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	for stage in range(1, 7): await _bosses(stage)
	await _hero_and_mob()
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	for i in 12: await process_frame
	if failures.is_empty(): print("FATE MUTUAL OK: %d checks" % checks)
	else:
		for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
