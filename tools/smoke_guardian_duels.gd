extends SceneTree
var checks := 0
var errors: Array[String] = []
var main: Node
var menu: Control

func _init() -> void: call_deferred("_run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func _layout() -> void:
	for size in [Vector2i(390,844),Vector2i(844,390),Vector2i(320,568),Vector2i(1280,720)]:
		root.size = size
		for n in 3: await process_frame
		var screen := Rect2(Vector2.ZERO,root.get_visible_rect().size)
		for item in [menu.headline,menu.tip,menu.exit_button,menu.loadout]:
			check(screen.encloses(item.get_global_rect()),"picker header, footer and exit fit %s" % size)
		for card: Button in menu.cards:
			var bounds := card.get_global_rect()
			check(screen.encloses(bounds) and not bounds.intersects(menu.exit_button.get_global_rect()),"pickable card in %s" % size)
			for other in menu.cards:
				if card!=other: check(not bounds.intersects(other.get_global_rect()),"cards do not overlap %s" % size)
			for child in card.get_children():
				check(bounds.grow(1).encloses(child.get_global_rect()),"portrait and text stay inside card %s" % size)
				if child is TextureRect: check(child.texture != null and child.size.x > 0,"portrait is available")

func _combo(b: Node, g: Node, stage: int) -> void:
	# This fixture tests the baseline interrupt / recovery timing. The
	# independent matchup rules have dedicated live-encounter checks.
	b.counter_kind = -1
	var hero: Node = g.player
	hero.global_position = Vector2(120,0)
	hero.velocity = Vector2.DOWN * 100
	hero.player_health = 100000
	b.global_position = Vector2.ZERO
	b.last_hitstop_msec = Time.get_ticks_msec()+100000
	b.pattern_index = 1
	b.begin_attack()
	check(b.dive and not b.is_control_immune(),"opener can be interrupted")
	var start: Vector2 = b.dive_end
	if stage==4: check(start.y > 60,"lion aims ahead of a runner")
	b.apply_electric_stun(0.4)
	check(not b._counter_open() and b.shapes.is_empty() and not b.attack_visual.visible,"a stun cancels but does not manufacture a recovery bonus")
	b._physics_process(0.5)
	b._physics_process(0.16)
	b._physics_process(0.12)
	check(b.state==b.State.WARN and b.is_control_immune(),"shock interrupted the first move but cannot loop it forever")
	b.apply_electric_stun(1.0)
	check(b.electric_stun_left==0 and not b.apply_whip_root(1.0),"counter retains its full tell and control armor")
	var hp: float = b.boss_current_health
	b.apply_hit({"damage":20.0,"from_status":true})
	check(b.boss_current_health<hp,"armor allows damage")
	b.apply_hit({"damage":b.health_max_value*0.51,"from_status":true,"damage_is_final":true})
	check(b.phase==2 and b.state==b.State.PHASE and not b.attack_visual.visible and b.shapes.is_empty(),"fresh phase clears the interrupted combo")
	b._physics_process(0.9)
	b._physics_process(0.28)
	var first := Vector2.ZERO
	var first_axis := Vector2.ZERO
	for step in 3:
		check(b.state==b.State.WARN and b.state_left>=25.0/60.0 and b.state_left<=40.0/60.0 and is_equal_approx(b.state_left,b.warning_seconds()) and b.attack_visual.warning_progress==0,"each beat gets a full tell")
		var before: Array = b.shapes.duplicate(true)
		match stage:
			3:
				if step==0:
					first=b._sequence.origin
					first_axis=b._sequence.axis
					check(b.attack_contains(first) and not b.attack_contains(first+first_axis.orthogonal()*47),"visible first gap")
				if step==1: check(not b.attack_contains(first) and b.attack_contains(first+first_axis.orthogonal()*47),"return wave inverts safe lanes")
				if step==2: check(absf(b._sequence.axis.dot(first_axis))<0.001,"final wave crosses the original lanes")
			4:
				if step==0: first=before[0].center
				if step==1: check(b.dive,"lion follows the mark with a pounce")
				if step==2: check(b.attack_contains(first) and b.attack_contains(hero.global_position),"mark detonates again beside a fresh strike")
			6:
				if step==1: check(b.attack_contains(Vector2.ZERO) and not b.attack_contains(Vector2.RIGHT*96),"core releases into a safe band")
				else: check(not b.attack_contains(Vector2.ZERO) and b.attack_contains(Vector2.RIGHT*96),"rim leaves a safe heart")
		hero.global_position += Vector2(0,56)
		var delay: float = b.state_left
		paused = true
		b._physics_process(1)
		paused = false
		check(is_equal_approx(b.state_left,delay),"pause preserves tell")
		b._physics_process(delay*0.6)
		check(before==b.shapes and before==b.attack_visual.geometry and b.shapes.size()<=5,"locked live warning matches the renderer")
		b._physics_process(delay*0.4+0.005)
		check(b.state == b.State.ACTIVE and b.attack_visual.active,"attack really releases")
		b._physics_process(b.state_left+0.01)
	check(b._counter_open() and not b.attack_visual.visible and b.is_control_immune(),"a complete combo opens a punish window without disabling phase II immunity")
	b._process(0.01)
	check(b._signs.visible and b._signs._state==2,"cracked shield visible in recovery")
	hp=b.boss_current_health
	b.apply_hit({"damage":80.0,"from_status":true})
	check(is_equal_approx(hp-b.boss_current_health,100.0),"exact +25% instead of multiplying burst defense")
	b._physics_process(b.state_left+0.05)
	check(not b._counter_open(),"vulnerability expires")

func _run() -> void:
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	for frame in 5: await process_frame
	if main.guardian_practice == null: main._open_guardians()
	menu=main.guardian_practice
	check(menu.is_visible_in_tree() and paused,"sparring picker opens without starting combat")
	await _layout()
	for stage in range(3,7):
		menu.cards[stage-3].pressed.emit()
		for i in 8: await process_frame
		var g: Node=main.game
		check(not paused and not menu.is_visible_in_tree() and g.spawner.stage==stage,"card opens stage %d" % stage)
		check(g.forge.training and g.forge.enabled and g.equipment_panel.five_whips_active and g.current_level==15 and g.arcane_weapons.levels.lightning_whip==3,"training wallet, real forge, Whips III")
		check(g.spawner._active_bosses.size()==(2 if stage==5 else 1),"correct guardian count")
		if not g.spawner._active_bosses.is_empty():
			var boss: Node = g.spawner._active_bosses[0]
			check(boss._resolve.health_scale>1 and boss._strike_power(65)>65,"real entrance adapts to medium kit")
			for body in g.spawner._active_bosses: body.set_physics_process(false)
			if stage!=5: _combo(boss,g,stage)
		if stage==4:
			await main._on_game_end_ui_retry_pressed()
			check(main.game!=g and main.game.forge.training and main.game.spawner.stage==4,"retry re-enters same opponent on a fresh run")
		await main._on_game_end_ui_main_menu_pressed()
		for i in 4: await process_frame
		check(menu.is_visible_in_tree() and get_nodes_in_group("beast_boss").is_empty(),"home restores selector without lingering guardians")
	menu.exit_button.pressed.emit()
	check(main.menu_page.is_visible_in_tree() and not menu.is_visible_in_tree(),"exit opens title")
	await main._launch_run(&"")
	check(not main.game.equipment_panel.five_whips_active and not main.game.forge.training,"kit cannot leak into regular play")
	main.game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	paused = false
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	if errors.is_empty(): print("GUARDIAN DUELS OK: %d checks" % checks)
	else:
		for message in errors: push_error(message)
	quit(0 if errors.is_empty() else 1)
