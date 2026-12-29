extends SceneTree
## Complete real game scene. Do not change the production draft or roller.
const SPEC := preload("res://script/summon_stats.gd")
const IMPACT_TIMES := [0.59, 0.95, 1.245, 2.12, 2.56]
const IMPACT_X := [-72, 72, 72, 72, -72]
var failed: Array[String] = []
var checks := 0
var main: Node

func check(ok: bool, note: String) -> void:
	checks+=1
	if not ok: failed.append(note)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await main._launch_run(&"atlas")
	var g: Node = main.game
	var p: Node = g.player
	var s: Node = g.summons
	var knight: Node = g.spawner._active_bosses[0]
	knight.global_position = p.global_position+Vector2(110,0)
	knight.reset_physics_interpolation()
	# Allow allies to fight during the complete introduction. Their hits
	# may slow time and accumulate the knight's three-second control guard.
	var end_pose := 0.0
	var saw_pause := false
	for i in 510:
		await physics_frame
		if s.board_age < 0.0:
			if end_pose>0: break
			continue
		end_pose = s.board_age
		check(s.piloting and not s.grabbing() and s.slams==0 and s.remaining==s.mech.life,"boarding reserves a full battery without attacking")
		if not saw_pause and end_pose>0.4:
			saw_pause = true
			paused = true
			for j in 4: await process_frame
			check(s.board_age==end_pose and s._board_voice.stream_paused,"pause freezes the entry pose and voice")
			paused = false
	check(saw_pause and end_pose>=s.BOARD_TIME-0.018 and s.board_age<0 and s.piloting,"full drop, cockpit jump and ignition")
	check(s.bots[1].data.missiles==4 and s.launched>=4,"allied launcher stays live during boarding")
	for frames in preload("res://script/hero_roster.gd").FRAMES:
		for t in [0.3,0.5,0.7,0.9,1.0,1.16,1.44,1.7,1.97,2.07,2.21,2.35,2.46]:
			check(s.BOARDING_ART._pose(frames,t) != null,"hero pose at " + str(t))
	s._disembark(true)
	s._embark()
	Input.action_press("roll")
	for i in 3: await physics_frame
	Input.action_release("roll")
	check(s.piloting and p.atlas_air>0 and s.board_age<0 and not s._board_voice.playing,"dash interrupts the introduction and immediately takes flight")
	g.end_game()
	main.show_main_menu()
	# Start the independent five-slam regression with a fresh, unguarded
	# knight and the same weapon cooldowns as before the entry animation.
	await main._launch_run(&"atlas")
	g = main.game
	p = g.player
	s = g.summons
	knight = g.spawner._active_bosses[0]
	knight.global_position = p.global_position+Vector2(110,0)
	knight.reset_physics_interpolation()
	for i in 90:
		await physics_frame
		if s.board_age>=0: s._tick_boarding(s.BOARD_TIME)
		if s.grabbing() and s._age>=0.12: break
	check(s.rank==7 and s.piloting and s._hud.visible,"debug opens in a level seven mech")
	check(s.grabbing() and s._caught==knight,"real knight in grip")
	check(p.atlas==s and p.animated_sprite_2d.visibility_layer==0,"one body, not a second hero")
	check(is_equal_approx(s.pilot_hit(100),14.04),"linked defensive multiplication")
	check(s.bots[0].data.shred==0.12 and s._power(100,1)==112,"rank 7 break and amplification")
	check(s.bots[1].data.missiles==4 and s.launched==0,"loaded rack holds while knight is in hand")
	var ttl: float = s.remaining
	var grip_time: float = s._age
	paused = true
	for i in 10: await process_frame
	check(s._age==grip_time and s.remaining==ttl,"pausing freezes grab and battery")
	paused = false
	var start: Vector2 = p.global_position
	Input.action_press("roll")
	for i in 2: await physics_frame
	Input.action_release("roll")
	check(p._atlas_queued and not p.dashing,"dash waits for the last slam")
	var observed := 0
	var peak_stretch := 0.0
	var stare_frames := 0
	var crossings := Vector3(-1, -1, -1)
	var last_held := 0.0
	var nominal: Vector2 = knight.base_sprite_scale
	var airborne := false
	var health: float = knight.boss_current_health
	for i in 430:
		await physics_frame
		if s.grabbing():
			check(s.launched==0,"the launcher does not target the captive")
			last_held = s._age
			var offset: Vector2 = knight.global_position - s._origin
			var body: Transform2D = knight.sprite_2d.transform
			# Measure the sprite along the direction of pull, even on diagonal swings.
			var pose: Vector3 = s.ART.load_pose(s._age)
			if pose.y>0.0:
				var axis := Vector2.from_angle(pose.z)
				var length_scale := Vector2(body.x.dot(axis)/nominal.x,body.y.dot(axis)/nominal.y).length()
				peak_stretch = maxf(peak_stretch,length_scale)
			# Measure the actual rendered bands, not just the transform of the sprite.
			if s.slams == 1 and s._age > 0.75 and knight.summon_grip != null:
				var skin: RefCounted = knight.summon_grip.skin
				if skin and skin.stroke == 1:
					skin.build_grid()
					var pin: int = skin.N >> 1
					for j in 3:
						var vertex: int = (pin + j * (pin >> 1)) * skin.ROW + pin
						var world: Vector2 = knight.sprite_2d.global_transform * skin.points[vertex]
						if world.x > s._origin.x and crossings[j] < 0.0: crossings[j] = s._age
			if s._age>=1.50 and s._age<=1.93 and s.slams==3 and offset.distance_to(Vector2(82,-64))<5 \
					and knight.sprite_2d.flip_h and knight.poses.current == &"idle":
				stare_frames += 1
			if s.slams>observed and observed<IMPACT_TIMES.size():
				var last := observed==4
				var hit_time: float = IMPACT_TIMES[observed]
				var dx: float = IMPACT_X[observed]
				check(s._age>=hit_time and s._age-hit_time<0.017,"impact timing "+str(s.slams))
				check(absf(offset.x-dx)<0.15,"impact side and reach "+str(s.slams))
				var strike: Vector2 = s._origin + Vector2(dx,0)
				var kind := &"final" if last else &"slam"
				check(s._fx.any(func(v): return v.kind==kind and v.at.distance_to(strike)<.1 and is_equal_approx(v.left,v.duration)), "fresh pulse at real impact")
				var height := Vector2(body.x.y,body.y.y).length()/nominal.y
				var width := Vector2(body.x.x,body.y.x).length()/nominal.x
				check(absf(height-(0.23 if last else 0.40))<0.03 and width>1.45,"impact squash and bulge "+str(s.slams))
				observed += 1
		if p.atlas_air>0.0: airborne = true
		if airborne and not p.dashing and s.landed>=4: break
	check(crossings.x > .75 and crossings.y - crossings.x > .045, "waist trails the palm across centre")
	check(crossings.z > crossings.y and crossings.z < IMPACT_TIMES[1], "feet catch up after the waist before impact")
	check(peak_stretch>1.8,"captive stretches during the swing")
	check(stare_frames>=24,"lift and hold at eye level after the third hit")
	check(last_held>=2.76-0.017 and last_held<2.76,"release after final recovery")
	check(observed==5 and s.slams==5 and knight.summon_grip==null and knight.boss_current_health<health,"5 hits and release")
	check(airborne and not p.dashing and p.global_position.distance_to(start)>125,"queued flight and landing")
	check(s.landed>=4,"missiles retarget or detonate")
	var inventory: Dictionary = s.levels.duplicate()
	# Simulate a zap taking ownership of visible while the pilot is inside.
	p.animated_sprite_2d.hide()
	s._disembark(true)
	check(p.animated_sprite_2d.visibility_layer==1 and not p.animated_sprite_2d.visible and p.hurt_lock>=0.5,"zap survives normal dismount with grace")
	p.can_dash = false
	p.can_dasing_timer.start(1.5)
	s._embark()
	check(p.can_dash and p.can_dasing_timer.is_stopped(),"boarding charges a fresh leap")
	p.animated_sprite_2d.show()
	check(p.animated_sprite_2d.visibility_layer==0,"zap ending cannot reveal a seated pilot")
	g.variety.clear_combat_effects()
	check(s.board_age<0 and not s._board_voice.playing,"aborting the entry clears its pose and sound")
	check(p.atlas==null and not s.piloting and p.animated_sprite_2d.visible and p.animated_sprite_2d.visibility_layer==1,"cockpit visuals restored")
	check(not s._hud.visible and s._drawn.is_empty() and not s._pool.any(func(r): return r.flying),"all effects cleared")
	check(s.levels==inventory,"rest keeps equipment")
	g.end_game()
	check(s.levels.is_empty() and not s.is_physics_processing(),"run reset")
	main.show_main_menu()
	await main._launch_run(&"",{"cards":SPEC.IDS})
	g = main.game
	p = g.player
	s = g.summons
	check(s.rank==1 and g.forge.enabled and not s.piloting,"normal roll does not inherit pilot or ranks")
	for i in 3:
		for id in SPEC.IDS: g._on_upgrade_selected(id)
	check(s.rank==4 and s.bots[1].data.missiles==1 and s.bots[2].data.buff==0.03,"real forge power applied just once")
	g.trials.begin("wooden")
	g.trials.start_attempt()
	for i in 4: await physics_frame
	var stationary: Vector2 = p.global_position
	s._button.pressed.emit()
	for i in 75: await physics_frame
	check(s.piloting and p.movement_locked and stationary==p.global_position,"stationary trial allows piloting but not movement")
	g.trials.reset()
	g.variety.clear_combat_effects()
	g.spawner._rest_open = false
	g.spawner._transitioning = false
	for i in 3: await physics_frame
	for i in 2:
		g.trials.begin("demon")
		g.trials.start_attempt()
		for j in 5: await physics_frame
		var d: Node = g.trials.enemy.arsenal.summons
		for id in SPEC.IDS:
			check(s.levels.get(id,0)+d.levels.get(id,0)==4 and s.levels.has(id)!=d.levels.has(id),"rank split "+id)
		check(s.rank==0 and d.rank==0,"partial sets cannot combine across sides")
		g.trials.reset()
		for j in 2: await physics_frame
		check(s.rank==4 and p.mirror_status==null,"return stolen cards")
	g.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 4: await process_frame
	for f in failed: push_error(f)
	print("SUMMON SQUAD ", "PASS" if failed.is_empty() else "FAIL"," checks=",checks," failures=",failed.size())
	quit(0 if failed.is_empty() else 1)
