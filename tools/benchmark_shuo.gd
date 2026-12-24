extends SceneTree
## Run headless with --fixed-fps 60 --script res://tools/benchmark_shuo.gd
## and optional -- <first_seed> <exclusive_end> <stride>. Real damage, no invulnerability.
var main: Node
var hits := 0
var injury := 0.0
var failed := false

func _init() -> void:
	call_deferred("_run")

func _hurt(amount: float) -> void:
	injury += amount
	hits += 1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size()>0 else 0
	var end := int(args[1]) if args.size()>1 else first+1
	var stride := maxi(1,int(args[2])) if args.size()>2 else 1
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for key in range(first,end,stride):
		await _duel(key)
		await main._on_game_end_ui_main_menu_pressed()
		for i in 3: await process_frame
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	quit(1 if failed else 0)

func _duel(key: int) -> void:
	seed(key)
	await main._launch_run(&"balance_random")
	var g: Node = main.game
	var p: Node = g.player
	var t: Node = g.trials
	var ranks := {}
	for card in g.forge.cards: ranks[card.id] = card.level
	hits = 0
	injury = 0.0
	p.health_damaged.connect(_hurt)
	p._critical_rng.seed = key
	t._watch_button.pressed.emit()
	t._pilot.rng.seed = key+78
	seed(key+1000)
	var b: Node = t.enemy
	var total: float = b.health_max_value
	var force: float = b.duel.force
	var left := total
	var breaks := 0
	var storm := -1.0
	var action := -1.0
	var minimum := 1.0
	var history := []
	for frame in 150*60:
		if not t.active_fight(): break
		if frame%300==0: history.append(roundi(100.0*b.boss_current_health/total))
		if b.phase==1 and storm<0: storm=t.elapsed
		if b.phase==1 and b.rig.ability in [4,5,6,8] and action<0: action=t.elapsed
		breaks=b.breaks
		left=b.boss_current_health
		minimum=minf(minimum,p.player_health/p.max_player_health)
		await physics_frame
	var alive: bool = p.player_health>0
	if t.active_fight() or t._pilot!=null or (t._passed and (not alive or action<0)):
		failed = true
	print("DUEL ",JSON.stringify({"key":key,"ranks":ranks,"hp":p.max_player_health,"dr":p.damage_reduction,
		"max":total,"scale":force,"sec":snappedf(t.elapsed,0.01),"left":roundi(left),"win":t._passed,
		"phase":snappedf(storm,0.01),"action":snappedf(action,0.01),"p":roundi(p.player_health),
		"min_hp":snappedf(minimum,0.001),"hits":hits,"injury":roundi(injury),"breaks":breaks,"history":history}))
