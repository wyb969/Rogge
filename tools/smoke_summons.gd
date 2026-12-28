extends SceneTree
## Complete real game scene. Do not change the production draft or roller.
const SPEC := preload("res://script/summon_stats.gd")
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
	for i in 90:
		await physics_frame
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
	var xs := []
	var airborne := false
	var health: float = knight.boss_current_health
	for i in 430:
		await physics_frame
		if s.slams>xs.size(): xs.append(knight.global_position.x-p.global_position.x)
		if p.atlas_air>0.0: airborne = true
		if airborne and not p.dashing and s.landed>=4: break
	check(xs.size()==4 and xs[0]<0 and xs[1]>0 and xs[2]<0 and xs[3]>0,"alternating impacts "+str(xs))
	check(s.slams==4 and knight.summon_grip==null and knight.boss_current_health<health,"4 hits and release")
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
