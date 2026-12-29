extends SceneTree
## Isolate capture and taunt authority from cooldowns and random draft choices.
const CONTROL := preload("res://script/summon_control.gd")
class Arm extends Node2D:
	var absorbed := 0.0
	func bastion_alive() -> bool: return true
	func bastion_position() -> Vector2: return global_position
	func hurt_bastion(amount: float) -> void: absorbed += amount

var main: Node
var arm := Arm.new()
var other := Arm.new()
var checks := 0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	checks += 1
	if not ok: failures.append(note)

func _launch() -> Node:
	await main._launch_run(&"", {"cards":[]})
	var game: Node = main.game
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.weather.stop()
	game.player.set_physics_process(false)
	game.player.player_health = 100000
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	arm.global_position = game.player.global_position + Vector2(95, 20)
	return game

func _run() -> void:
	root.add_child(arm)
	root.add_child(other)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	for stage in range(1,7):
		var game := await _launch()
		game.spawner.stage = stage
		game.spawner.spawn_boss()
		for boss in game.spawner._active_bosses:
			boss.set_physics_process(false)
			_stage_boss(boss,stage)
		main.show_main_menu()
	await _regroup(await _launch())
	main.show_main_menu()
	for kind in ["power","speed","wooden","shuo","demon"]:
		var game := await _launch()
		var t: Node = game.trials
		t.begin(kind)
		t.start_attempt()
		check(t.active_fight() and t.kind == kind, kind + " loaded")
		if kind == "wooden":
			_horde(game)
		else:
			var boss: Node2D = t.enemy
			boss.set_physics_process(false)
			if kind == "speed":
				check(not CONTROL.try_grab(boss,arm), "hidden speed duelist cannot be grabbed")
				boss.trial_state = boss.TrialState.RECOVER
				boss._exposed = true
			if kind == "shuo":
				boss._cast(boss.Rig.MOVE_TIDE)
			_grip(boss,kind)
			if kind == "shuo":
				check(boss.rig.ability == boss.Rig.IDLE, "Shuo's committed attack is discarded")
				check(boss.board.to_world(boss.feet).is_equal_approx(boss.global_position), "Shuo root follows new feet")
				boss._physics_process(0.02)
				check(boss.board.to_world(boss.feet).is_equal_approx(boss.global_position), "Shuo does not snap to his old root")
			if kind == "demon": _mirror(boss)
		main.show_main_menu()
	arm.queue_free()
	other.queue_free()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 5: await process_frame
	for message in failures: push_error(message)
	print(("PASS " if failures.is_empty() else "FAIL "),"SUMMON CONTROL ",checks," checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func _grip(boss: Node2D, label: String) -> void:
	var hero: CharacterBody2D = boss.player
	var prior: bool = hero.get_collision_exceptions().has(boss)
	check(CONTROL.can_grab(boss) and CONTROL.try_grab(boss,arm),label + " grip starts")
	if not CONTROL.is_held(boss,arm): return
	var art: Node2D = boss.summon_grip.art
	var old_angle: float = boss.summon_grip.angle
	var rest := art.transform
	var callbacks := art.draw.get_connections().size()
	var skin: RefCounted = boss.summon_grip.skin
	var flipped: bool = art.flip_h if art is Sprite2D else false
	if skin:
		CONTROL.move_held(boss, boss.global_position, .08, 1.13, PI/2, true, 1.0)
		skin.paint()
		var mid: int = skin.ROW * (skin.N >> 1)
		var across: float = skin.points[mid].distance_to(skin.points[mid + skin.N])
		check(across < art.get_rect().size.x * 1.01, label + " held mesh keeps bounded width")
		check(art.flip_h and skin.uv[0].x > skin.uv[skin.N].x, label + " turns left at the visor")
		check(skin.points[0].distance_to(art.get_rect().position) > 1.0, label + " loose edges curl")
	var shape: Transform2D = boss.collision_shape_2d.transform
	CONTROL.move_held(boss, boss.global_position, -1.4, -0.77, PI/2)
	var flat := art.transform
	check(flat.determinant() * rest.determinant() > 0, label + " keeps handedness during impact")
	CONTROL.move_held(boss, boss.global_position, -1.4, -0.77, PI/2)
	check(art.transform.is_equal_approx(flat), label + " no cumulative scale drift")
	check(boss.collision_shape_2d.transform == shape, label + " art only, collider untouched")
	check(not CONTROL.try_grab(boss,other),label + " single owner")
	CONTROL.release(boss,other)
	check(CONTROL.is_held(boss,arm),label + " mismatched release ignored")
	for side in [-1,1,1,1,-1]:
		var pos := hero.global_position + Vector2(72*side,-10)
		CONTROL.move_held(boss,pos,1.14*side)
		boss._physics_process(.1)
		check(boss.global_position.is_equal_approx(pos),label + " can hold at impact")
		check(is_equal_approx(art.rotation,old_angle+1.14*side),label + " visible arm rotation")
		var hp: float = boss.boss_current_health
		boss.apply_hit({"damage":5.0,"damage_is_final":true,"from_status":true,"hitstop":false})
		check(is_equal_approx(hp-5.0,boss.boss_current_health),label + " takes valid damage")
	CONTROL.move_held(boss,boss.global_position,0.67,0.23,-0.41)
	CONTROL.release(boss,arm)
	if skin:
		check(art.draw.get_connections().size() == callbacks - 1 and art.flip_h == flipped, label + " mesh and facing released")
	check(art.transform.x.is_equal_approx(rest.x) and art.transform.y.is_equal_approx(rest.y),label + " signed axes restored")
	check(not CONTROL.is_held(boss,arm) and is_equal_approx(art.rotation,old_angle),label + " pose restored")
	check(hero.get_collision_exceptions().has(boss)==prior,label + " collision ownership restored")

func _stage_boss(boss: Node2D, stage: int) -> void:
	var label := "stage " + str(stage)
	if stage==1:
		boss.start_charge_attack()
	elif stage==2:
		boss._set_state(boss.AttackState.SLASH,.4)
		check(not CONTROL.try_grab(boss,arm),"knight armor blocks grip")
		boss._set_state(boss.AttackState.RECOVER,.4)
		boss._begin_slash()
	else:
		boss.begin_attack()
	_grip(boss,label)
	if stage==1:
		check(boss.charge_state==boss.ChargeState.RECOVER and not boss.line.visible,"rush telegraph cancelled")
	elif stage==2:
		check(boss.attack_state==boss.AttackState.RECOVER,"knight slash cancelled")
	else:
		check(boss.shapes.is_empty(), label + " attack warning cancelled")
	CONTROL.taunt(boss,arm,.12)
	check(boss._prey_position()==arm.global_position,label + " targets Bastion")
	var before: float = arm.absorbed
	boss._strike_prey(42)
	check(is_equal_approx(arm.absorbed-before,42.0),label + " hurts Bastion")
	var hp: float = boss.boss_current_health
	boss.apply_hit({"damage":100.0,"from_status":true})
	check(is_equal_approx(hp-boss.boss_current_health,112.0), label + " applies Boss vulnerability once")
	CONTROL.clear_taunt(boss,arm)
	check(boss._prey_position()==boss.player.global_position and boss.summon_shred==0.0,label + " player aggro restored")
	boss.control_time = 2.9
	check(CONTROL.try_grab(boss,arm),label + " grip before break")
	boss._physics_process(.1)
	check(boss.is_control_immune() and not CONTROL.is_held(boss,arm),label + " chain guard releases victim")
	check(not CONTROL.try_grab(boss,arm),label + " cannot bypass immunity")
	boss._tick_environment_control(3.0)
	check(CONTROL.try_grab(boss,arm),label + " cooldown expires")
	if stage==2:
		boss.apply_hit({"damage":hp*.51,"damage_is_final":true,"from_status":true})
		CONTROL.release(boss,arm)
		check(boss.phase==2 and boss.attack_state==boss.AttackState.PHASE_SHIFT,"phase change survives release")
		boss._physics_process(1.2)
		check(boss.attack_state==boss.AttackState.APPROACH,"second phase resumes")
	boss.suspend_feedback()
	check(boss.summon_grip==null and not boss.health_bar.is_visible_in_tree(),label + " teardown releases captive and hides HUD")

func _horde(game: Node) -> void:
	game.trials.horde.advance(.4,0)
	var mob: Node2D = get_first_node_in_group("wooden_trial_enemy")
	var hp: float = game.player.player_health
	mob.global_position = arm.global_position + Vector2(4,0)
	mob.contact_timer = 0
	mob.defense = .25
	var prior: float = arm.absorbed
	CONTROL.taunt(mob,arm,.12)
	mob._physics_process(.02)
	check(arm.absorbed > prior and game.player.player_health==hp,"wooden horde strikes tank")
	check(is_equal_approx(mob._mitigate(100),87.0),"12 points of armor stripped")
	CONTROL.clear_taunt(mob,other)
	check(mob.summon_taunter==arm,"taunt owner checked")
	CONTROL.clear_taunt(mob,arm)
	check(is_equal_approx(mob._mitigate(100),75.0),"defense restored")
	check(CONTROL.try_grab(mob,arm),"wooden horde catchable")
	var pos := arm.global_position + Vector2(15,20)
	var mob_art: Node2D = mob.summon_grip.art
	var mob_scale := mob_art.scale
	CONTROL.move_held(mob,pos,.9,-.48,PI/2)
	check(not mob_art.scale.is_equal_approx(mob_scale),"horde art compresses")
	mob._physics_process(.2)
	check(mob.global_position==pos and game.player.movement_locked,"held horde stops without unlocking player")
	var before: int = game.spawner.enemy_killed_num
	mob.apply_hit({"damage":5000,"damage_is_final":true,"from_status":true})
	check(mob.summon_grip==null and game.spawner.enemy_killed_num==before+1,"single kill reward and no dangling grip")

func _regroup(game: Node) -> void:
	# Real ranged telegraph ownership and a free occurring between two aura scans.
	var actor: Node2D = game.spawner.enemy.instantiate()
	actor.set_enemy_data(load("res://resource/BoomerangImp.tres"))
	actor.set_player_ref(game.player)
	actor.add_to_group("EnemyGroup")
	game.add_child(actor)
	actor.global_position = game.player.global_position + Vector2(150,0)
	actor.tactical_ai.cooldown = 0.0
	actor._physics_process(.01)
	var slot: RefCounted = actor.tactical_ai.slot
	check(slot != null and slot.active, "ranged slot was committed")
	CONTROL.taunt(actor, arm, .12)
	check(slot != null and not slot.active and not actor.tactical_ai.committed, "old hostile warning cancelled exactly once")
	var gap := actor.global_position.distance_to(arm.global_position)
	actor._physics_process(.05)
	check(actor.global_position.distance_to(arm.global_position) < gap, "ranged actor chases instead of kiting")
	CONTROL.clear_taunt(actor,arm)
	var temp := Arm.new()
	game.add_child(temp)
	check(CONTROL.try_grab(actor,temp), "temporary controller grabs actor")
	var sprite: Node2D = actor.summon_grip.art
	var saved := sprite.transform
	CONTROL.move_held(actor,actor.global_position,.9,-.55,PI/2)
	temp.free()
	check(sprite.transform.is_equal_approx(saved),"owner deletion restores exact captive pose")
	check(actor.summon_grip == null and actor.summon_grabber == null,"controller teardown releases actor")
	var squad: Node = game.summons
	for id in ["summon_bastion","summon_lance","summon_halo"]:
		squad.set_forged_stats(id,7,squad.stats_for(id,7))
	squad.set_physics_process(false)
	# The real supports continue firing while the pilot climbs aboard.
	actor.health = 100000
	squad.request_board()
	for i in ceili(squad.BOARD_TIME*60)+13: squad._physics_process(1.0/60.0)
	check(CONTROL.is_held(actor,squad), "actual pilot controls the actor")
	actor.queue_free()
	await process_frame
	await process_frame
	for i in ceili(squad.STATS.GRAB_TIME*60): squad._physics_process(1.0/60.0)
	check(squad.slams == 5 and not squad.grabbing(),"early despawn still completes five ground impacts")
	# Empty searches after the last target dies must not poll the registry at 60 Hz.
	squad._clear_rockets()
	var r: RefCounted = squad._pool[0]
	r.flying = true
	r.age = 0.0
	r.seek_at = 0.0
	r.pos = Vector2(100000,100000)
	r.dir = Vector2.RIGHT
	var registry := root.get_node("CombatTargets")
	var q: int = registry.queries
	for i in 24: squad._rockets(1.0/60.0)
	check(registry.queries-q<=4 and registry.queries-q>=3,"bounded empty reacquisition")
	squad.reset()
	game.spawner.stage = 3
	var guardian: Node2D = game.spawner.spawn_treasure_guardian()
	guardian.warning_left = .50
	check(CONTROL.try_grab(guardian,arm) and guardian.warning_left==0, "guardian warning discarded")
	guardian._physics_process(.75)
	check(guardian.impact_left == 0 and guardian.warning_left == 0, "guardian cannot slam while held")
	CONTROL.release(guardian,arm)

func _mirror(boss: Node2D) -> void:
	var victim: Node2D = boss.arsenal.target
	var hero: CharacterBody2D = boss.player
	hero.dash_grace_left = .15
	check(not CONTROL.can_grab(victim), "player dash grace blocks hostile grab")
	hero.dash_grace_left = 0.0
	CONTROL.taunt(victim,arm,.12)
	var d0 := hero.global_position.distance_to(arm.global_position)
	victim._physics_process(.1)
	check(hero.global_position.distance_to(arm.global_position)<d0, "hostile Bastion pulls player")
	CONTROL.clear_taunt(victim,arm)
	check(CONTROL.try_grab(victim,arm), "mirror proxy transfers hold")
	var pos := arm.global_position + Vector2(-20,30)
	var initial: Transform2D = hero.animated_sprite_2d.transform
	CONTROL.move_held(victim,pos,-.67,-.44,PI/2)
	var compressed: Transform2D = hero.animated_sprite_2d.transform
	hero._tick_visuals(0.05)
	check(hero.animated_sprite_2d.transform.x.is_equal_approx(compressed.x),"walking scale does not override hostile slam")
	check(victim.pocket_shrink(.5),"mirror shrink while held")
	check(hero.animated_sprite_2d.transform.x.is_equal_approx(compressed.x * 0.5),"shrink keeps compression")
	victim.pocket_restore()
	check(hero.animated_sprite_2d.transform.x.is_equal_approx(compressed.x),"shrink expires in hand")
	Input.action_press("right")
	hero._physics_process(.01)
	Input.action_release("right")
	check(hero.global_position.is_equal_approx(pos) and victim.global_position.is_equal_approx(pos), "real player, proxy, and grip coincide")
	victim.close()
	check(hero.animated_sprite_2d.transform.x.is_equal_approx(initial.x) and hero.animated_sprite_2d.transform.y.is_equal_approx(initial.y),"player axes restored")
	check(victim.summon_grip==null and is_zero_approx(hero.animated_sprite_2d.rotation), "mirror shutdown releases player and pose")
