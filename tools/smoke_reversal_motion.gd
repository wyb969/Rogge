extends SceneTree
## Sample the actual atlas cells after the pilot's physics step. AI walk
## tests alone don't cover the half-speed input accepted during recovery.
const STEP := 1.0 / 60.0
var errors: Array[String] = []
var checks := 0
var stick: Node
var label := ""

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(label + " " + message)

func tick(b: Node, axis: Vector2) -> void:
	stick.set_move_vector(axis)
	b._physics_process(STEP)
	b.poses._physics_process(STEP)

func wall_stop(b: Node) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1 << 18
	var shape := CollisionShape2D.new()
	var block := RectangleShape2D.new()
	block.size = Vector2(4,300)
	shape.shape = block
	wall.add_child(shape)
	b.get_parent().add_child(wall)
	wall.global_position = b.collision_shape_2d.global_position + Vector2.RIGHT * (b.collision_shape_2d.shape.size.x * 0.5 + 3)
	b.collision_mask = wall.collision_layer
	wall.force_update_transform()
	b.force_update_transform()
	for i in 4:
		tick(b, Vector2.RIGHT)
	check(b.is_on_wall() and b.poses.current == &"idle", "no walking into a wall")
	b.collision_mask = 0
	wall.free()

func exercise(b: Node, stage: int) -> void:
	var r: Node = b.reversal
	var pose: Node = b.poses
	var sprite: Sprite2D = b.sprite_2d
	label = sprite.texture.resource_path
	r.pilot = b
	b.global_position = Vector2.ZERO
	b.collision_mask = 0
	b.player.global_position = Vector2(300,0)
	b.player.velocity = Vector2.ZERO
	var frames := {}
	var changes := 0
	for i in 60:
		var previous := sprite.frame
		# Simulate a dense stream of weapon hits while driving away.
		if i % 4 == 0: pose.hurt_left = 0.18
		tick(b, Vector2.LEFT)
		if i == 0: check(sprite.frame == 1, "first step lifts foot")
		if sprite.frame != previous: changes += 1
		frames[sprite.frame] = true
	check(b.position.x < -100 and sprite.flip_h, "walk away from the AI")
	check(frames.size() == 3 and frames.has_all([0,1,2]), "both strides survive repeated hits")
	check(changes >= 8 and changes <= 13, "readable cadence: %d" % changes)
	tick(b, Vector2(0.04,1))
	check(sprite.flip_h, "near-vertical input retains facing")
	tick(b, Vector2.ZERO)
	check(sprite.flip_h and pose.current == &"idle", "release stick without snapping to AI")
	b.position.x += 28.0
	pose._physics_process(STEP)
	check(sprite.flip_h and pose.current == &"idle", "external displacement is not a step")
	match stage:
		1:
			b.charge_state = b.ChargeState.CHARGE
			b.stop_charge()
			check(sprite.flip_h, "ending a charge retains pilot facing")
		2: b._set_state(b.AttackState.RECOVER,0.64)
		_:
			b.state = b.State.RECOVER
			b.state_left = 0.64
	tick(b, Vector2.ZERO)
	check(pose.current == &"recover", "stationary recovery still plays")
	var start: Vector2 = b.global_position
	for i in 18: tick(b, Vector2.RIGHT)
	check(b.pose_action() == &"recover" and pose.current == &"approach", "recovering pilot steps without cancelling the cooldown")
	check(not sprite.flip_h and absf(b.global_position.x-start.x-r.SPEED[stage-1]*0.55*18*STEP)<0.01, "right at recovery speed")
	for i in 26: tick(b, Vector2.ZERO)
	wall_stop(b)
	r.request(b.role if stage == 5 else 0)
	start = b.global_position
	for i in 6: tick(b, Vector2.LEFT)
	check(pose.current == b.pose_action() and pose.current not in [&"idle",&"recover",&"approach"], "attack pose wins")
	check(b.global_position == start and not sprite.flip_h, "stick never steers a warning")
	stick.clear_move()

func fall(b: Node) -> void:
	b.apply_hit({"damage":1.0e8,"damage_is_final":true,"from_status":true,"hitstop":false})
	var pose: Node = b.poses
	pose._physics_process(STEP)
	check(b.is_visible_in_tree() and pose.current == &"defeat" and pose.sprite.frame == 8, "visible recoil")
	# Advance only the fall clock, keeping the real settlement pending.
	pose._fall_start -= 600
	pose._physics_process(STEP)
	check(pose.sprite.frame == 7, "kneel")
	pose._fall_start -= 550
	pose._physics_process(STEP)
	check(pose.sprite.frame == 11, "fall")
	pose._fall_start -= 300
	pose._physics_process(STEP)
	check(pose.sprite.frame == 11, "hold final pose")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	stick = root.get_node("MobileInput")
	for i in 4: await process_frame
	for stage in range(1,7):
		await main._launch_run(StringName("reversal_%d" % stage))
		var g: Node = main.game
		g.weather.stop()
		# Step a fixed second of movement. An unrelated combat hitstop would
		# make move_and_slide read a shorter physics delta in these manual steps.
		g.combat_feedback.impact_feedback.reset()
		g.reversal.reel._process(3.0)
		g.reversal.reel.confirm()
		g.reversal.reel._process(0.2)
		g.reversal.exchange._process(5.0)
		await physics_frame
		stick.controls_enabled = true
		for b in g.spawner._active_bosses: exercise(b,stage)
		if stage == 6: fall(g.reversal.pilot)
		await main._on_game_end_ui_main_menu_pressed()
		main.reversal_practice.exit_button.pressed.emit()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for sound in root.find_children("*","AudioStreamPlayer",true,false): sound.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for issue in errors: push_error(issue)
	if errors.is_empty(): print("REVERSAL MOTION OK: %d checks on seven bodies" % checks)
	quit(0 if errors.is_empty() else 1)
