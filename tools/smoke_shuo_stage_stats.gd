extends SceneTree
## --headless --rendering-method gl_compatibility --script res://tools/smoke_shuo_stage_stats.gd
var errors: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: errors.append(label)

func _run() -> void:
	var stats = load("res://shuo/duel_stats.gd")
	var timing = load("res://shuo/timing.gd")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await main._launch_run(&"",{"cards":["gun_up"]})
	var g: Node = main.game
	var p: Node = g.player
	g.current_level = 8
	p.apply_level_growth(8)
	g._ensure_rest_hub()
	var duel = stats.new()
	duel.configure_inner_demon(g)
	var base_hp: float = duel.health
	var base_force: float = duel.force
	check(base_hp > 0 and base_hp < 500,"a mirror with one remaining weapon has a small base health pool")
	check(duel.absorb(4,false) <= 4.0 and duel.pressure == 4.0,"opening contact cannot amplify damage")
	var plain := roundi(112.0 * base_force / 0.13)
	check(plain > 0 and plain < p.max_player_health*0.2,"mirror base hit leaves room to recover")
	g._on_upgrade_selected("shield_up")
	g._on_upgrade_selected("regen_up")
	p.player_health = 1
	p.beast_damage_scale = 0.1
	p.gain_jade_shield(300.0)
	p.melee_multiplier = 1.5
	duel.configure_inner_demon(g)
	check(duel.health == base_hp and duel.force == base_force,"temporary effects, wounded health and utility cards excluded")
	check(duel.pressure == 0.0,"retry clears previous pressure")
	g._on_rest_reward("defense")
	duel.configure_inner_demon(g)
	var armored: int = roundi(112.0 * duel.force / 0.13)
	check(armored > plain and armored*(1.0-p.damage_reduction) < plain,"armor still lowers damage taken")
	var previous_fraction: float = armored / float(p.max_player_health)
	g._on_rest_reward("max_hp")
	duel.configure_inner_demon(g)
	var tough: int = roundi(112.0 * duel.force / 0.13)
	check(tough > armored and tough / float(p.max_player_health) < previous_fraction,"extra health still increases survival")
	check(duel.health == base_hp,"durability does not inflate boss health")
	var force: float = duel.force
	for id in ["gun_up","gun_up","critical_glasses","drone_up","drone_up","drone_up"]:
		var previous: float = duel.health
		g._on_upgrade_selected(id)
		duel.configure_inner_demon(g)
		check(duel.health > previous and duel.force == force,"permanent offense changes health only: "+id)
	var before_cd: float = duel.health
	g._on_rest_reward("cooldown")
	duel.configure_inner_demon(g)
	check(duel.health > before_cd,"gun fire rate counted")
	var combined: float = duel.absorb(1200.0,false)
	duel.configure_inner_demon(g)
	var split := 0.0
	for i in 120: split += duel.absorb(10.0,false)
	check(is_equal_approx(split,combined) and combined < 1200.0,"burst guard independent of packet count")
	var pressured: float = duel.absorb(10.0,false)
	check(pressured >= 1.25 and pressured < 10.0,"sustained guard is bounded")
	for i in 360: duel.tick()
	check(duel.absorb(10.0,false) > pressured,"pressure decays")
	duel.configure_inner_demon(g)
	check(duel.absorb(1200.0,true) > combined,"stagger rewards burst")
	for id in g.equipment_panel.EQUIP_DEFS:
		g._on_upgrade_selected(id)
		duel.configure_inner_demon(g)
		check(duel.health > 0.0 and duel.health <= stats.DEMON_BASE_CAP and duel.pressure == 0.0,"valid profile: "+id)
	check(duel.health == stats.DEMON_BASE_CAP,"late gear cannot exceed mirror base cap")
	var practice = stats.new()
	practice.configure(g)
	duel.configure(g)
	check(duel.health == practice.health and duel.force == practice.force and duel.health >= stats.BASE_HP,"the full duel uses separate tuning")
	check(duel.absorb(5000.0,false) == practice.absorb(5000.0,false),"mirror guard cannot leak into the full duel")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"",{"cards":["gun_up","drone_up","ice_wave","draw_slash"]})
	g = main.game
	p = g.player
	g.current_level = 27
	p.apply_level_growth(27)
	g._ensure_rest_hub()
	for i in 4:
		for id in ["gun_up","drone_up","ice_wave","draw_slash"]: g._on_upgrade_selected(id)
	duel.configure(g)
	var full_hp: float = duel.health
	var full_hit: float = duel.force
	check(full_hp > stats.BASE_HP and duel.guard > 0,"late forged gear raises Shuo's health and guard")
	g._on_upgrade_selected("critical_glasses")
	duel.configure(g)
	check(duel.health > full_hp and duel.force == full_hit,"critical power increases only effective durability")
	full_hp = duel.health
	g._on_rest_reward("defense")
	duel.configure(g)
	var raw: int = timing.CLIPS[5].groups[0][2]
	var scale: float = timing.MELEE_SCALE[1]
	var baseline: int = stats.strike(raw,scale,false,full_hit)
	var adapted: int = stats.strike(raw,scale,false,duel.force)
	check(adapted > baseline and adapted*(1-p.damage_reduction)<baseline,"Shuo scales damage but armor retains value")
	var protected_ratio: float = adapted / float(p.max_player_health)
	g._on_rest_reward("max_hp")
	duel.configure(g)
	var strong: int = stats.strike(raw,scale,false,duel.force)
	check(strong > adapted and strong / float(p.max_player_health)<protected_ratio,"vitality still helps against the scaled strike")
	check(duel.health==full_hp,"defense leaves Shuo's health unchanged")
	var full_force: float = duel.force
	p.player_health=1.0
	p.beast_damage_scale=0.1
	p.gain_jade_shield(300.0)
	duel.configure(g)
	check(duel.health==full_hp and duel.force==full_force,"temporary buffs and low current health never weaken the snapshot")
	g.spawner.stage=5
	g._open_rest_hub()
	check(g.rest_hub._subtitle.text==g.rest_hub._duel_preview(""),"last rest previews the finale duel")
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for error in errors: push_error(error)
	print("SHUO STATS OK " if errors.is_empty() else "SHUO STATS FAIL ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
