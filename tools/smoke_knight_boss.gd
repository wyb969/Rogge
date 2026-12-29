extends SceneTree
var failures: Array[String] = []
var checks := 0

func _init() -> void :
	call_deferred("_run")

func _run() -> void :
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	main.get_node("mainUI/Control/MenuCenter/VBoxContainer/DebugButton").pressed.emit()
	var entry: Button = main.debug_page.box.get_node("DebugKnightButton")
	main.debug_page.ensure_control_visible(entry)
	_expect(entry.is_visible_in_tree() and not entry.disabled, "knight is accessible from the real Debug page")
	entry.pressed.emit()
	await process_frame
	await process_frame
	await physics_frame
	var game: Node = main.game
	var spawner: Node = game.spawner
	var player: Node = game.player
	for name in ["HandWeapon", "CircleWeapon", "Weapon", "DroneController", "MolotovController", "FreezeController"]:
		game.get_node(name).process_mode = Node.PROCESS_MODE_DISABLED
	game.weather.stop()
	player.set_physics_process(false)
	player.velocity=Vector2.ZERO
	player.player_health = 10000.0
	var knight: Node
	for node in get_nodes_in_group("EnemyGroup"):
		if node.get_script() == load("res://script/knight_boss.gd"):
			knight = node
	_expect(knight != null, "debug preset spawns the actual knight scene")
	if knight == null:
		quit(1)
		return
	knight.set_physics_process(false)
	_expect(spawner.stage == 2 and spawner._boss_fight_active, "debug entry is a stage-two boss fight")
	_expect( not paused and not main.main_ui.visible, "debug entry leaves menu pause and displays gameplay")
	_expect(spawner.timer.is_stopped() and spawner.get_node("Elite").is_stopped(), "debug entry suppresses minion timers")
	_expect(get_nodes_in_group("EnemyGroup").size() == 1, "debug entry has exactly one boss")
	_expect(game.gun_weapon.level == 2 and player.max_player_health == 725.0 and player.growth_level == 5, "debug build includes normal level growth and rest health without invincibility")
	_expect(knight.sprite_2d.texture.resource_path.ends_with("/knight/poses.png") and knight.sprite_2d.hframes == 4 and knight.sprite_2d.vframes == 4, "knight atlas uses real character frames")
	_expect(knight.health_max_value == 3200.0 and knight.health_bar.size.y >= 12.0, "knight retains 3200 HP and a readable HUD bar")
	for viewport_size in [Vector2i(390, 844), Vector2i(900, 500)]:
		root.size = viewport_size
		await process_frame
		var bounds: = Rect2(Vector2.ZERO, root.get_visible_rect().size)
		_expect(bounds.encloses(knight.health_bar.get_global_rect()), "boss health HUD fits %s" % viewport_size)
		_expect(bounds.encloses(knight._title.get_global_rect()), "boss title fits %s" % viewport_size)
	var audio: Node = root.get_node("AudioManager")
	var boss_music: AudioStreamPlayer = audio.get_node("BossAudioPlayer")
	_expect(boss_music.stream.resource_path.ends_with("duels/knight.ogg") and boss_music.stream.loop, "stage two uses its own looping duel score")
	audio.play_boss_bgm(1)
	_expect(boss_music.stream.resource_path.ends_with("duels/lizard.ogg"), "stage-one music remains selectable")
	audio.play_boss_bgm(2)

	knight.global_position = Vector2.ZERO
	player.global_position = Vector2(240, 0)
	knight._begin_dash()
	var hp: float = player.player_health
	player.global_position = Vector2(0, 240)
	knight._physics_process(0.1)
	_expect(is_zero_approx(knight.attack_angle) and player.player_health == hp, "dash warning locks aim and causes no damage")
	knight._physics_process(1.0)
	_expect_armor(knight,player)
	player.global_position = Vector2(180, 0)
	player.hurt_lock = 0.0
	knight._physics_process(0.4)
	_expect(player.player_health == hp - 80.0, "dash hits along the swept lane without tunneling")
	player.hurt_lock = 0.0
	knight._physics_process(0.01)
	_expect(player.player_health == hp - 80.0, "dash cannot hit twice")
	knight._physics_process(0.5)
	_expect(knight.attack_state == knight.AttackState.SLASH_WINDUP, "dash chains into a warned sword attack")
	_expect(knight.global_position.is_equal_approx(Vector2(284,0)), "rush stops at the warned endpoint")
	_expect_armor(knight,player)

	knight.global_position = Vector2.ZERO
	player.global_position = Vector2(70, 0)
	knight._begin_slash()
	hp = player.player_health
	player.hurt_lock = 0.0
	knight._physics_process(0.3)
	_expect(player.player_health == hp, "red sword warning is harmless")
	_expect(knight.slash_contains(Vector2(110, 0)) and not knight.slash_contains(Vector2(114, 0)), "sword radius matches its warning")
	_expect( not knight.slash_contains(Vector2(-70, 0)) and not knight.slash_contains(Vector2(0, 90)), "back and sides outside the sector are safe")
	knight._physics_process(0.5)
	knight._physics_process(0.01)
	_expect(player.player_health == hp - 75.0, "sword damages only during active swing")
	player.hurt_lock = 0.0
	knight._physics_process(0.01)
	_expect(player.player_health == hp - 75.0, "one sword swing deals at most one hit")

	player.dashing = true
	knight.attack_hit = false
	hp = player.player_health
	knight._physics_process(0.01)
	_expect(player.player_health == hp, "player dash invulnerability works against the sword")
	player.dashing = false
	knight._begin_slash()
	player.global_position = Vector2(-70, 0)
	knight._physics_process(1.0)
	knight._physics_process(0.01)
	_expect(player.player_health == hp, "dodging behind the boss avoids the locked sword sector")
	knight._physics_process(0.2)
	_expect(knight.swing==2 and knight.attack_state==knight.AttackState.SLASH_WINDUP, "opening sword miss still chains into a second warning")
	_expect(knight.slash_contains(Vector2(-150,0)) and not knight.slash_contains(Vector2(-151,0)), "heavy finish turns once and reaches its new boundary")
	player.global_position=Vector2(65,0)
	knight._physics_process(0.8)
	knight._physics_process(0.3)
	_expect(player.player_health==hp and not knight.is_control_immune(), "second warning cannot track a late sidestep")
	_check_sequence(knight, player, [75,95])
	_check_pursuit(knight, player)

	var body_origin: = Vector2(0, -8)
	var max_body_offset: = 0.0
	knight.last_hitstop_msec = Time.get_ticks_msec() + 10000
	for i in range(40):
		knight.apply_hit({"damage": 1.0, "direction": Vector2.LEFT, "from_status": true, "ignore_side_bonus": true})
		knight.hurt_tween.custom_step(0.025)
		knight.global_position += Vector2(4, -2)
		max_body_offset = maxf(max_body_offset, knight.sprite_2d.position.distance_to(body_origin))
		_expect(knight.sprite_2d.texture.resource_path.ends_with("/knight/poses.png") and knight.sprite_2d.get_parent() == knight, "sword stays attached to moving boss")
	_expect(max_body_offset <= 6.01, "repeated interrupted hits cannot separate body and sword (offset %.2f)" % max_body_offset)
	knight.hurt_tween.custom_step(0.3)
	_expect(knight.sprite_2d.position.is_equal_approx(body_origin), "hit feedback returns to the original body anchor")

	var old_windup: float = knight.slash_windup_seconds()
	var old_recover: float = knight.recovery_seconds()
	knight.apply_hit({"damage": 960.0})
	_expect(knight.phase == 1, "knight does not use the dinosaur's 72% phase transition")
	knight.apply_hit({"damage": 672.0})
	_expect(knight.phase == 2 and knight.attack_state == knight.AttackState.PHASE_SHIFT, "half health enters phase two with a safe transition")
	_expect(knight.slash_windup_seconds() < old_windup and knight.recovery_seconds() < old_recover, "phase two increases attack frequency")
	_expect(knight.slash_windup_seconds() >= 0.45 and knight.dash_windup_seconds() >= 0.6, "phase two keeps readable warning times")
	knight._physics_process(1.2)
	_expect(knight.attack_state == knight.AttackState.APPROACH, "phase transition resumes attacks")
	_check_sequence(knight, player, [90,90,115])
	knight._begin_dash()
	knight._physics_process(1)
	_expect(knight.is_control_immune(),"final hit test starts inside the protected dash")

	var result: = {"victory": false}
	game.game_over.connect( func(stats: Dictionary) -> void : result["victory"] = stats.get("victory", false))
	knight.apply_hit({"damage": 100000.0})
	_expect(knight.is_dying and not knight.is_control_immune(), "lethal damage ends the attack and removes armor")
	# The two defeat timers finish on separate frames, followed by a deferred
	# reward. A single 1.3 s timer can fire before that sequence on slow hosts.
	var deadline := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < deadline and not result["victory"]:
		if is_instance_valid(game.rest_hub) and game.rest_hub.visible and paused: break
		await process_frame
	_expect(not result["victory"] and is_instance_valid(game.rest_hub) and game.rest_hub.visible and paused, "defeating stage-two knight opens the rest gate to stage three")
	_expect(is_equal_approx(Engine.time_scale, 1.0), "boss death restores time scale")
	if failures.is_empty():
		print("KNIGHT BOSS OK: %d checks, rush, two/three-hit chains, armored attacks, active dodge, counter windows and rest gate" % checks)
	else:
		for failure in failures:
			push_error(failure)
	paused = false
	quit(0 if failures.is_empty() else 1)

func _expect(ok: bool, message: String) -> void :
	checks += 1
	if not ok:
		failures.append(message)

func _expect_armor(knight: Node, player: Node) -> void:
	var state: int = knight.attack_state
	var health: float = knight.boss_current_health
	_expect(knight.is_control_immune() and knight.sprite_2d.material==knight._armor_outline, "gold edge and armor are synchronized")
	knight.apply_terrain_impulse(Vector2(350,0))
	knight.apply_electric_stun(0.8)
	knight.set_poison_exposure(true,0.5,Color.WHITE)
	_expect(not knight.bind_ghost() and not knight.encase_in_blade_ice(RefCounted.new()) and not knight.catch_blood_vortex(player),"armor rejects bind, ice and vortex")
	_expect(knight.attack_state==state and knight.electric_stun_left==0 and knight.terrain_impulse.left==0 and knight.poison_slow==1, "attack continues through shock, knockback and slow")
	knight.apply_hit({"damage":1.0,"from_status":true})
	_expect(knight.boss_current_health==health-1 and knight.attack_state==state, "armor still takes damage")

func _check_sequence(knight: Node, player: Node, damages: Array) -> void:
	knight.global_position=Vector2.ZERO
	player.global_position=Vector2(70,0)
	player.hurt_lock=0
	var normal: Material = knight.sprite_2d.material
	var initial: int = knight.slash_count
	knight._begin_slash()
	for i in damages.size():
		var hp: float=player.player_health
		_expect(knight.attack_state==knight.AttackState.SLASH_WINDUP and knight.state_left>=0.45, "all swings give a separate readable warning")
		_expect(knight.is_control_immune()==(i>0), "first windup is interruptible, linked attacks are protected")
		knight._physics_process(knight.state_left+0.001)
		_expect(player.player_health==hp and knight.slash_count==initial+i+1,"windup is harmless")
		_expect_armor(knight,player)
		player.hurt_lock=maxf(0.0,player.hurt_lock-0.45)
		knight._physics_process(0.01)
		_expect(player.player_health==hp-damages[i], "swing %d in phase %d connects" % [i+1,knight.phase])
		knight._physics_process(0.32)
		_expect(player.player_health==hp-damages[i], "swing cannot hit twice")
	_expect(knight.attack_state==knight.AttackState.RECOVER and knight.state_left>=0.6, "finite chain leaves a punish window")
	_expect(knight.sprite_2d.material==normal and not knight.is_control_immune(), "recovery restores the original material and control")
	knight.apply_electric_stun(0.2)
	_expect(knight.electric_stun_left>0, "control works in recovery")
	knight._physics_process(0.3)

func _check_pursuit(knight: Node, player: Node) -> void:
	knight.global_position=Vector2.ZERO
	player.global_position=Vector2(75,0)
	knight._begin_slash()
	knight._physics_process(1.0)
	player.global_position=Vector2(-240,0)
	player.velocity=Vector2.UP*100
	knight._physics_process(0.3)
	_expect(knight.attack_state==knight.AttackState.DASH_WINDUP and knight.is_control_immune(), "the knight can chase between swings")
	var locked: float = Vector2(-240,-24).angle()
	_expect(is_equal_approx(knight.attack_angle,locked),"rush samples the target's motion only at warning start")
	player.velocity=Vector2.ZERO
	knight._physics_process(1.0)
	_expect(is_equal_approx(knight.attack_angle,locked),"turning after the warning cannot redirect the rush")
	var distance: float=knight.dash_distance_left
	paused=true
	knight._physics_process(0.3)
	paused=false
	_expect(knight.dash_distance_left==distance and knight.is_control_immune(), "pause freezes armored movement")
	player.global_position=Vector2(-240,85)
	var hp: float=player.player_health
	knight._physics_process(0.6)
	_expect(knight.swing==2 and knight.attack_state==knight.AttackState.SLASH_WINDUP and player.player_health==hp, "sidestep avoids chase and chase does not restart the combo")
	knight._physics_process(1.0)
	knight._physics_process(0.4)
	_expect(knight.attack_state==knight.AttackState.RECOVER, "chase ends after the finisher")
	player.global_position=knight.global_position+Vector2.RIGHT*65
	for round_index in 2:
		knight._physics_process(1.0)
		knight._physics_process(0.6)
		_expect(knight.attack_state==(knight.AttackState.SLASH_WINDUP if round_index==0 else knight.AttackState.DASH_WINDUP), "close pressure still alternates slash and dash")
		knight.apply_electric_stun(0.1)
		_expect(knight.attack_state==knight.AttackState.RECOVER, "initial warning remains interruptible")
		knight._physics_process(0.2)
