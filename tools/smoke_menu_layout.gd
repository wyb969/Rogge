extends SceneTree


func _init() -> void :
	call_deferred("_run")

func _run() -> void :
	var failures: Array[String] = []
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_check_keys(failures)
	await _check_menu(main, Vector2i(390, 844), "portrait", failures)
	await _check_menu(main, Vector2i(900, 500), "landscape", failures)
	await _check_practice(main, failures)
	await _check_debug_page(main, Vector2i(390, 844), "portrait", failures)
	await _check_debug_page(main, Vector2i(900, 500), "landscape", failures)
	var end_ui: Node = main.get_node("GameEndUI")
	end_ui.show_result({"victory": false, "minutes": 1, "seconds": 5, "kills": 3, "level": 2, "stage": 1})
	await process_frame
	await _check_result(end_ui, Vector2i(390, 844), "portrait", failures)
	await _check_result(end_ui, Vector2i(900, 500), "landscape", failures)
	await _check_settings(main, failures)
	_reset_settings()
	main.game.end_game()
	root.get_node("AudioManager").stop_bgm()
	main.queue_free()
	await create_timer(0.3,true,false,true).timeout
	if failures.is_empty():
		print("MENU LAYOUT OK")
		quit(0)
	else:
		for failure in failures:
			print("MENU LAYOUT FAIL: ", failure)
		quit(1)

func _check_keys(failures: Array[String]) -> void :
	if not _action_has_key("up", KEY_W) or not _action_has_key("up", KEY_UP):
		failures.append("up is missing W or arrow")
	if not _action_has_key("down", KEY_S) or not _action_has_key("down", KEY_DOWN):
		failures.append("down is missing S or arrow")
	if not _action_has_key("left", KEY_A) or not _action_has_key("left", KEY_LEFT):
		failures.append("left is missing A or arrow")
	if not _action_has_key("right", KEY_D) or not _action_has_key("right", KEY_RIGHT):
		failures.append("right is missing D or arrow")
	if not _action_has_key("roll", KEY_SHIFT):
		failures.append("dash is missing Shift")
	if _action_has_key("roll", KEY_Z):
		failures.append("legacy Z dash binding is still active")

	var shift: = InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	if not InputMap.event_is_action(shift, "roll"):
		failures.append("Shift event does not trigger dash action")

func _action_has_key(action: StringName, keycode: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false

func _set_viewport(size: Vector2i) -> void :
	root.size = size
	await process_frame
	await process_frame

func _check_menu(main: Node, size: Vector2i, label: String, failures: Array[String]) -> void :
	await _set_viewport(size)
	var start: Button = main.get_node("mainUI/Control/MenuCenter/VBoxContainer/StartButton")
	var debug: Button = main.get_node("mainUI/Control/MenuCenter/VBoxContainer/DebugButton")
	var settings: Button = main.get_node("mainUI/Control/MenuCenter/VBoxContainer/SettingButton")
	var title: Label = main.get_node("mainUI/Control/MenuCenter/VBoxContainer/TitleLabel")
	var hint: Label = main.get_node("mainUI/Control/MenuCenter/VBoxContainer/ControlsHint")
	var vp: = root.get_visible_rect().size
	var version: Label = main.get_node("mainUI/Control/BuildVersionLabel")
	_expect_inside(version, vp, "build version %s" % label, failures)
	if version.text != "v" + str(ProjectSettings.get_setting("application/config/version", "dev")):
		failures.append("menu version must use the packaged build stamp")
	if version.position.x > vp.x * 0.1 or version.position.y < vp.y * 0.9 or version.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		failures.append("menu version must stay at the bottom left without intercepting input")
	_check_background(main.get_node("mainUI/Control/ColorRect/TextureRect"), label, failures)
	_expect_inside(start, vp, "start %s" % label, failures)
	_expect_inside(settings, vp, "settings %s" % label, failures)
	_expect_inside(debug, vp, "debug entry %s" % label, failures)
	_expect_inside(title, vp, "title %s" % label, failures)
	_expect_inside(hint, vp, "controls hint %s" % label, failures)
	var practice: Button = main.menu_page.practice_button
	_expect_inside(practice,vp,"practice %s"%label,failures)
	if hint.get_global_rect().intersects(debug.get_global_rect()) or hint.get_global_rect().intersects(settings.get_global_rect()):
		failures.append("control tips overlap menu actions")
	if vp.y > vp.x or DisplayServer.is_touchscreen_available():
		if not hint.text.contains("摇杆") and not hint.text.contains("stick"): failures.append("touch move hint missing")
	elif not (hint.text.contains("↑ ↓ ← →") or hint.text.contains("Arrow keys")) or not hint.text.contains("Shift"):
		failures.append("keyboard movement hint missing")
	if start.custom_minimum_size.y < 48.0:
		failures.append("start %s button is too short (%s)" % [label, start.custom_minimum_size])
	if start.custom_minimum_size.x > vp.x - 16.0:
		failures.append("start %s wider than viewport" % label)

func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame

func _tap(button: Control, touch: bool) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true,false]:
		if touch:
			var press := InputEventScreenTouch.new()
			press.position = root.get_final_transform()*center
			press.pressed = down
			Input.parse_input_event(press)
		else:
			var click := InputEventMouseButton.new()
			click.position = center
			click.global_position = center
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			root.push_input(click,true)
		await process_frame
		await process_frame

func _check_practice(main: Node, failures: Array[String]) -> void:
	var page: Variant = main.practice
	var entry: Button = main.menu_page.practice_button
	var language := TranslationServer.get_locale()
	await _key(KEY_DOWN)
	if not entry.has_focus():
		failures.append("practice must follow Start")
		return
	await _key(KEY_ENTER)
	if not page.melee_tab.button_pressed or not page.enter.has_focus():
		failures.append("practice must open with melee ready to play")
	await _key(KEY_UP)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	if not page.weapons[1].button_pressed or not page.enter.has_focus():
		failures.append("keyboard must select the maul and return focus to Play")
	await _key(KEY_UP)
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	if not page.dragon_tab.button_pressed or not page.enter.has_focus():
		failures.append("keyboard must reach Twin Fists and return focus to Play")
	await _key(KEY_UP)
	if not page.dragon_tab.has_focus(): failures.append("Up must restore the active tab")
	await _key(KEY_ESCAPE)
	if page.visible or not entry.has_focus(): failures.append("Escape must restore practice focus")

	# Include a very short English canvas where two-line tips must still fit.
	for sample in [
		["en",Vector2i(320,568),true,0,"twin_fangs"],
		["en",Vector2i(732,320),true,1,"star_maul"],
		["zh_CN",Vector2i(390,844),true,2,"cloud_pike"],
		["zh_CN",Vector2i(900,600),false,0,"pairs"],
		["en",Vector2i(568,320),true,1,"dragon"],
		["zh_CN",Vector2i(390,844),true,0,"dragon"]
	]:
		var locale: String = sample[0]
		var viewport: Vector2i = sample[1]
		var touch: bool = sample[2]
		var index: int = sample[3]
		var expected: String = sample[4]
		TranslationServer.set_locale(locale)
		await _set_viewport(viewport)
		await _tap(entry,touch)
		var vp := root.get_visible_rect().size
		var fullscreen: Rect2 = main.fullscreen_toggle.button.get_global_rect()
		for control in [page.melee_tab,page.dragon_tab,page.pair_tab,page.note,page.back,page.enter]+page.weapons:
			_expect_inside(control,vp,"practice "+locale,failures)
			if not control.is_visible_in_tree() or control.get_global_rect().intersects(fullscreen):
				failures.append("practice control obscured in "+locale)
		_check_practice_cards(page.weapons,locale,failures)
		await _tap(page.weapons[index],touch)
		await _tap(page.dragon_tab,touch)
		if page.weapons[0].visible or not page.rhythm.is_visible_in_tree() or not page.rhythm.is_processing():
			failures.append("Twin Fists must replace the choices and start the rhythm strip")
		_check_practice_cards(page.dragon_cards,locale,failures)
		for control in page.dragon_cards + [page.rhythm]:
			_expect_inside(control,vp,"Twin Fists "+locale,failures)
			if not control.visible or control.get_global_rect().intersects(fullscreen):
				failures.append("Twin Fists obscured in "+locale)
		if not page.rhythm.get_global_rect().grow(1).encloses(page.rhythm.caption.get_global_rect()):
			failures.append("rhythm caption overflows in "+locale)
		await _tap(page.dragon_cards[2],touch)
		for card in page.dragon_cards:
			if not card.button_pressed: failures.append("Twin Fists must equip the full kit together")
		await _tap(page.pair_tab,touch)
		if not page.rows[0].visible or page.weapons[0].visible or page.dragon_cards[0].visible or page.rhythm.is_processing():
			failures.append("combo tab must replace weapon choices and stop the rhythm strip")
		var pairs := expected == "pairs"
		if expected == "dragon":
			await _tap(page.dragon_tab,touch)
		elif not pairs:
			await _tap(page.melee_tab,touch)
			if not page.weapons[index].button_pressed: failures.append("lost melee selection changing tabs")
		await _tap(page.enter,touch)
		if paused or main._test_mode != expected or main.game.forge.enabled:
			failures.append("practice failed to start "+expected)
		if page.rhythm.is_processing(): failures.append("hidden rhythm must stop during play")
		for id in ["left_fist","right_fist","dragon_amp"]:
			var rank := 1 if id == "dragon_amp" else 3
			if main.game.equipment_panel.get_level(id) != (rank if expected=="dragon" else 0):
				failures.append("unexpected "+id+" rank during "+expected)
		if pairs and main.game.equipment_panel._active_combo_borders.size() != 6:
			failures.append("combo practice needs all three pairs")
		for card in page.weapons:
			if (main.game.equipment_panel.get_level(card.id)>0) != (card.id == expected):
				failures.append("unexpected practice loadout for "+expected)
		await main._on_game_end_ui_main_menu_pressed()
	TranslationServer.set_locale(language)

func _check_practice_cards(cards: Array, locale: String, failures: Array[String]) -> void:
	for card in cards:
		if not card.sprite.texture: failures.append("missing practice art "+card.id)
		for label in [card.title,card.perk,card.risk]:
			if label.get_visible_line_count() != label.get_line_count() or not card.get_global_rect().grow(1).encloses(label.get_global_rect()):
				failures.append("practice copy clipped in "+locale+" "+card.id)

func _check_result(end_ui: Node, size: Vector2i, label: String, failures: Array[String]) -> void :
	await _set_viewport(size)
	var retry: Button = end_ui.get_node("CanvasLayer/Control/ResultCenter/BoxContainer/RetryButton")
	var title: Label = end_ui.get_node("CanvasLayer/Control/ResultCenter/BoxContainer/ResultTitle")
	var vp: = root.get_visible_rect().size
	_check_background(end_ui.get_node("CanvasLayer/Control/ColorRect/TextureRect"), "result " + label, failures)
	_expect_inside(retry, vp, "retry %s" % label, failures)
	_expect_inside(title, vp, "result title %s" % label, failures)
	if retry.custom_minimum_size.y < 48.0:
		failures.append("retry %s button is too short" % label)

func _check_settings(main: Node, failures: Array[String]) -> void :
	var host: Variant = main
	var store: Variant = root.get_node("SettingsStore")
	var player: Variant = host.game.get_node("Player")
	var health_before: float = player.player_health
	var max_before: float = player.max_player_health
	store.set_master_linear(0.4)
	store.set_control_scale(1.3)
	store.set_control_opacity(0.5)
	store.set_difficulty(store.DIFF_HARD)
	store.set_stick_norm(Vector2(0.22, 0.72))
	store.set_dash_norm(Vector2(0.78, 0.62))
	store.master_linear = 1.0
	store.load_from_disk()
	if absf(store.master_linear - 0.4) > 0.001:
		failures.append("master volume did not round-trip")
	if absf(store.control_scale - 1.3) > 0.001:
		failures.append("control scale did not round-trip")
	if absf(store.control_opacity - 0.5) > 0.001:
		failures.append("control opacity did not round-trip")
	if store.difficulty != store.DIFF_HARD:
		failures.append("difficulty did not round-trip")
	if player.player_health != health_before or player.max_player_health != max_before:
		failures.append("difficulty changed player health")
	store.apply_audio()
	var bus: = AudioServer.get_bus_index("Master")
	var db: = AudioServer.get_bus_volume_db(bus)
	if db > -6.0 or db < -10.0:
		failures.append("master bus db %s is outside the saved 40%% range" % db)
	await _set_viewport(Vector2i(390, 844))
	main._on_setting_button_pressed()
	await process_frame
	await process_frame
	var page: Variant = main.get_node("SettingsPage")
	if not page.visible:
		failures.append("settings page did not open")
	page._scroll.ensure_control_visible(page.difficulty_button)
	await process_frame
	await process_frame
	var picker: Variant = page.difficulty_button
	var choices: Variant = page.difficulty_list
	if choices.get_child_count() != 3:
		failures.append("difficulty choice count %s" % choices.get_child_count())
	var easy_label: Variant = choices.get_child(0).get_child(0)
	var hard_label: Variant = choices.get_child(2).get_child(0)
	if L10n.text(easy_label.text) != L10n.text("简单  Easy") or L10n.text(hard_label.text) != L10n.text("困难  Hard"):
		failures.append("difficulty labels mismatch")
	if picker.text != L10n.text("困难  Hard") + "  v":
		failures.append("picker did not sync to hard (%s)" % picker.text)
	var controls: Variant = host.mobile_controls
	if not controls.visible or not controls.layout_edit:
		failures.append("layout edit did not show the on-screen buttons")
	controls.apply_saved_layout()
	await process_frame
	var vp: = root.get_visible_rect().size
	var stick_center: Vector2 = controls.stick_base.global_position + controls.stick_base.size * 0.5
	var expected: = Vector2(0.22, 0.72) * vp
	if stick_center.distance_to(expected) > 6.0:
		failures.append("stick layout %s expected %s" % [stick_center, expected])
	var expected_stick: = 56.0 * 1.3 * 2.0
	if absf(controls.stick_base.size.x - expected_stick) > 1.0:
		failures.append("stick size %s" % controls.stick_base.size)
	if absf(controls.stick_base.modulate.a - 0.5) > 0.02:
		failures.append("stick opacity %s" % controls.stick_base.modulate.a)
	var panel: Control = page._panel
	var back: Control = page.back_button
	_expect_inside(panel, vp, "settings portrait panel", failures)
	_expect_inside(back, vp, "settings portrait back", failures)
	_expect_inside(picker, vp, "settings portrait difficulty", failures)
	page._toggle_difficulty_list()
	await process_frame
	_expect_inside(choices.get_child(2).get_child(0), vp, "settings portrait hard choice", failures)
	page._toggle_difficulty_list()
	await _set_viewport(Vector2i(900, 500))
	page._fit()
	controls.apply_saved_layout()
	await process_frame
	vp = root.get_visible_rect().size
	_expect_inside(page._panel, vp, "settings landscape panel", failures)
	_expect_inside(page.back_button, vp, "settings landscape back", failures)
	var press: = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = controls.dash_button.global_position + Vector2(8, 8)
	controls._input(press)
	var release: = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(120, 80)
	controls._input(release)
	store.load_from_disk()
	if not store.has_custom_dash():
		failures.append("dash drag did not save")
	if store.dash_norm.x > 0.5 or store.dash_norm.y > 0.5:
		failures.append("dash drag stayed in the old corner %s" % store.dash_norm)
	page.close_page()
	await process_frame
	if page.visible or controls.visible:
		failures.append("settings close left the page or buttons up")

func _reset_settings() -> void :
	var store: Variant = root.get_node_or_null("SettingsStore")
	if store == null:
		return
	store.master_linear = 1.0
	store.control_scale = 1.0
	store.control_opacity = 0.85
	store.difficulty = store.DIFF_MEDIUM
	store.stick_norm = Vector2(-1, -1)
	store.dash_norm = Vector2(-1, -1)
	store.save_to_disk()
	store.apply_audio()

func _check_background(rect: TextureRect, label: String, failures: Array[String]) -> void :
	if rect.size.y < 1.0:
		failures.append("background %s has no size" % label)
		return
	var skin := preload("res://script/painted_ui.gd")
	var expected := skin.TIDE_GROUND if label.begins_with("result") else skin.MOSS_GROUND
	if rect.texture != expected or rect.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_COVERED:
		failures.append("painted background must fill the viewport without stretching: " + label)

func _expect_inside(control: Control, vp: Vector2, label: String, failures: Array[String]) -> void :
	var rect: = control.get_global_rect()
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		failures.append("%s has no size %s" % [label, rect])
		return
	if rect.position.x < -2.0 or rect.position.y < -2.0:
		failures.append("%s starts offscreen %s" % [label, rect])
	if rect.end.x > vp.x + 4.0 or rect.end.y > vp.y + 4.0:
		failures.append("%s overflows viewport %s vp=%s" % [label, rect, vp])

func _check_debug_page(main: Node, size: Vector2i, label: String, failures: Array[String]) -> void :
	await _set_viewport(size)
	var original_game: Node = main.game
	main.get_node("mainUI/Control/MenuCenter/VBoxContainer/DebugButton").pressed.emit()
	await process_frame
	if main.menu_page.visible or not main.debug_page.visible or not paused:
		failures.append("Debug page does not replace paused home menu")
	var vp: = root.get_visible_rect().size
	var controls: Array[Control] = [main.debug_page.title, main.debug_page.hint, main.debug_page.back_button, main.debug_page.report_button, main.debug_page.prev_button, main.debug_page.next_button, main.debug_page.page_label]
	controls.append_array(main.debug_page.entries)
	for control in controls:
		main.debug_page.ensure_control_visible(control)
		await process_frame
		_expect_inside(control, vp, "Debug %s %s" % [control.name, label], failures)
	main.get_node("mainUI/Control/DebugCenter/VBoxContainer/BackButton").pressed.emit()
	if not main.menu_page.visible or main.debug_page.visible or main.game != original_game:
		failures.append("Debug back does not restore the original home page")
