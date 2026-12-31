extends SceneTree
var failures: Array[String] = []
func _init() -> void : call_deferred("_run")
func _expect(ok: bool, message: String) -> void :
	if not ok: failures.append(message)

func _check_shadows(game: Node, enemy: Node) -> void:
	var lights: Node = game.combat_lighting
	var hero: AnimatedSprite2D = game.player.animated_sprite_2d
	var layer := hero.visibility_layer
	_expect(lights._player_casts() and lights.PLAYER_FOOT == game.player.player_ring.position and is_equal_approx(lights.PLAYER_GROUND_RATIO, 22.0/24.0), "hero projects from the ring and the authored foot row")
	hero.visibility_layer = 0
	_expect(not lights._player_casts(), "a mech pilot cannot cast a second human silhouette or reflection")
	hero.visibility_layer = layer
	lights._process(0.11)
	var i: int = lights._shadows.find(enemy)
	_expect(i >= 0 and is_equal_approx(lights._shadow_feet[i], 10.5 * enemy.global_scale.y) and lights._shadow_sizes[i] == Vector2.ZERO, "horde uses one ground stamp, with its cast registered to the 32 px sheet")
	if i >= 0:
		enemy.sprite_2d.hide()
		_expect(lights._shadow_opacity(i) == 0, "no silhouette left by a hidden sprite between cache updates")
		enemy.sprite_2d.show()
		enemy.hide()
		_expect(lights._shadow_opacity(i) == 0, "a hidden actor cannot leave a contact shadow")
		enemy.show()
		enemy.summon_grip = RefCounted.new()
		_expect(lights._shadow_opacity(i) == 0, "airborne captive cannot drag a planted shadow across the floor")
		enemy.summon_grip = null
	var chest: Node = load("res://scenes/treasure_guardian.tscn").instantiate()
	chest.configure_guardian(100, 20)
	chest.set_player_ref(game.player)
	chest.add_to_group("EnemyGroup")
	game.add_child(chest)
	chest.global_position = game.player.global_position
	lights._process(0.11)
	i = lights._shadows.find(chest)
	_expect(i >= 0 and is_equal_approx(lights._shadow_feet[i], 18.5) and lights._shadow_sizes[i] != Vector2.ZERO, "treasure guardian uses its own scaled feet and a single contact shadow")
	chest.free()
	var budget: int = lights._shadow_budget
	lights._shadow_budget = 1
	for item in [["boss",1,65],["knight_boss",2,54],["beast_boss",3,57],["beast_boss",4,57],["wind_boss",5,45],["beast_boss",6,57]]:
		var boss: Node = load("res://scenes/%s.tscn" % item[0]).instantiate()
		boss.set_player(game.player)
		boss.configure_stage(item[1])
		boss.add_to_group("EnemyGroup")
		game.add_child(boss)
		boss.global_position = game.player.global_position
		game.spawner._active_bosses.append(boss)
		boss.sprite_2d.position.y -= 30
		lights._process(0.001)
		_expect(lights._shadow_count == 1 and lights._shadows[0] == boss and lights._shadow_feet[0] == item[2] and lights._shadow_ratios[0] == 45.0/48.0, "boss priority and fixed feet during lift, stage %d" % item[1])
		boss.summon_grip = RefCounted.new()
		_expect(lights._shadow_opacity(0) == 0, "grip removes the cached boss shadow")
		boss.summon_grip = null
		_expect(lights._shadow_opacity(0) > 0, "release restores the cached boss shadow immediately")
		game.spawner._active_bosses.erase(boss)
		boss.free()
		lights._process(0.001)
	lights._shadow_budget = budget
	for kind in ["power","speed"]:
		var trial: Node = load("res://scenes/trial_enemy.tscn").instantiate()
		trial.set_player(game.player)
		trial.configure_trial(kind, game.trials)
		trial.add_to_group("EnemyGroup")
		game.add_child(trial)
		trial.global_position = game.player.global_position
		lights._process(0.11)
		i = lights._shadows.find(trial)
		var foot := 53.37 if kind == "power" else 41.48
		_expect(i >= 0 and absf(lights._shadow_feet[i] - foot) < 0.01 and lights._shadow_ratios[i] == 1.0, "standalone trial art keeps its own foot offset")
		if i >= 0 and kind == "speed":
			trial._step_speed()
			_expect(is_equal_approx(lights._shadow_opacity(i), 0.22), "vanishing wizard fades its reflection and cast")
		trial.free()
	var weather: Node = game.weather
	var before: float = weather._weights[1]
	weather._weights[1] = 0.5
	lights._process(0.11)
	_expect(is_equal_approx(lights._shadow_alpha, lerpf(0.72, 0.88, weather.daylight) * 0.91), "cloud shadow strength crossfades continuously")
	weather._weights[1] = before
	lights._process(0.11)

func _run() -> void :
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	game.diagnostic_mode = "light_test"
	game.spawner.set_process(false)
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.player.set_physics_process(false)
	game.level_manager.signal_level_up.disconnect(game.on_level_up)
	game.level_manager.level_need_coin_number = 100000
	for name in ["HandWeapon", "CircleWeapon", "Weapon", "DroneController", "MolotovController", "FreezeController"]:
		game.get_node(name).process_mode = Node.PROCESS_MODE_DISABLED
	var lights: Node = game.combat_lighting
	_expect(lights.get_child_count() == 3 and lights.find_children("*", "PointLight2D", true, false).is_empty(), "three fixed batches provide light/shadow without per-source realtime lights")
	_expect(lights._fields[0].z_index < lights._fields[1].z_index and lights._fields[2].z_index < 0, "ground and halo layers remain below opaque actors, warnings and hostile shots")
	var texture: Texture2D = lights.glow_texture()
	_expect(texture.get_width() == 64 and texture == load("res://script/combat_lighting.gd").glow_texture(), "all local lights and shadows share one small cached texture")
	var enemy: Node = load("res://scenes/enemy_shell.tscn").instantiate()
	enemy.set_enemy_data(load("res://resource/Enemy_1.tres"))
	enemy.set_player_ref(game.player)
	enemy.add_to_group("EnemyGroup")
	game.add_child(enemy)
	enemy.global_position = Vector2(120, 0)
	enemy.health = 10000
	enemy.set_physics_process(false)
	_check_shadows(game, enemy)
	var drone: Node = load("res://scenes/drone.tscn").instantiate()
	game.effect_container.add_child(drone)
	drone.setup(game.player, 8, 1, 10, 0)
	drone.set_process(false)
	drone.global_position = Vector2(40, 0)
	var before_hp: float = enemy.health
	drone._start_laser()
	drone._update_laser(0.1)
	_expect(enemy.health == before_hp - 16 and lights._drones.has(drone), "lit laser retains the original actual damage ticks")
	var points: int = drone.laser_line.get_point_count()
	for _i in 100: drone._draw_laser_to(enemy.global_position)
	_expect(points == 2 and drone.laser_line.get_point_count() == 2 and drone.get_child_count() == 2, "laser core reuses two points and adds no per-drone glow nodes")
	game.gun_weapon.upgrade()
	game.gun_weapon.auto_attack_timer.stop()
	game.gun_weapon.cool_down = true
	game.gun_weapon.shoot()
	var bullet: Node = game.effect_container.get_children().back()
	_expect(bullet.is_in_group("player_projectile") and lights._bullets.has(bullet) and bullet.SPEED == 1200 and bullet.pierce == 3, "real shooting registers cosmetic light without changing projectile speed or piercing")
	var flashes: = 0
	for flash in lights._flashes:
		if flash.left > 0: flashes += 1
	_expect(flashes == 1, "one actual shot emits one pooled muzzle flash")
	bullet.set_physics_process(false)
	bullet.monitoring = false
	for i in 80:
		var extra: Node = load("res://scenes/bullet.tscn").instantiate()
		game.effect_container.add_child(extra)
		extra.global_position = Vector2(80 + i * 4, 30)
		extra.set_physics_process(false)
		extra.monitoring = false
	_expect(lights._bullets.size() == 64, "cosmetic projectile registration has a fixed cap even for larger shot storms")
	for i in 200:
		var orb: Node = game.spawn_healing_orb(Vector2(-100 + i % 8 * 30, 80 + float(i / 8) * 30), 5)
		orb.set_physics_process(false)
	lights._process(0.11)
	_expect(lights._orb_count <= 8 and game._healing_actors.size() == 96, "many healing drops keep the pickup cap and a separate small glow budget")
	for i in lights._orb_count:
		for j in i: _expect(lights._cells[i] != lights._cells[j], "healing lights cluster by ground cell instead of stacking into a wash")
	var node_count: int = lights.get_child_count()
	var slots: Array = lights._flashes.duplicate()
	for _i in 500: lights.muzzle(Vector2.ZERO, Vector2.RIGHT)
	var reused: = true
	for i in slots.size(): reused = reused and is_same(slots[i], lights._flashes[i])
	_expect(reused and lights.get_child_count() == node_count and slots.size() == 8, "500 muzzle bursts recycle fixed records without adding nodes")

	var audio: Node = root.get_node("AudioManager")
	var glow: Node = game.level_manager.pickup_glow
	audio.reset_pickup_combo()
	var previous: = 0.0
	var xp: int = game.level_manager.coin_number
	for i in 6:
		if i > 0: audio._pickup_stamp = Time.get_ticks_msec() - 80
		audio.play_pickup()
		_expect(is_equal_approx(glow.pitch, audio.pick_coin_audio_player.pitch_scale) and glow.peak > previous and glow.peak <= 1, "every higher admitted note produces a brighter matching XP pulse")
		previous = glow.peak
		var stamp: int = audio._pickup_stamp
		audio.play_pickup()
		_expect(glow.peak == previous and audio._pickup_stamp == stamp, "same-frame suppressed pickup sounds cannot artificially pump the XP glow")
	_expect(glow.pitch == 2 and game.level_manager.coin_number == xp, "the audible octave peak maps to full glow without granting fake XP")
	paused = true
	# Both pickup pitch and HUD fade use the monotonic clock.
	var until := Time.get_ticks_msec() + 650
	while Time.get_ticks_msec() < until:
		await process_frame
	_expect( not glow.visible and glow.energy == 0, "XP glow fades away through a reward pause and stops processing")
	paused = false
	audio.play_pickup()
	_expect(glow.pitch == 1 and is_equal_approx(glow.peak, 0.18), "a gap resets both audible pitch and visual brightness")
	game.level_manager.coin_number = 50000
	game.level_manager._process(0)
	_expect(game.level_manager.progress_bar.value == 50 and game.level_manager.progress_bar.modulate == Color.WHITE, "new HUD glow preserves exact progress and avoids unbounded level-color modulation")
	var expired: Node = game.spawn_healing_orb(Vector2(80, 90), 5)
	expired.set_physics_process(false)
	lights._process(0.11)
	expired.free()
	enemy.free()
	_expect( not lights._visible(expired) and not lights._visible(enemy), "cached pickups/targets may disappear between source refresh and drawing without dereferencing freed objects")
	await process_frame
	await process_frame
	drone.queue_free()
	await process_frame
	await process_frame
	_expect(lights._drones.is_empty(), "source deletion unregisters beam lights synchronously")
	main.show_main_menu()
	_expect( not lights._running and lights._bullets.is_empty() and lights._drones.is_empty() and not glow.visible, "return clears all cached sources and XP illumination")
	await main._launch_run(&"lighting")
	_expect(main.game.gun_weapon.level == 3 and main.game.drone_controller.level == 3 and main.game._healing_actors.size() > 0, "real lighting Debug equips the intended attack and pickup examples")
	main.show_main_menu()
	if failures.is_empty(): print("COMBAT LIGHTING OK: planted feet, visibility, guardian priority, trial opacity, weather crossfade, fixed batches, drone/gun, light caps, XP glow, deletion/Debug/return")
	else:
		for message in failures: push_error(message)
	paused = false
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
