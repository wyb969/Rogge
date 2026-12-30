extends SceneTree
## Godot 4.7 --headless --rendering-method gl_compatibility --script res://tools/smoke_beast_resolve.gd
var errors: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func _run() -> void:
	var model = load("res://script/beast_resolve.gd")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await main._launch_run(&"", {"cards":["gun_up","thorn_whip","lightning_whip","light_thorn"]})
	var game: Node = main.game
	var hero: Node = game.player
	var sample = model.new()
	sample.configure(game, 3)
	check(sample.health_scale == 1.0, "small starter kit keeps default HP")
	check(sample.guard_damage(300.0, false) == 300.0, "starter hits are not penalized")
	check(sample.strike_power(65.0) > 65.0, "opening tide strike is dangerous")
	check(sample.guard_damage(100.0, true) == 125.0, "starter kits also benefit from a punish")
	hero.apply_level_growth(22)
	for i in 4:
		for id in ["gun_up","thorn_whip","lightning_whip","light_thorn"]: game._on_upgrade_selected(id)
	sample.configure(game, 6)
	var old_health: float = sample.health_scale
	var old_hit: float = sample.strike_power(89.0)
	check(old_health > 1.0, "forged weapons raise boss HP")
	game._on_upgrade_selected("critical_glasses")
	check(sample.health_scale == old_health, "in-fight changes do not rescale an existing boss")
	sample.configure(game, 6)
	check(sample.health_scale > old_health and sample.strike_power(89.0) == old_hit, "permanent critical power affects HP only")
	old_health = sample.health_scale
	game._on_upgrade_selected("shield_up")
	game._on_upgrade_selected("regen_up")
	hero.player_health = 2.0
	hero.beast_damage_scale = 0.1
	hero.gain_jade_shield(300.0)
	hero.melee_multiplier = 1.5
	sample.configure(game, 6)
	check(sample.health_scale == old_health and sample.strike_power(89.0) == old_hit, "wounds, temporary buffs, shields and utility cards excluded")
	hero.damage_reduction = 0.35
	sample.configure(game, 6)
	var armored: float = sample.strike_power(89.0)
	check(armored > old_hit and armored * 0.65 < old_hit, "armor still lowers damage taken")
	var fraction: float = armored / hero.max_player_health
	hero.apply_rest_max_hp(300.0)
	sample.configure(game, 6)
	check(sample.strike_power(89.0) > armored and sample.strike_power(89.0) / hero.max_player_health < fraction, "health still increases survival")
	check(sample.health_scale == old_health, "durability affects strikes only")
	for stage in range(3, 7):
		sample.configure(game, stage)
		var other = model.new()
		other.configure(game, stage)
		var burst: float = sample.guard_damage(12000.0, false)
		check(burst >= 2400.0 and burst < 6000.0, "large burst mitigated within limits")
		check(sample.reduction() > 0.0 and sample.reduction() <= 0.80, "bounded visible protection")
		check(other.pressure == 0.0 and other.reduction() == 0.0, "separate bodies have independent defense")
		var split := 0.0
		for i in 40:
			split += other.guard_damage(275.0, false)
			split += other.guard_damage(25.0, false)
		check(is_equal_approx(split, burst), "same-tick packet split preserves damage")
		var before: float = sample.pressure
		check(sample.guard_damage(500.0, true) == 625.0 and sample.pressure == before, "exposure ignores and does not build guard")
		check(sample.guard_damage(0.0, false) == 0.0 and sample.pressure == before, "blocked hits never build guard")
		for i in 120: sample.tick(1.0/60.0)
		other.tick(2.0)
		check(is_equal_approx(sample.pressure, other.pressure), "elapsed-time decay independent of frame count")
		var hot: float = sample.guard_damage(100.0, false)
		sample.tick(10.0)
		check(sample.guard_damage(100.0, false) > hot, "delayed attacks recover effectiveness")
		sample.configure(game, stage)
		check(sample.pressure == 0.0 and sample.reduction() == 0.0, "restart clears accumulated pressure")
		check(sample.guard_damage(1000000.0, false) > 100000.0, "no damage cap or health lock")
	game.equipment_panel.set_card_count("gun_up", 100)
	sample.configure(game, 6)
	check(is_equal_approx(sample.health_scale, 2.4), "extreme weapon ranks cannot scale HP indefinitely")
	main.queue_free()
	for i in 3: await process_frame
	root.get_node("AudioManager").stop_bgm()
	for audio in root.find_children("*","AudioStreamPlayer",true,false): audio.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for error in errors: push_error(error)
	print("BEAST RESOLVE ", "OK " if errors.is_empty() else "FAIL ", checks, " checks, failures=", errors.size())
	quit(0 if errors.is_empty() else 1)
