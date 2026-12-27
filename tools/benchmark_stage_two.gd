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
	var mobile := root.get_node("MobileInput")
	mobile.controls_enabled = true
	seed(key+1000)
	var b: Node = s._active_bosses[0]
	var total: float = b.health_max_value
	var left := total
	var second_phase := -1.0
	var minimum := 1.0
	var slashes := 0
	var dashes := 0
	for frame in 90*60:
		if not is_instance_valid(b) or p.player_health <= 0.0: break
		if b.phase==2 and second_phase<0: second_phase=s.run_seconds
		slashes=b.slash_count
		dashes=b.dash_count
		left=b.boss_current_health
		minimum=minf(minimum,p.player_health/p.max_player_health)
		if b.is_dying:
			mobile.clear_move()
		else:
			# Stay within melee range, circle to evade the visible lane, and
			# dash past a locked slash only when the ordinary cooldown allows.
			var offset: Vector2 = b.global_position - p.global_position
			var direction := offset.normalized()
			var stick := direction if offset.length()>74.0 else direction.orthogonal()
			var action: StringName = b.pose_action()
			if action in [&"dash_warn",&"dash"]:
				stick = Vector2.RIGHT.rotated(b.attack_angle).orthogonal()
			var threatened: bool = action==&"slash_warn" and b.slash_contains(p.global_position)
			mobile.set_move_vector(direction if threatened else stick)
			if threatened and p.can_dash and b.state_left<=0.14: mobile.request_dash()
		await physics_frame
	mobile.clear_move()
	mobile.clear_dash()
	mobile.controls_enabled = false
	if is_instance_valid(b) and p.player_health>0.0: failed = true
	print("STAGE_KNIGHT ",JSON.stringify({"key":key,"ranks":ranks,"hp":p.max_player_health,"dr":p.damage_reduction,
		"max":total,"sec":snappedf(s.run_seconds,0.01),"left":roundi(left),"win":s._bosses_cleared.has(2),
		"phase":snappedf(second_phase,0.01),"p":roundi(p.player_health),
		"min_hp":snappedf(minimum,0.001),"slashes":slashes,"dashes":dashes}))
