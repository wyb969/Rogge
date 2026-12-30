extends SceneTree

# Sample real weapon contacts with a frozen clock. The multiplier deliberately
# changes without re-equipping any weapon, including immediately after the song.
class Target extends StaticBody2D:
	var hits := 0
	var amount := 0.0
	var whip_root_left := 0.0
	func apply_whip_root(seconds: float) -> bool:
		whip_root_left = seconds
		return true
	func apply_hit(hit: Dictionary) -> void:
		hits += 1
		amount += hit.damage

var game: Node
var target: Target
var checks := 0
var errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok: errors.append(label)

func _take(label: String, expected: float) -> void:
	_expect(target.hits == 1 and is_equal_approx(target.amount, expected),
		"%s at ×%.3f expected one hit for %.3f, got %d for %.3f" % [
			label, game.player.melee_multiplier, expected, target.hits, target.amount])
	target.hits = 0
	target.amount = 0.0

func _sample(multiplier: float) -> void:
	_expect(is_equal_approx(game.player.melee_multiplier, multiplier), "live speaker ×%.2f" % multiplier)
	var origin: Vector2 = game.player.global_position
	var axe: Node = game.hand_weapon
	axe.relative_pos = Vector2.ZERO
	axe.start_attack()
	axe._physics_process(1.05)
	_take("outbound axe", 14.0 * multiplier)
	axe._physics_process(1.05)
	_take("returning axe", 14.0 * multiplier)
	var book: Node = game.circle_weapon.get_child(0)
	book._on_area_2d_body_entered(target)
	_take("orbiting book", 8.0 * multiplier)
	var slash: Node = game.draw_slash
	slash._physics_process(2.0)
	slash._physics_process(0.1)
	_take("draw slash", 42.0 * multiplier)
	var lash: Node = game.light_thorn
	lash.clear_combat_effects()
	_expect(lash.cast(), "light lash can cast")
	for i in range(lash.LINKS+1):
		lash.previous[i] = origin + Vector2(i*8, -10)
		lash.points[i] = origin + Vector2(i*8, 10)
	lash._sweep(lash.previous, lash.points)
	_take("light lash", 38.0 * multiplier)
	lash.clear_combat_effects()
	var melee: Node = game.melee_weapons
	var base := {"twin_fangs":14.0, "star_maul":66.0, "cloud_pike":25.0}
	for id in base:
		melee.clear_combat_effects()
		for key in melee.IDS: melee.cooldowns[key] = 5.0
		melee.cooldowns[id] = 0.0
		_expect(melee.cast(id), id + " can cast")
		melee._physics_process(0.30)
		_take(id, base[id] * multiplier)
	var arcane: Node = game.arcane_weapons
	arcane.clear_combat_effects()
	target.whip_root_left = 0.0
	_expect(arcane.cast("thorn_whip") and target.hits==0,"thorns travel before applying melee damage")
	arcane.whips.advance(0.24,false)
	_take("thorn whip", 32.0 * multiplier)
	_expect(is_equal_approx(target.whip_root_left,0.9),"melee multiplier leaves root time unchanged")
	_expect(arcane.cast("lightning_whip") and target.hits==0,"lightning has a windup")
	arcane.whips.advance(0.36,false)
	_take("uncharged lightning whip", 40.0 * multiplier)
	arcane.cast("pulse_aura")
	_take("aura is unaffected", 8.0)
	arcane.cast("rune_bolt")
	arcane._physics_process(0.18)
	_take("rune projectile is unaffected", 18.0)
	var bullet: Node = load("res://scenes/bullet.tscn").instantiate()
	game.effect_container.add_child(bullet)
	bullet.has_lightning = false
	bullet.setBulletDemage(24)
	bullet._on_body_entered(target)
	_take("gunshot is unaffected", 24.0)

func _check_sides() -> void:
	# A single fist used to buff all damage on one side and nerf the other.
	game._on_upgrade_selected("left_fist")
	var enemy: Node = load("res://scenes/enemy_shell.tscn").instantiate()
	enemy.set_enemy_data(load("res://resource/Enemy_1.tres"))
	enemy.set_player_ref(game.player)
	game.add_child(enemy)
	enemy.health = 1000
	enemy.defense = 0.25
	var boss: Node = load("res://scenes/boss.tscn").instantiate()
	boss.set_player(game.player)
	game.add_child(boss)
	boss.rush_timer.stop()
	boss.last_hitstop_msec = Time.get_ticks_msec() + 100000
	for side in [-1,1]:
		enemy.global_position = game.player.global_position + Vector2(40*side,0)
		boss.global_position = enemy.global_position
		var hp: float = enemy.health
		enemy.apply_hit({"damage": 20.0, "hitstop":false})
		_expect(is_equal_approx(hp-enemy.health,15.0), "ordinary direct damage neutral on both sides")
		_expect(is_equal_approx(enemy.get_status_echo_damage(20),15.0), "ordinary poison unaffected")
		hp = boss.boss_current_health
		boss.apply_hit({"damage":20.0, "hitstop":false})
		_expect(is_equal_approx(hp-boss.boss_current_health,20.0), "boss direct damage neutral on both sides")
		_expect(is_equal_approx(boss.get_status_echo_damage(20),20.0), "boss poison unaffected")

func _run() -> void:
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	# Multiple swings are sampled in one frame. Keep their stacked audio out
	# of the asynchronous mixer, which has its own dedicated regression.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stream = null
	root.get_node("AudioManager").weather_audio._playback_allowed = false
	game.start_game()
	game.weather.stop()
	game.spawner.stop_run()
	game.clear_enemies()
	game.player.set_physics_process(false)
	game.hand_weapon.get_node("AttackTimer").stop()
	game.circle_weapon.set_process(false)
	for id in ["draw_slash","light_thorn","thorn_whip","lightning_whip","rune_bolt","pulse_aura","twin_fangs","star_maul","cloud_pike"]:
		game._on_upgrade_selected(id)
	for weapon in [game.draw_slash,game.light_thorn,game.melee_weapons,game.arcane_weapons]:
		weapon.set_physics_process(false)
	target = Target.new()
	target.collision_layer = 8
	target.collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = 6
	var collider := CollisionShape2D.new()
	collider.shape = shape
	target.add_child(collider)
	target.add_to_group("EnemyGroup")
	game.add_child(target)
	target.global_position = game.player.global_position + Vector2(40,0)
	await physics_frame
	await physics_frame
	_sample(1.0)
	game._on_upgrade_selected("dragon_amp")
	_sample(1.3)
	game.dragon_fists._physics_process(1.01)
	_sample(1.5)
	game.dragon_fists._physics_process(6.05)
	_sample(1.3)
	game.dragon_fists.reset()
	_sample(1.0)
	_check_sides()
	game.end_game()
	game.queue_free()
	root.get_node("AudioManager").stop_bgm()
	# The mixer drains in wall time even when --fixed-fps advances a whole
	# simulated second in a few milliseconds. Retire the same-frame samples.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	if errors.is_empty(): print("MELEE AMPLIFIER OK: %d checks covering 9 melee weapons, gun, rune, aura, player sides and poison" % checks)
	for error in errors: push_error(error)
	quit(0 if errors.is_empty() else 1)
