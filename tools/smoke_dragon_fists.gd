extends SceneTree

# godot --headless --rendering-method gl_compatibility --script res://tools/smoke_dragon_fists.gd
const FISTS := ["left_fist", "right_fist"]
const AMP := "dragon_amp"
const IDS := ["left_fist", "right_fist", AMP]
const HP := 10000.0
const WINDUP := {"left_fist":0.06, "right_fist":0.12}
const BASE := {"left_fist":14.0, "right_fist":34.0}
const REACH := {"left_fist":60.0, "right_fist":52.0}
const INTERVAL := {"left_fist":0.38, "right_fist":0.85}

var main: Node
var game: Node
var fists: Node
var checks := 0
var failures: Array[String] = []
var song: AudioStreamPlayer

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok: failures.append(why)

func near(actual: float, expected: float, why: String, tolerance := 0.002) -> void:
	check(absf(actual-expected) <= tolerance, "%s expected %.3f, got %.3f" % [why, expected, actual])

func isolate() -> void:
	game = main.game
	fists = game.dragon_fists
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	game.weather.stop()
	game.player.set_physics_process(false)
	game.variety._courier_left = 99999
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED

func enemy(distance: float) -> Node2D:
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(game.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.add_to_group("EnemyGroup")
	game.add_child(actor)
	actor.global_position = game.player.global_position + Vector2.RIGHT*distance
	actor.set_physics_process(false)
	actor.health = HP
	actor.defense = 0.0
	return actor

# Use the real physics callback with a fixed step to measure combat time,
# independent of wall-clock hit stop or how fast the CI host renders.
func advance(ticks: int) -> void:
	for i in ticks: fists._physics_process(0.01)

func hold_regular() -> void:
	fists.set_physics_process(false)
	for id in FISTS: fists.cooldowns[id] = 999.0

func cast(id: String) -> void:
	fists.cooldowns[id] = 0.0
	var before: int = fists.casts
	check(fists.cast(id) and fists.casts == before+1, id+" begins once")
	var stats: Dictionary = fists.forged_stats.get(id,fists.stats_for(id,fists.levels[id]))
	near(fists.cooldowns[id],stats.interval,id+" cooldown matches stats")
	check(not fists.cast(id),id+" cannot duplicate a pending hit")

func ordinary(id: String) -> void:
	await main._launch_run(&"")
	isolate()
	var live := enemy(27)
	var lottery: Script = load("res://script/starter_lottery.gd")
	check(id in lottery.WEAPONS and not AMP in lottery.WEAPONS,id+" counts as a starter, speaker does not")
	check(not fists.cast(id),id+" unavailable before pickup")
	game._on_upgrade_selected(id)
	hold_regular()
	check(fists.levels[id] == 1 and game.equipment_panel.get_level(id) == 1,id+" appears on HUD")
	near(fists.stats_for(id,1).interval,INTERVAL[id],id+" initial interval")
	# Both weapons can hit either side. Neither changes the damage of unrelated attacks.
	for side in [-1,1]:
		live.global_position = game.player.global_position + Vector2.RIGHT*27*side
		live.health = HP
		live.apply_hit({"damage":10,"direction":Vector2.RIGHT,"source":game.player,"hitstop":false})
		near(HP-live.health,10,id+" no directional passive")
		cast(id)
		fists._physics_process(WINDUP[id]-0.005)
		near(HP-live.health,10,id+" no early damage")
		fists._physics_process(0.01)
		near(HP-live.health,10+BASE[id],id+" one contact")
		if id=="right_fist": check(live._blast_velocity.x*side > 0,"right punch knocks away on either side")
		hold_regular()
		advance(95)
		near(HP-live.health,10+BASE[id],id+" no duplicate on recovery")
	live.health = HP
	live.global_position = game.player.global_position + Vector2.RIGHT*(REACH[id]+8.5)
	fists.cooldowns[id] = 0
	check(not fists.cast(id),id+" misses half a pixel outside the body edge")
	live.global_position.x -= 1
	cast(id)
	hold_regular()
	advance(40)
	near(HP-live.health,BASE[id],id+" catches half a pixel of the body")
	cast(id)
	live.global_position.x += 200
	advance(45)
	near(HP-live.health,BASE[id],id+" target escapes during windup")
	live.global_position = game.player.global_position + Vector2.RIGHT*27
	cast(id)
	game.player.apply_electric_stun(0.6)
	advance(10)
	check(not fists.cast(id),id+" cannot fire during electric stun")
	game.player.electric_stun_left = 0
	hold_regular()
	advance(630)
	near(HP-live.health,BASE[id],id+" electric stun cancels pending contact")
	check(fists.burst_strikes == 0,id+" alone cannot flurry")
	live.free()
	game._on_treasure_claimed(id,3)
	check(fists.levels[id] == 4,id+" triple chest levels")
	game._on_treasure_claimed(id,3)
	check(fists.levels[id] == 5 and game.equipment_panel.get_level(id) == 5,id+" normal cap")
	check(not game.pause_menu.available_upgrades().any(func(item): return item.id == id),id+" leaves draft at cap")
	game.end_game()

func flurry() -> void:
	await main._launch_run(&"")
	isolate()
	for id in FISTS: game._on_upgrade_selected(id)
	hold_regular()
	var target := enemy(360)
	advance(710)
	check(fists.burst_strikes == 0,"flurry held when no foe is in reach")
	check(fists.burst_cooldown == 0,"flurry ready after waiting for enemies")
	target.global_position = game.player.global_position+Vector2.RIGHT*34
	var times: Array[int] = []
	var starts: Array[int] = []
	var damage: Array[float] = []
	for tick in 150:
		var previous: float = target.health
		var fired: int = fists.burst_strikes
		fists._physics_process(0.01)
		if fists.burst_strikes > fired: starts.append(tick)
		if previous > target.health:
			times.append(tick)
			damage.append(previous-target.health)
		if times.size() == 12: break
	check(fists.burst_strikes == 12 and times.size() == 12,"ready flurry lands exactly twelve hits, got "+str(damage))
	if times.size() == 12 and starts.size() == 12:
		for i in range(1,12): near(starts[i]-starts[i-1],9,"burst start spacing %d" % i)
		check(times[0] < 20,"ready flurry starts promptly when foe enters")
		# Start times are 90 ms apart and the finisher has a longer windup.
		for i in range(1,12): near(times[i]-times[i-1],11 if i==11 else 9,"flurry spacing %d" % i,1.0)
		for i in 12:
			near(damage[i],BASE[FISTS[i%2]]*(1.6 if i==11 else 0.65),"alternating hit %d" % i)
		near(fists.burst_cooldown,5.0,"six-second cooldown measured from first hit",0.16)
	advance(470)
	check(fists.burst_strikes == 12,"second flurry cannot fire early")
	advance(70)
	check(fists.burst_strikes > 12 and fists.burst_strikes < 24,"second flurry in progress after six seconds")
	fists.set_physics_process(true)
	paused = true
	var clock: float = fists.burst_cooldown
	var health: float = target.health
	var left: int = fists.burst_left
	for frame in 10: await physics_frame
	check(fists.burst_left == left and target.health == health and fists.burst_cooldown == clock,"pause freezes combo and damage")
	paused = false
	hold_regular()
	game.variety.clear_combat_effects()
	check(fists.burst_left == 0 and fists.levels.left_fist == 1 and fists.levels.right_fist == 1,"stage clears flurry but keeps both weapons")
	game.spawner._rest_open = true
	advance(670)
	near(target.health,health,"no lingering or new punches during rest")
	game.spawner._rest_open = false
	target.free()
	game.end_game()

func amplifier() -> void:
	await main._launch_run(&"")
	isolate()
	near(game.player.melee_multiplier,1,"fresh multiplier")
	game._on_upgrade_selected("left_fist")
	var offense: int = game.spawner._offense_cards
	game._on_treasure_claimed(AMP,3)
	check(fists.levels[AMP] == 1 and game.equipment_panel.get_level(AMP) == 1,"speaker is unique in non-forge runs")
	check(game.spawner._offense_cards == offense,"speaker is a passive")
	check(not game.pause_menu.available_upgrades().any(func(item): return item.id == AMP),"speaker leaves draft after pickup")
	hold_regular()
	var live := enemy(-35)
	live.defense = 0.25
	near(game.player.melee_multiplier,1.3,"speaker passive on pickup")
	cast("left_fist")
	hold_regular()
	advance(95)
	near(HP-live.health,14*1.3*0.75,"passive and armor each apply once")
	check(fists.songs == 0 and fists.song_left == 0,"no music before first second")
	advance(10)
	check(fists.songs == 1 and song.playing,"speaker starts first song")
	near(fists.song_left,5.95,"six-second song",0.03)
	near(game.player.melee_multiplier,1.5,"active dragon replaces passive")
	fists.set_physics_process(true)
	paused = true
	var before: float = fists.song_left
	var cooldown: float = fists.song_cooldown
	for frame in 10: await physics_frame
	check(fists.song_left == before and fists.song_cooldown == cooldown and song.stream_paused,"pause freezes speaker timers and audio")
	hold_regular()
	paused = false
	live.health = HP
	cast("left_fist")
	hold_regular()
	advance(590)
	near(HP-live.health,14*1.5*0.75,"song and defense each apply once")
	near(game.player.melee_multiplier,1.5,"song still playing just before six seconds")
	advance(10)
	near(game.player.melee_multiplier,1.3,"passive restored after six seconds")
	check(not song.playing,"combat clock releases music at six seconds")
	advance(1190)
	check(fists.songs == 1,"no early second song")
	advance(10)
	check(fists.songs == 2 and fists.song_left > 5.8,"next song starts eighteen seconds after first")
	game.variety.clear_combat_effects()
	check(fists.song_left == 0 and fists.levels[AMP] == 1 and not song.playing,"stage transition cancels active song, retains speaker")
	near(game.player.melee_multiplier,1.3,"stage transition retains only passive")
	live.free()
	game.end_game()
	near(game.player.melee_multiplier,1.0,"end removes passive")
	check(fists.song_left == 0 and fists.burst_left == 0 and fists.levels.values().count(0) == 3,"end clears controller")

func combined() -> void:
	await main._launch_run(&"")
	isolate()
	for id in IDS: game._on_upgrade_selected(id)
	hold_regular()
	var live := enemy(26)
	# One complete burst has six jabs, five regular crosses and one finisher.
	var expected := (6*14+5*34)*0.65 + 34*1.6
	advance(114)
	check(fists.burst_strikes == 0 and fists.songs == 1,"first flurry waits for opening song")
	advance(110)
	check(fists.burst_strikes == 12 and fists.hits == 12,"only one contact per synchronized strike")
	near(HP-live.health,expected*1.5,"opening flurry receives the song bonus once")
	live.health = HP
	hold_regular()
	advance(600)
	check(fists.burst_strikes == 24 and fists.hits == 24,"second flurry remains automatic")
	near(HP-live.health,expected*1.3,"next flurry keeps only the permanent bonus")
	live.free()
	game.end_game()

func trial() -> void:
	await main._launch_run(&"")
	isolate()
	for hand in FISTS: game._on_upgrade_selected(hand)
	var director: Node = game.trials
	director.begin("speed")
	director.start_attempt()
	var boss: Node2D = director.enemy
	boss.global_position = game.player.global_position + Vector2(40,0)
	var hp: float = boss.boss_current_health
	hold_regular()
	for hand in FISTS:
		fists.cooldowns[hand] = 0
		check(not fists.cast(hand),hand+" cannot target a shielded trial boss")
	advance(650)
	check(fists.burst_strikes == 0,"invulnerable boss does not consume the flurry")
	boss.trial_state = boss.TrialState.RECOVER
	boss._exposed = true
	fists.burst_cooldown = 4
	cast("right_fist")
	hold_regular()
	boss._exposed = false
	advance(30)
	near(boss.boss_current_health,hp,"shield closing before contact blocks the punch")
	check(fists.hits == 0,"no hit credit while shielded")
	boss._exposed = true
	boss.global_position = game.player.global_position + Vector2(81,0)
	cast("left_fist")
	hold_regular()
	advance(30)
	near(hp-boss.boss_current_health,14,"large exposed boss can be hit at the body edge")
	game.end_game()

func forge_run() -> void:
	await main._launch_run(&"",{"cards":IDS})
	isolate()
	var forge: RefCounted = game.forge
	check(forge.enabled,"rolled opening uses forge")
	for id in IDS:
		check(fists.levels[id] == 1 and fists.forged_stats.has(id),id+" forged opening")
		var maximum := 7 if id == AMP else 9
		for rank in range(2,maximum+1):
			game._on_upgrade_selected(id)
			check(fists.levels[id] == rank and game.equipment_panel.get_level(id) == rank,id+" forged rank %d" % rank)
			if id == AMP:
				near(fists.forged_stats[id].interval,19-rank,"speaker rank scales cooldown")
			else:
				var increase := 5 if id=="left_fist" else 12
				var expected: float = (BASE[id]+increase*(forge.power_for(rank)-1))*(1.2 if rank>=9 else 1.0)
				near(fists.forged_stats[id].damage,expected,id+" forge power and awakening %d" % rank)
	near(game.player.melee_multiplier,1.3,"forged speakers do not stack")
	var uids := {}
	for card in forge.cards: uids[card.id] = card.uid
	forge.earn(500)
	forge.seal_stage()
	hold_regular()
	var live := enemy(25)
	fists.song_cooldown = 0
	fists.burst_cooldown = 0
	advance(30)
	check(fists.song_left > 0 and fists.burst_left > 0,"forge test begins during music and flurry")
	var plan: Dictionary = forge.preview(uids.left_fist,[uids.right_fist,uids[AMP]])
	check(plan.valid and plan.warnings.size() >= 3,"forge warns about both sacrifices and broken flurry")
	var result: Dictionary = forge.attempt(uids.left_fist,[uids.right_fist,uids[AMP]])
	check(result.ok and fists.levels.left_fist >= 24,"keep one fist after forging")
	check(fists.song_left == 0 and fists.burst_left == 0,"sacrificing one fist and speaker stops both effects")
	near(game.player.melee_multiplier,1.0,"speaker consumption restores ordinary damage")
	for id in ["right_fist",AMP]:
		check(fists.levels[id]==0 and not fists.forged_stats.has(id) and game.equipment_panel.get_level(id)==0,id+" removed from runtime and HUD")
	var strikes: int = fists.burst_strikes
	hold_regular()
	advance(700)
	check(fists.burst_strikes == strikes and fists.song_left == 0,"single survivor cannot resume combo or music")
	live.health = HP
	cast("left_fist")
	hold_regular()
	advance(25)
	near(HP-live.health,fists.forged_stats.left_fist.damage,"surviving fist damage matches forge")
	live.free()
	game.end_game()

func practice() -> void:
	for id in ["left_fist","right_fist","dragon"]:
		await main._launch_run(StringName(id))
		for retry in 2:
			if retry: await main._on_game_end_ui_retry_pressed()
			isolate()
			for hand in FISTS:
				var expected := 3 if id == hand or id == "dragon" else 0
				check(fists.levels[hand] == expected,id+" practice "+hand)
			check(fists.levels[AMP] == (1 if id == "dragon" else 0),id+" practice speaker")
			check(not game.forge.enabled and game.equipment_panel.get_level("axe_up")==0 and game.equipment_panel.get_level("circle_up")==0,id+" isolated practice loadout")
			if id == "dragon" and not retry:
				game.level_manager.level_need_coin_number = 100000
				for frame in 170: await physics_frame
				check(fists.burst_strikes == 12 and fists.songs == 1 and fists.song_left > 0,"live physics runs a full flurry during the song")
			else:
				for frame in 32: await physics_frame
			check(fists.casts > 0 and fists.hits > 0,id+" automatic practice hits")
			game.end_game()
	await main._launch_run(&"")
	isolate()
	check(fists.forged_stats.is_empty() and fists.levels.values().count(0)==3,"clean normal run after practice")
	near(game.player.melee_multiplier,1.0,"no leaked practice multiplier")
	game.end_game()

func _run() -> void:
	root.size = Vector2i(900,600)
	song = root.get_node("AudioManager").dragon_song
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	for id in FISTS: await ordinary(id)
	await flurry()
	await amplifier()
	await combined()
	await trial()
	await forge_run()
	await practice()
	root.get_node("AudioManager").stop_bgm()
	await create_timer(0.3,true,false,true).timeout
	if failures.is_empty(): print("DRAGON FISTS OK: %d checks covering hit timing, body edges, alternating flurries, song, pause, forge, practice and retry" % checks)
	for why in failures: push_error(why)
	quit(0 if failures.is_empty() else 1)
