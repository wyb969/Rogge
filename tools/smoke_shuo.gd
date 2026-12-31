extends SceneTree
## Exercise the in-game encounter with a deterministic 60 Hz clock.
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func _check(passed: bool, description: String) -> void:
	checks += 1
	if not passed: failures.append(description)

func _step(actor: Node, frames: int) -> void:
	for i in frames: actor._physics_process(1.0/60.0)

func _strike(actor: Node, count: int) -> void:
	for i in count: actor.apply_hit({"damage":1.0})

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"trial_shuo")
	var game: Node = main.game
	var t: Node = game.trials
	var p: Node = game.player
	t.set_process(false)
	p.set_physics_process(false)
	p.critical_glasses_level = 0
	var camera := root.get_camera_2d()
	var zoom: Vector2 = camera.zoom
	var bg: Node = game.get_node("InfiniteBackground")
	var caption: bool = game.weather._caption.visible
	var weather: bool = game.weather.running
	_check(t.kind=="shuo" and paused and t.enemy==null,"practice opens with the same paused introduction")
	t.start_button.pressed.emit()
	var a: Node = t.enemy
	a.set_physics_process(false)
	var rig: Node = a.rig
	_check(camera==p.get_node("Camera2D") and root.get_camera_2d()==camera and zoom==camera.zoom,"normal follow camera and zoom")
	_check(bg.visible and game.weather.running==weather and not game.weather.surface.active() and not game.weather._caption.visible,"same map and weather without stage hazards")
	_check(not p.movement_locked and a.board.player_on_bridge().is_zero_approx(),"no wooden lock or entry displacement")
	var start: Vector2 = a.feet
	_step(a,10)
	_check(is_equal_approx(a.feet.distance_to(start),a._chase_step(start.length())),"first closing step uses actual separation")
	_check(a._chase_step(200)>a._chase_step(45) and a._chase_step(45)*60*a.board.UNIT>p.effective_move_speed(),"sprint closes faster than normal pursuit")
	_check(is_equal_approx(a.board.to_world(Vector2(0,90)).distance_to(p.global_position),a.board.to_world(Vector2(90,0)).distance_to(p.global_position)),"free two-axis scale")
	p.global_position = a.board.to_world(a.feet-Vector2(36,0))
	var hp: float = a.boss_current_health
	var pressure: float = a.duel.pressure
	var hit := {"damage":100.0,"effect":"gun"}
	a.apply_hit(hit)
	_check(a.boss_current_health<hp and is_equal_approx(a.duel.pressure-pressure,17.0) and hit.damage==100.0,"projectile mitigation without modifying shared damage")
	hp = a.boss_current_health
	pressure = a.duel.pressure
	a.apply_hit({"damage":100.0})
	_check(a.boss_current_health<hp and is_equal_approx(a.duel.pressure-pressure,36.0),"ordinary close damage")
	a.apply_hit({"damage":1.0,"from_status":true})
	a.apply_hit({"damage":1.0,"effect":"burn"})
	a.apply_hit({"damage":1.0,"damage_is_final":true})
	_check(a.streak==2,"status and secondary damage excluded")
	p.hurt_lock = 999
	_step(a,96)
	_check(a.streak==2,"streak grace")
	_step(a,1)
	_check(a.streak==1,"decay is gradual")
	_strike(a,22)
	_check(a.streak==23 and a.stance==a.Stance.FIGHT,"23 hits do not interrupt")
	rig.begin(rig.MOVE_SCAR)
	rig.frame = 78
	_check(rig._active_group()==0 and rig._contains_ground(Vector2(212,32),0) and not rig._contains_ground(Vector2(213,32),0) and not rig._contains_ground(Vector2(211,33),0),"first form stroke geometry")
	start = a.feet
	_strike(a,1)
	_check(a.breaks==1 and a.stance==a.Stance.BUCKLE and a.feet==start and not rig.warn,"24th hit breaks at current feet")
	_check(rig.try_hit(Vector2(44,0))==0 and rig._active_group()==-1,"no stale hit or delayed cut")
	_step(a,11)
	_check(not a.exposed() and rig.stagger_frame==11,"transition does not spend exposure time")
	_step(a,1)
	_check(a.exposed() and a.stance_tick==0 and a.meter()==1,"two second exposure starts on landing")
	paused = true
	_step(a,30)
	_check(a.stance_tick==0,"pause freezes the opening")
	paused = false
	hp = a.boss_current_health
	pressure = a.duel.pressure
	a.apply_hit({"damage":100.0})
	_check(a.boss_current_health<hp and is_equal_approx(a.duel.pressure-pressure,125.0),"weak melee multiplier")
	hp = a.boss_current_health
	pressure = a.duel.pressure
	a.apply_hit(hit)
	_check(a.boss_current_health<hp and is_equal_approx(a.duel.pressure-pressure,72.0),"ranged exposure")
	_strike(a,28)
	_step(a,119)
	_check(a.exposed() and a.stance_tick==119 and a.breaks==1,"last weak frame cannot be extended by hits")
	_step(a,1)
	_check(not a.exposed() and a.stance==a.Stance.RISE,"120 ticks exactly")
	_step(a,18)
	_check(a.stance==a.Stance.FIGHT and rig.warn and a.stable_left==300,"recovery and rearm")
	_step(a,299)
	_strike(a,24)
	_check(a.streak==0 and a.stable_left==1,"rapid hits cannot stunlock")
	_step(a,1)
	_strike(a,1)
	_check(a.streak==1,"five second protection expires")
	a.boss_current_health = a.health_max_value*.5
	rig.begin(rig.IDLE)
	_step(a,1)
	_check(a.phase==1 and rig.storm and rig.ability==rig.AWAKEN,"half health changes outfit")
	_strike(a,23)
	_step(a,77)
	_check(a.stance==a.Stance.FIGHT and rig.ability==rig.AWAKEN and a.streak==24,"pending break preserves transformation")
	_step(a,1)
	_check(a.stance==a.Stance.BUCKLE and a.breaks==2,"break paid once after transformation")
	_step(a,150)
	rig.begin(rig.RIFT)
	rig.frame = 56
	_check(rig._active_group()==0 and rig._contains_ground(Vector2(270,41),0) and not rig._contains_ground(Vector2(270,42),0) and not rig._contains_ground(Vector2(271,0),0),"second form earlier, longer and wider")
	_check(rig.try_hit(Vector2(44,0),true)==0 and rig.try_hit(Vector2(44,0))>0 and rig.try_hit(Vector2(44,0))==0,"dash immunity and no repeated first hit")
	p.hurt_lock = 0
	var where: Vector2 = p.global_position
	p.receive_attack(100000)
	_check(not paused and t.enemy==a and root.get_camera_2d()==camera, "fall preserves the duel arena and camera")
	await preload("res://tools/smoke_trials.gd").wait_for_fall(t)
	_check(paused and t.enemy==null and root.get_camera_2d()==camera and game.weather.running==weather,"death restores world")
	_check(p.global_position.is_equal_approx(where) and game.weather._caption.visible==caption,"no teleport on exit, stage HUD restored")
	t.retry_button.pressed.emit()
	_check(t.enemy!=a and t.enemy.streak==0 and t.enemy.phase==0 and get_nodes_in_group("trial_enemy").size()==1,"fresh retry")
	var fresh: Node = t.enemy
	fresh.set_physics_process(false)
	_check_chains(fresh,p)
	_check_motion(fresh.rig)
	_check_damage(fresh,p)
	await physics_frame
	_check_field(fresh,p,camera)
	game.end_game()
	_check(root.get_camera_2d()==camera and not game.weather.running and get_nodes_in_group("trial_enemy").is_empty(),"exit cannot restart stale weather")
	paused = false
	root.get_node("AudioManager").stop_bgm()
	await create_timer(.2,true,false,true).timeout
	for failure in failures: push_error(failure)
	if failures.is_empty(): print("SHUO OK ",checks," checks, damage, sweeping arcs, pursuit, locked warnings, turn windows, stance, phase, retry and teardown")
	quit(0 if failures.is_empty() else 1)

func _check_chains(a: Node, p: Node) -> void:
	var rig: Node = a.rig
	p.hurt_lock = 999
	a.origin = Vector2(148,0)
	a.feet = a.origin
	a.side = 1
	p.global_position = a.board.to_world(Vector2(189,0))
	a._cast(rig.MOVE_TIDE)
	_step(a,14)
	_check(rig.warned_group()==0,"first tell appears before initial cut")
	var locked: Vector2 = a.origin
	p.global_position = a.board.to_world(Vector2(126,-24))
	while rig.frame<53: _step(a,1)
	_check(a.origin.is_equal_approx(locked) and a.side==1,"crossing after lock does not bend the red area")
	var foot: Vector2 = a.feet
	while rig.frame<56: _step(a,1)
	_check(a.side==-1 and a.feet.distance_to(foot)<12.0,"turn from planted foot in the gap")
	while rig.frame<61: _step(a,1)
	_check(rig.warned_group()==1 and a.origin.y<0,"new red area follows a new position")
	locked = a.origin
	p.global_position = a.board.to_world(Vector2(200,45))
	while rig.frame<112: _step(a,1)
	_check(a.origin.is_equal_approx(locked) and a.side==-1,"second area stays locked for every sub-hit")
	while rig.frame<119: _step(a,1)
	_check(a.side==1 and rig.warned_group()==2,"third burst turns again")
	a.sequence=2
	a.last_cast=rig.MOVE_TIDE
	_check(a._choose(Vector2(16,0))==rig.MOVE_SCAR,"long retreats draw a lunging slash")
	a.phase=1
	_check(a._choose(Vector2(16,0))==rig.RIFT,"long retreats draw the storm version in phase two")

func _check_motion(rig: Node) -> void:
	for move in [0,1,2,4,5,6,8]:
		rig.storm = move>=4
		rig.begin(move)
		var seen := {}
		var cues := {}
		var clock := 0
		var last := 0
		var correct := true
		while not rig.ended and clock<250:
			var tell: int = rig.warned_group()
			var group: int = rig._active_group()
			if tell>=0 and not cues.has(tell): cues[tell] = clock
			if group>=0:
				last = clock
				if not seen.has(group): seen[group] = clock
				if group!=tell or rig.tracking_group()!=-1: correct=false
			rig.advance_one()
			clock+=1
		_check(rig.ended and seen.size()==rig.clip.groups.size() and correct,"all groups rendered under their own locked warning %d"%move)
		_check(seen[0]-cues[0]>=15,"first strike keeps a readable warning %d"%move)
		_check(clock-last<=26,"no long idle tail %d"%move)
		if move in rig.SWEEPS:
			for i in rig.clip.groups.size():
				var pivot: Vector2 = rig._pivots[i]
				var edge: Vector2 = rig._arcs[i][rig.ARC_STEPS/2]
				var span := edge.x-pivot.x
				_check(span>=118 and rig._contains_ground(edge,i) and not rig._contains_ground(edge+Vector2.RIGHT,i) and not rig._contains_ground(pivot-Vector2.RIGHT,i),"fan far edge and safe back %d/%d"%[move,i])
				var middle: Vector2=rig._arcs[i][11]
				_check(rig._contains_ground(pivot.lerp(middle,.999),i) and not rig._contains_ground(pivot.lerp(middle,1.02),i),"drawn and actual arc agree %d/%d"%[move,i])

func _check_damage(a: Node, p: Node) -> void:
	var rig: Node = a.rig
	a.side = 1
	a.origin = Vector2(17,0)
	for rule in [[2,78,185,861],[5,56,256,984],[1,86,110,32],[8,114,110,18]]:
		a.phase = 1 if rule[0]>=4 else 0
		a._cast(rule[0])
		rig.frame = rule[1]
		rig.cooldown = 0
		p.hurt_lock = 0
		p.player_health = p.max_player_health
		p.global_position = a.board.to_world(a.origin+Vector2(rule[2],0))
		a._attack(a.board.player_on_bridge())
		_check(is_equal_approx(p.max_player_health-p.player_health,rule[3]),"actual damage at range %d for move %d"%[rule[2],rule[0]])
		a._attack(a.board.player_on_bridge())
		_check(is_equal_approx(p.max_player_health-p.player_health,rule[3]),"no frame-based double damage for move %d"%rule[0])

func _check_field(a: Node,p: Node,camera: Camera2D) -> void:
	p.hurt_lock = 300.0
	p.reset_dash()
	p.velocity = Vector2.ZERO
	var start: Vector2 = p.global_position
	var speed: float = p.effective_move_speed()
	for action in ["up","right"]:
		var before: Vector2 = p.global_position
		Input.action_press(action)
		for i in 210: p._physics_process(1.0/60.0)
		Input.action_release(action)
		p.velocity = Vector2.ZERO
		_check(before.distance_to(p.global_position)>speed*3.0,"no bridge edge or compressed movement "+action)
	_check(root.get_camera_2d()==camera and camera.global_position.distance_to(p.global_position)<18,"camera follows past the old edge")
	var far: Vector2 = a.board.player_on_bridge()
	_check(a.board.to_world(far).distance_to(p.global_position)<0.01 and far.y < -62 and far.x>304,"coordinate round trip beyond both former walls")
	var old: Vector2 = p.global_position
	p._start_dash(Vector2.UP)
	for i in 6: p._physics_process(1.0/60.0)
	_check(old.y-p.global_position.y > 75.0,"full vertical dash")
	p.reset_dash()
	p.SPEED = 280.0
	for stage in 2:
		a.phase=stage
		a.rig.storm=stage==1
		a.boss_current_health=a.health_max_value
		for k in 8:
			var direction := Vector2.RIGHT.rotated(TAU*k/8.0)
			p.global_position = start + direction*1400
			p.velocity = direction*p.effective_move_speed()
			a.origin=a.board.player_on_bridge()-direction*340
			a.feet=a.origin
			a.rig.begin(a.rig.IDLE)
			a.intent=a.rig.MOVE_TIDE if stage==0 else a.rig.TEMPEST
			a.rest=0
			var bounded:=true
			for tick in 85:
				var last: Vector2=a.feet
				p.global_position+=p.velocity/60.0
				_step(a,1)
				if a.feet.distance_to(last)>a.SPRINT[stage]+0.01: bounded=false
				if a.rig.ability!=a.rig.IDLE: break
			_check(bounded and a.rig.ability!=a.rig.IDLE and a.global_position.distance_to(p.global_position)<130,"smooth intercept in phase %d heading %d"%[stage,k])
			for i in 20:
				if a.rig.warned_group()>=0:break
				p.global_position+=p.velocity/60.0
				_step(a,1)
			var fixed:Vector2=a.origin
			var facing:int=a.side
			p.global_position+=Vector2(-facing*130,220)
			_step(a,10)
			_check(a.origin==fixed and a.side==facing and a.rig.warned_group()==0,"cannot redirect a telegraphed attack %d/%d"%[stage,k])
