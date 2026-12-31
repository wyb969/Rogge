extends SceneTree
## Real wheel confirm, enemy bodies, defense, ticks, guardian guard and falcon deaths.
const RULE := preload("res://script/fate_symbols.gd")
const COUNTER := preload("res://script/guardian_counters.gd")
var main: Node
var game: Node
var failures: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func near(value: float, expected: float, message: String) -> void:
	check(is_equal_approx(value, expected), "%s (%f vs %f)" % [message, value, expected])

func _encounter(stage: int, rule: int, speed_ranks := 0) -> void:
	await main._launch_run(&"", {"cards":[]})
	game = main.game
	game.weather.stop()
	game.player.set_physics_process(false)
	game.spawner.stage = stage
	game.reversal.practice = true
	game.reversal.practice_rule = rule
	for i in speed_ranks: game._on_upgrade_selected("speed_up")
	game.spawner.boss_show_up()
	check(paused and game.reversal.reel._rule == rule and game.reversal.blessing.rule == -1,"no bonus before confirm")
	game.reversal.reel._process(3.0)
	game.reversal.reel.confirm()
	game.reversal.reel._process(0.2)
	check(not paused and game.reversal.blessing.rule == rule, "confirmed reward active")
	for boss in game.spawner._active_bosses:
		boss.set_physics_process(false)
		boss.rush_timer.stop()

func _enemy(hp: float, defense := 0.0) -> Node2D:
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	game.spawner.prepare_mob(actor,load("res://resource/Enemy_1.tres"))
	actor.health = hp
	actor.defense = defense
	actor.add_to_group("EnemyGroup")
	actor.death_signal.connect(game.spawner.on_enemy_killed.bind(actor))
	game.add_child(actor)
	actor.global_position = game.player.global_position + Vector2.RIGHT * 145
	actor.set_physics_process(false)
	return actor

func _last_stand() -> void:
	await _encounter(1, RULE.LAST_STAND)
	var hero: Node = game.player
	var boss: Node = game.spawner._active_bosses[0]
	var actor := _enemy(1000,0.25)
	var hit := {"damage":40.0, "can_crit":false, "hitstop":false}
	hero.player_health = hero.max_player_health
	hero.shield = 500.0
	actor.apply_hit(hit)
	near(actor.health,970,"full health, shield ignored")
	hero.player_health = hero.max_player_health * 0.5
	actor.apply_hit(hit)
	near(actor.health,925,"half health after mitigation")
	var hp: float = boss.boss_current_health
	boss.apply_hit(hit)
	near(hp-boss.boss_current_health,60,"half health boss hit")
	check(hit.damage==40.0,"same immutable packet")
	hero.player_health = hero.max_player_health * 0.75
	actor.take_damage(40)
	near(actor.health,887.5,"healing lowers bonus immediately")
	hero.player_health = hero.max_player_health * 0.5
	actor.apply_hit({"damage":40.0,"from_status":true,"effect":"poison_trail"})
	near(actor.health,842.5,"poison tick")
	game.summons._physics_process(0.0)
	game.summons._strike(actor,40.0,Vector2.RIGHT,&"bot_laser")
	near(actor.health,797.5,"real summon path")
	actor.apply_burn({"burn_stacks":1, "burn_dps":20.0})
	boss.apply_burn({"burn_stacks":1, "burn_dps":20.0})
	var echo := {"damage_is_final":true,"effect":"fan_status_bonus","from_status":true}
	echo.damage = actor.get_status_echo_damage(0.0)
	actor.apply_hit(echo)
	near(797.5-actor.health,9*0.75*1.5,"fan echoes an armored burn once")
	var before: float = actor.health
	actor._update_statuses(0.45)
	near(before-actor.health,9*0.75*1.5,"periodic burn once")
	before = boss.boss_current_health
	echo.damage = boss.get_status_echo_damage(0.0)
	boss.apply_hit(echo)
	boss._tick_burn(0.45)
	near(before-boss.boss_current_health,2*9*1.5,"boss burn and fan each once")
	before = actor.health
	actor.apply_hit({"damage":10.0,"damage_is_final":true,"effect":"landmine","from_status":true})
	near(before-actor.health,10,"fixed terrain packet")
	hero.shield = 0
	hero.hurt_lock = 0
	before = hero.player_health
	hero.receive_attack(10, boss)
	near(before-hero.player_health,10,"hostile hits unchanged")
	main.show_main_menu()
	check(game.reversal.blessing.rule == -1,"return clears bonus")

func _speed() -> void:
	await _encounter(3,RULE.SPEED,3)
	var boss: Node = game.spawner._active_bosses[0]
	var actor := _enemy(500)
	check(game.forge.enabled and game.equipment_panel.get_level("speed_up") == 3,"three real move cards")
	var hit := {"damage":50.0,"attack":&"drone_laser","from_status":true}
	actor.apply_hit(hit)
	near(500-actor.health,95,"rank three uses ranks, not forge power")
	boss._resolve._span = 170.0
	boss._resolve.pressure = 0
	var base: float = boss._resolve.guard_damage(50.0,false)
	boss._resolve.pressure = 0
	var before: float = boss.boss_current_health
	boss.apply_hit(hit)
	near(before-boss.boss_current_health,base * 1.9,"post-guard bonus")
	near(boss._resolve.pressure,50.0,"guard receives raw strike once")
	game._ensure_rest_hub()
	game._on_rest_reward("move_speed")
	game.player.growth_move_multiplier = 1.5
	actor.apply_hit(hit)
	near(actor.health,295,"one permanent rest upgrade, no temporary multiplier")
	game._on_upgrade_selected("speed_up")
	actor.apply_hit(hit)
	near(actor.health,170,"new rank adds thirty points")
	main.show_main_menu()

func _dragon() -> void:
	await _encounter(5,RULE.DRAGON)
	var minion := _enemy(200,0.5)
	var count: int = game.spawner.enemy_killed_num
	minion.apply_hit({"damage":368,"can_crit":false,"hitstop":false})
	near(minion.health,16,"exactly eight percent survives")
	minion.apply_hit({"damage":0})
	check(not minion._death_started,"zero damage cannot execute")
	minion.apply_hit({"damage":2,"from_status":true})
	check(minion._death_started and minion.health==0,"threshold crossing on a tick")
	minion.apply_hit({"damage":30})
	check(game.spawner.enemy_killed_num==count+1,"normal death and reward exactly once")
	var burnt := _enemy(100)
	burnt.health = 9
	burnt.apply_burn({"burn_stacks":1,"burn_dps":5.0})
	burnt._update_statuses(0.45)
	check(burnt._death_started,"periodic fire executes")
	var wings: Array = game.spawner._active_bosses.duplicate()
	check(wings.size()==2,"duo")
	for i in wings.size():
		var boss: Node = wings[i]
		boss.apply_hit({"damage":boss.health_max_value*0.92,"damage_is_final":true,"from_status":true})
		check(not boss.is_dying,"eight percent inclusive survivor on a scaled body")
		boss.counter_kind = COUNTER.ELEMENT
		boss.immune_element = COUNTER.FIRE
		boss.apply_hit({"damage":20,"effect":"burn_tick","from_status":true})
		check(not boss.is_dying,"immune packet rejected")
		boss.counter_kind = -1
		boss.apply_hit({"damage":1.0,"from_status":true,"effect":"poison_trail"})
		check(boss.is_dying and boss.boss_current_health==0.0,"falcon execution enters normal death")
		await create_timer(1.12,true,false,true).timeout
		if i == 0:
			check(game.reversal.blessing.rule==RULE.DRAGON and game.spawner._active_bosses.size()==1,"first defeat retains reward")
	check(game.spawner._active_bosses.is_empty() and game.reversal.blessing.rule == -1,"last wing clears reward")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	await _last_stand()
	await _speed()
	await _dragon()
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	for i in 12: await process_frame
	if failures.is_empty(): print("FATE DAMAGE OK: %d checks" % checks)
	else:
		for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
