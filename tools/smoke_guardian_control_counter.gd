extends SceneTree
## Force each encounter to draw the control rule without rolling player gear.
const RULE := preload("res://script/guardian_counters.gd")
const HAND := preload("res://script/summon_control.gd")
const STATS := preload("res://script/summon_stats.gd")
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok: failures.append(detail)

func expect_hp(b: Node, ratio: float, detail: String) -> void:
	check(is_equal_approx(b.boss_current_health,ratio*b.health_max_value),detail)
	check(is_equal_approx(b.health_bar.health,b.boss_current_health),detail + " HUD")

func _controls(g: Node, b: Node) -> void:
	b.begin_attack()
	var plan: Array = b.shapes.duplicate(true)
	b.apply_hit({"damage":b.health_max_value*0.40,"from_status":true,"damage_is_final":true})
	check(b.is_control_immune() and b.phase == 1,"immunity starts before the normal phase gate")
	b.apply_whip_root(0.0)
	b.apply_electric_stun(0.0)
	paused = true
	b.apply_electric_stun(1.0)
	paused = false
	for i in 12: b.is_control_immune()
	expect_hp(b,0.60,"queries, zero duration and pause do not heal")
	check(not b.apply_whip_root(1.0) and b.whip_root_left == 0,"root rejected")
	expect_hp(b,0.65,"root heals exactly five percent")
	check(b._signs._heal_left > 0 and b._signs.visible,"green crosses pulse on the affected actor")
	g.weather.electric_grid._zap(b)
	check(b.electric_stun_left == 0 and not g.weather.electric_grid.owns_stun(b),"no electric pose")
	expect_hp(b,0.70,"electric grid reaches immune target")
	g.ice_wave._freeze(b)
	check(b.blade_ice == null and g.ice_wave._shells.is_empty(),"rejected ice never owns a shell")
	expect_hp(b,0.75,"blade ice")
	check(not b.bind_ghost() and not b.ghost_bound,"ghost control prevented")
	expect_hp(b,0.80,"ghost")
	b.apply_terrain_impulse(Vector2.UP*300)
	check(not b.terrain_impulse.is_active(),"launch blocked")
	expect_hp(b,0.85,"launch")
	for i in 12: b.set_poison_exposure(true,0.4,Color.PURPLE)
	check(b.poison_slow == 1.0,"poison slow prevented")
	expect_hp(b,0.90,"continuous cloud heals once")
	b.set_poison_exposure(false,1.0,Color.WHITE)
	b.set_poison_exposure(true,0.3,Color.PURPLE)
	expect_hp(b,0.95,"new cloud entry")
	b.set_poison_exposure(false,1.0,Color.WHITE)
	check(plan == b.shapes and b.state == b.State.WARN,"no cancellation of incoming attack")
	b.apply_hit({"damage":b.health_max_value*0.55,"from_status":true,"damage_is_final":true})
	check(b.phase == 2,"phase II still starts on a damaging hit")
	for i in 16: HAND.taunt(b,g.summons,0.33)
	check(b.summon_taunter == null and b.summon_shred == 0,"taunt cannot redirect or shred")
	expect_hp(b,0.45,"one taunt, even in phase II")
	HAND.clear_taunt(b,g.summons)
	HAND.taunt(b,g.summons,0.33)
	expect_hp(b,0.50,"taunt re-entry")
	HAND.clear_taunt(b,g.summons)
	var inside := {b.get_instance_id():b}
	for i in 12: g.blood_vortex._capture(inside)
	check(b.blood_vortex_source == null,"vortex cannot pull")
	expect_hp(b,0.55,"vortex scans are not separate attempts")
	g.blood_vortex._capture({})
	g.blood_vortex._capture(inside)
	g.blood_vortex._release_all()
	expect_hp(b,0.60,"vortex re-entry")
	g.black_hole._center = b.global_position
	for i in 8: g.black_hole._scan(0.05)
	g.black_hole.clear_combat_effects()
	expect_hp(b,0.65,"one gravity field entry")
	check(not b.solar_blind(0.85) and not b.pocket_shrink(1.0) and not b.pocket_launch(false),"reject blind, shrink and launch")
	expect_hp(b,0.80,"each discrete attempt counts once")
	for i in 10: b.apply_electric_stun(1.0)
	expect_hp(b,1.0,"discrete attempts count separately up to max HP")
	check(b.phase == 2,"healing does not rewind phases")
	b._signs.refresh(0.5)
	check(b._signs._heal_left == 0,"green signs expire")

func _atlas(g: Node, b: Node) -> void:
	var s: Node = g.summons
	for i in 3: s.set_forged_stats(STATS.IDS[i],1,STATS.spec(i,1))
	s.set_physics_process(false)
	s._running = true
	s._origin = g.player.global_position
	# Inside at least one blast disc. No hidden second hit is allowed.
	b.global_position = s._origin + Vector2(72,0)
	var stationary: Vector2 = b.global_position
	b.apply_hit({"damage":b.health_max_value*0.6,"from_status":true,"damage_is_final":true})
	var hp: float = b.boss_current_health
	s._grab()
	check(s.grabbing() and s._counter_target == b and s._caught == null,"arm locks to resisting guardian")
	check(b.summon_grip == null and b.summon_grabber == null,"no physical capture")
	check(hp == b.boss_current_health,"no extra heal when claw opens")
	for i in range(1,STATS.SLAM_COUNT+1):
		b._signs.refresh(0.50)
		s._swing(STATS.IMPACT_TIMES[i] - s._age + 0.001)
		hp += 0.05*b.health_max_value - roundf(s.mech.slamDmg*(1.5 if i == STATS.SLAM_COUNT else 0.75))
		check(s.slams == i and is_equal_approx(hp,b.boss_current_health),"one hit and one heal on slam %d" % i)
		check(b.global_position == stationary and b.summon_grip == null,"slam %d keeps body free" % i)
		check(b._signs._heal_left > 0,"slam %d restarts green pulse" % i)
	s._swing(0.4)
	check(not s.grabbing() and s._counter_target == null,"link is cleared when arm releases")
	s._grab()
	s.clear_combat_effects()
	check(not s.grabbing() and s._counter_target == null,"cleanup during arm windup")

func _frost(g: Node, b: Node) -> void:
	g.freeze_controller.level = 9
	seed(44965)
	for i in 8:
		var hp: float = b.boss_current_health
		b.apply_hit({"damage":1.0,"from_status":true})
		b.apply_hit({"damage":1.0,"damage_is_final":true})
		check(is_equal_approx(hp - b.boss_current_health,2.0),"no passive slow from periodic or final damage")
	var triggered := false
	for i in 16:
		var hp: float = b.boss_current_health
		b.apply_hit({"damage":1.0,"hitstop":false})
		if hp < b.boss_current_health:
			triggered = is_equal_approx(hp - 1.0 + 0.05*b.health_max_value,b.boss_current_health)
			break
	check(triggered,"a direct frost passive proc triggers exactly one recovery")
	g.freeze_controller.reset()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for stage in range(3,7):
		await main._launch_run(&"",{"cards":[]})
		var g: Node = main.game
		g.weather.stop()
		g.spawner.stage = stage
		g.counters.kinds[stage-3] = RULE.CONTROL
		g.spawner.preview_counter(stage)
		g.spawner.spawn_boss()
		check(g.spawner._active_bosses.size() == (2 if stage == 5 else 1),"guardian count")
		for b in g.spawner._active_bosses:
			b.set_physics_process(false)
			_controls(g,b)
			if stage == 3:
				_atlas(g,b)
				_frost(g,b)
			b.boss_current_health = 0
			b.apply_electric_stun(1.0)
			check(b.boss_current_health == 0,"counter cannot revive a guardian")
			b.suspend_feedback()
			check(not b.counters_control() and not b._signs.visible,"suspend releases the ward")
		main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	for i in 6: await process_frame
	for failure in failures: push_error(failure)
	print("GUARDIAN CONTROL COUNTER %s %d checks" % ["OK" if failures.is_empty() else "FAIL",checks])
	quit(0 if failures.is_empty() else 1)
