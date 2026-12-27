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
	duel.configure_stage_two(g)
	var base_hp: float = duel.health
	var base_force: float = duel.force
	check(base_hp > 0 and base_hp < 500,"one basic weapon has an early-game health pool")
	check(duel.absorb(4,false) <= 4.0 and duel.pressure == 4.0,"opening contact cannot amplify damage")
	var raw: int = timing.CLIPS[5].groups[0][2]
	var scale: float = timing.MELEE_SCALE[1]
	var plain: int = stats.strike(raw,scale,false,base_force)
	check(plain > 0 and plain < p.max_player_health*0.2,"second phase leaves room to recover")
	g._on_upgrade_selected("shield_up")
	g._on_upgrade_selected("regen_up")
	p.player_health = 1
	p.beast_damage_scale = 0.1
	p.gain_jade_shield(300.0)
	p.melee_multiplier = 1.5
	duel.configure_stage_two(g)
	check(duel.health == base_hp and duel.force == base_force,"temporary effects, wounded health and utility cards excluded")
	check(duel.pressure == 0.0,"retry clears previous pressure")
	g._on_rest_reward("defense")
	duel.configure_stage_two(g)
	var armored: int = stats.strike(raw,scale,false,duel.force)
	check(armored > plain and armored*(1.0-p.damage_reduction) < plain,"armor still lowers damage taken")
	var previous_fraction: float = armored / float(p.max_player_health)
	g._on_rest_reward("max_hp")
	duel.configure_stage_two(g)
	var tough: int = stats.strike(raw,scale,false,duel.force)
	check(tough > armored and tough / float(p.max_player_health) < previous_fraction,"extra health still increases survival")
	check(duel.health == base_hp,"durability does not inflate boss health")
	var force: float = duel.force
	for id in ["gun_up","gun_up","critical_glasses","drone_up","drone_up","drone_up"]:
		var previous: float = duel.health
		g._on_upgrade_selected(id)
		duel.configure_stage_two(g)
		check(duel.health > previous and duel.force == force,"permanent offense changes health only: "+id)
	var before_cd: float = duel.health
	g._on_rest_reward("cooldown")
	duel.configure_stage_two(g)
	check(duel.health > before_cd,"gun fire rate counted")
	var combined: float = duel.absorb(1200.0,false)
	duel.configure_stage_two(g)
	var split := 0.0
	for i in 120: split += duel.absorb(10.0,false)
	check(is_equal_approx(split,combined) and combined < 1200.0,"burst guard independent of packet count")
	var pressured: float = duel.absorb(10.0,false)
	check(pressured >= 1.25 and pressured < 10.0,"sustained guard is bounded")
	for i in 360: duel.tick()
	check(duel.absorb(10.0,false) > pressured,"pressure decays")
	duel.configure_stage_two(g)
	check(duel.absorb(1200.0,true) > combined,"stagger rewards burst")
	for id in g.equipment_panel.EQUIP_DEFS:
		g._on_upgrade_selected(id)
		duel.configure_stage_two(g)
		check(duel.health > 0.0 and duel.health <= stats.STAGE_TWO_MAX_HP and duel.pressure == 0.0,"valid profile: "+id)
	check(duel.health == stats.STAGE_TWO_MAX_HP,"late gear cannot exceed stage cap")
	var practice = stats.new()
	practice.configure(g)
	duel.configure(g)
	check(duel.health == practice.health and duel.force == practice.force and duel.health >= stats.BASE_HP,"practice tuning stays separate")
	check(duel.absorb(5000.0,false) == practice.absorb(5000.0,false),"stage guard cannot leak into practice")
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for error in errors: push_error(error)
	print("SHUO STAGE STATS ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
