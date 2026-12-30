extends SceneTree
## Exercise the shared spark pool without depending on graphics hardware.

class Target extends Node2D:
	var hits: Array[Dictionary] = []
	func apply_hit(hit: Dictionary) -> void: hits.append(hit)

var failures: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _check_arc(chain: Node2D, start: Vector2, end: Vector2) -> void:
	check(chain.line_lifetime == 0.14 and chain.jump_delay == 0.08, "gun chain timing")
	check(chain.ARC.get_size() == Vector2(1536, 256), "eight gun arc poses per band")
	check(chain._axes[0].origin.is_equal_approx(start) and chain._bands[0] == 2, "bullet creates a short arc")
	var span: float = chain.SPANS[chain._bands[0]]
	check((chain._axes[0] * Vector2(span, 0)).is_equal_approx(end), "bullet connects exact strike points")
	for pose in 8:
		var left := 0.14 * (1.0 - (pose + 0.5) / 8.0)
		check(chain._pose(left) == pose, "pulse pose %d" % pose)
	# Exercise a different direction and length at every insertion, wrapping the ring.
	var sizes := [156.0, 70.0, 34.0, 9.0, 0.0]
	for i in 25:
		var a := Vector2(465.5, -118.25)
		var b: Vector2 = a + Vector2.RIGHT.rotated(i * 0.71) * sizes[i % 5]
		var slot: int = chain._next_link
		chain.draw_line_between(a, b)
		var axes: Transform2D = chain._axes[slot]
		var band: int = chain._bands[slot]
		check(band == i % 5 and axes.is_finite() and absf(axes.determinant()) > 0.0, "short arcs never degenerate")
		check(axes.origin.is_equal_approx(a) and (axes * Vector2(chain.SPANS[band], 0)).is_equal_approx(b), "world anchors")
		check(is_equal_approx(axes.y.length(), 1.0), "distance does not stretch the filament width")
	check(chain._axes.size() == 8 and chain._bands.size() == 8 and chain.get_child_count() == 0, "fixed arc slots")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for frame in 4: await process_frame
	await main._launch_run(&"", {"cards":[]})
	var game: Node = main.game
	game.spawner.stop_run()
	game.weather.stop()
	var fx: Node = game.combat_feedback
	var gun: Node = game.gun_weapon
	gun.set_forged_rank(3, {"lo":41, "hi":41})
	fx.start()
	gun.shoot()
	var shot: Node = game.effect_container.get_child(-1)
	for node in [gun, shot]:
		check(node.find_children("*", "CPUParticles2D", true, false).is_empty(), "no local emitters")
	check(not shot.has_node("LightingChain") and shot.life_left == 3.0, "lean projectile, original lifetime")
	var flash: Sprite2D = gun.muzzle_flash
	check(flash.visible and is_equal_approx(flash.global_scale.x * flash.texture.get_width(), 20.48), "muzzle world size")
	check(fx.shards.size() == 2, "shells use the pool")
	gun._process(0.05)
	check(flash.visible, "flash lasts through 50 ms")
	gun._process(0.011)
	check(not flash.visible, "flash retires at 60 ms")
	var first := Target.new()
	var second := Target.new()
	second.position.x = 40.0
	for enemy in [first, second]:
		enemy.add_to_group(&"EnemyGroup")
		game.add_child(enemy)
	shot._on_body_entered(first)
	shot._on_body_entered(first)
	check(first.hits.size() == 1 and first.hits[0].damage == 41 and not first.hits[0].hitstop, "one direct hit without hitstop")
	check(second.hits.size() == 1 and second.hits[0].effect == "lightning", "real lightning chain still fires")
	if not second.hits.is_empty():
		check(second.hits[0].damage == shot.lightning_damage and not second.hits[0].hitstop, "original secondary hit")
		_check_arc(second.hits[0].source, first.global_position, second.global_position)
	check(fx.shards.size() == 8 and shot.pierce == 5, "one burst and one pierce per target")
	var impact: Color = fx.shards.back().color
	shot._physics_process(0.4)
	shot.has_lightning = false
	for i in fx.MAX_BURSTS_PER_FRAME: fx.spray(Vector2.ZERO, Vector2.UP, Color.WHITE, 1, 50)
	var suppressed: int = fx.suppressed
	shot._on_body_entered(second)
	check(fx.suppressed == suppressed + 1, "spark budget can suppress an impact without cancelling the hit")
	check(second.hits.size() == 2 and is_equal_approx(shot.life_left, 0.2), "later hits do not extend first-contact lifetime")
	shot._physics_process(0.201)
	check(shot.is_queued_for_deletion(), "piercing projectile retires independently of sparks")
	gun.set_forged_rank(0, {})
	first.free()
	second.free()
	await process_frame

	var trial: Node = game.trials
	trial.begin("demon")
	var original: Array[Dictionary] = trial.demon_loadout.stolen
	var stolen: Array[Dictionary] = [{"id":"gun_up", "level":3}]
	trial.demon_loadout.stolen = stolen
	trial.start_attempt()
	trial.demon_loadout.stolen = original
	var rig: Node = trial.enemy.arsenal
	var proxy: Node = rig.target
	fx.start()
	rig.gun_weapon.shoot()
	var reflected: Node = rig.get_node("EffectContainer").get_child(-1)
	var hp: float = game.player.player_health
	reflected._on_body_entered(proxy)
	check(game.player.player_health < hp and not reflected.is_in_group("player_projectile"), "mirror hits the hero")
	check(fx.shards.size() >= 8 and fx.shards[2].color != impact, "mirror has a distinct shared impact")
	rig.gun_weapon.cool_down = true
	rig.gun_weapon.shoot()
	var airborne: Node = rig.get_node("EffectContainer").get_child(-1)
	trial.reset()
	hp = game.player.player_health
	airborne._on_body_entered(proxy)
	check(airborne.hit_enemies.is_empty() and game.player.player_health == hp, "after retirement an in-flight round cannot connect")
	await process_frame
	await process_frame
	check(not is_instance_valid(reflected) and not is_instance_valid(airborne), "mirror projectiles leave with their owner")
	game.end_game()
	main.queue_free()
	var audio: Node = root.get_node("AudioManager")
	audio.stop_bgm()
	audio.stop_gun_audio()
	audio.hurt_audio_player.stop()
	for frame in 12: await process_frame
	for failure in failures: push_error(failure)
	print("GUN FEEDBACK ", checks, " checks, failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
