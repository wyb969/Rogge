extends SceneTree
## Cover single-weapon selection, rank caps and restoration of the arsenal.

var checks := 0
var errors: Array[String] = []
var g: Node
var w: Node
var signals := 0

func _controllers() -> Dictionary:
	var ranks := {
		"gun_up": g.gun_weapon.level, "axe_up": g.hand_weapon.level,
		"circle_up": g.circle_weapon.card_level, "drone_up": g.drone_controller.level,
		"echo_ember": g.variety.echo_level, "wind_emblem": g.variety.wind_level,
		"molotov_up": g.molotov_controller.level, "summon_lance": g.summons.levels.get("summon_lance", 0)
	}
	for group in [g.melee_weapons, g.arcane_weapons, g.dragon_fists, g.relic_weapons]:
		ranks.merge(group.levels)
	for id in g.forge.STATS.SINGLE_SPELLS:
		ranks[id] = g.get(g.forge.STATS.SINGLE_SPELLS[id]).level
	return ranks

func _init() -> void: call_deferred("_run")
func check(ok: bool, info: String) -> void:
	checks += 1
	if not ok: errors.append(info)

func _pick(id: String) -> void:
	var slot: int = w.ids.find(id)
	check(slot >= 0, "owned choice " + id)
	var page := floori(slot / float(w.PAGE_SIZE))
	while w._page < page: w.next.pressed.emit()
	while w._page > page: w.previous.pressed.emit()
	w.cards[slot % w.PAGE_SIZE].pressed.emit()
	check(w.selected == id, "correct page and card " + id)

func _snapshot() -> Dictionary:
	var p: Node = g.player
	var panel: Node = g.equipment_panel
	var inv: RefCounted = g.forge
	return {
		"controllers": _controllers(), "order": panel._slots.keys(), "nodes": panel.slot_list.get_children(),
		"cards": inv.cards.duplicate(true),
		"economy": [inv.wallet, inv.materials, inv._next_uid, inv.stage_income, inv.run_materials],
		"progress": [g.spawner._offense_cards, g._growth_xp_tenths, p.awakened_crits, g.variety.wildfire.ignite_left],
		"hero": [p.max_player_health, p.SPEED, p.pickup_range, p.pick_shape.shape.radius, p.melee_multiplier, p.growth_move_multiplier, p.growth_heal_multiplier],
		"passives": [p.regen_level, p.shield_level, p.lifesteal_level, p.critical_glasses_level, p.monster_necklace_level, p.forged_passives.duplicate(true), p.awakened.duplicate(), p.orange_weapons.duplicate()],
		"combos": [panel.crimson_active, panel.five_whips_active, panel.wildfire_active, g.growth_combo_active, g.arsenal_combo.unlocked, g.summons.rank],
		"weapons": [g.hand_weapon.level, g.circle_weapon.card_level, g.gun_weapon.level, g.gun_weapon.forged_shot_range, g.drone_controller.level, g.drone_controller.get_damage(), g.summons.levels.duplicate(), g.variety.wildfire.multiplier]
	}

func _layout() -> void:
	var saved := root.size
	for size in [Vector2i(390, 844), Vector2i(844, 390), Vector2i(320, 568), Vector2i(1280, 720)]:
		root.size = size
		for i in 3: await process_frame
		var bounds := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		for node in w.cards + [w._title, w._hint, w.previous, w.next, w.confirm]:
			check(bounds.grow(1).encloses(node.get_global_rect()), "control in viewport " + str(size))
		for card in w.cards:
			check(not card.get_global_rect().intersects(w.confirm.get_global_rect()), "clear confirm at " + str(size))
			for child in card.get_children():
				check(card.get_global_rect().grow(2).encloses(child.get_global_rect()), "card text and icon fit " + str(size))
	root.size = saved

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	main.hero_index = 0
	await main._launch_run(&"", {"cards": []})
	paused = true
	g = main.game
	w = g.reversal.wager
	w.finished.connect(func(): signals += 1)
	check(not w.eligible(g), "one card has nothing to fuse")
	g._on_upgrade_selected("speed_up")
	check(not w.eligible(g), "support-only build cannot roll an unwinnable duel")
	var choices: Array = g.forge.STARTER.WEAPONS + g.forge.OTHER_ATTACKS
	for id in choices + ["shield_up", "regen_up", "critical_glasses", "summon_halo", "summon_bastion", "dragon_amp"]:
		g._on_upgrade_selected(id)
	for i in 2: g._on_upgrade_selected("gun_up")
	for i in 8: g._on_upgrade_selected("critical_glasses")
	g.player.apply_rest_move_speed(40)
	g.player.awakened_crits = 3
	g._growth_xp_tenths = 7
	g.variety.wildfire.ignite_left = 1.7
	g.forge.wallet = 112
	var before := _snapshot()
	var total := 0
	for item in g.forge.cards: total += item.level
	w.open(g)
	check(w.visible and w.active() and w.confirm.disabled, "wait for deliberate choice")
	await _layout()
	_pick("speed_up")
	w._claim()
	check(w.confirm.disabled and not w._fusion.visible and w.visible, "reject a passive as last weapon")
	_pick("gun_up")
	w.suspended = true
	w._claim()
	check(not w._fusion.visible, "nested menu owns input")
	w.suspended = false
	w._claim()
	w._process(0.33)
	w.suspended = true
	w._process(4.0)
	check(w._age == 0.33 and w._voice.stream_paused and w._fusion.visible, "pause clock and audio")
	w.cancel(g)
	w.suspended = false
	w._process(4.0)
	check(_snapshot() == before and signals == 0 and not w.active(), "abort mid-forge without committing")
	for i in choices.size():
		var id: String = choices[i]
		w.open(g)
		_pick(id)
		check(not w.confirm.disabled, "weapon can fight " + id)
		var cap: int = g.forge.rank_cap(id)
		var target := total if cap == 0 else mini(total, cap)
		check(w._target(id) == target, "accurate preview " + id)
		w.confirm.pressed.emit()
		w._claim()
		w._process(1.24)
		check(g.forge.cards == before.cards and signals == i, "no premature merge " + id)
		w._process(0.02)
		w._process(3.0)
		check(not w.visible and w.active() and signals == i + 1, "exactly one commit " + id)
		check(g.forge.cards.size() == 1 and g.forge.cards[0].id == id and g.forge.cards[0].level == target and g.forge.cards[0].tier == 3, "one orange card " + id)
		check(g.equipment_panel._slots.keys() == [id] and g.equipment_panel.get_level(id) == target, "exact HUD match " + id)
		check(g.player.critical_glasses_level == 0 and g.player.shield_level == 0 and g.player.regen_level == 0, "passives unequipped")
		check(not g.arsenal_combo.unlocked and not g.growth_combo_active and not g.equipment_panel.wildfire_active and not g.equipment_panel.five_whips_active and not g.summons.rank, "no set bonuses")
		var live := _controllers()
		for key in choices:
			check(live.get(key, -1) == (target if id == key else 0), "controller %s while using %s" % [key, id])
		if id == "gun_up":
			var stats: Dictionary = g.forge.STATS.profile(g, id, target, g.forge.power_for(target), 1.0)
			check(g.gun_weapon.forged_shot_range == Vector2i(stats.lo, stats.hi), "actual full forge damage")
		g.player.player_health = 111.0 - i
		if i % 2 == 0: w.cancel(g)
		else: w.restore(g)
		w.restore(g)
		check(not w.active() and not w.visible and is_equal_approx(g.player.player_health, 111.0 - i), "never reset hero HP")
		var after := _snapshot()
		for key in before:
			check(before[key] == after[key], "restore %s after %s" % [key, id])
		await process_frame
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	var end := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < end: await process_frame
	for error in errors: push_error(error)
	print("WAGER ", checks, " checks, failures=", errors.size())
	quit(0 if errors.is_empty() else 1)
