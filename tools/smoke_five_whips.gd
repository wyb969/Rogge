extends SceneTree
## Exercise the real Debug launch, equipment clock, grid, targets and transitions.
var failures: Array[String] = []
var checks := 0
var game: Node
var grid: Node
var rig: Node
var whips: Node

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func enemy(offset: Vector2) -> Node2D:
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(game.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.health = 10000
	actor.defense = 0
	actor.add_to_group("EnemyGroup")
	game.add_child(actor)
	actor.global_position = game.player.global_position + offset
	actor.set_physics_process(false)
	return actor

func _grid_and_bolt(spawn: Vector2) -> void:
	var at: Vector2 = game.player.global_position
	grid._physics_process(0.05)
	check(grid._running and grid.zones.size() == 4, "practice grid is running")
	check(grid.whip_source(at) == null, "no charge during first warning")
	grid._physics_process(0.71)
	check(grid.whip_source(at) == spawn + Vector2(-90,0), "spawn in charging band")
	check(game.player.electric_stun_left == 0, "spawn away from dangerous tiles")
	grid._physics_process(0.37)
	check(not grid.energized() and grid.whip_source(at) != null, "short pulse gap retains charge")
	for circle in [true,false]:
		var bounds := Rect2(at - Vector2(152,45),Vector2(90,90))
		grid.zones.assign([grid.make_zone(bounds,circle,grid._clock+0.4)])
		check(grid.whip_source(at) == null, "new zone warns before charge")
		grid.zones[0].armed_at = grid._clock
		check(grid.whip_source(at) != null, "inclusive 62px edge")
		check(grid.whip_source(at+Vector2.RIGHT) == null, "outside 62px edge")
	rig.reset()
	rig.upgrade("lightning_whip")
	rig.set_physics_process(false)
	var far := enemy(Vector2(202,0))
	check(rig.cast("lightning_whip"), "charged cast acquires distant enemy")
	check(whips.bolt.charged and whips.bolt.reach == 223 and whips.bolt.damage == 60, "charged Lv1 profile")
	whips.advance(0.54,false)
	check(far.health == 10000, "no damage while charging")
	game.weather.set_hazard(0)
	check(grid.whip_source(at) == null, "disabled stage cannot lend power")
	whips.advance(0.03,false)
	check(far.health == 9940 and far.electric_stun_left == 1, "cast retains its charge at impact")
	check(not far.sprite_2d.visible and whips._shocks.size()==1, "shock art replaces the sprite")
	whips.advance(0.26,false)
	check(far.health == 9940, "one impact per lash")
	whips.clear()
	check(far.sprite_2d.visible and far.electric_stun_left == 0, "teardown restores body and control")
	check(not rig.cast("lightning_whip"), "ordinary Lv1 cannot acquire distant target")
	far.queue_free()
	var actors: Array[Node2D] = []
	for i in 8: actors.append(enemy(Vector2(52+10*i,0)))
	for rank in range(1,6):
		if rank > 1: rig.upgrade("lightning_whip")
		var damage := 40 + 12*(rank-1)
		check(rig.cast("lightning_whip"), "cast Lv%d" % rank)
		whips.advance(0.32,false)
		var touched := 0
		for actor in actors:
			if actor.health == 10000: continue
			touched += 1
			check(actor.health == 10000 - damage and actor.electric_stun_left == 1, "single hit and stun Lv%d" % rank)
			actor.health = 10000
		check(touched == rank+1, "actual victim count Lv%d" % rank)
		whips.clear()
	game.clear_enemies()

func _fighter() -> void:
	var target := enemy(Vector2(90,0))
	rig.reset()
	rig.upgrade("thorn_whip")
	rig.upgrade("lightning_whip")
	rig.set_physics_process(false)
	for id in rig.IDS: rig.cooldowns[id] = 99
	game.light_thorn.reset()
	rig._physics_process(9.0)
	check(whips.summons == 0, "two whips cannot summon")
	game.light_thorn.upgrade()
	game.light_thorn.set_physics_process(false)
	rig._physics_process(0.46)
	check(is_equal_approx(whips.FIGURE_SCALE,0.696), "fighter sprite enlarged by 20 percent")
	check(whips.summons == 1 and whips.fighter.level == 1 and whips.fighter.damage == 40 and whips.fighter.reach == 154, "Lv1 set summons Lv1")
	check(not whips.fighter.charged and whips.strikes == 0, "summon starts with windup")
	paused = true
	var age: float = whips.fighter.age
	var cd: float = whips.summon_left
	rig._physics_process(12.0)
	check(whips.fighter.age == age and whips.summon_left == cd and target.health == 10000, "pause freezes performance and cooldown")
	paused = false
	var beats := [0.66,1.14,1.62,2.46,3.54]
	var expected_hp := 10000
	var crowd: Array[Node2D] = []
	for i in 6: crowd.append(enemy(Vector2(96+4*i,0)))
	for i in beats.size():
		if i > 0:
			paused = true
			rig.upgrade("lightning_whip")
			rig.set_physics_process(false)
			rig.cooldowns.lightning_whip = 99
			paused = false
		check(whips.fighter.level == i+1 and whips.fighter.reach == 154+19*i, "current player level and reach at beat %d" % i)
		rig._physics_process(beats[i] - whips.fighter.age - 0.005)
		check(whips.strikes == i, "no early strike %d" % i)
		rig._physics_process(0.01)
		expected_hp -= 40 + 12*i
		check(whips.strikes == i+1 and target.health == expected_hp, "exact impact %d" % i)
		check(whips.fighter.links.size() == 2+i, "arc target count grows with each upgrade")
	for actor in crowd: actor.queue_free()
	rig._physics_process(1.01)
	check(whips.fighter.is_empty() and whips.summons == 1, "fighter leaves after five impacts")
	rig._physics_process(whips.summon_left - 0.01)
	check(whips.summons == 1, "no early resummon")
	rig._physics_process(0.02)
	check(whips.summons == 2, "eight seconds between entrances")
	rig._physics_process(3.6)
	check(whips.strikes == 10 and target.health == expected_hp-5*88, "next summon keeps Lv5 and catches up all beats")
	game.spawner._rest_open = true
	rig._physics_process(0.1)
	check(whips.fighter.is_empty() and whips.voices.all(func(v):return not v.playing), "rest clears fighter and sounds")
	check(rig.levels.lightning_whip == 5 and rig.levels.thorn_whip == 1, "rest preserves equipment")
	game.spawner._rest_open = false
	target.queue_free()
	rig._physics_process(8.1)
	check(whips.summons == 2, "empty arena waits for a target")

func _crowd() -> void:
	rig.reset()
	rig.upgrade("thorn_whip")
	rig.upgrade("lightning_whip")
	rig.set_physics_process(false)
	var actors: Array[Node2D] = []
	for i in 180: actors.append(enemy(Vector2(45+i%9,i%7-3)))
	var count: int = whips.get_child_count()
	var registry := root.get_node("CombatTargets")
	check(rig.cast("thorn_whip"),"crowd acquired")
	var previous: int = registry.queries
	whips.advance(0.65,false)
	check(registry.queries == previous + 1, "one query for the whole swept band")
	check(whips._roots.size() == 32 and whips.get_child_count() == count, "bounded cage art without actor nodes")
	check(actors.all(func(a):return a.whip_root_left > 0 and a.health == 9968), "all 180 receive root even without a drawn cage")
	rig.clear_combat_effects()
	check(actors.all(func(a):return a.whip_root_left == 0), "all 180 controls released on transition")
	check(rig.cast("lightning_whip"), "crowd lightning acquired")
	whips.advance(0.35,false)
	check(whips._shocks.size() == 2, "crowd respects arc budget")
	var held: Node = whips._shocks[0].actor
	game.weather.set_hazard(1)
	grid._physics_process(0.02)
	grid._zap(held)
	rig.clear_combat_effects()
	check(held.electric_stun_left > 0, "whip cleanup cannot cancel grid stun")
	grid.stop()
	check(held.electric_stun_left == 0 and held.sprite_2d.visible, "grid stop releases the shared actor")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	main._on_debug_button_pressed()
	main.debug_page.box.get_node("DebugFiveWhipsButton").pressed.emit()
	# Ambient wind can move the hero between frames. The grid stays at spawn.
	var spawn: Vector2 = main.game.player.global_position
	for i in 3: await process_frame
	game = main.game
	rig = game.arcane_weapons
	whips = rig.whips
	grid = game.weather.electric_grid
	check(main._test_mode == &"five_whips" and not paused, "launch via Debug")
	check(game.equipment_panel.five_whips_active and game.light_thorn.level == 3 and rig.levels.lightning_whip == 3 and rig.levels.thorn_whip == 3, "practice starts with three Lv3 whips")
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	game.player.set_physics_process(false)
	game.light_thorn.set_physics_process(false)
	grid.set_physics_process(false)
	rig.set_physics_process(false)
	game.clear_enemies()
	_grid_and_bolt(spawn)
	_fighter()
	_crowd()
	game.end_game()
	check(whips.strikes == 0 and whips.summons == 0 and not game.equipment_panel.five_whips_active, "run reset clears set and counters")
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for failure in failures: push_error(failure)
	print("FIVE WHIPS ", "OK " if failures.is_empty() else "FAILED ",checks," checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
