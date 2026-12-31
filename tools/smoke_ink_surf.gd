extends SceneTree
## The former passive is suspended. Keep the dash and equipment signals live,
## while grounded defeat splashes remain visual feedback only.
const STAINS := preload("res://script/death_stains.gd")
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _check_unmounted(game: Node) -> void:
	_expect(not game.has_node("InkSurf"), "no passive controller")
	_expect(not game.player.has_node("InkFootHud"), "no charge meter or cooldown label")

func _dash(player: Node) -> void:
	player.global_position = Vector2.ZERO
	player.reset_dash()
	player._start_dash(Vector2.RIGHT)
	_expect(player.dashing, "ordinary dash still starts")
	player.global_position = Vector2(90,0)
	player._on_dashing_timer_timeout()
	_expect(not player.dashing and player.dash_grace_left > 0, "dash completes with invulnerability")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	_expect(not main.debug_page.box.has_node("DebugInkSurfButton"), "no retired preset in Debug")
	await main._launch_run(&"", {"cards":[]})
	var game: Node = main.game
	_check_unmounted(game)
	var target: Node2D = game.spawner.enemy.instantiate()
	game.spawner.prepare_mob(target, load("res://resource/Enemy_1.tres"))
	target.add_to_group("EnemyGroup")
	game.add_child(target)
	game.spawner.place_mob(target, Vector2(110,0))
	target.health = 300
	target.defense = 0
	target.set_physics_process(false)
	var stains: Node = game.combat_feedback.death_stains
	for i in 3:
		stains.splat(Vector2(20+i*30,0), STAINS.color_for(&"chaser"), Vector2.RIGHT)
		stains.stamps[i].age = 0.6
	_expect(stains.active_count == 3, "defeat splashes are still drawn")
	var registry: Node = root.get_node("CombatTargets")
	var before: int = registry.queries
	for i in 2:
		_dash(game.player)
		_expect(stains.active_count == 3, "dash does not consume three landed splashes")
		_expect(target.health == 300 and target._blast_left == 0, "no dash shockwave damage or knockback")
		_expect(registry.queries == before, "no free radius attack")
	_expect(not game.combat_feedback.ghosts.is_empty(), "dash afterimages remain active")
	game._on_upgrade_selected("wind_emblem")
	_dash(game.player)
	_expect(game.variety.pulses_cast == 1 and target.health == 268, "equipped wind emblem still deals its own damage once")
	_expect(stains.active_count == 3, "equipment does not consume defeat feedback")
	game.variety.clear_combat_effects()
	_expect(stains.active_count == 0, "stage cleanup resets splash art")
	await main._on_game_end_ui_main_menu_pressed()
	_check_unmounted(main.game)
	await main._launch_run(&"motion_vfx")
	_check_unmounted(main.game)
	_expect(main.game.has_node("MotionVfxDebug"), "afterimage and projectile practice still opens")
	_expect(main.game.combat_feedback.death_stains.active_count == 0, "no synthetic trail during practice")
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 8: await process_frame
	if failures.is_empty(): print("INK SURF OFF OK: %d checks" % checks)
	for message in failures: push_error(message)
	quit(0 if failures.is_empty() else 1)
