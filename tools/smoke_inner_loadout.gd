extends SceneTree
## --headless --rendering-method gl_compatibility --script res://tools/smoke_inner_loadout.gd
var errors: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: errors.append(label)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	main.hero_index = 0
	await main._launch_run(&"",{"cards":[]})
	paused = true
	var g: Node = main.game
	var kit = load("res://script/inner_demon_loadout.gd").new()
	kit.split(g)
	check(kit.stolen == [{"id":"pickup_up","level":1}] and g.forge.cards.is_empty(),"sole starter can be stolen")
	check(g.equipment_panel.get_level("pickup_up")==0,"starter hidden")
	kit.restore(g)
	for i in 3: g._on_upgrade_selected("gun_up")
	var last := ""
	for trial in 10:
		kit.split(g)
		check(kit.stolen.size()==1 and kit.stolen[0].id!=last,"two-item rematch must change")
		last = kit.stolen[0].id
		check(g.gun_weapon.level==(0 if last=="gun_up" else 3),"no protected weapon")
	kit.restore(g)
	# Five distinct items, even though the gun occupies three ranks.
	for id in ["regen_up","speed_up","bomb"]: g._on_upgrade_selected(id)
	kit.split(g)
	check(kit.stolen.size()==3 and g.forge.cards.size()==2,"round up odd number of item types")
	kit.restore(g)
	_exercise(g)
	await main._on_game_end_ui_main_menu_pressed()
	main.hero_index = 2
	await main._launch_run(&"",{"cards":["speed_up"]})
	g = main.game
	paused = true
	for i in 2:
		g.clear_run_objects()
		kit.split(g)
		var drones: Node = g.drone_controller
		drones._process(0.016)
		check(drones.active_drones.size()==drones.level,"retained drone returns on the first tick")
		kit.restore(g)
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"classic")
	paused = true
	_exercise(main.game)
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for audio in root.find_children("*","AudioStreamPlayer",true,false): audio.stop()
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end: await process_frame
	for error in errors: push_error(error)
	print("INNER LOADOUT ",checks," checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)

func _exercise(g: Node) -> void:
	var kit = load("res://script/inner_demon_loadout.gd").new()
	var panel: Node = g.equipment_panel
	var p: Node = g.player
	g.current_level = 18
	p.apply_level_growth(18)
	p.apply_rest_max_hp(120)
	p.apply_rest_defense(0.15)
	p.apply_rest_move_speed(40)
	var base_speed: float = p.SPEED - panel.get_level("speed_up") * p.SPEED_CARD_BONUS
	var ranks := {}
	for id in panel.EQUIP_DEFS:
		var count := 9 if g.forge.enabled and id in ["critical_glasses","speed_up","draw_slash","ice_wave"] else 3
		for i in count: g._on_upgrade_selected(id)
		ranks[id] = panel.get_level(id)
	g._growth_xp_tenths = 7
	g.variety.wildfire.ignite_left = 1.7
	if g.forge.enabled: p.awakened_crits = 3
	var baseline := _snapshot(g)
	var seen := {}
	var previous := {}
	seed(6814)
	for trial in 16:
		kit.split(g)
		var taken := {}
		for item in kit.stolen:
			check(not taken.has(item.id) and ranks[item.id]==item.level,"whole distinct card "+item.id)
			seen[item.id] = true
			taken[item.id] = true
		check(taken.size()==ceili(0.5*ranks.size()) and taken!=previous,"fresh half")
		previous = taken
		for id in ranks:
			check(panel.get_level(id)==(0 if taken.has(id) else ranks[id]),"panel "+id)
		if g.forge.enabled:
			check(g.forge.cards==baseline.cards.filter(func(card): return not taken.has(card.id)),"only remaining cards visible to the forge")
		check(p.SPEED==(base_speed if taken.has("speed_up") else baseline.speed),"rest speed preserved while split")
		check(p.critical_glasses_level==panel.get_level("critical_glasses"),"passive disabled")
		check(g.gun_weapon.level==panel.get_level("gun_up") and g.drone_controller.level==panel.get_level("drone_up"),"ranged controllers match HUD")
		check(g.draw_slash.level==panel.get_level("draw_slash") and g.circle_weapon.card_level==panel.get_level("circle_up"),"melee controllers match HUD")
		check(g.arsenal_combo.unlocked==panel.COMBOS.ARSENAL_MEMBERS.all(func(id): return not taken.has(id)),"arsenal split")
		check(g.growth_combo_active==panel.COMBOS.GROWTH_MEMBERS.all(func(id): return not taken.has(id)),"growth split")
		check(panel.crimson_active==panel.COMBOS.CRIMSON_MEMBERS.all(func(id): return not taken.has(id)),"crimson split")
		kit.restore(g)
		kit.restore(g)
		var restored := _snapshot(g)
		for key in baseline:
			check(restored[key]==baseline[key],"restored "+key+" in "+("forge" if g.forge.enabled else "classic"))
	check(seen.size()==ranks.size(),"every equipment type can be stolen")

func _snapshot(g: Node) -> Dictionary:
	var p: Node = g.player
	var f = g.forge
	var panel: Node = g.equipment_panel
	var c: Node = g.circle_weapon
	return {
		"order": panel._slots.keys(), "nodes": panel.slot_list.get_children(),
		"cards":f.cards, "economy":[f.wallet,f.materials,f._next_uid,f.stage_income,f.run_materials],
		"progress":[g.current_level,g.spawner._offense_cards,g._growth_xp_tenths,p.awakened_crits,g.variety.wildfire.ignite_left,g.variety.wildfire.multiplier],
		"speed":p.SPEED, "hero":[p.max_player_health,p.damage_reduction,p.pickup_range,p.pick_shape.shape.radius,p.melee_multiplier,p.growth_move_multiplier,p.growth_heal_multiplier],
		"passives":[p.regen_level,p.shield_level,p.lifesteal_level,p.critical_glasses_level,p.monster_necklace_level,p.forged_passives,p.awakened,p.orange_weapons],
		"combos":[panel.crimson_active,panel.pocket_active,panel.dragon_active,panel.dimension_active,g.growth_combo_active,g.arsenal_combo.unlocked],
		"axe":[g.hand_weapon.level,g.hand_weapon.weapon_demage,g.hand_weapon.max_speed],
		"books":[c.card_level,c.num_weapons,c.rotation_speed,c.get_child(0).weapon_demage],
		"ranged":[g.gun_weapon.level,g.gun_weapon.forged_shot_range,g.gun_weapon.fire_interval,g.drone_controller.level,g.drone_controller.get_damage()],
		"melee":[g.melee_weapons.levels,g.melee_weapons.forged_stats,g.dragon_fists.levels,g.dragon_fists.forged_stats],
		"magic":[g.arcane_weapons.levels,g.arcane_weapons.forged_stats,g.relic_weapons.levels,g.relic_weapons.forged_stats],
		"schools":[g.turtle_school.profiles,g.pocket_school.profiles,g.dimension_lab.profiles],
		"other":[g.variety.forged_damage,g.molotov_controller.get_burn_dps(),g.freeze_controller.get_frozen_bonus(),g.lightning_ring._current_stats(),g.draw_slash._stats,g.ice_wave._stats]
	}.duplicate(true)
