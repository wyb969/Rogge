extends SceneTree

var PREVIEW: Script
var failures: Array[String] = []
var checks := 0
var main: Node
var game: Node

func _init() -> void: call_deferred("_run")
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func settle() -> void:
	await process_frame
	await process_frame
	await process_frame
func fresh() -> void:
	paused = false
	await main._launch_run(&"")
	game = main.game
	game.level_manager.signal_level_up.disconnect(game.on_level_up)
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	game.player.set_physics_process(false)
	game.weather.stop()
	game.meteors.set_process(false)
	game.variety.set_process(false)
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED

func observed(id: String) -> Dictionary:
	var p: Node = game.player
	var level: int = game.equipment_panel.get_level(id)
	match id:
		"summon_bastion":
			var s: Dictionary = game.summons.profiles[id]
			return {"机体生命":s.hp, "自身减伤":s.dr * 100, "存活时间":s.life, "嘲讽半径":s.range, "削减护甲":s.shred * 100, "重召触发间隔":s.cd}
		"summon_lance":
			var s: Dictionary = game.summons.profiles[id]
			return {"激光伤害":s.dmg, "射击间隔":s.rate, "射程":s.range, "光束宽度":s.width, "齐射枚数":s.missiles, "导弹间隔":s.rocketCd, "导弹伤害":s.rocketDmg, "爆炸半径":s.rocketRadius, "重召触发间隔":s.cd}
		"summon_halo":
			var s: Dictionary = game.summons.profiles[id]
			return {"每次回复":s.heal, "增幅半径":s.range, "额外减伤":s.armor * 100, "驻场延长":s.extra, "机体增伤":s.buff * 100, "重召触发间隔":s.cd}
		"twin_fangs", "star_maul", "cloud_pike":
			var stats: Dictionary = game.melee_weapons.stats_for(id,level)
			return {"单次伤害":stats.damage,"攻击距离":stats.get("range",0),"作用半径":stats.get("radius",0),"触发间隔":stats.interval}
		"thorn_whip", "lightning_whip":
			var stats: Dictionary = game.arcane_weapons.stats_for(id, level)
			if game.forge.enabled: stats = game.arcane_weapons.forged_stats[id]
			var values := {"单次伤害":stats.damage, "攻击距离":stats.range, "触发间隔":stats.interval}
			if id == "thorn_whip":
				values["禁锢宽度"] = stats.half_width * 2
				values["禁锢时间"] = stats.root_seconds
			else:
				values["麻痹目标"] = stats.stun_limit
				values["麻痹时间"] = stats.stun_seconds
				values["传导距离"] = stats.chain_radius
			return values
		"rune_bolt", "pulse_aura":
			var stats: Dictionary = game.arcane_weapons.stats_for(id,level)
			var values := {}
			for key in stats:
				var label: String = {"damage":"单次伤害","count":"飞弹数量","range":"攻击距离","radius":"脉冲半径","duration":"持续时间","interval":"触发间隔"}.get(key,"")
				if not label.is_empty(): values[label] = stats[key]
			return values
		"silver_knife", "cross_blade", "holy_water":
			var stats: Dictionary = game.relic_weapons.stats_for(id,level)
			var values := {}
			for key in stats:
				var label: String = {"damage":"单次伤害","dps":"每秒伤害","count":"飞刀数量","range":"飞行距离","radius":"净化半径","duration":"持续时间","interval":"触发间隔"}.get(key,"")
				if not label.is_empty(): values[label] = stats[key]
			return values
		"ghost_dash":
			var stats: Dictionary = game.ghost_dash._stats
			return {"基础伤害":stats.damage, "冲刺距离":stats.range, "冲刺冷却":stats.interval * p.cooldown_scale}
		"solar_flare", "kienzan", "kamehameha", "small_light", "air_cannon", "big_light":
			var school: Node = game.turtle_school if id in game.turtle_school.DRAGON else game.pocket_school
			var result := {}
			for key in school.profiles[id]: result[school.LABELS[key]] = school.profiles[id][key]
			return result
		"portal_gun", "errand_box", "micro_cell":
			var s: Dictionary = game.dimension_lab.profiles[id]
			return {"单次伤害":s.damage,"通行次数":s.get("count",0),"电弧目标":s.get("count",0),"充电路程":s.get("range",0),"触发间隔":s.get("interval",0)}
		"blood_vortex":
			var s: Dictionary = game.blood_vortex._stats
			return {"作用距离":s.range,"施放冷却":s.recovery,"单段伤害":s.damage,"终斩伤害":s.damage * game.blood_vortex.FINISH_MULTIPLIER,"触发间隔":s.interval,"持续时间":s.duration,"攻击段数":s.beats}
		"speed_up": return {"移速":p.effective_move_speed()}
		"pickup_up": return {"拾取半径":p.pickup_range}
		"axe_up": return {"基础伤害":game.hand_weapon.weapon_demage,"飞行速度":game.hand_weapon.max_speed}
		"circle_up": return {"每本伤害":game.circle_weapon.get_child(0).weapon_demage,"书本数量":game.circle_weapon.num_weapons,"环绕速度":game.circle_weapon.rotation_speed}
		"gun_up": return {"单弹下限":game.gun_weapon.damage+5,"单弹上限":game.gun_weapon.damage+15,"射击间隔":game.gun_weapon.fire_interval,"穿透":game.gun_weapon.pierce}
		"drone_up": return {"激光伤害":game.drone_controller.get_damage(),"射击间隔":game.drone_controller.get_fire_cd(),"无人机数":game.drone_controller.get_drone_count(),"存活时间":game.drone_controller.get_lifetime()}
		"molotov_up": return {"每层秒伤":game.molotov_controller.get_burn_dps() * game.variety.wildfire.multiplier,"燃烧层数":game.molotov_controller.get_burn_stacks(),"投掷间隔":game.molotov_controller.get_throw_interval(),"爆炸半径":game.molotov_controller.get_explode_radius()}
		"echo_ember":
			var fire: Node = game.variety.wildfire
			return {"灼烧增伤":(fire.multiplier - 1.0) * 100.0, "燃烧层数":fire.IGNITE_STACKS, "触发间隔":fire.IGNITE_INTERVAL}
		"freeze_up": return {"冰冻几率":game.freeze_controller.get_on_hit_chance()*100,"持续时间":game.freeze_controller.get_freeze_duration(),"减速幅度":(1-game.freeze_controller.get_slow_factor())*100,"冻伤增伤":game.freeze_controller.get_frozen_bonus()*100}
		"regen_up": return {"每次回复":p.effective_heal_amount(p.regen_amount()),"回复间隔":p.regen_interval()}
		"monster_necklace": return {"每球回复":p.effective_heal_amount(p.monster_necklace_heal_for(level))}
		"lifesteal_up": return {"命中回复比例":p.lifesteal_percent_for(level)*p.total_healing_multiplier()*100,"固定回复":p.LIFESTEAL_FLAT*p.total_healing_multiplier(),"每次回复上限":p.effective_heal_amount(p.lifesteal_cap_for(level))}
		"shield_up": return {"每杀护盾":p.shield_gain_for(level),"衰减等待":p.shield_idle_for(level),"每秒衰减":p.shield_decay_for(level)}
		"critical_glasses": return {"暴击率":p.CRITICAL_GLASSES.chance_for(level)*100,"暴击伤害":p.CRITICAL_GLASSES.damage_multiplier_for(level)*100}
		"left_fist", "right_fist":
			var stats: Dictionary = game.dragon_fists.stats_for(id,game.dragon_fists.levels[id])
			return {"单次伤害":stats.damage,"攻击距离":stats.range,"触发间隔":stats.interval}
		"dragon_amp":
			var stats: Dictionary = game.dragon_fists.stats_for(id,game.dragon_fists.levels[id])
			return {"近战增伤":(p.melee_multiplier - 1.0) * 100,"触发间隔":stats.interval,"持续时间":stats.duration}
		_:
			var stats: Dictionary
			if id == "wind_emblem": stats = game.variety.wind_stats(game.variety.wind_level)
			else:
				var actor: Node = {"bomb":game.bomb_controller,"banana_fan":game.banana_fan,"black_hole":game.black_hole,"light_thorn":game.light_thorn,"ice_wave":game.ice_wave,"ghost_dash":game.ghost_dash,"draw_slash":game.draw_slash,"poison_trail":game.poison_trail,"lightning_ring":game.lightning_ring}[id]
				stats = actor._stats if id != "lightning_ring" else actor.stats_for(actor.level)
			var result := {}
			if id == "ice_wave": result["冰冻几率"] = stats.freeze_chance * 100
			for key in stats:
				var label: String = {"damage":"基础伤害","dps":"每秒伤害","radius":"作用半径","range":"作用距离","swing_time":"挥击用时","interval":"触发间隔","bolts":"闪电目标"}.get(key,"")
				if not label.is_empty(): result[label] = stats[key]
			return result

func check_wildfire_forge() -> void:
	var combo := preload("res://script/equipment_combos.gd")
	await main._launch_run(&"", {"cards":combo.WILDFIRE_MEMBERS})
	game = main.game
	paused = true
	var panel: Node = game.equipment_panel
	var forge: RefCounted = game.forge
	var menu: Node = game.pause_menu
	var ids := {}
	for card in forge.cards: ids[card.id] = card.uid
	expect(forge.enabled and panel.wildfire_active and game.variety.wildfire.complete(), "Wildfire is active on a real starter roll")
	expect(panel._active_combo_borders.size() == 3, "exactly three Wildfire borders")
	for border in panel._active_combo_borders:
		expect(border.visible and border.tint == combo.WILDFIRE_COLOR, "orange set tint")
	# Sacrificing the can into the bottle must preview the unboosted bottle.
	var split: Dictionary = forge.preview(ids.molotov_up, [ids.echo_ember])
	var kept: Dictionary = forge.preview(ids.molotov_up, [ids.banana_fan])
	var raw: float = game.molotov_controller.get_burn_dps(2)
	expect(split.changes.contains(L10n.text("每秒伤害") + " " + CardNumbers.number(raw)), "sacrifice preview removes the burn bonus")
	expect(kept.changes.contains(L10n.text("每秒伤害") + " " + CardNumbers.number(raw * 1.5)), "keeping the tank retains the burn bonus")
	for level in range(2, 11):
		for id in combo.WILDFIRE_MEMBERS:
			var before := observed(id)
			var preview: Dictionary = PREVIEW.build(game, id)
			game._on_upgrade_selected(id)
			var after := observed(id)
			expect(panel.get_level(id) == level and preview.desc.contains(L10n.text(combo.WILDFIRE_HINT)), "Wildfire rank and hint " + id)
			for row in preview.rows:
				expect(is_equal_approx(before[row.label], row.before) and is_equal_approx(after[row.label], row.after),
					"forged %s %s at rank %d" % [id, row.label, level])
	expect(is_equal_approx(game.variety.wildfire.multiplier,3.0) and game.player.orange_weapons.has("echo_ember"), "tank ceiling retains rank 9 awakening")
	expect(not menu.available_upgrades().any(func(card): return card.id == "echo_ember"), "no tank above rank 10")
	forge.seal_stage()
	forge.wallet = 10000
	var primary: int = ids[main.HEROES.START_CARDS[main.hero_index]]
	expect(not forge.preview(ids.echo_ember, []).valid and forge.add_card("echo_ember") == -1, "forge and rewards respect the cap")
	for id in combo.WILDFIRE_MEMBERS:
		var plan: Dictionary = forge.preview(primary,[ids[id]])
		expect(L10n.text("%s 将失效") % L10n.text(combo.WILDFIRE_TITLE) in plan.warnings, "Wildfire loss warned for " + id)
		expect(forge.attempt(primary,[ids[id]]).ok, "sacrifice " + id)
		expect(not panel.wildfire_active and not game.variety.wildfire.complete() and panel._active_combo_borders.is_empty(), "Wildfire removed " + id)
		var card: Dictionary = menu.upgrade_pool.filter(func(item):return item.id == id)[0]
		expect(menu._discovery_weight(panel,id) == 5 and menu._build_card_data(card).combo == "wildfire", "last fire piece is favored and advertised")
		game._on_upgrade_selected(id)
		expect(panel.wildfire_active and game.variety.wildfire.complete() and menu._build_card_data(card).combo == "", "redraw activates Wildfire once")
	paused = false

func check_whip_forge() -> void:
	var combo := preload("res://script/equipment_combos.gd")
	await main._launch_run(&"", {"cards":combo.WHIP_MEMBERS})
	game = main.game
	paused = true
	var panel: Node = game.equipment_panel
	var forge: RefCounted = game.forge
	var whips: Node = game.arcane_weapons.whips
	expect(forge.enabled and panel.five_whips_active, "rolled trio enters a forge run")
	var uids := {}
	for card in forge.cards: uids[card.id] = card.uid
	# Compare with the controller after the actual upgrade, including the
	# additional damage and range at each third rank beyond the practice cap.
	for level in range(2, 10):
		for id in combo.WHIP_MEMBERS:
			var before := observed(id)
			var preview: Dictionary = PREVIEW.build(game, id)
			game._on_upgrade_selected(id)
			var after := observed(id)
			expect(panel.get_level(id) == level and preview.desc.contains(L10n.text(combo.WHIP_HINT)), "rank and hint " + id)
			for row in preview.rows:
				expect(is_equal_approx(before[row.label], row.before) and is_equal_approx(after[row.label], row.after),
					"forged %s %s at rank %d" % [id, row.label, level])
	var target: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	target.set_player_ref(game.player)
	target.set_enemy_data(load("res://resource/Enemy_1.tres"))
	target.add_to_group("EnemyGroup")
	game.add_child(target)
	target.global_position = game.player.global_position + Vector2(40, 0)
	forge.seal_stage()
	forge.wallet = 10000
	var primary: int = uids[main.HEROES.START_CARDS[main.hero_index]]
	for id in combo.WHIP_MEMBERS:
		whips.advance(0.5, true)
		var stats: Dictionary = game.arcane_weapons.forged_stats.lightning_whip
		expect(whips.fighter.get("level", 0) == panel.get_level("lightning_whip"), "summon inherits actual forge rank")
		expect(whips.fighter.damage == stats.damage and whips.fighter.reach == stats.range, "summon inherits forged damage and reach")
		var plan: Dictionary = forge.preview(primary, [uids[id]])
		expect(L10n.text("%s 将失效") % L10n.text(combo.WHIP_TITLE) in plan.warnings, "set loss warned for " + id)
		expect(forge.attempt(primary, [uids[id]]).ok, "sacrifice " + id)
		expect(not panel.five_whips_active and panel._active_combo_borders.is_empty(), "set borders disabled immediately")
		expect(whips.fighter.is_empty() and whips.summon_left == whips.FIRST_SUMMON, "no paused summon survives losing " + id)
		game._on_upgrade_selected(id)
		expect(panel.five_whips_active and panel.get_level(id) == 1, "redraw reactivates the trio " + id)
	whips.advance(0.5, true)
	expect(whips.fighter.level == 1 and whips.fighter.damage == 40, "redrawn lightning resets the fighter to Lv1")
	game._on_upgrade_selected("lightning_whip")
	game._on_upgrade_selected("lightning_whip")
	var updated: Dictionary = game.arcane_weapons.forged_stats.lightning_whip
	expect(whips.fighter.level == 3 and whips.fighter.damage == updated.damage and whips.fighter.reach == updated.range,
		"pending lashes update even at a third-rank forge milestone")
	paused = false

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await settle()
	PREVIEW = load("res://script/card_preview.gd")
	await check_wildfire_forge()
	await check_whip_forge()
	var ids: Array = main.game.equipment_panel.EQUIP_DEFS.keys()
	for id in ids:
		await fresh()
		# Real character progression must be included in axe/book previews.
		game.current_level = 7
		var ranks := 12 if id in ["summon_bastion", "summon_lance", "summon_halo"] else 3
		if id == "echo_ember": ranks = 11
		if id in ["light_thorn", "thorn_whip", "lightning_whip"]: ranks = 5
		for _step in ranks:
			var before_speed: float = game.player.SPEED
			var data: Dictionary = PREVIEW.build(game,id)
			expect(not data.rows.is_empty() and data.desc.contains("→"), id+" has a numeric comparison")
			var state: int = game.player._critical_rng.state
			PREVIEW.build(game,id)
			expect(state == game.player._critical_rng.state and game.player.SPEED == before_speed, "preview is read-only and consumes no combat RNG")
			game._on_upgrade_selected(id)
			var actual := observed(id)
			for row in data.rows:
				expect(actual.has(row.label) and is_equal_approx(float(actual.get(row.label,-999)),float(row.after)), "%s %s preview=%s actual=%s" % [id,row.label,row.after,actual.get(row.label)])
			if id == "speed_up": expect(game.player.SPEED == before_speed+20,"speed balance remains fixed +20")

	await fresh()
	game.player.healing_multiplier = 1.5
	for id in ["pickup_up","speed_up"]: game._on_upgrade_selected(id)
	var regen: Dictionary = PREVIEW.build(game,"regen_up")
	game._on_upgrade_selected("regen_up")
	for row in regen.rows: expect(is_equal_approx(float(observed("regen_up")[row.label]),float(row.after)),"first growth combo and easy healing are reflected immediately")
	var menu: Node = game.pause_menu
	var panel: Node = game.equipment_panel
	game._on_upgrade_selected("left_fist")
	expect(not panel._slots.left_fist.combo_border.visible,"one fist has no combo border")
	expect(menu._discovery_weight(panel,"right_fist") == 4, "missing fist is favored in a draft")
	var right: Dictionary = menu.upgrade_pool.filter(func(e):return e.id=="right_fist")[0]
	expect(menu._build_card_data(right).combo == "fists", "the second fist advertises the chain")
	var fist: Dictionary = PREVIEW.build(game,"right_fist")
	game._on_upgrade_selected("right_fist")
	for row in fist.rows: expect(is_equal_approx(float(observed("right_fist")[row.label]),float(row.after)),"paired damage and reach match the right glove")
	var lhs: Control = panel._slots.left_fist.combo_border
	var rhs: Control = panel._slots.right_fist.combo_border
	expect(lhs.visible and rhs.visible and lhs.tint != rhs.tint and lhs.phase == rhs.phase, "paired glove borders share a phase but keep distinct colors")
	expect(menu._build_card_data(right).combo == "", "upgrading the pair does not trigger it twice")
	game._on_upgrade_selected("light_thorn")
	game._on_upgrade_selected("thorn_whip")
	var bolt: Dictionary = menu.upgrade_pool.filter(func(e): return e.id == "lightning_whip")[0]
	expect(not panel.five_whips_active and menu._discovery_weight(panel, bolt.id) == 5, "the missing whip is favored")
	expect(menu._build_card_data(bolt).combo == "five_whips", "the third whip advertises the set")
	game._on_upgrade_selected(bolt.id)
	expect(panel.five_whips_active and menu._build_card_data(bolt).combo == "", "the set triggers once")
	for id in panel.COMBOS.WHIP_MEMBERS:
		var border: Control = panel._slots[id].combo_border
		expect(border.visible and border.tint == panel.COMBOS.WHIP_COLOR, "charged border " + id)
	var chosen: Array = []
	for entry in menu.upgrade_pool:
		if entry.id in ["drone_up","bomb","freeze_up"]: chosen.append(entry)
	menu.upgrade_pool = chosen
	for dimensions in [Vector2i(900,600),Vector2i(390,844),Vector2i(844,390)]:
		root.size = dimensions
		await settle()
		menu.show_upgrade_options()
		await settle()
		menu._fit_cards()
		await settle()
		var screen := Rect2(Vector2.ZERO,root.get_visible_rect().size)
		expect(screen.encloses(menu.reroll_button.get_global_rect()),"reroll fits "+str(dimensions))
		expect(screen.encloses(menu._card_area.get_global_rect()),"card area fits "+str(dimensions))
		for card in menu.h_box_container.get_children():
			# Translated explanations can be taller than a phone in landscape.
			# They must fit horizontally and remain reachable in the outer scroll.
			expect(card.get_global_rect().position.x >= 0 and card.get_global_rect().end.x <= screen.end.x,"card width fits "+str(dimensions))
			expect(card.get_global_rect().encloses(card.desc_label.get_global_rect()),"comparison text stays inside card "+str(dimensions))
			expect(card.desc_label.get_content_height() <= card.desc_label.size.y+1,"all rich text visible "+str(dimensions))
		for card in menu.h_box_container.get_children():
			expect(card.get_global_rect().end.y <= menu._card_area.get_global_rect().end.y+1,"all card bottoms fit without scrolling "+str(dimensions))
		menu.hide()
		paused = false

	root.size = Vector2i(900,600)
	var controls: Node = main.mobile_controls
	var settings: Node = root.get_node("SettingsStore")
	settings.set_control_scale(1.15)
	settings.set_control_opacity(0.62)
	settings.set_stick_norm(Vector2(0.2,0.72))
	settings.set_dash_norm(Vector2(0.8,0.73))
	controls.begin_layout_edit()
	await settle()
	expect(controls.stick_base.size.is_equal_approx(Vector2.ONE*112*1.15) and is_equal_approx(controls.stick_base.modulate.a,0.62),"custom control scale/opacity preserved")
	expect(settings.stick_norm == Vector2(0.2,0.72) and settings.dash_norm == Vector2(0.8,0.73),"custom positions preserved")
	var style: StyleBoxFlat = controls.stick_base.get_theme_stylebox("panel")
	expect(style.bg_color.is_equal_approx(Color(0.22,0.24,0.27,0.4)),"actual stick uses neutral semantic style")
	controls.dash_button.set_pressed_visual(true)
	controls.dash_button.set_cooldown(0.5,false,false)
	expect(not controls.dash_button.available and controls.dash_button.progress == 0.5,"cooldown presentation does not change gameplay state")
	controls.end_layout_edit()
	main.show_main_menu()
	if failures.is_empty(): print("PALETTE CARDS OK: %d checks; all equipment upgrades/current character level, shared formulas, read-only preview, combo/heal/fist interactions, three layouts and saved controls" % checks)
	else:
		for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
