extends SceneTree
## --fixed-fps 60 --script res://tools/benchmark_stage_two.gd -- <start> <end> <stride>
## Fresh level-eight heroes with a rolled starter, seven picks and one rest.
## Exercise the stage fight, without the preceding wave or any guardian powers.
const REST := ["max_hp","defense","cooldown","move_speed"]
var main: Node
var failed := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size()>0 else 0
	var end := int(args[1]) if args.size()>1 else first+1
	var stride := maxi(1,int(args[2])) if args.size()>2 else 1
	root.get_node("SettingsStore").set_difficulty(1)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for key in range(first,end,stride):
		await _attempt(key)
		await main._on_game_end_ui_main_menu_pressed()
		for i in 3: await process_frame
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	quit(1 if failed else 0)

func _attempt(key: int) -> void:
	seed(key+333)
	main.hero_index = key%4
	var roll = load("res://script/starter_lottery.gd")
	var kit: Dictionary = roll.draw_loadout(main.HEROES.START_CARDS[main.hero_index])
	var choices: Array = []
	for i in 7:
		choices.append(kit.cards.pick_random() if randf()<0.65 else roll.WEAPONS.pick_random())
	await main._launch_run(&"",kit)
	var g: Node = main.game
	var p: Node = g.player
	var s: Node = g.spawner
	g.current_level = 8
	g.level_manager.level = 8
	p.apply_level_growth(8)
	for id in choices: g._on_upgrade_selected(id)
	g._ensure_rest_hub()
	g._on_rest_reward(REST[(key/4)%4])
	p._critical_rng.seed = key+156
	var ranks := {}
	for card in g.forge.cards: ranks[card.id] = card.level
	s.debug_start_stage2_boss()
	var pilot = load("res://shuo/sparring.gd").new()
	pilot.rng.seed = key+78
	seed(key+1000)
	var b: Node = s.stage_duelist
	var total: float = b.health_max_value
	var force: float = b.duel.force
	var left := total
	var breaks := 0
	var storm := -1.0
	var action := -1.0
	var minimum := 1.0
	for frame in 90*60:
		if not is_instance_valid(s.stage_duelist): break
		if b.phase==1 and storm<0: storm=s.run_seconds
		if b.phase==1 and b.rig.ability in [4,5,6,8] and action<0: action=s.run_seconds
		breaks=b.breaks
		left=b.boss_current_health
		minimum=minf(minimum,p.player_health/p.max_player_health)
		pilot.step(g,b)
		await physics_frame
	pilot.stop()
	if is_instance_valid(s.stage_duelist): failed = true
	print("STAGE_DUEL ",JSON.stringify({"key":key,"ranks":ranks,"hp":p.max_player_health,"dr":p.damage_reduction,
		"max":total,"scale":force,"sec":snappedf(s.run_seconds,0.01),"left":roundi(left),"win":s._bosses_cleared.has(2),
		"phase":snappedf(storm,0.01),"action":snappedf(action,0.01),"p":roundi(p.player_health),
		"min_hp":snappedf(minimum,0.001),"breaks":breaks}))
