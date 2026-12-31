extends SceneTree
var failures: Array[String] = []
func _init() -> void :
	call_deferred("_run")
func _expect(ok: bool, message: String) -> void :
	if not ok: failures.append(message)
func _run() -> void :
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	var player: Node = game.player
	var flash: Node = game.damage_flash
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	player.set_physics_process(false)
	_expect( not flash._rect.visible, "fresh run begins without a red veil")
	player.receive_attack(50)
	_expect(player.player_health == 450 and flash._rect.visible and is_equal_approx(flash._rect.color.a, flash.PEAK_ALPHA), "real HP damage immediately produces a visible red flash")
	_expect(flash._rect.mouse_filter == Control.MOUSE_FILTER_IGNORE, "flash does not intercept movement/skill UI")

	paused = true
	Engine.time_scale = 0.1
	await _wait_for_real_fade(flash)
	_expect( not flash._rect.visible and is_zero_approx(flash._rect.color.a), "flash finishes in real time through pause and slow motion")
	Engine.time_scale = 1
	paused = false
	player.hurt_lock = 0
	player.dashing = true
	player.receive_attack(50)
	_expect( not flash._rect.visible, "invulnerable dash does not produce a false damage flash")
	player.dashing = false
	player.shield = 100
	player.hurt_lock = 0
	player.receive_attack(50)
	_expect(player.player_health == 450 and not flash._rect.visible, "fully absorbed shield damage does not flash red")
	player.hurt_lock = 0
	player.receive_attack(100)
	_expect(player.player_health == 400 and flash._rect.visible, "shield overflow that removes HP does flash (HP=%s visible=%s elapsed=%s ms)" % [player.player_health, flash._rect.visible, Time.get_ticks_msec() - flash._last_flash_msec])
	var first_stamp: int = flash._last_flash_msec
	player.hurt_lock = 0
	player.receive_attack(10)
	_expect(flash._last_flash_msec == first_stamp, "rapid accepted hits do not stack or endlessly refresh the veil")
	await _wait_for_real_fade(flash)
	_expect( not flash._rect.visible, "repeated-hit flash clears fully")
	player.hurt_lock = 0
	player.receive_attack(10)
	_expect(flash._rect.visible and flash._last_flash_msec > first_stamp, "later damage starts a fresh pulse")
	for size in [Vector2i(390, 844), Vector2i(900, 500)]:
		root.size = size
		await process_frame
		await process_frame
		_expect(flash._rect.get_global_rect().encloses(Rect2(Vector2.ZERO, root.get_visible_rect().size)), "red overlay covers the whole resized viewport")
	main.on_game_over({"victory": false})
	_expect( not flash._rect.visible, "ending the run immediately clears the flash")
	await main._on_game_end_ui_retry_pressed()
	_expect( not main.game.damage_flash._rect.visible, "Retry has no stale red flash")
	await _defeat(main)
	if failures.is_empty(): print("DAMAGE FLASH OK: real damage, shields/dash, bounded repeated hits, wall-clock fade, viewport coverage and run reset")
	else:
		for failure in failures: push_error(failure)
	paused = false
	quit(0 if failures.is_empty() else 1)

func _wait_for_real_fade(flash: Node) -> void :


	var deadline: = Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < deadline and (flash._rect.visible or Time.get_ticks_msec() - flash._last_flash_msec < 350):
		await process_frame

func _defeat(main: Node) -> void:
	var game: Node = main.game
	game.weather.stop()
	game.spawner.spawn_boss()
	var boss: Node = game.spawner._active_bosses.front()
	var p: Node = game.player
	var results := []
	game.game_over.connect(func(stats: Dictionary): results.append(stats.victory))
	var start := Time.get_ticks_msec()
	p.receive_attack(1e6, boss)
	boss.apply_hit({"damage":1e8, "damage_is_final":true})
	game.on_player_died()
	_expect(game._death_presented and not paused and p.animated_sprite_2d.animation == p._clip("defeat"), "lethal hit starts the visible fall")
	var frames := {}
	var slow := true
	while results.is_empty() and Time.get_ticks_msec()-start < 2600:
		frames[p.animated_sprite_2d.frame] = true
		slow = slow and is_equal_approx(Engine.time_scale,0.15)
		await process_frame
	var elapsed := Time.get_ticks_msec()-start
	print("Hero fall: ", elapsed, " ms, frames ", frames.keys())
	_expect(elapsed >= 1499 and elapsed < 2400 and slow, "last attack cannot overwrite the 1.5s death clock")
	_expect(frames.has_all([0,1,2,3]), "all four hero poses play before settlement")
	_expect(results == [false] and not game.spawner._bosses_cleared.has(1), "simultaneous kill gives exactly one loss without a stage reward")
	_expect(not has_meta("player_death_slowmo") and Engine.time_scale==1.0, "death releases the global clock")
