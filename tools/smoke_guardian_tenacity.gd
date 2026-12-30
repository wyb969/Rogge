extends SceneTree
const HAND := preload("res://script/summon_control.gd")

class Arm extends Node2D:
	func bastion_alive() -> bool: return true
	func bastion_position() -> Vector2: return global_position
	func hurt_bastion(_amount: float) -> void: pass

var arm := Arm.new()
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _first(g: Node, b: Node) -> void:
	b.apply_electric_stun(1.0)
	check(is_equal_approx(b.electric_stun_left,0.4),"shock lasts 24 frames")
	paused = true
	b._tick_environment_control(1.0)
	paused = false
	check(is_equal_approx(b.electric_stun_left,0.4),"shock timer pauses")
	b._tick_environment_control(0.4)
	check(b.electric_stun_left<=0,"shock ends")
	check(b.apply_whip_root(0.9) and is_equal_approx(b.whip_root_left,0.36),"rank one root")
	check(b.apply_whip_root(2.1) and is_equal_approx(b.whip_root_left,0.60),"root ceiling")
	b._reset_control_guard()
	g.ice_wave._freeze(b)
	check(b.blade_ice!=null and is_equal_approx(b.blade_ice.left,0.34),"short blade ice")
	b._tick_environment_control(0.35)
	check(b.blade_ice==null and g.ice_wave._shells.is_empty(),"early thaw returns its shell to the wave")
	b.set_poison_exposure(true,0.5,Color.WHITE)
	check(is_equal_approx(b.poison_slow,0.80),"poison slow loses potency")
	b.apply_terrain_impulse(Vector2(80,0))
	check(is_equal_approx(b.terrain_impulse.left,0.112),"shorter knockback")
	b._reset_control_guard()
	check(b.bind_ghost(),"ghost mark controls the first phase")
	b._tick_environment_control(0.41)
	check(not b.ghost_bound,"early release does not require the ghost timer to end")
	var inside := {b.get_instance_id():b}
	g.blood_vortex._capture(inside)
	check(b.blood_vortex_source==g.blood_vortex,"vortex initially holds")
	b._tick_environment_control(0.61)
	g.blood_vortex._capture(inside)
	check(b.blood_vortex_source==null,"a sustained funnel cannot reapply a released hold")
	g.blood_vortex._release_all()
	b._reset_control_guard()
	check(HAND.try_grab(b,arm),"mech can still catch a phase I boss")
	b._tick_environment_control(0.75)
	check(HAND.is_held(b,arm),"capture allows a real slam")
	b._tick_environment_control(0.25)
	check(not HAND.is_held(b,arm) and not g.player.get_collision_exceptions().has(b),"mech release restores collisions")
	b._reset_control_guard()

func _immune(g: Node,b: Node) -> void:
	var before: float=b.state_left
	var footprint: Array=b.shapes.duplicate(true)
	check(b.is_control_immune(),"all second phase states resist control")
	b.apply_electric_stun(1.0)
	b.set_poison_exposure(true,0.2,Color.WHITE)
	b.apply_terrain_impulse(Vector2(300,0))
	g.ice_wave._freeze(b)
	HAND.taunt(b,arm,0.3)
	check(b.electric_stun_left==0 and b.poison_slow==1 and not b.terrain_impulse.is_active() and b.blade_ice==null,"shock, slow, launch and freeze rejected")
	check(not b.apply_whip_root(3.0) and not b.bind_ghost() and not b.catch_blood_vortex(g.blood_vortex),"root, bind and pull rejected")
	check(not HAND.try_grab(b,arm) and b.summon_taunter==null and b._prey_position()==g.player.global_position,"grab and taunt rejected")
	check(b.state_left==before and b.shapes==footprint,"refused controls never reset a tell or a recovery")
	var hp: float=b.boss_current_health
	b.apply_hit({"damage":20.0,"from_status":true})
	check(hp>b.boss_current_health,"damage remains live during control immunity")

func _second(g: Node,b: Node) -> void:
	b.last_hitstop_msec=Time.get_ticks_msec()+100000
	b.state=b.State.APPROACH
	b.begin_attack()
	var p1: float=b._strike_power(80)
	check(p1>b._resolve.strike_power(80)*1.33,"opening strike buff")
	HAND.taunt(b,arm,0.1)
	check(HAND.try_grab(b,arm) and b.bind_ghost() and b.catch_blood_vortex(g.blood_vortex),"hold several controls before threshold")
	b.apply_whip_root(1.0)
	b.apply_electric_stun(1.0)
	g.ice_wave._freeze(b)
	b.set_poison_exposure(true,0.4,Color.WHITE)
	b.apply_hit({"damage":b.health_max_value*0.5,"damage_is_final":true,"from_status":true})
	check(b.phase==2 and b.state==b.State.PHASE and b.control_time==0 and b.control_immunity_left==0,"threshold has independent protection")
	check(b.summon_grip==null and b.summon_grabber==null and b.summon_taunter==null and not HAND.is_held(b,arm),"detach before the next mech pose")
	check(not b.ghost_bound and b.whip_root_left==0 and b.blood_vortex_source==null and b.electric_stun_left==0 and b.blade_ice==null and b.poison_slow==1,"threshold clears all prior holds")
	check(not g.player.get_collision_exceptions().has(b) and g.ice_wave._shells.is_empty(),"release external owners")
	_immune(g,b)
	b._physics_process(0.57)
	check(b.state==b.State.APPROACH,"phase change completes")
	_immune(g,b)
	b.begin_attack()
	check(b._strike_power(80)>p1 and b.warning_seconds()<=0.67,"phase II hits harder with short anticipation")
	_immune(g,b)
	b._physics_process(b.state_left+0.001)
	check(b.state==b.State.ACTIVE,"uninterrupted release")
	_immune(g,b)
	for n in 10:
		if b.state==b.State.RECOVER: break
		b._physics_process(b.state_left+0.001)
	check(b._counter_open(),"punish is still available in phase II")
	_immune(g,b)
	var hp: float=b.boss_current_health
	b.apply_hit({"damage":40.0,"from_status":true})
	check(is_equal_approx(hp-b.boss_current_health,50.0),"blue shield still awards 25 percent")
	b._tick_environment_control(30.0)
	check(b.is_control_immune() and b.control_immunity_left==0,"permanent phase protection never expires via the generic timer")

func _timing(g: Node,b: Node) -> void:
	# Count impacts in physics frames. First wave and return have distinct
	# safe lanes, so step into the new lane deliberately to take both hits.
	b.state=b.State.APPROACH
	b.pattern_index=2
	g.player.global_position=Vector2(120,0)
	g.player.velocity=Vector2.ZERO
	b.global_position=Vector2.ZERO
	b.begin_attack()
	var frames: Array[int]=[]
	for frame in range(1,130):
		g.player.hurt_lock=maxf(0,g.player.hurt_lock-1.0/60)
		if b.state==b.State.WARN:
			var line: Dictionary=b.shapes[0]
			g.player.global_position=(line.a+line.b)*0.5
		var hp: float=g.player.player_health
		b._physics_process(1.0/60)
		if hp>g.player.player_health: frames.append(frame)
		if frames.size()==2: break
	check(frames.size()==2 and frames[0]==33 and frames[1]-frames[0]==30,"second-phase tide follows the 32/30 frame double-strike rhythm")

func run() -> void:
	var main: Node=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	root.add_child(arm)
	current_scene=main
	for i in 4: await process_frame
	for stage in range(3,7):
		await main._launch_run(StringName("beast_%d" % stage))
		var g: Node=main.game
		g.weather.stop()
		g.player.set_physics_process(false)
		g.player.player_health=100000.0
		for b in g.spawner._active_bosses: b.set_physics_process(false)
		for b in g.spawner._active_bosses:
			_first(g,b)
			_second(g,b)
			if stage==3: _timing(g,b)
			b.suspend_feedback()
			check(not b.is_control_immune(),"menu teardown clears the phase guard")
		main.show_main_menu()
	main.queue_free()
	arm.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	paused=false
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	if failures.is_empty(): print("GUARDIAN TENACITY OK: %d checks" % checks)
	else:
		for error in failures: push_error(error)
	quit(0 if failures.is_empty() else 1)
