extends SceneTree
## Exercise actual campaign gates as well as practice. The test chooses RNG
## seeds, never forces a production roll or adds an alternative reward path.
var main: Node
var checks := 0
var errors: Array[String] = []
var mobile: Node

func _init() -> void: call_deferred("_run")
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: errors.append(what)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _roll(game: Node, swapped: bool) -> void:
	var trial := RandomNumberGenerator.new()
	for i in 60:
		trial.seed = i
		var deck: Array = game.reversal.choices(game.spawner.stage)
		if deck[trial.randi_range(0, deck.size() - 1)] == (game.reversal.RULE.SWAP if swapped else game.reversal.RULE.TIME):
			game.reversal.rng.seed = i
			return
	check(false,"seed coverage")

func _hit(b: Node) -> void:
	b.apply_hit({"damage":1.0e8,"damage_is_final":true,"from_status":true,"hitstop":false})

func _home(via_session := false) -> void:
	if via_session:
		main.session_menu.open_menu()
		main.session_menu.home_button.pressed.emit()
		await process_frame
	else:
		await main._on_game_end_ui_main_menu_pressed()
	await _frames(3)
	check(not main.game.reversal.busy() and main.game.player.reversal==null,"fresh decision owner")
	check(get_nodes_in_group("reversal_buttons").is_empty() and main.mobile_controls.dash_button.visible,"no leaked controls")
	check(not has_meta("player_death_slowmo") and is_equal_approx(Engine.time_scale,1.0),"slow motion restored")
	if main.reversal_practice != null and main.reversal_practice.is_visible_in_tree():
		main.reversal_practice.exit_button.pressed.emit()

func _exchange(g: Node) -> void:
	var r: Node = g.reversal
	var sp: Node = g.spawner
	var shot: Node = r.exchange
	check(r.reel == null and r.mode == r.Mode.SWAP and r.flipping() and paused, "reversal enters exchange under the existing pause")
	check(is_instance_valid(shot) and shot.can_process() and shot.visible,"exchange has a pause-safe clock")
	if not is_instance_valid(shot): return
	var completions := [0]
	shot.finished.connect(func(): completions[0] += 1)
	shot._process(1.55)
	sp.boss_show_up()
	sp.spawn_boss()
	check(r.exchange==shot and sp._active_bosses.is_empty() and g.player.reversal==null,"exchange blocks early spawns and takeover")
	main.session_menu.open_menu()
	var age: float = shot._age
	shot._process(5.0)
	check(main.session_menu.active and shot.suspended and shot._age==age and shot._sound.stream_paused,"menu freezes motion and sound together")
	main.session_menu.close_menu()
	check(paused and not shot.suspended and not shot._sound.stream_paused,"resume shot without resuming gameplay")
	shot._process(4.24-age)
	check(paused and r.flipping() and sp._active_bosses.is_empty(),"hold through fade")
	shot._process(0.02)
	var pilot: Node = r.pilot
	shot._process(5.0)
	check(completions[0]==1 and r.exchange==null and r.fighting() and not paused and r.pilot==pilot,"exchange hands off once")
	check(sp._active_bosses.size()==(2 if sp.stage==5 else 1),"one encounter after exchange")

func _start(swapped: bool, stage: int, forged := false) -> Node:
	await main._launch_run(&"",{"cards":["speed_up","gun_up"]} if forged else {})
	var g: Node = main.game
	g.weather.stop()
	var sp: Node = g.spawner
	var r: Node = g.reversal
	sp.stage = stage
	g.player.player_health = 173.0
	g.player.shield = 12.0
	_roll(g, swapped)
	sp.boss_show_up()
	check(r.flipping() and paused and (r.current_rule == r.RULE.SWAP) == swapped and sp._active_bosses.is_empty(), "pre-boss pause")
	var c: Node = r.reel
	sp.boss_show_up()
	sp.spawn_boss()
	check(r.reel == c and sp._active_bosses.is_empty(), "cannot bypass wheel")
	main.session_menu.open_menu()
	var age: float = c._age
	c._process(5.0)
	check(r.flipping() and c._age == age and main.session_menu.active, "menu freezes wheel")
	main.session_menu.close_menu()
	check(paused and r.flipping(), "restore wheel")
	c._process(3.0)
	c.confirm()
	c._process(0.2)
	if swapped: _exchange(g)
	else: check(r.exchange == null and not r.busy(), "time rule skips exchange")
	check(not paused and sp._active_bosses.size()==(2 if stage == 5 else 1),"valid spawn")
	check(r.fighting() == swapped and (g.player.reversal == r) == swapped, "correct side")
	return g

func _reward(g: Node, stage: int, kills: int) -> void:
	var r: Node = g.reversal
	var p: Node = g.player
	p.hurt_lock = 0
	p.reset_dash()
	p.receive_attack(200000.0,r.pilot)
	check(paused and r.mode==r.Mode.WON and not g._death_presented,"AI defeat is not run defeat")
	r._process(1.0)
	check(r.mode==r.Mode.PICK and paused and r.reward.visible,"award precedes normal drops")
	check(p.health_damaged.is_connected(g.damage_flash.flash),"hero hurt flash reconnected")
	check(p.player_health == 173 and p.shield==12 and p.reversal == null,"HP and shield restored")
	check(not g.spawner._rest_open and not g.pause_menu.visible and not g._forge_collecting,"no concurrent panels")
	var popup: Node = r.reward
	if popup.ids.is_empty():
		check(false,"starting card owned")
		return
	var id: String = popup.ids[0]
	var level: int = g.equipment_panel.get_level(id)
	popup.cards[0].pressed.emit()
	main.session_menu.open_menu()
	popup.confirm.pressed.emit()
	check(paused and r.mode==r.Mode.PICK and popup.suspended,"no reward while in settings")
	main.session_menu.close_menu()
	popup.confirm.pressed.emit()
	popup.confirm.pressed.emit()
	check(g.equipment_panel.get_level(id)==level+1,"exactly one rank")
	check(g.spawner._bosses_cleared.has(stage) and g.spawner._active_bosses.is_empty(),"one cleared gate")
	check(g.spawner.enemy_killed_num==kills and not r.busy(),"normal kill count")
	check(g._forge_collecting==g.forge.enabled,"original forge gate")
	if stage>=3: check(g._blessing_pending==stage,"blessing queued after rank")
	else: check(g._rest_pending,"rest after rank")
	await _frames(5)

func _campaign() -> void:
	var g := await _start(false,1)
	check(g.player.player_health == 173 and g.player.shield == 12 and not g.reversal.busy(), "time rule preserves health")
	var b: Node = g.spawner._active_bosses[0]
	check(b.reversal==null and not b.rush_timer.is_stopped(),"standard charge AI")
	g.spawner._on_boss_defeated(b)
	await _frames(3)
	check(g.rest_hub.visible and not is_instance_valid(g.reversal.reward),"normal rest without rank")
	g._on_rest_next_stage()
	await create_timer(1.25,false).timeout
	_roll(g,true)
	g.spawner.stage_boss_countdown=0.001
	g.spawner._process(0.1)
	check(g.reversal.flipping() and g.reversal.current_rule == g.reversal.RULE.SWAP and g.spawner.stage == 2, "second stage rolls anew")
	g.reversal.reel._process(3.0)
	g.reversal.reel.confirm()
	g.reversal.reel._process(0.2)
	var shot: Node = g.reversal.exchange
	shot._process(2.1)
	var voice: Node = shot._sound
	await _home(true)
	check(not is_instance_valid(shot) and not is_instance_valid(voice),"return home releases unfinished exchange and audio")
	check(not main.session_menu.active and not main.game.reversal.busy() and main.game.spawner._active_bosses.is_empty(),"no stale duel on return home")
	g = await _start(true,1)
	b = g.reversal.pilot
	check(b.rush_timer.is_stopped() and b.reversal==g.reversal and g.player.player_health==g.player.max_player_health,"real pilot and normalized opponent")
	check(not main.mobile_controls.dash_button.visible,"hide hero dash")
	check(not g.player.health_damaged.is_connected(g.damage_flash.flash),"no friendly hurt flash")
	var flash: Node = g.damage_flash
	var fx: Node = g.combat_feedback
	var shake_before: float = fx._shake
	var stops_before: int = fx.impact_feedback.stops
	var hp_before: float = g.player.player_health
	g.player.receive_attack(15.0,b)
	check(g.player.player_health < hp_before and not flash._rect.visible and fx._shake == shake_before and fx.impact_feedback.stops == stops_before, "AI damage stays local, hp %s/%s shake %s/%s stops %s/%s" % [g.player.player_health,hp_before,fx._shake,shake_before,fx.impact_feedback.stops,stops_before])
	g.player.shield = 12
	b.apply_hit({"damage":1.0, "damage_is_final":true, "hitstop":false})
	check(flash._rect.visible and fx._shake > 0.0, "first point of pilot damage has screen feedback")
	fx._shake = 0.0
	b.apply_hit({"damage":1.0, "damage_is_final":true, "hitstop":false})
	check(fx._shake == 0.0, "rapid pilot damage cannot restart camera impulses")
	var pos: Vector2 = b.global_position
	mobile.controls_enabled = true
	mobile.set_move_vector(Vector2.DOWN)
	for i in 5: await physics_frame
	mobile.clear_move()
	check(b.global_position.y>pos.y+4 and b.charge_state==b.ChargeState.WAIT,"manual stick and no auto rush")
	var hud: Node = g.reversal.ui
	var press := InputEventScreenTouch.new()
	press.index = 2
	press.position = hud.zones[1].get_center()
	press.pressed = true
	hud._input(press)
	await physics_frame
	await physics_frame
	check(b.charge_state==b.ChargeState.WARN and b._combo_left==1,"touch commands a double rush")
	main.session_menu.open_menu()
	check(not hud.held(1),"pause releases held input")
	var cd: float = g.reversal.cooldown[1]
	await _frames(4)
	check(g.reversal.cooldown[1]==cd and paused,"cooldown paused")
	main.session_menu.close_menu()
	await _reward(g,1,1)
	check(g.rest_hub.visible and not g._death_presented,"rest actually opens")
	await _home()
	g = await _start(true,5,true)
	var a: Node = g.reversal.pilot
	g.reversal.request(1)
	await physics_frame
	await physics_frame
	b = g.reversal.pilot
	check(b!=a and b.role==1 and b.dive,"take over diver")
	a.apply_hit({"damage":1.0, "damage_is_final":true, "hitstop":false})
	check(not g.damage_flash._rect.visible, "the other falcon never drives screen feedback")
	_hit(b)
	check(not g._death_presented and not paused and not b.visible, "first falcon transfers control without slow motion")
	check(g.reversal.pilot==a and g.reversal.fighting() and g.spawner.enemy_killed_num==0 and b.is_dying,"handover without early settlement")
	await _reward(g,5,2)
	await _home()
	for difficulty in 3:
		root.get_node("SettingsStore").set_difficulty(difficulty)
		g = await _start(true,2,true)
		var knight: Node = g.reversal.pilot
		check(is_equal_approx(knight.health_max_value, knight.MAX_HEALTH * [1.2, 1.0, 0.8][difficulty]), "reversal applies knight difficulty to the human side once")
		var start := Time.get_ticks_msec()
		_hit(knight)
		check(g.reversal.mode==g.reversal.Mode.LOST and not g.spawner._rest_open,"boss loss")
		check(knight.visible and not paused and g._death_presented and Engine.time_scale < 0.2,"pilot stays visible in slow motion")
		g.reversal._process(1.0)
		check(not g.spawner._run_closed,"victory pause cannot skip the fall")
		while not g.spawner._run_closed and Time.get_ticks_msec() - start < 2600:
			await process_frame
		var elapsed := Time.get_ticks_msec() - start
		print("Pilot fall: ", elapsed, " ms")
		check(elapsed >= 1499 and elapsed < 2400 and is_equal_approx(Engine.time_scale,1.0),"1.5 real seconds with a normal clock after loss")
		check(g.spawner._run_closed and g.spawner.enemy_killed_num==0 and not g.spawner._bosses_cleared.has(2) and not is_instance_valid(g.reversal.reward),"lost run pays nothing")
		await _home()
	root.get_node("SettingsStore").set_difficulty(1)

func _practice() -> void:
	main._on_debug_button_pressed()
	main.debug_page.box.get_node("DebugReversalButton").pressed.emit()
	var menu: Control = main.reversal_practice
	check(menu.visible and not main.debug_page.visible and paused and menu.practice_rule == -1, "debug starts on the random wheel without resuming")
	menu.loadout.pressed.emit()
	check(menu.practice_rule == menu.RULE.SWAP, "first switch selects guaranteed reversal")
	for resolution in [Vector2i(320,568),Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		root.size = resolution
		await _frames(3)
		var bounds := Rect2(Vector2.ZERO,root.get_visible_rect().size)
		for item in menu.cards:
			check(bounds.encloses(item.get_global_rect()) and not item.get_global_rect().intersects(menu.exit_button.get_global_rect()),"menu card fits")
			for other in menu.cards:
				if other != item: check(not item.get_global_rect().intersects(other.get_global_rect()),"distinct choices")
			for child in item.get_children():
				check(item.get_global_rect().grow(1.0).encloses(child.get_global_rect()),"child inside portrait %s %s %s %s %s" % [resolution,item.name,child.get_class(),item.get_global_rect(),child.get_global_rect()])
	menu.cards[2].pressed.emit()
	await _frames(2)
	check(main.game.reversal.practice and main.game.reversal.flipping(),"practice selection")
	await _home()
	for stage in range(1,7):
		for skill in 2:
			await main._launch_run(StringName("reversal_%d" % stage))
			var g: Node = main.game
			var r: Node = g.reversal
			check(g.forge.training and r.practice and (r.current_rule == r.RULE.SWAP), "reversal practice only")
			r.reel._process(3.0)
			r.reel.confirm()
			r.reel._process(0.2)
			_exchange(g)
			check(r.stage==stage and not paused and not g.beast_powers._canvas.visible,"pilot HUD")
			if skill == 1:
				# The breakout drill requires a body that can be stunned.
				if stage >= 3:
					for beast in g.spawner._active_bosses: beast.counter_kind = -1
				var controlled: Node = r._wing_for(1)
				controlled.apply_electric_stun(0.95)
				check(controlled.electric_stun_left>0,"stunned before E")
			var key := InputEventKey.new()
			key.keycode = KEY_Q if skill==0 else KEY_E
			key.pressed = true
			r.ui._input(key)
			for i in 3: await physics_frame
			check(r.cooldown[skill]>0 and r.cooldown[1-skill]==0,"skill %d / %d" % [stage,skill])
			var b: Node = r.pilot
			if skill == 1:
				check(b.electric_stun_left==0 and r.braced(b) and b.is_control_immune(),"E breaks stun")
				var hp: float = b.boss_current_health
				b.apply_hit({"damage":16.0,"from_status":true})
				check(b.boss_current_health<hp and hp-b.boss_current_health<=8.01,"guard halves a hit but never grants damage immunity")
				b.apply_electric_stun(1.0)
				check(b.electric_stun_left==0,"second stun rejected")
			if stage == 1: check(b.charge_state==b.ChargeState.WARN and b._combo_left==skill,"rush count")
			if stage == 2: check(b.attack_state==(b.AttackState.SLASH_WINDUP if skill==0 else b.AttackState.DASH_WINDUP),"knight cast")
			if stage >= 3: check(b.state==b.State.WARN and not b.shapes.is_empty() and b.attack_visual.visible,"real warning geometry")
			await _home()
	await main._launch_run(&"")
	check(not main.game.reversal.practice and not main.game.forge.training,"no practice state leak")
	await _home()

func _run() -> void:
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	mobile=root.get_node("MobileInput")
	await _frames(6)
	await _campaign()
	await _practice()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for sound in root.find_children("*","AudioStreamPlayer",true,false): sound.stop()
	paused = false
	for i in 18:
		OS.delay_msec(10)
		await process_frame
	if errors.is_empty(): print("BOSS REVERSAL OK: %d checks" % checks)
	else:
		for issue in errors: push_error(issue)
	quit(0 if errors.is_empty() else 1)
