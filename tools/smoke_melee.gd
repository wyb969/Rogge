extends SceneTree

# Run with Godot --headless --rendering-method gl_compatibility --script res://tools/smoke_melee.gd
const IDS := ["twin_fangs", "star_maul", "cloud_pike"]
const BASE_HP := 10000.0
var checks := 0
var failures: Array[String] = []
var game: Node
var melee: Node
var targets: Array[Node2D] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func isolate(run: Node) -> void:
	game = run
	melee = game.melee_weapons
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	game.weather.stop()
	game.player.set_physics_process(false)
	game.variety._courier_left = 99999
	for path in ["HandWeapon", "CircleWeapon", "Weapon", "DroneController", "MolotovController", "FreezeController"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED

func enemy(x: float, y := 0.0) -> Node2D:
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(game.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.add_to_group("EnemyGroup")
	game.add_child(actor)
	actor.global_position = game.player.global_position + Vector2(x,y)
	actor.set_physics_process(false)
	actor.health = BASE_HP
	actor.defense = 0.0
	targets.append(actor)
	return actor

func damage(actor: Node, expected: float, scenario: String) -> void:
	var actual: float = BASE_HP - actor.health
	check(absf(actual - expected) < 0.002, "%s expected %.3f damage, got %.3f" % [scenario,expected,actual])

# Advance actual controller physics deterministically without unrelated auto-attacks.
func hold() -> void:
	melee.set_physics_process(false)
	for id in IDS: melee.cooldowns[id] = 999.0

func clear_arena() -> void:
	melee.clear_combat_effects()
	hold()
	for actor in targets: actor.free()
	targets.clear()

func start(id: String) -> void:
	melee.cooldowns[id] = 0.0
	var casts: int = melee.casts
	check(melee.cast(id) and melee.casts == casts + 1, id + " begins one attack")
	var live: Dictionary = melee.forged_stats.get(id,melee.stats_for(id,melee.levels[id]))
	check(is_equal_approx(melee.cooldowns[id], live.interval), id + " cooldown matches live interval")
	check(not melee.cast(id) and melee.casts == casts + 1, id + " cannot restart during windup")

func draft_and_codex() -> void:
	var menu: Node = game.pause_menu
	var pool: Array = menu.upgrade_pool
	var book: Script = load("res://script/codex_data.gd")
	var entries: Array = book.entries()
	var lottery: Script = load("res://script/starter_lottery.gd")
	menu.upgrade_pool = pool.filter(func(item): return item.id in IDS)
	check(menu.available_upgrades().size() == 3, "all three melee cards draftable")
	for id in IDS:
		check(id in lottery.WEAPONS, id + " can start a run")
		var matching := entries.filter(func(item): return item.id == id)
		check(matching.size() == 1, id + " has one Codex entry")
		if matching.size() == 1:
			var item: Dictionary = matching[0]
			check(book.texture_for(item) != null and not item.detail.is_empty() and book.description(item,game).length() > 15, id + " has icon, detail and live preview")
		check(melee.levels[id] == 0 and not melee.cast(id), id + " is unowned before selection")
		menu.show_upgrade_options()
		for frame in 4: await process_frame
		check(paused and menu.h_box_container.get_child_count() == 3, id + " in three-card draft")
		for card in menu.h_box_container.get_children():
			if card.upgrade_id != id: continue
			var at: Vector2 = card.get_global_rect().get_center()
			var motion := InputEventMouseMotion.new()
			motion.position = at
			motion.global_position = at
			root.push_input(motion,true)
			for down in [true,false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = at
				click.global_position = at
				click.pressed = down
				root.push_input(click,true)
			break
		for frame in 3: await process_frame
		check(not paused and not menu.visible, id + " click resumes play")
		check(melee.levels[id] == 1 and game.equipment_panel.get_level(id) == 1, id + " selected once, shown on HUD")
	menu.upgrade_pool = pool
	clear_arena()

func blades() -> void:
	var front := enemy(28)
	var flank := enemy(27,38)
	var rear := enemy(-68)
	var far := enemy(-130)
	var hits: int = melee.hits
	for strike in 3:
		start("twin_fangs")
		melee._physics_process(0.07)
		damage(front, 14.0 * strike, "blade windup")
		melee._physics_process(0.01)
		check(melee.chain == (strike+1)%3, "blade chain counts strikes, not targets")
		melee._physics_process(0.2)
		var total := 52.5 if strike == 2 else 14.0 * (strike+1)
		damage(front, total, "one hit per swing")
		damage(flank, total, "forward arc cleaves")
		damage(rear, 24.5 if strike == 2 else 0.0, "only finisher reaches behind")
		damage(far, 0.0, "outside finisher range")
	check(melee.hits == hits + 7, "two cones and a 360-degree finisher")
	start("twin_fangs")
	melee._physics_process(0.25)
	for actor in targets: actor.global_position += Vector2(500,0)
	melee._physics_process(1.6)
	check(melee.chain == 0, "combo expires without hits")
	clear_arena()

func hammer() -> void:
	var origin: Vector2 = game.player.global_position
	var dodge := enemy(57)
	var edge := enemy(115)
	var late := enemy(200)
	var outside := enemy(170)
	start("star_maul")
	melee._physics_process(0.27)
	damage(dodge, 0.0, "no early hammer damage")
	game.player.global_position += Vector2(0,200)
	dodge.global_position += Vector2(0,-180)
	late.global_position = origin + Vector2(67,8)
	melee._physics_process(0.02)
	damage(late, 66.0, "landing area stays locked as attacker moves")
	damage(edge, 66.0, "body touching edge of blast")
	check(late._blast_velocity.x > 0.0, "hammer knocks ordinary enemies away from impact")
	melee._physics_process(0.4)
	damage(late, 66.0, "aftershock is cosmetic")
	damage(dodge, 0.0, "target can dodge locked blast")
	damage(outside, 0.0, "outside blast")
	game.player.global_position = origin
	clear_arena()

func pike() -> void:
	var near := enemy(28)
	var regular := enemy(83)
	var tip := enemy(84)
	var graze := enemy(110,14)
	var wide := enemy(90,47)
	var far := enemy(172)
	var rear := enemy(-68)
	tip.defense = 0.25
	start("cloud_pike")
	melee._physics_process(0.1)
	damage(near, 0.0, "thrust windup")
	game.player.melee_multiplier = 1.3
	melee._physics_process(0.02)
	damage(near, 32.5, "one amplifier bonus applied at impact after windup")
	damage(regular, 32.5, "pierces one pixel before the final third")
	damage(tip, 48.75, "first pixel of final third doubles damage, amplifier and defense apply once")
	melee._physics_process(0.4)
	damage(graze, 65.0, "blade edge intersects enemy body")
	damage(wide, 0.0, "outside thrust width")
	damage(far, 0.0, "outside thrust length")
	damage(rear, 0.0, "behind thrust")
	damage(near, 32.5, "retraction never doubles damage")
	game.player.melee_multiplier = 1.0
	clear_arena()

func body_edges() -> void:
	for id in IDS:
		var range_limit: float = {"twin_fangs":56.0, "star_maul":98.4, "cloud_pike":126.0}[id]
		var target := enemy(range_limit+8.5)
		melee.cooldowns[id] = 0.0
		check(not melee.cast(id), id + " requires body in acquisition range")
		target.global_position.x -= 1.0
		start(id)
		melee._physics_process(0.30)
		var base: float = melee.stats_for(id,1).damage
		damage(target, base*2 if id == "cloud_pike" else base, id + " acquires and hits at body edge")
		clear_arena()

func pause_and_cancel() -> void:
	var actor := enemy(45)
	start("star_maul")
	melee.set_physics_process(true)
	var cd: float = melee.cooldowns.star_maul
	paused = true
	for frame in 20: await physics_frame
	check(is_equal_approx(melee.cooldowns.star_maul, cd), "pause freezes attack clock")
	damage(actor, 0.0, "pending impact stays paused")
	melee.cooldowns.cloud_pike = 0.0
	check(not melee.cast("cloud_pike"), "pause blocks new attacks")
	hold()
	paused = false
	melee._physics_process(0.29)
	damage(actor, 66.0, "resume resolves pending strike once")
	clear_arena()
	actor = enemy(35)
	game.spawner._rest_open = true
	for id in IDS:
		melee.cooldowns[id] = 0.0
		check(not melee.cast(id), id + " cannot start during rest")
	game.spawner._rest_open = false
	for id in IDS: start(id)
	var hits: int = melee.hits
	game.variety.clear_combat_effects()
	hold()
	melee._physics_process(0.65)
	damage(actor, 0.0, "stage cleanup cancels all three pending impacts")
	check(melee.hits == hits and melee.chain == 0, "cleanup cancels hit and combo state")
	check(IDS.all(func(id): return melee.levels[id] == 1), "transition preserves ranks")
	clear_arena()

func rank_caps() -> void:
	var preview: Script = load("res://script/card_preview.gd")
	for id in IDS:
		game._on_treasure_claimed(id,3)
		check(melee.levels[id] == 4 and game.equipment_panel.get_level(id) == 4, id + " triple lottery")
		var rows: Array = preview.build(game,id).rows
		check(rows.size() >= 3 and rows[0].before == melee.stats_for(id,4).damage and rows[0].after == melee.stats_for(id,5).damage, id + " rank preview matches actual damage")
		game._on_treasure_claimed(id,3)
		game._on_upgrade_selected(id)
		check(melee.levels[id] == 5 and game.equipment_panel.get_level(id) == 5, id + " lottery and card rank capped")
		check(melee.stats_for(id,6) == melee.stats_for(id,5), id + " no hidden normal ranks")
	check(game.spawner._offense_cards == 15, "capped grants do not inflate enemy pressure")
	check(not game.pause_menu.available_upgrades().any(func(item): return item.id in IDS), "capped weapons removed from card pool")
	clear_arena()

func speed_trial() -> void:
	var trial: Node = game.trials
	trial.begin("speed")
	trial.start_attempt()
	var boss: Node2D = trial.enemy
	boss.global_position = game.player.global_position + Vector2(40,0)
	var hp: float = boss.boss_current_health
	var hits: int = melee.hits
	for id in IDS:
		melee.cooldowns[id] = 0.0
		check(not melee.cast(id), id + " cannot target a shielded speed boss")
	boss.trial_state = boss.TrialState.RECOVER
	boss._exposed = true
	for id in IDS: start(id)
	boss._exposed = false
	hold()
	melee._physics_process(0.3)
	check(boss.boss_current_health == hp and melee.hits == hits and melee.chain == 0, "shield closing mid-attack prevents damage and hit credit")
	clear_arena()
	boss._exposed = true
	for id in IDS: start(id)
	hold()
	melee._physics_process(0.3)
	check(boss.boss_current_health < hp and melee.hits == hits + 3, "all weapons can punish during the counter window")

	clear_arena()
	# At level five only the boss body reaches into the blades' 72-pixel range.
	boss.global_position = game.player.global_position + Vector2(93,0)
	var outside := enemy(85)
	hp = boss.boss_current_health
	start("twin_fangs")
	melee._physics_process(0.1)
	check(boss.boss_current_health < hp, "large boss in reach despite a nearer out-of-range enemy")
	damage(outside, 0.0, "ordinary enemy cannot borrow a boss hit radius")
	clear_arena()

func forging() -> void:
	var forge: RefCounted = game.forge
	var uids := {}
	check(forge.enabled, "rolled opening uses live forge")
	for id in IDS:
		check(melee.levels[id] == 1 and melee.forged_stats.has(id), id + " starter grants forged weapon")
		for rank in range(2,10):
			game._on_upgrade_selected(id)
			check(melee.levels[id] == rank and game.equipment_panel.get_level(id) == rank, id + " forge grant %d" % rank)
			check(game.player.orange_weapons.has(id) == (rank >= 9), id + " awakening threshold")
		var stats: Dictionary = melee.forged_stats[id]
		check(stats.damage > melee.stats_for(id,5).damage and stats.interval > 0.0, id + " forging scales beyond normal cap")
		check(forge.card_preview(id) != "—", id + " forged preview")
		clear_arena()
		var actor := enemy(32)
		start(id)
		hold()
		melee._physics_process(0.30)
		damage(actor, stats.damage, id + " battle uses forged damage")
		clear_arena()
	for card in forge.cards: uids[card.id] = card.uid
	forge.earn(500)
	forge.seal_stage()
	var target := enemy(32)
	for id in ["twin_fangs","star_maul"]: start(id)
	var result: Dictionary = forge.attempt(uids.cloud_pike,[uids.twin_fangs,uids.star_maul])
	check(result.ok and melee.levels.cloud_pike >= 26, "forge combines levels and keeps the surviving weapon")
	hold()
	melee._physics_process(0.4)
	damage(target, 0.0, "sacrifice cancels two pending attacks")
	for id in ["twin_fangs","star_maul"]:
		check(melee.levels[id] == 0 and not melee.forged_stats.has(id) and not game.player.orange_weapons.has(id), id + " sacrifice removes rank, stats and awakening")
	clear_arena()

func practice_runs(main: Node) -> void:
	for id in IDS:
		await main._launch_run(StringName(id))
		isolate(main.game)
		check(melee.levels[id] == 3 and melee.levels.values().count(0) == 2, id + " practice gives just this rank-three weapon")
		check(game.equipment_panel.get_level("axe_up") == 0 and game.equipment_panel.get_level("circle_up") == 0, id + " practice removes starters")
		check(melee.is_physics_processing(), id + " enables automatic attacks")
		for frame in 20: await physics_frame
		check(melee.casts >= 1 and melee.hits > 0, id + " practice connects automatically")
		game.end_game()

func _run() -> void:
	root.size = Vector2i(900,600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await main._launch_run(&"")
	isolate(main.game)
	await draft_and_codex()
	blades()
	hammer()
	pike()
	body_edges()
	await pause_and_cancel()
	rank_caps()
	speed_trial()
	game.end_game()
	check(melee.hits == 0 and melee.casts == 0 and melee.chain == 0, "end game clears attack state")
	await main._launch_run(&"",{"cards":IDS})
	isolate(main.game)
	forging()
	game.end_game()
	await practice_runs(main)
	await main._launch_run(&"")
	melee = main.game.melee_weapons
	check(melee.forged_stats.is_empty() and IDS.all(func(id): return melee.levels[id] == 0), "fresh run contains no stale equipment")
	main.game.end_game()
	root.get_node("AudioManager").stop_bgm()
	await create_timer(0.28,true,false,true).timeout
	if failures.is_empty(): print("MELEE OK: %d checks covering draft, Codex, lottery, geometry, timing, defense, trials, forge and reset" % checks)
	for message in failures: push_error(message)
	quit(0 if failures.is_empty() else 1)
