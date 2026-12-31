extends SceneTree
## Check the shared 10-second clock and damage applied to the actual targets.

const EVENT := preload("res://script/overdrive.gd")
var main: Node
var failures: Array[String] = []
var checks := 0

class Tank extends Node2D:
	var absorbed := 0.0
	func bastion_alive() -> bool: return true
	func bastion_position() -> Vector2: return global_position
	func hurt_bastion(value: float) -> void: absorbed += value

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _attack(boss: Node2D, stage: int) -> float:
	var hero: Node2D = boss.player
	hero.hurt_lock = 0
	var before: float = hero.player_health
	if stage == 1:
		boss._contact_left = 0
		boss._try_charge_sweep(hero.global_position - Vector2(80, 0), hero.global_position + Vector2(80, 0))
	elif stage == 2:
		boss._hit_player(70.0)
	else:
		boss._hit()
	return before - hero.player_health

func _blade(boss: Node2D) -> Node2D:
	boss.global_position = boss.player.global_position - Vector2(210, 0)
	boss.begin_attack()
	boss._fire_wind_blades()
	var center: Node2D = boss._blades[1]
	center.global_position = boss.player.global_position
	return center

func _encounter(stage: int) -> void:
	await main._launch_run(&"", {"cards": []})
	var game: Node = main.game
	var s: Node = game.spawner
	var p: Node2D = game.player
	s.stage = stage
	game.reversal.practice = true
	game.reversal.practice_rule = game.reversal.RULE.TIME
	s.boss_show_up()
	check(paused and not game.has_node(EVENT.SLOT) and s._active_bosses.is_empty(), "wheel does not spend countdown")
	game.reversal.reel._process(3.0)
	game.reversal.reel.confirm()
	game.reversal.reel._process(0.2)
	check(not paused and not game.reversal.busy() and not game.counter_ui.visible, "single rule without swap or counters")
	var actors: Array = s._active_bosses.duplicate()
	check(actors.size() == (2 if stage == 5 else 1), "live stage %d" % stage)
	var raw: Array[float] = []
	var touch: Array[float] = []
	p.max_player_health = 100000
	p.player_health = p.max_player_health
	p.shield = 0
	p.damage_reduction = 0
	for boss: Node2D in actors:
		boss.set_physics_process(false)
		raw.append(_attack(boss, stage))
		touch.append(boss.get_touch_damage())
		check(raw.back() > 0 and boss.overdrive_multiplier == 1.0, "unmodified boss %d" % stage)
	var timer := game.get_node(EVENT.SLOT) as EVENT.Encounter
	check(game.get_node(EVENT.SLOT) == timer and timer.clock._clock == "10.0", "starts full")
	Engine.time_scale = 1.0
	for i in 599: timer._physics_process(1.0 / 60.0)
	timer._physics_process(9.99 - 599.0 / 60.0)
	check(timer.tier == 0 and timer.clock._clock == "00.1" and not timer.rings[0].visible, "no premature boost")
	paused = true
	timer._physics_process(99)
	check(timer.tier == 0 and is_equal_approx(timer.elapsed, 9.99), "no pause debt")
	paused = false
	var blade: Node2D
	if stage == 5: blade = _blade(actors[0])
	timer._physics_process(0.01)
	check(timer.tier == 1 and timer.clock._power == "×2" and timer.clock._clock == "10.0", "first boundary")
	if stage == 5:
		p.hurt_lock = 0
		var before: float = p.player_health
		blade._physics_process(0.0)
		check(before - p.player_health == blade.damage * 2, "blade in flight uses the impact tier exactly once")
	for i in actors.size():
		check(timer.rings[i].visible and timer.rings[i].get_parent() == actors[i], "ring belongs to the right body")
		check(_attack(actors[i], stage) == raw[i] * 2, "attack doubles once %d" % stage)
		check(actors[i].get_touch_damage() == touch[i] * 2, "contact doubles once %d" % stage)
	Engine.time_scale = 0.2
	timer._physics_process(2)
	Engine.time_scale = 1.0
	check(timer.tier == 2 and timer.clock._power == "×4", "hitstop does not extend countdown")
	var tank := Tank.new()
	game.add_child(tank)
	actors[0].summon_taunter = tank
	actors[0]._strike_prey(25)
	check(tank.absorbed == 100, "taunted attack amplified once")
	actors[0].summon_taunter = null
	p.hurt_lock = 0
	var normal: float = p.player_health
	p.receive_attack(11)
	check(normal - p.player_health == 11, "environment not doubled")
	if stage == 5:
		actors[0].summon_taunter = tank
		blade = _blade(actors[0])
		blade.global_position = tank.global_position
		blade._physics_process(0)
		check(tank.absorbed == 100 + blade.damage * 4, "wind blade against taunt")
		actors[0].is_dying = true
		s._on_boss_defeated(actors[0])
		timer._physics_process(10)
		check(not timer.rings[0].visible and timer.rings[1].visible and timer.tier == 3, "one clock continues for one survivor")
		check(_attack(actors[1], stage) == raw[1] * 8, "surviving falcon ×8")
		actors[0].free()
	timer._physics_process(20)
	check(timer.tier == (5 if stage == 5 else 4), "catch up crossed deadlines")
	if stage == 1:
		p.player_health = 0
		timer._physics_process(1)
	elif stage == 2:
		actors[0].is_dying = true
		timer._physics_process(1)
	elif stage == 3:
		EVENT.clear(game)
		timer = EVENT.start(game, actors)
		check(timer.tier == 0 and actors[0].overdrive_multiplier == 1, "same-frame retry clean")
		EVENT.clear(game)
	elif stage == 4:
		s._on_boss_defeated(actors[0])
	else:
		s.stop_run()
	check(not game.has_node(EVENT.SLOT) and not timer.visible, "HUD released")
	for boss in actors:
		if not is_instance_valid(boss): continue
		check(boss.overdrive_multiplier == 1.0, "multiplier released")
	main.show_main_menu()

func _clock_layout() -> void:
	var clock := EVENT.CLOCK.new()
	root.add_child(clock)
	clock.present(0, 0)
	for resolution in [Vector2i(320, 568), Vector2i(568, 320), Vector2i(600, 340), Vector2i(844, 390), Vector2i(1280, 720)]:
		root.size = resolution
		for i in 3: await process_frame
		var screen := root.get_visible_rect()
		var ui := clock._ui
		var box := Rect2(clock.position, (Vector2(84, 40) if clock._compact else Vector2(150, 26)) * ui)
		var wide := screen.size.x >= 832 * ui
		var toolbar := Rect2(screen.size.x / 2 - 64 * ui, 8 * ui, 128 * ui, 40 * ui)
		var header := clock.LAYOUT.header_top(clock)
		var total := Rect2(screen.size.x - 108 * ui, header * ui, 96 * ui, 30 * ui)
		var w := minf(420 * ui, screen.size.x - (616 if wide else 32) * ui)
		var y := 60.0 if wide else header + 112
		var bars := Rect2((screen.size.x - w) / 2, y * ui, w, 32 * ui)
		check(screen.encloses(box), "countdown fits " + str(resolution))
		check(not box.intersects(toolbar) and not box.intersects(total), "toolbar clear " + str(resolution))
		check(not box.intersects(bars), "both boss bars clear " + str(resolution))
	clock.queue_free()

func _run() -> void:
	await _clock_layout()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for stage in range(1, 7): await _encounter(stage)
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	for i in 8: await process_frame
	for error in failures: push_error(error)
	print(("OVERDRIVE OK " if failures.is_empty() else "OVERDRIVE FAIL "), checks, " checks")
	quit(0 if failures.is_empty() else 1)
