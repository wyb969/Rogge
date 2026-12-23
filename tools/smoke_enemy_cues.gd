extends SceneTree

# Set ROGGE_CAPTURE_DIR for optional color and luminance captures under a real renderer.
var game: Node
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value: failures.append(message)

func _actor(file: String, at: Vector2) -> Node:
	var enemy: Node = load("res://scenes/enemy_shell.tscn").instantiate()
	var data: Resource = load("res://resource/" + file + ".tres")
	enemy.set_enemy_data(data)
	enemy.set_player_ref(game.player)
	game.spawner._monster_art.apply(enemy, 1, data)
	game.add_child(enemy)
	enemy.global_position = at
	enemy.set_physics_process(false)
	return enemy

func _take(name: String) -> void:
	var destination := OS.get_environment("ROGGE_CAPTURE_DIR")
	if destination == "":
		await process_frame
		return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	check(shot.save_png(destination + "/cues-" + name + ".png") == OK, "color capture")
	shot.convert(Image.FORMAT_L8)
	check(shot.save_png(destination + "/cues-" + name + "-luma.png") == OK, "luminance capture")

func _check_airborne_hit() -> void:
	var enemy := _actor("Enemy_1", Vector2(900, 900))
	enemy.health = 500
	enemy.apply_terrain_impulse(Vector2(180,0))
	enemy._process(0.13)
	var age: float = enemy.terrain_impulse.visual_age
	enemy.apply_hit({"damage":2.0, "direction":Vector2.RIGHT, "hitstop":false})
	check(enemy.is_processing(), "direct damage cannot strand an airborne enemy")
	enemy.terrain_impulse.tick(enemy, 0.3)
	enemy.set_poison_exposure(true, 0.5, Color(1,0.7,1))
	enemy.apply_hit({"damage":2.0,"effect":"poison","from_status":true})
	check(enemy.is_processing() and enemy.terrain_impulse.left == 0, "poison keeps the visual tail alive after movement stops")
	check(enemy.sprite_2d.self_modulate == Color(1,0.7,1), "airborne hit preserves poison tint")
	check(enemy.terrain_impulse.visual_age == age, "hit effects do not advance or restart the flight")
	enemy._process(0.31)
	enemy._process(0.14)
	check(not enemy.terrain_impulse.is_active() and not enemy.is_processing(), "landing releases idle processing")
	enemy.queue_free()

func _run() -> void:
	root.size = Vector2i(1200, 800)
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.add_to_group("game")
	game.variety.begin_run()
	game.enemy_attacks.begin_run()
	await process_frame
	game.weather.stop()
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.get_node("HandWeapon").hide()
	game.get_node("CircleWeapon").hide()
	_check_airborne_hit()
	var field: Node = game.enemy_attacks
	field._last_warning = Time.get_ticks_msec() + 10000 # Silent, visual-only fixture.
	var player_z: int = game.player.get_node("AnimatedSprite2D").z_index
	check(field._telegraphs.z_index < player_z and field.z_index == 13 and field.z_index > player_z, "warnings go below the player and shots above")
	var dasher := _actor("Enemy_5", Vector2(-165, -30))
	dasher.dash_windup = 0.13
	dasher.dash_dir = Vector2(1, -0.3).normalized()
	dasher._dash_surface_scale = 1.25
	var hunter := _actor("Enemy_5", Vector2(-168, 60))
	hunter.dash_windup = 0.34
	hunter.dash_dir = Vector2(1, 0.25).normalized()
	hunter.pocket_shrink(2.0)
	hunter.set_poison_exposure(true, 0.5, Color(1,0.7,1))
	var tank := _actor("Enemy_3", Vector2(118, 77))
	tank.slam_windup = 0.12
	var shooter := _actor("Enemy_4", Vector2(30, -30))
	shooter.shot_windup = 0.04
	var dart: Node = load("res://scenes/enemy_projectile.tscn").instantiate()
	game.add_child(dart)
	dart.launch(Vector2(54, 44), Vector2(-1,-0.2), 150, 37, shooter.marker_color)
	dart.set_physics_process(false)
	var wind: Node = load("res://scenes/wind_blade.tscn").instantiate()
	game.add_child(wind)
	wind.launch(Vector2(-30, -72), Vector2(1, 0.1), 145, 48, shooter.marker_color)
	wind.set_physics_process(false)
	game.player.global_position = Vector2(137, -50)
	var spore = field.cast(_actor("SporeBomber", Vector2(37, -92)), &"mortar")
	game.player.global_position = Vector2(60, 85)
	var slash = field.cast(_actor("BladeMantis", Vector2(-31, 84)), &"cleave")
	game.player.global_position = Vector2(0,-8)
	var blade = field.cast(_actor("BoomerangImp", Vector2(177, 11)), &"boomerang")
	game.player.global_position = Vector2.ZERO
	game.player.get_node("Camera2D").force_update_scroll()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for slot in [spore, slash, blade]:
		slot.age = slot.windup * 0.65
		slot.previous_age = slot.age
	var marks: Script = load("res://script/enemy_cues.gd")
	for texture in [marks.foot, marks.star, marks.seed_orb, marks.blade, marks.bolt, marks.wind]:
		check(texture.get_width() <= 32 and texture.get_height() <= 25, "bounded shared stamp size")
	check(is_equal_approx(dasher._contact_reach() + dasher.DASH_CONTACT_BONUS, 30.0), "dash warning reach")
	check(is_equal_approx(hunter._contact_reach() + hunter.DASH_CONTACT_BONUS, 19.0), "shrunk warning reach")
	check(hunter.status_move_scale() == 0.5 and hunter.dash_speed == 260, "slow only affects current dash travel")
	check(dasher.dash_warning_locked() and not hunter.dash_warning_locked(), "aim vs locked phase")
	check(tank.SLAM_CONTACT_RADIUS == 48 and tank.TANK_SLAM_WINDUP == 0.36 and shooter.SHOT_WINDUP == 0.2, "legacy warning clocks")
	await _take("charge")
	for slot in [spore, slash, blade]:
		check(is_equal_approx(slot.age, slot.windup * 0.65), "drawing preserves attack age")
		slot.age = slot.windup + (slot.leg * 1.57 if slot == blade else 0.09)
		slot.previous_age = slot.age
	wind._physics_process(0.1)
	check(is_equal_approx(wind.global_position.distance_to(Vector2(-30,-72)),14.5), "wind art follows existing projectile speed")
	field._refresh_visuals()
	await _take("release")
	check(field.attempted_hits == 0 and dart.life == 2.7, "visual updates never commit a hit")
	dasher.apply_electric_stun(0.6)
	tank.apply_airflow(Vector2.ZERO, 0.2)
	shooter.apply_blast_impulse(Vector2.ZERO, 0.2)
	check(dasher.dash_windup == 0 and tank.slam_windup == 0 and shooter.shot_windup == 0, "control clears windups")
	field.clear_combat_effects()
	game.queue_free()
	Input.set_custom_mouse_cursor(null)
	await process_frame
	for failure in failures: push_error(failure)
	if failures.is_empty(): print("ENEMY CUES OK")
	quit(0 if failures.is_empty() else 1)
