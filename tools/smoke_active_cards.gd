extends SceneTree

# The expected exclusions are independent of the implementation's filter.
const RETIRED := ["solar_flare", "kienzan", "kamehameha", "portal_gun", "errand_box", "micro_cell", "small_light", "air_cannon", "big_light"]
const STARTER := preload("res://script/starter_lottery.gd")
const HEROES := preload("res://script/hero_roster.gd")
const CHEST := preload("res://script/treasure_lottery.gd")
const DRAWS := 512
var failures: Array[String] = []
var active := {}
var icons := {}

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok and message not in failures: failures.append(message)

func check_pool(pool: Array, label: String) -> void:
	var seen := {}
	for card in pool:
		check(card.id in active, label + " contains " + card.id)
		check(card.icon in icons, label + " includes an unavailable icon")
		seen[card.id] = true
	check(pool.size() == active.size() and seen == active, label + " should contain each live card once")

func check_spin(machine: Node) -> void:
	if not machine.spinning: machine._on_button()
	for frame in 31:
		machine._process(0.1)
		for i in machine._reels.size():
			var icon: Texture2D = machine._reels[i].texture
			if icon == null:
				check(i < machine.outcomes.size() and machine.outcomes[i].is_empty(), "only a blank reel may have no icon")
			else:
				check(icon.resource_path in icons, "retired artwork on a spinning reel")
	check(machine.revealed, "lottery finishes normally")

func check_starter() -> void:
	for id in STARTER.WEAPONS: check(id in active, "retired starter weapon " + id)
	var seen := {}
	for perk in HEROES.START_CARDS:
		check(perk in active, "retired hero perk " + perk)
		var groups := {}
		# Cover every possible quarter-percent roll, including old jackpot boundaries.
		for n in 400:
			var loadout := STARTER.draw_loadout(perk, n * 0.25)
			groups[loadout.group] = groups.get(loadout.group, 0) + 1
			check(loadout.cards.size() >= 3, "starter hand is complete")
			var owned: Array = loadout.cards + [perk, loadout.backup]
			for group in STARTER.JACKPOTS:
				var complete := STARTER.COMBOS.members_for(group).all(func(id): return id in owned)
				check(complete == (loadout.group == group), "only the rolled starter set is present: " + group)
			check(owned.any(STARTER.has_auto_attack), "usable auto attack after an opening roll")
			check(loadout.backup == "" or loadout.backup in active, "retired backup weapon")
			for id in loadout.cards:
				check(id in active, "retired starter card " + id)
				seen[id] = true
		check(groups == {"":280, "growth":20, "arsenal":20, "crimson":20, "wildfire":20, "five_whips":20, "sky_atlas":20}, "70% mixed and 5% per active set for " + perk)
	check(seen == active, "all live starter cards reachable")
	var starter := STARTER.new()
	root.add_child(starter)
	check_pool(starter._pool, "starter reels")
	starter.open_for(HEROES.START_CARDS[0], 20)
	check_spin(starter)
	check(starter.loadout.group == "five_whips" and starter.loadout.cards == ["light_thorn", "thorn_whip", "lightning_whip"], "whip set on three reels")
	check(starter._title.text == L10n.text(STARTER.COMBOS.WHIP_TITLE), "whip set title")
	check(starter.foil.get_shader_parameter("toon_tint") == STARTER.COMBOS.WHIP_COLOR, "whip set foil")
	starter.open_for(HEROES.START_CARDS[0], 15)
	check_spin(starter)
	check(starter.loadout.group == "wildfire" and starter.loadout.cards == ["molotov_up", "echo_ember", "banana_fan"], "Wildfire on three reels")
	check(starter._title.text == L10n.text(STARTER.COMBOS.WILDFIRE_TITLE), "Wildfire title")
	check(starter.foil.get_shader_parameter("toon_tint") == STARTER.COMBOS.WILDFIRE_COLOR, "Wildfire foil")
	starter.open_for(HEROES.START_CARDS[0])
	check_spin(starter)
	for i in starter.MAX_REROLLS:
		starter._on_reroll_pressed()
		for id in starter.loadout.cards: check(id in active, "retired starter reroll")
		check(starter.spinning, "reroll starts a fresh spin")
		check_spin(starter)
	starter.queue_free()
	paused = false

func check_draft(game: Node, forged: bool) -> void:
	var menu: Node = game.pause_menu
	var panel: Control = game.equipment_panel
	panel.reset_equipment(false)
	if forged: game.forge.begin(game, true)
	menu.reset_draft()
	menu._draft_rng.seed = 20801
	check_pool(menu.upgrade_pool, "draft")
	# Simulate stale entries in a custom pool, including the last-resort redraw path.
	var original: Array = menu.upgrade_pool
	var stale: Array = [original.front()]
	for id in RETIRED:
		var card: Dictionary = STARTER.EQUIPMENT[id].duplicate()
		card.id = id
		stale.append(card)
	menu.upgrade_pool = stale
	var fallback: Array = menu._draw_upgrades(3, [original.front().id])
	check(fallback == [original.front()], "fallback returns only the one live card")
	menu.upgrade_pool = original
	check_pool(menu.available_upgrades(), "eligible upgrades")
	var seen := {}
	for n in DRAWS:
		var hand: Array = menu._draw_upgrades(3, active.keys() if n % 2 else [])
		check(hand.size() == 3, "draft still offers three cards")
		for option in hand:
			check(option.id in active, "retired upgrade " + option.id)
			seen[option.id] = true
	check(seen == active, "all live upgrades reachable")
	menu.show_upgrade_options()
	for n in 3:
		if n: menu._on_reroll()
		for card in menu.h_box_container.get_children():
			check(card.upgrade_id in active and card.icon.texture.resource_path in icons, "retired draft display")
		for id in RETIRED:
			menu.on_card_selected(id)
			check(menu.visible and panel.get_level(id) == 0, "retired selection rejected " + id)
	var eligible: Array = menu.available_upgrades()
	var chosen: String = menu._offered.front()
	menu.on_card_selected(chosen)
	check(panel.get_level(chosen) == 1, "live selection granted")
	if forged:
		check(game.forge.cards.size() == 1 and game.forge.cards.front().id == chosen, "forge receives the live card")

	var chest := CHEST.new()
	root.add_child(chest)
	for n in 64:
		chest.open_lottery(stale if n == 0 else eligible, panel, forged)
		for card in chest.outcomes:
			check(card.is_empty() or card.id in active, "retired treasure")
		if n == 0:
			check(chest._pool == [original.front()], "stale chest leaves only one eligible prize")
			check_spin(chest)
		elif n == 1:
			check(chest._pool == menu.available_upgrades(), "reels skip capped ranks even for a stale pool")
			check_spin(chest)
	if not forged:
		# One rank left for each member guarantees a complete, non-duplicate chest.
		var members: Array = eligible.filter(func(card): return card.id in STARTER.COMBOS.WHIP_MEMBERS)
		for card in members: panel.set_card_count(card.id, 4)
		chest.open_lottery(members, panel, false, 99)
		check_spin(chest)
		check(chest._set_id == "five_whips" and chest._title.text == L10n.text(STARTER.COMBOS.WHIP_TITLE), "three whip prizes reveal the set")
		var fire_pool: Array = []
		for card in eligible:
			if card.id in STARTER.COMBOS.WILDFIRE_MEMBERS:
				var last: Dictionary = card.duplicate()
				last.max_level = panel.get_level(card.id) + 1
				fire_pool.append(last)
		chest.open_lottery(fire_pool, panel, false, 99)
		check_spin(chest)
		check(chest._set_id == "wildfire" and chest._title.text == L10n.text(STARTER.COMBOS.WILDFIRE_TITLE), "three fire prizes reveal the set")
		panel.reset_equipment(false)
	chest.queue_free()
	paused = false

func _run() -> void:
	for id in STARTER.EQUIPMENT:
		if id in RETIRED: continue
		active[id] = true
		icons[STARTER.EQUIPMENT[id].icon] = true
	check(active.size() == 41, "expected 41 available cards including Lightning Whip")
	for id in ["left_fist", "right_fist", "dragon_amp", "summon_bastion", "summon_lance", "summon_halo", "light_thorn", "thorn_whip", "lightning_whip"]:
		check(id in active, "unrelated equipment preserved " + id)
	var codex := {}
	for entry in load("res://script/codex_data.gd").entries():
		if entry.category == 0: codex[entry.id] = true
		check(entry.id not in ["combo_dragon", "combo_dimension", "combo_pocket"], "retired set in codex")
	check(codex == active, "codex matches the active roster")
	seed(6117)
	check_starter()
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.add_to_group("game")
	await process_frame
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for forged in [false, true]: check_draft(game, forged)
	game.queue_free()
	# The final jackpot sound retires in real time, even under --fixed-fps.
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for issue in failures: push_error(issue)
	if failures.is_empty():
		print("ACTIVE CARDS OK: %d active, %d starts, %d drafts, 130 chests, rerolls, forge and codex" % [active.size(), 400 * HEROES.START_CARDS.size(), DRAWS * 2])
	quit(0 if failures.is_empty() else 1)
