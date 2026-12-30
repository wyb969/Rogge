extends SceneTree
var failures: Array[String] = []
var checks := 0
var main: Node
func _init() -> void: call_deferred("_run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func isolate(game: Node) -> void:
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	game.weather.stop()
	game.player.set_physics_process(false)
	game.variety._courier_left = 99999
	if game.level_manager.signal_level_up.is_connected(game.on_level_up): game.level_manager.signal_level_up.disconnect(game.on_level_up)
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]: game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
func enemy(game: Node, offset: Vector2) -> Node2D:
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(game.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.health = 10000
	actor.defense = 0
	actor.add_to_group("EnemyGroup")
	game.add_child(actor)
	actor.global_position = game.player.global_position+offset
	actor.set_physics_process(false)
	return actor
func hold(w: Node) -> void:
	w.set_physics_process(false)
	for id in w.IDS: w.cooldowns[id] = 999
func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	isolate(game)
	var w: Node = game.arcane_weapons
	var ids: Array = []
	for entry in game.pause_menu.available_upgrades(): ids.append(entry.id)
	for id in w.IDS:
		check(ids.has(id),"card is draftable and lottery eligible")
		check(not w.cast(id),"unowned cannot cast")
		check(load(game.equipment_panel.EQUIP_DEFS[id].icon) is Texture2D,id+" equipped icon imports")
		game._on_upgrade_selected(id)
		check(w.levels[id]==1 and game.equipment_panel.get_level(id)==1,"actual card dispatch/HUD")
	hold(w)
	var front := enemy(game,Vector2(50,0))
	var back := enemy(game,Vector2(-60,0))
	var far := enemy(game,Vector2(150,0))
	var side := enemy(game,Vector2(120,50))
	var distant := enemy(game,Vector2(240,0))
	var outside := enemy(game,Vector2(320,0))
	check(w.cast("thorn_whip") and not w.whips.wave.is_empty(),"nearest enemy starts a travelling wave")
	check(front.health==10000 and front.whip_root_left==0,"no instant hit before the wave arrives")
	check(w.whips.voices.size()==4 and w.whips.voices.all(func(v):return v is AudioStreamPlayer and v.bus == &"SFX"),"four dedicated SFX voices")
	w.whips.advance(0.24,false)
	check(w.whips.voices.any(func(v):return v.playing),"rolling thorn SFX plays")
	check(front.health==9968 and is_equal_approx(front.whip_root_left,0.9),"first contact deals 32 and roots for 0.9s")
	check(far.health==10000 and far.whip_root_left==0,"distant target stays mobile ahead of the wave")
	var start := front.global_position
	front._physics_process(0.2)
	check(front.global_position==start and is_equal_approx(front.whip_root_left,0.7),"root stops actual enemy movement")
	w.whips.advance(0.48,false)
	check(far.health==9968 and is_equal_approx(far.whip_root_left,0.9),"a long frame sweeps through the far target")
	check(front.health==9968 and is_equal_approx(front.whip_root_left,0.7),"one wave cannot damage or refresh the same target twice")
	check(back.health==10000 and side.health==10000 and distant.health==10000,"rank one respects direction, width and reach")
	front._physics_process(0.71)
	check(front.whip_root_left==0 and front.electric_stun_left==0,"root expires independently of paralysis")
	check(w.cast("pulse_aura"),"aura casts")
	check(front.health==9960 and back.health==9992 and far.health==9968,"aura hits both sides only within radius")
	check(w.cast("rune_bolt"),"rune casts")
	hold(w)
	var rune: Dictionary = w.runes[0]
	rune.direction = Vector2.RIGHT
	w._physics_process(0.8)
	check(front.health==9942 and far.health==9950,"rune sweeps through multiple targets and reflects on wall")
	check(rune.direction.x<0 and absf(rune.at.x-rune.center.x)<=rune.range,"reflection stays within fixed casting region")
	var hp: float = far.health
	w._sweep(rune,far.global_position-Vector2(1,0),far.global_position+Vector2(1,0))
	check(far.health==hp,"same rune cannot immediately repeat hit")
	w._physics_process(0.5)
	check(front.health<9942,"reflected pass can hit after local cooldown")
	var touching := enemy(game, Vector2.ZERO)
	check(w.cast("thorn_whip"),"point blank cast has a fallback direction")
	w.whips.advance(0.04,false)
	check(touching.health==9968 and touching.whip_root_left>0 and back.health==9992,"wave includes the origin without striking behind")
	check(w.cast("lightning_whip") and not w.whips.bolt.is_empty(),"lightning and thorn casts can coexist")
	w.clear_combat_effects()
	check(w.whips.voices.all(func(v):return not v.playing),"transition stops every whip cue")
	check(w.whips.wave.is_empty() and w.whips.bolt.is_empty(),"transition drops pending wave and lightning")
	check(w.runes.all(func(x):return not x.active) and w.flashes.all(func(x):return x.left==0),"transition clears projectiles and flash pool")
	paused = true
	check(not w.cast("thorn_whip"),"pause blocks casts")
	paused = false
	for id in w.IDS:
		game._on_treasure_claimed(id,3)
		check(w.levels[id]==4 and game.equipment_panel.get_level(id)==4,"real lottery applies3 levels")
		game._on_treasure_claimed(id,3)
		check(w.levels[id]==5 and game.equipment_panel.get_level(id)==5,"lottery clamps remaining rank")
	check(game.spawner._offense_cards==4*5,"capped rewards cannot add phantom offense pressure")
	ids.clear()
	for entry in game.pause_menu.available_upgrades(): ids.append(entry.id)
	for id in w.IDS: check(not ids.has(id),"max rank excluded from draft and lottery")
	hold(w)
	touching.queue_free()
	check(w.cast("thorn_whip"),"rank five wave casts")
	for i in 45: w.whips.advance(1.0/60.0,false)
	check(side.health==9920 and distant.health==9920,"rank five reaches wider and farther for 80 damage")
	check(is_equal_approx(side.whip_root_left,2.1) and is_equal_approx(distant.whip_root_left,2.1),"rank five roots for 2.1 seconds")
	check(outside.health==10000 and back.health==9992,"the longer wave still has forward and rear limits")
	distant.archetype = EnemyData.Archetype.RANGED
	distant.shot_windup = 0.1
	start = distant.global_position
	distant._physics_process(0.12)
	check(distant.global_position==start and distant.shots_fired==1,"rooted ranged enemies can still fire in place")
	w.clear_combat_effects()
	hold(w)
	for i in 100: w.cast("rune_bolt")
	for i in 100: w.cast("thorn_whip")
	for i in 100: w.cast("lightning_whip")
	check(w.runes.size()==8 and w.flashes.size()==12 and w.whips.voices.size()==4,"casting cannot grow the pools")
	check(not w.whips.wave.is_empty() and not w.whips.bolt.is_empty(),"both attacks live during render checks")
	var before: int = w.hits
	hp = front.health
	w._process(0.05)
	for j in 5:
		w.whips.queue_redraw()
		await process_frame
	check(w.hits==before and front.health==hp,"render frames never resolve a pending hit")
	game.end_game()
	check(w.runes.all(func(x):return not x.active) and w.whips.wave.is_empty() and w.whips.bolt.is_empty(),"end_game clears runes and whips")
	await main._launch_run(&"arcane_weapons")
	check(main.game.arcane_weapons.levels.values()==[1,1,1,1],"Debug equips all four arcane cards")
	check(main.game.relic_weapons.levels.silver_knife==1 and main.game.relic_weapons.levels.holy_water==1,"Debug also exposes fixed knife/water")
	await main._launch_run(&"")
	check(main.game.arcane_weapons.levels.values()==[0,0,0,0],"new normal run clears Debug loadout")
	main.game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	# Retire the burst of audio playbacks on the real mixer clock.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	if failures.is_empty():print("ARCANE WEAPONS OK: %d checks; rolling root, aura, ricochet, lottery caps, bounded effects, pause/end/new-run" % checks)
	for message in failures:push_error(message)
	quit(0 if failures.is_empty() else 1)
