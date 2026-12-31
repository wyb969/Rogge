extends SceneTree
## Exercise real launch paths, the stage gate and the combat API in one run.
const RULE := preload("res://script/guardian_counters.gd")
var main: Node
var errors: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: errors.append(label)

func _decks() -> void:
	var elements := {}
	var layouts := {}
	for n in 96:
		var deck := RULE.new()
		var order := deck.kinds.duplicate()
		layouts[str(order)] = true
		elements[deck.immunity] = true
		order.sort()
		check(order == [0,1,2,3] and deck.kind(2) == -1 and deck.kind(7) == -1,"no repeated or extraneous rules")
		for stage in range(3,7):
			var immune: int = deck.blocked_element(stage)
			check(immune == (deck.immunity if deck.kind(stage) == RULE.ELEMENT else -1),"exactly one immune fight")
	check(elements.size() == 3 and layouts.size() > 1,"independent draws include all elements")

func _amount(b: Node, hit: Dictionary) -> float:
	b._resolve.pressure = 0.0
	var hp: float = b.boss_current_health
	b.apply_hit(hit)
	return hp-b.boss_current_health

func _damage(g: Node, b: Node) -> void:
	# Keep a nonzero guard. Its nonlinear response must not dilute the %
	# or use a second hit for a two-component shatter.
	b._resolve._span = 170.0
	var packet := {"damage":50.0,"attack":&"drone_laser","from_status":true}
	b.counter_kind = -1
	var regular := _amount(b, packet)
	check(regular > 0 and regular < 50,"test exercises actual guard")
	for kind in [RULE.DISTANCE, RULE.SUMMON]:
		b.counter_kind = kind
		check(is_equal_approx(_amount(b,packet),regular * 0.7),"laser loses exactly thirty percent")
		check(packet.damage == 50.0,"shared hit remains reusable")
		check(is_equal_approx(_amount(b,{"damage":50,"attack":&"draw_slash","from_status":true}),regular * 1.3),"steel arc bonus")
	b.counter_kind = RULE.ELEMENT
	for element in 3:
		b.immune_element = element
		check(is_equal_approx(_amount(b,packet),regular*2.0),"untyped strike doubles exactly once")
		for i in 3:
			var kind: String = ["burn_tick","ice_wave","lightning"][i]
			var actual := _amount(b, {"damage":50,"attack":kind,"from_status":true})
			check(is_equal_approx(actual,0.0 if i == element else regular),"only the matching element is cancelled")
			if i == element: check(b._resolve.pressure == 0.0,"blocked hits leave guard untouched")
		match element:
			RULE.FIRE:
				b.apply_burn({"burn_stacks":4})
				b.apply_hit({"damage":40.0,"effect":"burn","burn_stacks":2,"from_status":true})
				check(b.burn_stacks == 0,"fire immunity denies splash, spread and direct ignition")
			RULE.ICE:
				g.ice_wave._freeze(b)
				check(b.blade_ice == null,"ice cannot encase the guardian")
			RULE.ELECTRIC:
				g.weather.electric_grid._zap(b)
				check(b.electric_stun_left <= 0 and not g.weather.electric_grid.owns_stun(b),"no electric hold or zap overlay")
	check(_amount(b,{"damage":24.0,"from_status":true,"damage_is_final":true}) == 24.0,"final values stay final")

func _adventure(swapped: bool) -> void:
	await main._launch_run(&"")
	var g: Node = main.game
	var s: Node = g.spawner
	var ui: CanvasLayer = g.counter_ui
	check(not ui.visible and g.counters != main._practice_counters,"fresh run has its own deck")
	s.stage = 5
	s.stage_boss_countdown = 6.4
	s._process(0.5)
	s._process(0.01)
	check(not ui.visible, "no false counter preview before spin")
	var kind: int = g.reversal.RULE.SWAP if swapped else g.counters.kind(5)
	var deck: Array = g.reversal.choices(5)
	var rng := RandomNumberGenerator.new()
	for seed_value in 128:
		rng.seed = seed_value
		if deck[rng.randi_range(0, deck.size() - 1)] == kind:
			g.reversal.rng.seed = seed_value
			break
	s.boss_show_up()
	check(paused and not ui.visible and g.reversal.reel._rule == kind and s._active_bosses.is_empty(), "one draw, no boss behind the wheel")
	var immunity: int = g.reversal.reel._element if kind == RULE.ELEMENT else -1
	g.reversal.reel._process(3.0)
	g.reversal.reel.confirm()
	g.reversal.reel._process(0.2)
	if swapped:
		check(not ui.visible,"exchange animation remains unobscured")
		g.reversal.exchange._process(5)
	check(ui.visible == (not swapped) and not paused and s._active_bosses.size() == 2, "both wings enter once")
	for b in s._active_bosses:
		b.set_physics_process(false)
		check(b.counter_kind == (-1 if swapped else kind) and b.immune_element == immunity, "both roles carry only the awarded rule")
	if not swapped:
		_damage(g,s._active_bosses[0])
		# The shared rule must remain on screen until the second bird dies.
		s._on_boss_defeated(s._active_bosses[0])
		check(ui.visible,"surviving wing retains the HUD")
		s._on_boss_defeated(s._active_bosses[0])
		check(not ui.visible and s._counter_stage == -1,"last wing removes the HUD")
	g.end_game()
	check(not ui.visible,"run closed during battle")

func _practice() -> void:
	main._on_debug_button_pressed()
	main.debug_page.box.get_node("DebugGuardianButton").pressed.emit()
	var picker: Control = main.guardian_practice
	var deck: RefCounted = main._practice_counters
	check(picker.is_visible_in_tree() and not main.debug_page.visible,"picker opened from Debug")
	for kit in [1,2,0]:
		picker.selected_kit = kit
		var i: int = deck.kinds.find([RULE.SUMMON,RULE.CONTROL,RULE.ELEMENT][kit])
		picker.cards[i].pressed.emit()
		for f in 5: await process_frame
		var g: Node = main.game
		var b: Node = g.spawner._active_bosses[0]
		check(g.counters == deck and b.counter_kind == deck.kinds[i] and b.immune_element == deck.blocked_element(3+i),"card and encounter agree")
		check(g.equipment_panel.wildfire_active == (kit == 2) and g.equipment_panel.five_whips_active == (kit == 0),"selected equipment only")
		check((g.summons.rank == 3) == (kit == 1),"Atlas set isolated")
		if kit == 1:
			check(g.summons._board or g.summons.piloting,"boarding requested")
			await main._on_game_end_ui_retry_pressed()
			check(main.game.counters == deck and main.game.summons.rank == 3,"retry preserves the visible roll and kit")
		await main._on_game_end_ui_main_menu_pressed()
		check(picker.is_visible_in_tree() and main._practice_counters == deck,"return to the same four options")
	picker.exit_button.pressed.emit()

func _run() -> void:
	_decks()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await _practice()
	await _adventure(false)
	await _adventure(true)
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	for i in 10: await process_frame
	if errors.is_empty(): print("GUARDIAN COUNTERS OK: %d checks" % checks)
	else:
		for message in errors: push_error(message)
	quit(0 if errors.is_empty() else 1)
