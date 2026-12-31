extends SceneTree
## Godot 4.7 --headless --rendering-method gl_compatibility --fixed-fps 60
## --script res://tools/benchmark_reversal.gd -- pursue 730
## Other inputs: stand (cast in place), idle (no commands), main, alt.
## An optional third argument restricts the run to one stage (1–6).
## The regular practice setup owns both combatants and their real loadouts.
const LIMIT := 90.0
var main: Node
var stick: Node
var style := "pursue"
var trial_seed := 730
var failed := false
var hits := 0
var rolls := 0

func _init() -> void: call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: style = args[0]
	if args.size() > 1: trial_seed = int(args[1])
	var single := int(args[2]) if args.size() > 2 else 0
	if style not in ["pursue","stand","idle","main","alt"] or single < 0 or single > 6:
		push_error("Use pursue|stand|idle|main|alt, seed and optional stage")
		quit(2)
		return
	stick = root.get_node("MobileInput")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5: await process_frame
	print("Reversal benchmark ", ProjectSettings.get_setting("application/config/version"), " ", style, " ", trial_seed)
	for stage in range(1,7):
		if single and single != stage: continue
		await _fight(stage)
		await main._on_game_end_ui_main_menu_pressed()
		for i in 4: await process_frame
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	paused = false
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failed else 0)

func _drive(duel: Node, offset: Vector2, casts: Array) -> void:
	if style == "idle": return
	if style != "stand":
		stick.set_move_vector(offset.normalized() if offset.length() > 62.0 else Vector2.ZERO)
	var slot := 0 if casts[0] <= casts[1] else 1
	if duel.cooldown[slot] > duel.cooldown[1-slot]: slot = 1-slot
	if style == "main": slot = 0
	if style == "alt": slot = 1
	duel.request(slot)

func _fight(stage: int) -> void:
	seed(trial_seed + stage)
	await main._launch_run(StringName("reversal_%d" % stage))
	var g: Node = main.game
	var p: Node = g.player
	var r: Node = g.reversal
	p._critical_rng.seed = trial_seed + stage
	# Acknowledge the rule when it is fully visible.
	# Start timing once the role exchange completes.
	var accepted := false
	for i in 540:
		if r.fighting(): break
		if not accepted and is_instance_valid(r.reel) and r.reel._waiting:
			r.reel.confirm()
			accepted = true
		await process_frame
	if not accepted or not r.fighting() or not r.practice or r.stage != stage or paused:
		push_error("Practice failed to start on stage %d" % stage)
		failed = true
		return
	var members: Array = g.spawner._active_bosses.duplicate()
	var hp := 0.0
	for boss in members: hp += boss.health_max_value
	hits = 0
	rolls = 0
	p.health_damaged.connect(func(_damage): hits += 1)
	p.dash_started.connect(func(_at): rolls += 1)
	var elapsed := 0.0
	var next_input := 0.0
	var casts := [0,0]
	var previous := [0.0,0.0]
	stick.controls_enabled = true
	for frame in 12000:
		if not r.fighting() or elapsed >= LIMIT: break
		if paused or not is_instance_valid(r.pilot) or r.pilot.is_dying:
			push_error("Invalid duel state at stage %d, frame %d" % [stage,frame])
			failed = true
			break
		if elapsed >= next_input:
			_drive(r, p.global_position-r.pilot.global_position, casts)
			next_input += 0.20
		await physics_frame
		elapsed += g.get_physics_process_delta_time()
		for i in 2:
			if r.cooldown[i] > previous[i]: casts[i] += 1
			previous[i] = r.cooldown[i]
	stick.clear_move()
	stick.clear_dash()
	stick.controls_enabled = false
	var remaining := 0.0
	for boss in members:
		if is_instance_valid(boss): remaining += boss.boss_current_health
	var outcome := "timeout"
	if r.mode in [r.Mode.WON,r.Mode.PICK]: outcome = "win"
	if r.mode == r.Mode.LOST: outcome = "loss"
	if outcome == "timeout": failed = true
	print("REV ", JSON.stringify({
		"stage":stage, "style":style, "seed":trial_seed, "sec":snappedf(elapsed,0.01),
		"outcome":outcome, "hits":hits, "rolls":rolls, "casts":casts,
		"boss_hp":roundi(hp), "boss_lost":roundi(hp-remaining),
		"hero_hp":roundi(p.max_player_health), "hero_lost":roundi(p.max_player_health-p.player_health)
	}))
