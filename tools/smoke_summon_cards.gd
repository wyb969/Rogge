extends SceneTree
## Exercise a genuine jackpot, all draft ranks and removal through the forge.
const SET := preload("res://script/equipment_combos.gd")
const IDS := SET.SUMMON_MEMBERS
# Trial II milestones: Bastion HP, Lance damage, Halo heal, missile cooldown.
const STATS := {
	1: [960, 42, 16, 0.0], 3: [1360, 58, 28, 0.0],
	4: [1510, 64, 34, 4.2], 5: [1660, 70, 40, 3.85],
	6: [1910, 80, 46, 3.50], 7: [2060, 86, 52, 3.15],
	9: [2460, 102, 64, 2.45], 12: [3010, 124, 82, 1.75]
}

var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	var slot: Node = main.starter_lottery
	var perk: String = main.HEROES.START_CARDS[main.hero_index]
	slot.open_for(perk, 25)
	slot._on_button()
	slot._process(3.0)
	check(slot.loadout.group == "sky_atlas" and slot.loadout.cards == IDS, "Atlas jackpot")
	check(slot._title.text == L10n.text(SET.SUMMON_TITLE) and slot.foil.get_shader_parameter("toon_tint") == SET.SUMMON_COLOR, "jackpot reveal")
	slot._on_button()
	for i in 3: await process_frame
	var g: Node = main.game
	g.spawner.stop_run()
	g.weather.stop()
	var f: RefCounted = g.forge
	var s: Node = g.summons
	var panel: Node = g.equipment_panel
	var uid := {}
	for card in f.cards: uid[card.id] = card.uid
	check(f.enabled and f.cards.size() == 4 and uid.has(perk), "three bots and a hero perk in the forge")
	check(panel._active_combo_borders.size() == 3, "three linked borders")
	for border in panel._active_combo_borders:
		check(border.tint == SET.SUMMON_COLOR and border.visible, "Atlas border")
	f.seal_stage()
	f.wallet = 10000
	for n in range(1, 13):
		for id in IDS:
			if n > 1:
				g._on_upgrade_selected(id)
			var label := "%s Lv.%d" % [id,n]
			check(s.levels[id] == n and panel.get_level(id) == n, label + " synchronized")
			check(f._card(uid[id]).tier == mini(3, floori(n/3.0)), label + " quality")
			check(g.player.awakened.has(id) == (n >= 9), label + " awakening")
			check(s.rank == (n if id == IDS.back() or n == 1 else n-1), label + " Atlas follows the lowest rank")
		var tank: Dictionary = s.profiles[IDS[0]]
		var gun: Dictionary = s.profiles[IDS[1]]
		var aura: Dictionary = s.profiles[IDS[2]]
		if STATS.has(n):
			check([tank.hp,gun.dmg,aura.heal,gun.rocketCd] == STATS[n], "trial stats Lv.%d" % n)
		check(tank.shred == maxi(n-3,0) * 3 / 100.0 and aura.buff == tank.shred, "3 percentage points per level")
		check(gun.missiles == clampi(n-3,0,4), "salvo size")
		if n == 3:
			var rows: Array = g.pause_menu.PREVIEW.build(g, IDS[1]).rows
			check(rows.any(func(r): return r.label == "齐射枚数" and r.before == 0 and r.after == 1), "first missile is previewed")
			check(rows.any(func(r): return r.label == "导弹间隔" and r.before == 0 and r.after == 4.2), "first salvo interval")
		if n == 6:
			var capped: Dictionary = f.preview(uid[IDS[0]], [uid[IDS[2]]])
			check(capped.valid and capped.up == 0 and capped.stay + capped.down == 100 and capped.levels.stay == 12, "exact inheritance at cap")
		if n == 7:
			check(not f.preview(uid[IDS[0]],[uid[IDS[2]]]).valid, "over-cap combination blocked")
	check(s.mech.dr == 0.86 and s.mech.life == 10 and s.mech.slamDmg == 122, "maximum Atlas")
	for id in IDS:
		check(f.add_card(id) == -1 and not f.preview(uid[id],[]).valid, id + " cannot overlevel")
	check(not g.pause_menu.available_upgrades().any(func(e): return e.id in IDS), "capped summons leave the draft")
	s.request_board()
	for i in 3: await physics_frame
	check(s.piloting, "pilot the complete set")
	var plan: Dictionary = f.preview(uid[perk], [uid[IDS[2]]])
	check(L10n.text("%s 将失效") % L10n.text(SET.SUMMON_TITLE) in plan.warnings, "preview warns of losing Atlas")
	check(f.attempt(uid[perk], [uid[IDS[2]]]).ok, "sacrifice Halo")
	check(not s.piloting and s.rank == 0 and s.levels.size() == 2 and not s.levels.has(IDS[2]), "immediate dismount and retirement")
	check(panel._active_combo_borders.is_empty() and not g.player.awakened.has(IDS[2]), "links and awakening cleared")
	check(g.pause_menu._discovery_weight(panel, IDS[2]) == 5, "reacquisition is favored")
	g._on_upgrade_selected(IDS[2])
	check(s.rank == 1 and panel._active_combo_borders.size() == 3, "set reactivates at lowest rank")
	g.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	# Let the dummy audio mixer release the jackpot and level-up voices.
	for audio in root.find_children("*","AudioStreamPlayer",true,false): audio.stop()
	var end := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < end: await process_frame
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("SUMMON CARDS OK checks=",checks)
	quit(0 if failures.is_empty() else 1)
