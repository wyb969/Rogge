extends SceneTree

# godot --headless --fixed-fps 60 --script res://tools/benchmark_legacy_melee.gd
# Append -- --include-new for the three new weapons and a separate spear tip sample.
# Same external script can be used with --main-pack <old.pck>. Real timers, Area2D
# contacts, forged cards and weapon physics. No crits, resistances or proc damage.
const IDS := ["axe_up", "circle_up", "draw_slash", "thorn_whip", "light_thorn"]
const SECONDS := 30
const HZ := 60

class Dummy extends StaticBody2D:
	var hits := {}
	var damage := {}
	var sources := {}
	var current_melee_id := ""
	func apply_hit(hit: Dictionary) -> void:
		var source: Node = hit.source
		var id: String = sources.get(source, sources.get(source.get_parent(), ""))
		if id == "melee": id = current_melee_id
		if id.is_empty():
			push_error("Unexpected hit by " + str(source))
			return
		hits[id] = hits.get(id, 0) + 1
		damage[id] = damage.get(id, 0.0) + hit.damage

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var passed := true
	for rank in [1, 5]:
		var result: bool = await _sample(rank)
		passed = passed and result
		if "--include-new" in OS.get_cmdline_user_args():
			for weapon in ["twin_fangs","star_maul","cloud_pike"]:
				result = await _sample(rank,weapon)
				passed = passed and result
				if weapon == "cloud_pike":
					result = await _sample(rank,weapon,125)
					passed = passed and result
	quit(0 if passed else 1)

func _sample(rank: int, weapon := "", distance := 40) -> bool:
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.current_level = rank
	# Accelerated combat outruns the audio driver's real-time mix queue.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stream = null
	game.start_game(true)
	game.spawner.stop_run()
	game.weather.stop()
	game.clear_enemies()
	var target := Dummy.new()
	target.sources = {
		game.hand_weapon: "axe_up", game.circle_weapon: "circle_up",
		game.draw_slash: "draw_slash", game.arcane_weapons: "thorn_whip",
		game.light_thorn: "light_thorn"
	}
	var equipped := IDS if weapon.is_empty() else [weapon]
	if not weapon.is_empty():
		target.sources = {game.melee_weapons:"melee"}
		target.current_melee_id = weapon
	for child in game.get_children():
		if not target.sources.has(child): child.process_mode = Node.PROCESS_MODE_DISABLED
	game.light_thorn._rng.seed = 73081
	for id in equipped:
		for step in rank: game._on_upgrade_selected(id)
	target.collision_layer = 8
	target.collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	var collider := CollisionShape2D.new()
	collider.shape = circle
	target.add_child(collider)
	target.add_to_group("EnemyGroup")
	game.add_child(target)
	target.global_position = game.player.global_position + Vector2(distance, 0)
	var elapsed := 0.0
	var passed := true
	for tick in SECONDS * HZ:
		await physics_frame
		elapsed += game.get_physics_process_delta_time()
	if not is_equal_approx(elapsed, SECONDS) or not game.variety._battle_active():
		push_error("Expected 30 combat seconds. Run with --fixed-fps 60.")
		passed = false
	print("MELEE rank=%d seconds=%.2f distance=%d dummy_radius=8" % [rank, elapsed, distance])
	for id in equipped:
		var damage: float = target.damage.get(id, 0.0)
		print("  %s hits=%d damage=%.1f DPS=%.2f" % [id, target.hits.get(id, 0), damage, damage / elapsed])
		if damage <= 0 or game.equipment_panel.get_level(id) != rank:
			push_error("Missing rank or hits for " + id)
			passed = false
	game.end_game()
	game.queue_free()
	await process_frame
	await process_frame
	return passed
