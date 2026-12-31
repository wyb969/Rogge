extends SceneTree
## Exercise both sides of an actual demon trial. Freeze only the boss AI:
## any damage to the player must come from the borrowed equipment.
var game: Node
var hero: Node
var trial: Node
var boss: Node
var rig: Node
var seen := {}
var checks := 0
var failures: Array[String] = []
var initial_tint: Color
var origin: Vector2

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures.append(note)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	main.hero_index = 1
	await main._launch_run(&"", {"cards":[]})
	game = main.game
	hero = game.player
	trial = game.trials
	origin = hero.global_position
	initial_tint = hero.animated_sprite_2d.self_modulate
	hero.set_physics_process(false)
	game.weather.stop()
	await _sides()
	await _crimson()
	await _elements()
	await _storm()
	await _machines()
	await _physical()
	await _schools()
	await _passives()
	await _summons()
	for id in game.equipment_panel.EQUIP_DEFS:
		check(seen.has(id), "missing equipment exercise: " + id)
	game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	# The fixed simulation clock can outrun the dummy mixer in headless runs.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for failure in failures: push_error(failure)
	print(("PASS " if failures.is_empty() else "FAIL "),"MIRROR GEAR ",seen.size()," cards, ",checks," checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func _spawn(ranks: Dictionary, distance := 46.0) -> void:
	hero.global_position = origin
	hero.clear_terrain_impulse()
	trial.begin("demon")
	# Substitute a deterministic batch only during construction. The real
	# speed-card split is retained for the normal restoration path.
	var original: Array[Dictionary] = trial.demon_loadout.stolen
	var batch: Array[Dictionary] = []
	trial.demon_loadout.stolen = batch
	for id in ranks:
		check(game.equipment_panel.EQUIP_DEFS.has(id), "unknown card: "+id)
		seen[id] = true
		trial.demon_loadout.stolen.append({"id":id,"level":ranks[id]})
	trial.start_attempt()
	trial.demon_loadout.stolen = original
	boss = trial.enemy
	boss.set_physics_process(false)
	boss.global_position = origin - Vector2.RIGHT * distance
	rig = boss.arsenal
	rig.player.sync()
	check(trial.active_fight() and rig.variety._battle_active(), "real fight and live controllers")
	check(get_nodes_in_group("mirror_target")==[rig.target] and not rig.target.is_in_group("EnemyGroup"), "single isolated target")
	check(rig.target.victim==hero and hero.mirror_status==rig.target, "effects belong to the opposing hero")
	for id in ranks:
		check(rig.equipment_panel.get_level(id)==ranks[id] and game.equipment_panel.get_level(id)==0, "exclusive gear rank: "+id)
	await physics_frame
	await physics_frame

func _finish(expect_damage := true) -> void:
	var label: String = str(rig.equipment_panel.ranks.keys())
	if expect_damage:
		check(hero.player_health < hero.max_player_health, "no equipment damage: "+label)
		check(is_equal_approx(boss.boss_current_health,boss.health_max_value), "equipment struck its owner: "+label)
	trial.reset()
	check(hero.mirror_status==null and hero.animated_sprite_2d.self_modulate==initial_tint, "control and tint restored: "+label)
	check(get_nodes_in_group("mirror_target").is_empty(), "proxy retired immediately")
	await process_frame
	await process_frame
	check(not is_instance_valid(rig) and not is_instance_valid(boss), "no lingering weapons or projectiles")
	check(game.equipment_panel.get_level("speed_up")==1 and game.forge.cards.size()==1, "original inventory restored")

func _sides() -> void:
	await _spawn({"draw_slash":3})
	var registry := root.get_node("CombatTargets")
	check(registry.nearest_for(game,origin)==boss and registry.nearest_for(rig,origin)==rig.target, "opposing nearest targets")
	check(registry.in_radius(origin,10000,game)==[boss] and registry.in_radius(origin,10000,rig)==[rig.target], "opposing area queries")
	var hp: float = hero.player_health
	game.draw_slash.upgrade()
	game.draw_slash._physics_process(0.3)
	game.draw_slash._physics_process(0.2)
	check(hero.player_health==hp and boss.boss_current_health<boss.health_max_value, "ordinary slash hits only the demon")
	game.draw_slash.reset()
	var boss_hp: float = boss.boss_current_health
	rig.draw_slash._physics_process(0.3)
	rig.draw_slash._physics_process(0.2)
	check(hero.player_health<hp and boss.boss_current_health==boss_hp, "mirror slash hits only the hero")
	await _finish(false)

func _crimson() -> void:
	await _spawn({"ghost_dash":4,"draw_slash":3,"ice_wave":5,"blood_vortex":2,"light_thorn":9})
	check(rig.equipment_panel.crimson_active and not game.equipment_panel.crimson_active, "crimson set belongs to one side")
	rig.player.begin_mirror_dash(Vector2.RIGHT)
	rig.ghost_dash.begin_pass()
	rig.ghost_dash.sweep(boss.global_position,origin+Vector2.RIGHT*30)
	rig.player.end_mirror_dash(true)
	check(rig.target.ghost_bound and rig.ghost_dash.marks.has(rig.target.get_instance_id()), "pass-through binds the hero")
	check(is_equal_approx(rig.ghost_dash.pass_distance,rig.ghost_dash._stats.range * rig.EQUIPMENT_COMBOS.CRIMSON_SIZE), "set range multiplier")
	for frame in 42: await physics_frame
	check(rig.ice_wave._hit.has(rig.target.get_instance_id()), "ice blade hits mirror body")
	check(rig.target.blood_vortex_source==rig.blood_vortex, "vortex captures mirror body")
	check(rig.light_thorn.hits>0 and rig.player.awakened.has("light_thorn"), "awakened whip connects")
	await _finish()

func _elements() -> void:
	await _spawn({"wind_emblem":2,"poison_trail":5,"banana_fan":3},64)
	var trail: Node = rig.poison_trail
	trail._emit_movement(origin+Vector2.RIGHT*18)
	trail._scan(0.1)
	check(rig.target.poison_slow<1 and trail.extra_tick_damage_for(rig.target)>0, "poison cloud applies slow and dose")
	rig.player.begin_mirror_dash(Vector2.RIGHT)
	rig.player.end_mirror_dash(true)
	check(rig.variety.pulses_cast==1 and rig.skill_pairs._burst_left>0, "dash triggers wind and poison burst")
	hero.hurt_lock = 0.0
	var before: float = hero.player_health
	check(rig.banana_fan.cast(), "fan aims at player")
	rig.banana_fan._physics_process(0.6)
	check(rig.banana_fan.status_echoes==1 and rig.banana_fan.status_feedback.flashes==1, "fan replays poison on animated hero")
	check(before-hero.player_health>rig.banana_fan._stats.damage*(1.0-hero.damage_reduction)*hero.beast_damage_scale, "poison replay adds damage through hit protection")
	await _finish()
	await _spawn({"molotov_up":2},64)
	check(rig.molotov_controller._pick_target()==rig.target, "bottle aims at player")
	for frame in 45: await physics_frame
	check(rig.target.burn_stacks>0, "bottle leaves burning status")
	await _finish()

func _storm() -> void:
	await _spawn({"black_hole":4,"lightning_ring":3},115)
	check(rig.lightning_ring.strike()==1, "visible player struck once")
	check(rig.black_hole.cast(), "vortex cast")
	rig.black_hole._physics_process(3.1)
	check(rig.black_hole.damage_ticks==3 and rig.skill_pairs._eye_left>0, "three gravity ticks and lightning collapse")
	await _finish()

func _machines() -> void:
	await _spawn({"gun_up":4,"drone_up":6,"bomb":2,"freeze_up":9},105)
	check(rig.drone_controller.active_drones.size()==3, "sixth rank deploys three drones")
	check(rig.gun_weapon.get_nearest_alive_enemy(origin)==rig.target, "gun aims at player")
	check(rig.freeze_controller.get_slow_factor()==0.0, "awakened frost immobilizes")
	for drone in rig.drone_controller.active_drones:
		check(drone._nearest_enemy_in_range()==rig.target and rig.is_ancestor_of(drone), "dedicated drone ownership")
	for frame in 90: await physics_frame
	check(rig.bomb_controller.hits>0, "bomb hits after its fuse")
	rig.arsenal_combo._physics_process(3.01-rig.arsenal_combo._elapsed)
	check(rig.player.arsenal_shield_active and not hero.arsenal_shield_active, "one-sided timed immunity")
	var before: float = boss.boss_current_health
	boss.apply_hit({"damage":50.0})
	check(boss.boss_current_health==before, "shield protects the actual boss")
	await _finish()

func _physical() -> void:
	await _spawn({"axe_up":2,"circle_up":4},40)
	check(rig.hand_weapon.get_nearest_enemy()==rig.target, "axe uses mirror target")
	check(rig.circle_weapon.get_child_count()==rig.circle_weapon.count_for(4), "orbiting books at stolen rank")
	rig.hand_weapon.start_attack()
	for frame in 42: await physics_frame
	await _finish()
	await _spawn({"left_fist":3,"right_fist":4,"dragon_amp":1,"twin_fangs":3,"star_maul":2,"cloud_pike":3})
	# Keep closing the distance after heavy punches push the player away.
	for frame in 100:
		boss.global_position = hero.global_position - Vector2.RIGHT * 46
		await physics_frame
	check(rig.dragon_fists.burst_strikes>0 and rig.dragon_fists.hits>0, "alternating fist combo")
	check(rig.dragon_fists.songs>0 and rig.player.melee_multiplier>1.3, "combat song boosts mirror melee")
	check(rig.melee_weapons.hits>0 and rig.melee_weapons.casts>=3, "melee weapons attack")
	await _finish()
	await _spawn({"silver_knife":4,"cross_blade":2,"holy_water":3,"thorn_whip":3,"rune_bolt":4,"pulse_aura":2})
	for frame in 100: await physics_frame
	check(rig.relic_weapons.hits>0 and rig.relic_weapons.casts>=3, "relic projectiles and pools")
	check(rig.arcane_weapons.hits>0 and rig.arcane_weapons.casts>=3, "arcane casts hit the hero")
	await _finish()
	await _spawn({"lightning_whip":3},85)
	for frame in 58: await physics_frame
	check(hero.electric_stun_left>0 and rig.arcane_weapons.whips.summons==0, "single borrowed lightning whip stuns without summoning")
	await _finish()

func _schools() -> void:
	# Legacy practice presets still expose these profiles outside normal drafts.
	await _spawn({"solar_flare":2,"kienzan":2,"kamehameha":2})
	check(rig.turtle_school.cast("solar_flare") and rig.target.solar_blind_left>0, "solar flare affects the hero")
	rig.player.begin_mirror_dash(Vector2.RIGHT)
	rig.player.end_mirror_dash(true)
	check(rig.turtle_school.echo_left>0, "dash starts the afterimage counter")
	await _finish()
	await _spawn({"portal_gun":2,"errand_box":2,"micro_cell":2})
	for frame in 43: await physics_frame
	check(rig.dimension_lab.sent.has(rig.target.get_instance_id()), "gate picks the opposing body")
	await _finish()
	await _spawn({"small_light":2,"air_cannon":2,"big_light":2})
	var base: Vector2 = hero._visual_base_scale
	check(rig.pocket_school.cast("small_light") and rig.target.pocket_small_left>0 and hero._visual_base_scale==base*0.5, "shrinking ray changes hero size")
	check(rig.pocket_school.cast("air_cannon") and rig.target.pocket_big and rig.target.pocket_rolling, "air cannon launches an enlarged roller")
	rig.pocket_school.advance(0.05)
	check(hero.global_position.x>origin.x and rig.target.global_position==hero.global_position, "roller moves the real body")
	await _finish()
	check(hero._visual_base_scale==base and hero.animated_sprite_2d.visible, "leaving mid-launch restores the hero")

func _passives() -> void:
	await _spawn({"speed_up":3,"pickup_up":2,"regen_up":4,"lifesteal_up":3,"critical_glasses":3,
		"monster_necklace":3,"shield_up":2,"echo_ember":3})
	check(rig.player.growth_move_multiplier>1 and rig.player.growth_heal_multiplier>1, "growth set")
	check(rig.player.shield_level==2 and rig.player.monster_necklace_level==3 and rig.variety.echo_level==3, "kill passives remain equipped")
	var fire: Node = rig.variety.wildfire
	fire._physics_process(0.33)
	check(fire._can.visible and fire._aim==rig.target and rig.target.burn_stacks==0, "the stolen can tracks only the opposing hero")
	fire._physics_process(0.47)
	check(fire.ignitions==1 and rig.target.burn_stacks==2, "a stolen can ignites its victim on landing")
	fire.clear_combat_effects()
	fire._physics_process(0.33)
	hero.arsenal_shield_active = true
	fire._physics_process(0.47)
	hero.arsenal_shield_active = false
	check(fire.ignitions==1 and rig.target.burn_stacks==2, "immunity acquired in flight blocks the can")
	check(rig.player.roll_critical_multiplier({"damage":20.0})>1.0, "guaranteed forged critical")
	boss.boss_current_health *= 0.5
	var hp: float = boss.boss_current_health
	rig.target.apply_hit({"damage":35.0,"source":rig})
	check(boss.boss_current_health>hp and hero.player_health<hero.max_player_health, "lifesteal heals the demon")
	hp = boss.boss_current_health
	rig._physics_process(rig.player.regen_interval())
	check(boss.boss_current_health>hp, "regeneration heals the demon")
	await _finish(false)

func _summons() -> void:
	await _spawn({"summon_lance":7},80)
	var s: Node = rig.summons
	check(s.rank==0 and not s.piloting and s.bots[1].lv==7,"only the stolen launcher")
	for i in 87: await physics_frame
	check(s.launched==4 and s.beams==1 and s.landed>0,"borrowed laser and homing missiles")
	await _finish()
	await _spawn({"summon_bastion":7,"summon_halo":7},86)
	s = rig.summons
	check(rig.target.summon_taunter==s and is_equal_approx(rig.target.summon_shred,0.12),"hostile taunt and armor debuff")
	var before: float = s.bots[0].hp
	boss.apply_hit({"damage":100,"direction":Vector2.RIGHT,"source":hero})
	check(s.bots[0].hp<before,"Bastion takes a share of demon damage")
	var health: float = boss.boss_current_health
	for i in 124: await physics_frame
	check(s.heals>0 and boss.boss_current_health>health,"hostile Halo restores actual boss health")
	await _finish(false)
	await _spawn({"summon_bastion":7,"summon_lance":7,"summon_halo":7},100)
	s = rig.summons
	check(s.rank==7 and s.piloting and not game.summons.piloting,"complete stolen set pilots automatically")
	check(s.pilot_hit(100)<20,"hostile cockpit armor")
	for i in 42: await physics_frame
	check(s._warned and s.catches==0,"hostile grapple has a windup")
	hero.dash_grace_left = 0.55
	for i in 28: await physics_frame
	check(not s._warned and s.catches==0,"dodge consumes the entire warning")
	hero.dash_grace_left = 0.0
	for i in 42: await physics_frame
	check(s._warned and s.catches==0,"second attempt needs a fresh warning")
	# Allow a fresh warning and the full five-hit combo, including the stare.
	for i in 220:
		await physics_frame
		if s.slams==5 and not s.grabbing(): break
	check(s.catches==1 and s.slams==5 and s.launched>=4,"enemy Atlas full grapple sequence and rockets")
	check(not s.grabbing() and rig.target.summon_grip==null,"hostile grip releases after the final hit")
	await _finish()
	check(hero.mirror_status==null and hero.atlas==null and hero.animated_sprite_2d.visible,"normal player restored")
