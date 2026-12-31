extends SceneTree
## Check temporary awakening through live controllers without replaying upgrades.

class Target extends Node2D:
	var pulses := 0
	var damage := 0.0
	func apply_hit(hit: Dictionary) -> void:
		if hit.source == get_parent().player and hit.get("from_status", false):
			pulses += 1
			damage += hit.damage

var failures: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures.append(note)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	await main._launch_run(&"", {"cards":[]})
	paused = true
	var game: Node = main.game
	var gear: Node = game.equipment_panel
	var p: Node = game.player
	var forge: RefCounted = game.forge
	var loan: RefCounted = load("res://script/fate_orange.gd").new()
	for id in gear.EQUIP_DEFS:
		var n := 9 if id in ["gun_up","left_fist"] else 3 if id=="critical_glasses" else 1
		while gear.get_level(id) < n:
			if forge.add_card(id) < 0: break
	var cards: Array = forge.cards.duplicate(true)
	var slots: Array = gear.slot_list.get_children()
	var awakened: Dictionary = p.awakened.duplicate()
	var orange: Dictionary = p.orange_weapons.duplicate()
	var fists: Node = game.dragon_fists
	var left: float = fists._stats("left_fist").damage
	var right: float = fists._stats("right_fist").damage
	var dash_cd: float = p.dash_base_cooldown()
	var speed: float = p.SPEED
	var ability_cd: float = game.black_hole._cooldown
	var money := [forge.wallet, forge._next_uid, forge.materials, game.spawner._offense_cards]
	p.player_health = 38
	p.shield = 7
	game.variety.wildfire.ignite_left = 1.37
	check(loan.eligible(game), "campaign can roll a useful upgrade")
	loan.begin(game)
	loan.begin(game)
	check(loan.active() and paused, "one loan under pause")
	check(p.player_health == 38 and p.shield == 7 and p.SPEED == speed, "no free heal, shield or ranks")
	check(game.black_hole._cooldown == ability_cd and game.variety.wildfire.ignite_left == 1.37, "cooldowns not reset")
	check(gear.slot_list.get_children() == slots, "reuse equipment nodes")
	gear.refresh_language()
	for card in forge.cards:
		var id: String = card.id
		check(card.tier == 3 and gear.get_level(id) == card.level, id+" tier and rank")
		check(gear._slots[id].level_label.get_theme_color("font_color") == gear.QUALITY.COLORS[3], id+" color after locale change")
		if id != "dragon_amp":
			check(gear._slots[id].icon_wrap.tooltip_text.contains(L10n.text(forge.STATS.orange_text(id))), id+" visible awakening")
		if id == "dragon_amp":
			check(not p.orange_weapons.has(id) and not p.awakened.has(id), "speaker remains a passive")
		elif forge.STATS.AWAKEN.has(id):
			check(p.awakened.has(id), id+" specialized awakening")
		else:
			check(p.orange_weapons.get(id, 0) == card.level, id+" contributes actual rank to the dash pulse")
	check(is_equal_approx(p.dash_base_cooldown(), dash_cd*0.75), "shorter dash")
	check(game.freeze_controller.get_slow_factor() == 0, "freeze immobilizes")
	check(fists._stats("left_fist").damage == left, "permanent fist not boosted twice")
	check(is_equal_approx(fists._stats("right_fist").damage, right*1.2), "temporary fist bonus")
	forge.refresh_level_stats()
	check(p.orange_weapons.has("axe_up") and p.orange_weapons.has("circle_up"), "level refresh keeps loan")
	var s: Node = game.summons
	var tank = s.bots[0]
	tank.hp = 20.0
	s._hurt_bot(0, 99999.0)
	check(tank.hp == 1 and tank.saved and tank.shield == 2, "awakened bastion intercepts a lethal hit")
	check(s._awakened(1) and s._awakened(2) and s.rank == 1, "lance and halo awaken without rank growth")
	var normal_crit: float = p.forged_passives.critical_glasses.crit
	for i in 5:
		check(is_equal_approx(p.roll_critical_multiplier({"damage":10}), normal_crit*(2 if i==4 else 1)), "fifth direct critical")
	var target := Target.new()
	target.add_to_group("EnemyGroup")
	game.add_child(target)
	target.global_position = p.global_position + Vector2(24, 0)
	var expected := 0
	for rank in p.orange_weapons.values(): expected += 2 * int(rank)
	paused = false
	p._emit_dash_skills()
	paused = true
	check(target.pulses == 1 and target.damage == expected, "exactly one pulse at true rank sum")
	p.player_health = 24
	p.shield = 3
	loan.restore(game)
	loan.restore(game)
	check(not loan.active() and forge.cards == cards, "restores card UID, tier, order and level")
	check([forge.wallet,forge._next_uid,forge.materials,game.spawner._offense_cards] == money, "economy and threat untouched")
	check(p.player_health == 24 and p.shield == 3, "combat losses kept")
	check(p.orange_weapons == orange and p.awakened == awakened, "permanent skills and only those remain")
	check(p.dash_base_cooldown()==dash_cd and game.freeze_controller.get_slow_factor()>0, "ordinary passives restored")
	check(fists._stats("right_fist").damage==right and not s._awakened(1), "ordinary controllers restored")
	for card in cards:
		check(gear._slots[card.id].level_label.get_theme_color("font_color") == gear.QUALITY.COLORS[card.tier], card.id+" rank color restored")
	for i in 6: forge.add_card("critical_glasses")
	p.awakened_crits = 3
	loan.begin(game)
	p.roll_critical_multiplier({"damage":10})
	loan.restore(game)
	check(p.awakened_crits == 4, "permanent critical streak continues")
	main.show_main_menu()
	await main._launch_run(&"")
	paused = true
	game = main.game
	p = game.player
	gear = game.equipment_panel
	for i in 5: game._on_upgrade_selected("critical_glasses")
	game._on_upgrade_selected("speed_up")
	game._on_upgrade_selected("lifesteal_up")
	check(not game.forge.enabled and loan.eligible(game), "classic support")
	loan.begin(game)
	for i in 5:
		check(p.roll_critical_multiplier({"damage":10}) == (4 if i==4 else 2), "classic critical awakening")
	p.player_health = 10
	p.notify_damage_dealt(12)
	check(p.player_health >= 10 + 0.02*(p.max_player_health-10), "classic lifesteal awakening")
	loan.restore(game)
	check(p.orange_weapons.is_empty() and p.awakened.is_empty() and game.forge.cards.is_empty(), "classic state restored")
	gear.reset_equipment(false)
	check(not loan.eligible(game), "skip empty loadout")
	for i in 10: game._on_upgrade_selected("speed_up")
	check(loan.eligible(game), "high classic ranks lack permanent forge awakenings")
	loan.begin(game)
	check(p.awakened.has("speed_up"), "high classic ranks also awaken")
	loan.restore(game)
	check(not p.awakened.has("speed_up"), "high classic state restored")
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 10: await process_frame
	for failure in failures: push_error(failure)
	print("FATE ORANGE ",checks," checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
