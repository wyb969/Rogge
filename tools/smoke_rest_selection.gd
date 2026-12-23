extends SceneTree

const REWARDS := ["max_hp", "defense", "move_speed", "cooldown", "regen_up", "lifesteal_up", "shield_up", "monster_necklace"]
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

static func offered(hub: Node) -> Array[String]:
	var result: Array[String] = []
	for card in hub._buttons:
		result.append(str(card.get_meta("reward_id")))
	return result

# Fixtures that exercise a specific reward must find it through the real deal.
# Never inject an unavailable ID into a card or bypass the confirmation flow.
static func deal_containing(hub: Node, wanted: Array) -> bool:
	if not hub.visible:
		return false
	hub._rng.seed = 20261213
	for attempt in 96:
		if attempt > 0:
			hub.close_hub()
			hub.open_hub()
		var ids := offered(hub)
		if wanted.all(func(id): return id in ids):
			return true
	return false

func _click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame

func _number_key(index: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_1 + index
		event.pressed = down
		root.push_input(event, true)
	await process_frame

func _check_layout(hub: Node) -> void:
	var bounds := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	_expect(bounds.encloses(hub._panel.get_global_rect()), "reward panel fits %s" % root.size)
	var occupied: Array[Rect2] = []
	for button: Button in hub._buttons + [hub.next_button]:
		var rect := button.get_global_rect()
		var height := (root.get_final_transform().basis_xform(Vector2(0, rect.size.y))).length()
		_expect(button.is_visible_in_tree() and bounds.encloses(rect), "all four cards and confirm fit %s" % root.size)
		_expect(height >= 39.5, "touch targets have sufficient height at %s, got %.2f" % [root.size, height])
		for previous in occupied:
			_expect(not previous.intersects(rect), "cards and confirm do not overlap at %s" % root.size)
		occupied.append(rect)
	_expect(occupied[0].end.x <= occupied[1].position.x, "choices form a card grid instead of a vertical list")
	for card in hub._buttons:
		for label: Label in [card.title, card.amount, card.detail]:
			_expect(not label.text.is_empty() and card.get_global_rect().encloses(label.get_global_rect()),
				"card text fits at %s (%s)" % [root.size,label.text])

func _check_deals(hub: Node, player: Node) -> void:
	hub._rng.seed = 969
	var seen := {}
	var deals := {}
	for i in 48:
		hub.open_hub()
		var ids := offered(hub)
		var distinct := {}
		for id in ids:
			distinct[id] = true
			seen[id] = true
		_expect(ids.size() == 4 and distinct.size() == 4, "four distinct cards per deal")
		_expect(not hub._picked and not hub._committed and hub._selected_id.is_empty() and hub.next_button.disabled,
			"new deal clears selection and locks confirmation")
		for card in hub._buttons:
			_expect(not card.button_pressed and not card.disabled, "new card is selectable and unselected")
			_expect(card.art != null and card.amount.text.contains("→") and str(card.get_meta("reward_label")).contains(card.amount.text),
				"card art and visible current/next values match the accessible preview")
		ids.sort()
		deals[",".join(ids)] = true
		hub.close_hub()
	_expect(deals.size() > 1, "different deals change the options, not only the order")
	_expect(seen.size() == REWARDS.size() and seen.has_all(REWARDS), "all eight rewards remain available")
	player.damage_reduction = 0.6
	player.cooldown_scale = 0.45
	player.regen_level = 1000
	for i in 16:
		hub.open_hub()
		var ids := offered(hub)
		_expect(ids.size() == 4 and "defense" not in ids and "cooldown" not in ids and "regen_up" not in ids,
			"capped stats are excluded and four rewards still appear")
		hub.close_hub()

func _stats(player: Node) -> Array:
	return [player.max_player_health, player.damage_reduction, player.SPEED, player.cooldown_scale,
		player.regen_level, player.lifesteal_level, player.shield_level, player.monster_necklace_level]

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	game.diagnostic_mode = "rest_test"
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.player.set_physics_process(false)
	game.spawner._on_boss_defeated()
	await process_frame
	var hub: Node = game.rest_hub
	_expect(paused and hub.visible and hub._buttons.size() == 4, "boss clear opens four reward cards and pauses combat")
	_expect(deal_containing(hub, ["max_hp"]), "max HP can be dealt")
	await create_timer(0.5, true, false, true).timeout
	var ids := offered(hub)
	var state: int = hub._rng.state
	var before := _stats(game.player)
	var events := {"reward": [], "next": 0}
	hub.reward_picked.connect(func(id: String): events.reward.append(id))
	hub.next_stage_pressed.connect(func(): events.next += 1)
	hub._on_reward_pressed("invalid")
	for id in REWARDS:
		if id not in ids:
			hub._on_reward_pressed(id)
	hub.next_button.pressed.emit()
	_expect(hub._selected_id.is_empty() and events.next == 0 and events.reward.is_empty() and hub.next_button.disabled,
		"unknown and undealt rewards cannot enable confirmation or advance")
	for i in 4:
		await _number_key(i)
		_expect(hub._selected_id == ids[i] and hub._buttons[i].has_focus(), "number key selects and focuses the corresponding reward")
	for i in [0, 1, 2, 3, ids.find("max_hp")]:
		await _click(hub._buttons[i])
		_expect(hub._selected_id == ids[i] and not hub.next_button.disabled, "a click selects the matching card")
		_expect(_stats(game.player) == before and events.reward.is_empty(), "reselection changes no stats before confirmation")
		for card in hub._buttons:
			_expect(not card.disabled and card.button_pressed == (card == hub._buttons[i]), "only the selected card is marked")
	for id in REWARDS:
		if id not in ids:
			hub._on_reward_pressed(id)
	var settings := root.get_node("SettingsStore")
	var original: String = settings.language
	main.session_menu.open_menu()
	_expect(main.session_menu.active and paused, "session menu opens while choosing a reward")
	await _number_key((ids.find("max_hp")+1)%4)
	_expect(hub._selected_id == "max_hp", "number keys cannot change the choice through the session menu")
	settings.set_language("zh_CN")
	main.session_menu.close_menu()
	_expect(paused and hub.visible, "returning to the cards preserves the combat pause")
	hub.open_hub()
	for locale in ["zh_CN","en"]:
		settings.set_language(locale)
		for size in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(568, 320), Vector2i(844, 390), Vector2i(1000, 700)]:
			root.size = size
			await process_frame
			await process_frame
			_check_layout(hub)
			_expect(hub._selected_id == "max_hp" and offered(hub) == ids and state == hub._rng.state,
				"menu, language, repeat open and rotation preserve the offer, selection and RNG")
	settings.set_language(original)
	await _click(hub.next_button)
	hub.next_button.pressed.emit()
	hub._on_reward_pressed(ids[1])
	var expected := before.duplicate()
	expected[0] += 120
	_expect(_stats(game.player) == expected, "exactly the final selection is granted")
	_expect(events.reward == ["max_hp"] and events.next == 1 and game.spawner.stage == 2 and not paused and not hub.visible,
		"duplicate confirm and hidden clicks cannot award again or skip a stage")
	paused = true
	_check_deals(hub, game.player)
	main.show_main_menu()
	main.queue_free()
	await process_frame
	paused = false
	if failures.is_empty():
		print("REST SELECTION OK: %d checks, random four-card offers, clicks, bilingual layouts, pause, exact grant, caps and one advance" % checks)
	else:
		for message in failures:
			push_error(message)
	quit(0 if failures.is_empty() else 1)
