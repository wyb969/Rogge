extends SceneTree

# Fixed inventory, independent draft stream, no picks. This measures the chance
# to see the missing part over a six-level window, not a playthrough win rate.
const WINDOWS := 1000
const PICKS := 6
const STARTER := preload("res://script/starter_lottery.gd")
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok and message not in failures: failures.append(message)

func _run() -> void:
	root.size = Vector2i(900,600)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.add_to_group("game")
	game.forge.begin(game, true)
	await process_frame
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var menu: Node = game.pause_menu
	var panel: Node = game.equipment_panel
	panel.reset_equipment(false)
	for id in ["gun_up", "drone_up", "pickup_up", "rune_bolt"]:
		panel.set_card_count(id, 1)
	panel.set_card_count("axe_up", 2)
	menu._draft_rng.seed = 561497
	seed(7431)
	var reference := randi()
	seed(7431)
	var bomb_windows := 0
	var pulse_windows := 0
	var repeats := 0
	var milestone := 0
	var seen := {}
	for sample in WINDOWS:
		menu._offered.clear()
		var bomb := false
		var pulse := false
		for pick in PICKS:
			var ids: Array = []
			var owned := 0
			for item in menu._draw_upgrades(3, [], menu._offered):
				if item.id in menu._offered: repeats += 1
				if item.id == "bomb": bomb = true
				if item.id == "pulse_aura": pulse = true
				if item.id == "axe_up": milestone += 1
				if panel.get_level(item.id) > 0: owned += 1
				seen[item.id] = true
				check(item.id not in ids, "each hand contains distinct cards")
				ids.append(item.id)
			check(ids.size() == 3 and owned in [1,2], "progress and discovery remain available")
			menu._offered = ids
		if bomb: bomb_windows += 1
		if pulse: pulse_windows += 1
	check(randi() == reference, "the draft never consumes combat RNG")
	check(seen.size() == menu.upgrade_pool.size(), "the whole pool is reachable")
	print("DRAFT samples=", WINDOWS, "x", PICKS, " arsenal=", bomb_windows, " prism=", pulse_windows, " repeats=", repeats, " milestone=", milestone, " unique=", seen.size())
	check(bomb_windows in range(430, 740) and pulse_windows in range(350, 740), "a set is favored without being guaranteed")
	check(repeats < 100, "fresh choices on consecutive levels")
	check(milestone > 1600 and milestone < 3000, "third-rank upgrades favored without dominating")

	menu.reset_draft()
	menu.rerolls = menu.MAX_REROLLS
	menu.show_upgrade_options()
	var dealt := {}
	for hand in range(4):
		if hand > 0: menu._on_reroll()
		for id in menu._offered:
			check(not dealt.has(id), "no recycling across all rerolls of the same draft")
			dealt[id] = true
	check(dealt.size() == 12, "all three rerolls yield new cards")
	paused = false
	menu.visible = false
	menu.reset_draft()
	panel.reset_equipment(false)
	panel.set_card_count("pickup_up", 2)
	for i in 60:
		var attack := false
		for option in menu._draw_upgrades(3, [], menu._offered):
			if option.id in STARTER.WEAPONS or option.id in game.forge.OTHER_ATTACKS: attack = true
		check(attack, "sacrificing the final attack leaves a way to recover")
	_check_waves(game.spawner)
	if failures.is_empty(): print("DRAFT PACING OK")
	for issue in failures: push_error(issue)
	quit(0 if failures.is_empty() else 1)

func _check_waves(spawner: Node) -> void:
	seed(1382)
	var radius := 0.0
	for i in 360:
		var pos: Vector2 = spawner.get_random_position(i * TAU / 360)
		radius += pos.distance_to(spawner.player.global_position)
	print("Opening mean radius=", radius / 360)
	check(radius / 360 < 515, "first contacts move closer to the visible edge")
	for stage_index in range(1,7):
		var level: int = [2,5,8,12,16,20][stage_index-1]
		spawner.stage = stage_index
		spawner.current_level = level
		spawner._stage_seconds = 0.0
		spawner._wave_remainder = 0.0
		var opening := 0
		var total := 0
		# Potential regular spawns in a 30s window at a fixed level, without
		# culling, elite spawns, boss locks, or the simultaneous alive cap.
		while spawner._stage_seconds < 30.0:
			spawner._apply_spawn_pressure()
			spawner._stage_seconds += spawner.timer.wait_time
			if spawner._stage_seconds > 30.0: break
			var wave: int = spawner._calc_wave_size()
			check(wave >= 1 and wave <= (5 if stage_index == 1 else 7), "wave size bounded")
			if spawner._stage_seconds <= 10.0: opening += wave
			total += wave
		print("WAVE stage=", stage_index, " lv=", level, " first10=", opening, " total30=", total)
		if stage_index == 1: check(total >= 32 and total <= 42, "first level is no longer a single-file queue")
		if stage_index == 2: check(opening <= 25 and total >= 81 and total <= 110, "second-stage arrival eases in")
	spawner.stage = 3
	spawner._stage_seconds = 7200.0
	spawner._apply_spawn_pressure()
	check(spawner.max_enmey_count < 60, "endless crowd budget stays bounded")
	spawner._mini_spawned = true
	spawner._mini_cleared = false
	spawner.spawn(Vector2(200,0), false)
	var before := get_node_count_in_group("EnemyGroup")
	spawner._on_timer_timeout()
	spawner._on_elite_timeout()
	check(before == 1 and get_node_count_in_group("EnemyGroup") == before, "guardian retains existing minions and blocks new waves")
	spawner._mini_cleared = true
	spawner._mini_reward_claimed = true
	spawner._on_timer_timeout()
	check(get_node_count_in_group("EnemyGroup") > before, "horde resumes after reward")
