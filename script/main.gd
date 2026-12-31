extends Node2D

@onready var main_ui: CanvasLayer = $mainUI
@onready var game_end_ui: Node2D = $GameEndUI
@onready var menu_page: Control = $mainUI / Control / MenuCenter
@onready var debug_page: Control = $mainUI / Control / DebugCenter
@onready var game_root: Node = $GameRoot
@onready var build_version_label: Label = $mainUI / Control / BuildVersionLabel

const GAME_SCENE: = preload("res://scenes/game.tscn")
const MOBILE_CONTROLS_SCENE: = preload("res://scenes/mobile_controls.tscn")
const FULLSCREEN_TOGGLE_SCENE: = preload("res://scenes/fullscreen_toggle.tscn")
const SETTINGS_PAGE_SCENE: = preload("res://scenes/settings_page.tscn")

const HEROES := preload("res://script/hero_roster.gd")
var hero_picker := preload("res://script/hero_picker.gd").new()
var starter_lottery := preload("res://script/starter_lottery.gd").new()
var hero_index := 0
var lantern := preload("res://script/lantern_trial.gd").new()
var practice := preload("res://script/pair_practice.gd").new()
var game: Node = null
var mobile_controls: CanvasLayer = null
var fullscreen_toggle: CanvasLayer = null
var settings_page: CanvasLayer = null
var guardian_practice: Control
var _practice_counters := preload("res://script/guardian_counters.gd").new()
var reversal_practice: Control
const EFFECTS_LAB := preload("res://script/effects_lab.gd")
var _effects_trial := false
var _test_mode: StringName = &""
var _rolled_start := false
var _starting_run: bool = false
var _fresh_game := false
var _returning_home := false
var _fitting_render_budget: = false
var session_menu: CanvasLayer

func _ready() -> void :
	get_viewport().size_changed.connect(_configure_render_budget)
	_configure_render_budget()
	_ensure_keyboard_actions()
	main_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	game_end_ui.process_mode = Node.PROCESS_MODE_ALWAYS

	UiFonts.ui()
	UiFonts.ui_bold()
	build_version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version", "dev"))
	build_version_label.tooltip_text = L10n.text("打包时间 · 北京时间 UTC+8")
	get_viewport().size_changed.connect(_layout_build_version)
	_layout_build_version()
	AudioManager.game_track_changed.connect(_on_game_track_changed)
	_ensure_mobile_controls()
	_ensure_fullscreen_toggle()
	session_menu = preload("res://script/session_menu.gd").new()
	session_menu.name = "SessionMenu"
	add_child(session_menu)
	fullscreen_toggle.menu_requested.connect(session_menu.open_menu)
	var codex_button := Button.new()
	codex_button.name = "CodexButton"
	codex_button.text = "游戏词典"
	UiFonts.apply_to_button(codex_button,20)
	codex_button.pressed.connect(func():session_menu.open_codex("","home"))
	var menu_box := $mainUI/Control/MenuCenter/VBoxContainer
	menu_box.add_child(codex_button)
	menu_box.move_child(codex_button,4)
	menu_page.configure()
	menu_page.shuo_button.pressed.connect(_start_pursuit)
	menu_page.demon_button.pressed.connect(_launch_run.bind(&"balance_demon"))
	menu_page.lantern_button.pressed.connect(_open_lantern)
	$mainUI/Control.add_child(practice)
	menu_page.practice.connect(func():
		menu_page.hide()
		build_version_label.hide()
		practice.open(true))
	practice.melee.connect(func(id: String): _launch_run(StringName(id)))
	practice.play.connect(func(): _launch_run(&"pairs"))
	practice.cancelled.connect(func():
		menu_page.show()
		build_version_label.show()
		menu_page.practice_button.grab_focus())

	hero_picker.hide()
	$mainUI/Control.add_child(hero_picker)
	add_child(starter_lottery)
	starter_lottery.loadout_claimed.connect(_on_starting_loadout_claimed)
	hero_picker.chosen.connect(_hero_chosen)
	hero_picker.cancelled.connect(func():
		hero_picker.hide()
		menu_page.show()
		build_version_label.show()
		$mainUI/Control/MenuCenter/VBoxContainer/StartButton.grab_focus())
	game_end_ui.hide_result()

	await load_new_game()
	show_main_menu()
	if DisplayServer.get_name() != "headless":
		var warm := preload("res://script/combat_prewarm.gd").new()
		warm.prepare(game)
		main_ui.add_child(warm)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		RenderingServer.frame_post_draw.connect(_notify_web_ready, CONNECT_ONE_SHOT)

	# Explicit playtest links use existing presets once. Home still returns to
	# the full title screen and does not carry equipment into a new run.
	for arg in OS.get_cmdline_user_args():
		match arg:
			"--practice-effects":
				_effects_trial = true
				await _launch_run(&"storm_demo")
			"--practice-dragon":
				# Give the browser a real tap to unlock audio before the opening song.
				menu_page.hide()
				build_version_label.hide()
				practice.open_dragon()
			"--practice-left": await _launch_run(&"left_fist")
			"--practice-right": await _launch_run(&"right_fist")
			"--practice-blades": await _launch_run(&"twin_fangs")
			"--practice-maul": await _launch_run(&"star_maul")
			"--practice-pike": await _launch_run(&"cloud_pike")
			"--practice-monsters": await _launch_run(&"tactical_enemies")
			"--practice-atlas": await _launch_run(&"atlas")
			"--practice-knight": await _launch_run(&"knight")
			"--practice-shuo": await _launch_run(&"trial_shuo")
			"--practice-shuo-27": await _launch_run(&"balance_random")
			# A real high-speed roll for the chase test. Reroll still picks a new kit.
			"--practice-shuo-fast": await _start_pursuit()
			"--practice-lantern": _open_lantern()
			"--practice-shuo-drone": await _launch_run(&"balance_drone")
			"--practice-shuo-mid": await _launch_run(&"balance_mid")
			"--practice-shuo-gun": await _launch_run(&"balance_gun")
			"--practice-shuo-mixed": await _launch_run(&"balance_mixed")
			"--practice-shuo-sword": await _launch_run(&"balance_sword")
			"--practice-shuo-bolt": await _launch_run(&"trial_shuo_bolt")
			"--practice-demon": await _launch_run(&"balance_demon")
			"--practice-wooden": await _launch_run(&"trial_wooden")
			"--practice-rush-a": await _launch_run(&"rush_a")
			"--practice-rush-b": await _launch_run(&"rush_b")
			"--practice-rush-c": await _launch_run(&"rush_c")
			"--practice-rush-d": await _launch_run(&"rush_d")
			"--practice-crimson": await _launch_run(&"crimson")
			"--practice-slash-max": await _launch_run(&"slash_max")
			"--practice-slash": await _launch_run(&"slash")
			"--practice-ghost-dash": await _launch_run(&"ghost_dash")
			"--practice-ice-wave": await _launch_run(&"ice_wave")
			"--practice-blood-vortex": await _launch_run(&"blood_vortex")
			"--practice-mines": await _launch_run(&"minefield")
			"--practice-spikes": await _launch_run(&"ice_scene")
			"--practice-wildfire": await _launch_run(&"wildfire")
			"--practice-five-whips": await _launch_run(&"five_whips")
			"--practice-grid": await _launch_run(&"electric_grid")
			"--practice-jade": await _launch_run(&"jade")
			"--practice-guardians": _open_guardians()
			"--practice-reversal": _open_reversal()
			"--practice-fate": _open_fate()
			"--practice-tide": await _launch_run(&"beast_3")
			_: continue
		break

func _open_fate() -> void:
	# Enter the same random pool as the campaign. On retries _open_reversal
	# preserves the selected practice rule and stage instead.
	_open_reversal()
	reversal_practice.practice_rule = -1
	reversal_practice._refresh_rules()
	reversal_practice.cards[0].grab_focus()

func _open_reversal(selected := 0) -> void:
	debug_page.hide()
	if reversal_practice == null:
		reversal_practice = preload("res://script/guardian_practice.gd").new()
		reversal_practice.reverse_mode = true
		$mainUI/Control.add_child(reversal_practice)
		reversal_practice.chosen.connect(_launch_run)
		reversal_practice.back.connect(show_main_menu)
	menu_page.hide()
	build_version_label.hide()
	reversal_practice.open(selected)

func _open_guardians(selected := 0, fresh := true) -> void:
	debug_page.hide()
	if fresh: _practice_counters = preload("res://script/guardian_counters.gd").new()
	if guardian_practice == null:
		guardian_practice = preload("res://script/guardian_practice.gd").new()
		$mainUI/Control.add_child(guardian_practice)
		guardian_practice.chosen.connect(_launch_run)
		guardian_practice.back.connect(show_main_menu)
	menu_page.hide()
	build_version_label.hide()
	if fresh: guardian_practice.selected_kit = 0
	guardian_practice.set_counters(_practice_counters.kinds, _practice_counters.immunity)
	guardian_practice.open(selected)

func _start_pursuit() -> void:
	await _launch_run(&"balance_random", {}, 1799)

func _open_lantern(after_demon := false) -> void:
	if not lantern.open(after_demon): return
	var owner_game: Node = game
	AudioManager.stop_bgm()
	var cleared: bool = await lantern.closed
	if after_demon:
		if not is_instance_valid(owner_game) or owner_game != game: return
		AudioManager.play_game_bgm(game.spawner.stage)
		game.trials.return_from_lantern(cleared)
	else:
		AudioManager.play_menu_bgm()
		menu_page.lantern_button.grab_focus()

# The Web shell covers engine startup until the first menu frame has actually drawn.
func _notify_web_ready() -> void:
	var bridge := Engine.get_singleton("JavaScriptBridge")
	var boot = bridge.call("get_interface", "RoggeBoot")
	if boot != null:
		boot.firstFrame()

func _exit_tree() -> void:
	lantern.dispose()
	if self == get_tree().current_scene:
		Input.set_custom_mouse_cursor(null)

func _configure_render_budget() -> void :
	if _fitting_render_budget: return
	_fitting_render_budget = true
	var window: = get_tree().root
	var pixels: = window.size
	var base: = window.content_scale_size
	if base.x > 0 and base.y > 0:


		var upscale: = minf(float(pixels.x) / base.x, float(pixels.y) / base.y)
		var desired: = Window.CONTENT_SCALE_MODE_VIEWPORT if upscale > 1.001 else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		if window.content_scale_mode != desired: window.content_scale_mode = desired
	_fitting_render_budget = false


func _ensure_keyboard_actions() -> void :
	_bind_key("up", KEY_W)
	_bind_key("up", KEY_UP)
	_bind_key("down", KEY_S)
	_bind_key("down", KEY_DOWN)
	_bind_key("left", KEY_A)
	_bind_key("left", KEY_LEFT)
	_bind_key("right", KEY_D)
	_bind_key("right", KEY_RIGHT)
	_bind_key("roll", KEY_SHIFT)
	_bind_key("beast_skill", KEY_E)
	_bind_key("beast_cycle", KEY_Q)

func _bind_key(action: StringName, keycode: Key) -> void :
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return
	var key: = InputEventKey.new()
	key.physical_keycode = keycode
	InputMap.action_add_event(action, key)

func _ensure_mobile_controls() -> void :
	if mobile_controls != null and is_instance_valid(mobile_controls):
		return
	mobile_controls = MOBILE_CONTROLS_SCENE.instantiate()
	add_child(mobile_controls)
	mobile_controls.hide_controls()


func _ensure_fullscreen_toggle() -> void:
	fullscreen_toggle = get_node_or_null("FullscreenToggle")
	if fullscreen_toggle == null:
		fullscreen_toggle = FULLSCREEN_TOGGLE_SCENE.instantiate()
		fullscreen_toggle.name = "FullscreenToggle"
		add_child(fullscreen_toggle)
	if not fullscreen_toggle.home_requested.is_connected(_on_game_end_ui_main_menu_pressed):
		fullscreen_toggle.home_requested.connect(_on_game_end_ui_main_menu_pressed)
	fullscreen_toggle.set_home_available(false)


func show_main_menu() -> void :
	if guardian_practice != null: guardian_practice.hide()
	if reversal_practice != null: reversal_practice.hide()
	practice.hide()
	starter_lottery.hide()
	if session_menu: session_menu.dismiss()
	fullscreen_toggle.set_home_available(false)
	_effects_trial = false
	_test_mode = &""
	hero_picker.hide()
	debug_page.hide()
	menu_page.show()
	menu_page.get_node("VBoxContainer/StartButton").grab_focus()
	build_version_label.show()
	Engine.time_scale = 1.0
	main_ui.show()
	game_end_ui.hide_result()
	AudioManager.play_menu_bgm()
	if mobile_controls:
		mobile_controls.hide_controls()
	if game and is_instance_valid(game):
		game.prepare_game()

	get_tree().paused = true

func _layout_build_version() -> void :
	var vp: = get_viewport().get_visible_rect().size
	var ui := preload("res://script/boss_hud_layout.gd").display_scale(self)
	var scale_ui := clampf(ui,0.85,minf(vp.x/285.0,vp.y/300.0))
	var tag := StyleBoxFlat.new()
	tag.bg_color = Color("06162bd9")
	tag.set_corner_radius_all(roundi(3*scale_ui))
	tag.set_content_margin_all(roundi(4*scale_ui))
	tag.content_margin_left = roundi(8*scale_ui)
	tag.content_margin_right = tag.content_margin_left
	build_version_label.add_theme_stylebox_override("normal",tag)
	build_version_label.add_theme_color_override("font_color",Color("d2ecff"))
	build_version_label.add_theme_color_override("font_outline_color",Color("06162b"))
	build_version_label.add_theme_constant_override("outline_size",1)
	build_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.apply_to_label(build_version_label,roundi(14*scale_ui))
	build_version_label.reset_size()
	var margin := clampf(roundf(9*scale_ui),3.0,maxf(3.0,vp.y*0.1-build_version_label.size.y))
	build_version_label.position = Vector2(roundf(12*scale_ui),floorf(vp.y-margin-build_version_label.size.y))


func start_game(rolled_start := false) -> void :
	_fresh_game = false
	fullscreen_toggle.set_home_available(true)
	_dismiss_settings()
	Engine.time_scale = 1.0

	if AudioManager.has_method("unlock_web_audio"):
		AudioManager.unlock_web_audio()
	AudioManager.play_game_bgm(1, true)
	main_ui.hide()
	game_end_ui.hide_result()

	get_tree().paused = false

	if game and is_instance_valid(game):
		game.start_game(rolled_start)
	if mobile_controls:
		mobile_controls.show_controls()


func _on_start_button_pressed() -> void :
	menu_page.hide()
	build_version_label.hide()
	hero_picker.open(hero_index)

func _hero_chosen(index: int) -> void:
	if _starting_run or not hero_picker.visible: return
	hero_index = index
	hero_picker.hide()
	starter_lottery.open_for(HEROES.START_CARDS[hero_index])


func _on_crimson_practice() -> void:
	debug_page.hide()
	starter_lottery.open_preset(HEROES.START_CARDS[hero_index], "crimson")

func _on_theme_practice(roll: int) -> void:
	debug_page.hide()
	starter_lottery.open_preset(HEROES.START_CARDS[hero_index], "dragon" if roll == 10 else "pocket")

func _on_dimension_practice() -> void:
	debug_page.hide()
	starter_lottery.open_preset(HEROES.START_CARDS[hero_index], "dimension")

func _on_starting_loadout_claimed(rolled: Dictionary) -> void:
	await _launch_run(&"", rolled)


func _on_setting_button_pressed() -> void :
	_ensure_settings_page()
	_ensure_mobile_controls()
	settings_page.layer = 70
	settings_page.hint_label.text=L10n.text("拖动摇杆和冲刺键   Drag stick and DASH")
	settings_page.open_page()
	if mobile_controls:
		mobile_controls.begin_layout_edit()


func _ensure_settings_page() -> void :
	if settings_page != null and is_instance_valid(settings_page):
		return
	settings_page = SETTINGS_PAGE_SCENE.instantiate()
	settings_page.name = "SettingsPage"
	add_child(settings_page)
	settings_page.closed.connect(_on_settings_closed)


func _on_settings_closed() -> void :
	if mobile_controls and is_instance_valid(mobile_controls):
		mobile_controls.end_layout_edit()


func _dismiss_settings() -> void :
	if settings_page and is_instance_valid(settings_page):
		settings_page.visible = false
	if mobile_controls and is_instance_valid(mobile_controls) and mobile_controls.layout_edit:
		mobile_controls.end_layout_edit()


func on_game_over(stat: Dictionary) -> void :
	if _returning_home: return
	if session_menu: session_menu.dismiss()
	fullscreen_toggle.set_home_available(false)
	Engine.time_scale = 1.0

	if game and is_instance_valid(game):
		game.end_game()
	if mobile_controls:
		mobile_controls.hide_controls()

	get_tree().paused = true

	if stat.get("victory", false):
		AudioManager.play_victory()
	else:
		AudioManager.play_game_over()

	game_end_ui.show_result(stat)


func _on_game_end_ui_retry_pressed() -> void :
	if _rolled_start:
		game_end_ui.hide_result()
		starter_lottery.open_for(HEROES.START_CARDS[hero_index])
	else:
		await _launch_run(_test_mode)


func _on_game_end_ui_main_menu_pressed() -> void :
	if _returning_home: return
	_returning_home = true
	if get_tree().has_meta("player_death_slowmo"):
		get_tree().remove_meta("player_death_slowmo")
	fullscreen_toggle.set_home_available(false)
	_dismiss_settings()
	Engine.time_scale = 1.0
	get_tree().paused = true
	game_end_ui.hide_result()

	var returning_to: int = game.GUARDIAN_BUILDS.find(_test_mode)
	var reversed_stage: int = game.REVERSAL_BUILDS.find(_test_mode)
	await load_new_game()

	show_main_menu()
	if returning_to >= 0: _open_guardians(returning_to, false)
	if reversed_stage >= 0: _open_reversal(reversed_stage)
	_returning_home = false


func load_new_game() -> void :
	_fresh_game = false
	if session_menu: session_menu.dismiss()
	if is_instance_valid(game):
		game.end_game()
	for child in game_root.get_children():
		child.queue_free()

	await get_tree().process_frame

	game = GAME_SCENE.instantiate()
	game.name = "game"
	game.add_to_group("game")
	game_root.add_child(game)
	if preload("res://script/lantern_trial.gd").supported():
		game.trials.lantern_requested.connect(_open_lantern.bind(true))
	mobile_controls.bind_player(game.player)

	if game.has_signal("game_over"):
		game.game_over.connect(on_game_over)
	_fresh_game = true

func _on_debug_button_pressed() -> void :
	menu_page.hide()
	build_version_label.hide()
	debug_page.open_page()

func _on_debug_back_pressed() -> void :
	AudioManager.play_menu_bgm()
	debug_page.hide()
	menu_page.show()
	build_version_label.show()
	$mainUI / Control / MenuCenter / VBoxContainer / DebugButton.grab_focus()

func _on_debug_music_pressed() -> void :
	AudioManager.unlock_web_audio()
	AudioManager.preview_game_bgm_next()

func _on_debug_report_pressed() -> void :
	debug_page.show_status(RunDiagnostics.export_report())

func _on_game_track_changed(title: String) -> void :
	var button: Button = debug_page.get_node_or_null("VBoxContainer/DebugMusicButton")
	if button == null or not debug_page.visible or not AudioManager.adventure_music.preview_mode:
		return
	var index: int = AudioManager.adventure_music.track_index + 1
	button.text = L10n.text("试听：%s（%d/8）· 下一首") % [L10n.text(title), index]

func _on_debug_five_whips_pressed() -> void:
	await _launch_run(&"five_whips")

func _on_debug_atlas_pressed() -> void:
	await _launch_run(&"atlas")

func _on_debug_knight_pressed() -> void :
	await _launch_run(&"knight")

func _on_debug_necklace_pressed() -> void :
	await _launch_run(&"necklace")

func _on_debug_treasure_pressed() -> void :
	await _launch_run(&"treasure")

func _launch_run(mode: StringName, opening: Dictionary = {}, duel_seed: int = -1) -> void :
	if _starting_run or _returning_home:
		return
	_starting_run = true
	_test_mode = mode
	_rolled_start = not opening.is_empty()
	AudioManager.unlock_web_audio()
	if not _fresh_game or not is_instance_valid(game):
		await load_new_game()
	game.diagnostic_mode = str(mode) if mode != &"" else "normal"
	game.player.set_hero(hero_index if mode == &"" else 0)
	start_game(_rolled_start or mode == &"forge" or mode in game.BALANCE_BUILDS or mode in game.GUARDIAN_BUILDS or mode in game.REVERSAL_BUILDS)
	if mode == &"":
		game._on_upgrade_selected(HEROES.START_CARDS[hero_index],0)
		for id in opening.get("cards", []):
			game._on_upgrade_selected(id)
		if opening.get("backup", "") != "":
			game._on_upgrade_selected(opening.backup)
	match mode:
		&"crimson", &"slash_max", &"slash":
			game.prepare_crimson_debug(mode)
		&"jade":
			game._on_upgrade_selected("shield_up")
			game.player.gain_jade_shield(game.player.max_player_health * 1.12)
		&"dragon", &"left_fist", &"right_fist":
			game.prepare_fist_practice(str(mode))
		&"twin_fangs", &"star_maul", &"cloud_pike":
			game.prepare_melee_practice(str(mode))
		&"pairs":
			for pair: Dictionary in preload("res://script/equipment_combos.gd").PAIRS.values():
				for id in pair.members: game._on_upgrade_selected(id)
		&"forge":
			game.spawner.stop_run()
			var practice_levels := {"axe_up":3,"gun_up":1,"drone_up":1,"bomb":1,"speed_up":2,"regen_up":1,"pickup_up":1,"ice_wave":6,"critical_glasses":8}
			for id: String in practice_levels:
				for i in int(practice_levels[id]): game._on_upgrade_selected(id)
			game.forge.materials = game.forge.furnace_cost()
			game.forge.earn(180)
			game.forge.seal_stage()
			game._forge_due = true
			game._open_forge()
		&"ghost_dash":
			game.prepare_ghost_dash_debug()
		&"blood_vortex":
			game.prepare_blood_vortex_debug()
		&"draw_slash":
			game.prepare_draw_slash_debug()
		&"ice_wave":
			game.prepare_ice_wave_debug()
		&"wildfire":
			game.prepare_wildfire_debug()
		&"five_whips":
			game.prepare_five_whips_debug()
		&"light_thorn":
			game.prepare_light_thorn_debug()
		&"arcane_weapons":
			game.prepare_arcane_debug()
		&"relic_weapons":
			game.prepare_relic_debug()
		&"hitstop":
			game.prepare_hitstop_debug()
		&"motion_vfx":
			game.prepare_motion_vfx_debug()
		&"tactical_enemies":
			game.prepare_tactical_enemy_debug()
		&"juice":
			game.prepare_feedback_debug()
		&"lighting":
			game.prepare_lighting_debug()
		&"rush_a", &"rush_b", &"rush_c", &"rush_d":
			game.prepare_rush_comparison(mode)
		&"boss1":
			game.prepare_first_boss_debug()
		&"blessings":
			game.prepare_blessing_debug()
		&"atlas":
			game.prepare_summon_debug()
		&"knight":
			game.prepare_knight_debug_fight()
		&"necklace":
			game.prepare_necklace_debug_run()
		&"treasure":
			game.prepare_treasure_debug_run()
		&"lightning":
			game.prepare_lightning_debug_run()
		&"star_chain":
			game.prepare_star_chain_debug()
		&"minefield":
			game.prepare_weather_debug()
			game.weather.set_preview(1,0)
			game.weather.set_hazard(0)
			game.variety.notify(L10n.text("九宫格地雷：红灯闪烁表示危险\n踩中后爆炸击退，触发3秒后恢复\n玩家24 / 怪物72起；冲刺可避伤害"))
		&"electric_grid":
			game.prepare_weather_debug()
			game.weather.set_hazard(1)
			game.variety.notify(L10n.text("电网：每0.5秒放电，探索刷新4处圆形 / 方形区域\n麻痹1秒；恢复后0.5秒电网保护\n引怪入网，近距离传导每次脉冲只命中一次"))
		&"wind_scene":
			game.prepare_surface_debug(4)
		&"ice_scene":
			game.prepare_surface_debug(5)
			game.weather.set_hazard(2)
		&"winter":
			game.prepare_weather_debug()
			game.weather.set_preview(3, 0)
		&"weather":
			game.prepare_weather_debug()
		&"variety":
			game.prepare_variety_debug()
		&"meteor":
			game.prepare_meteor_debug()
		&"poison", &"poison5":
			game.prepare_poison_debug(5 if mode == &"poison5" else 1)
		&"fan", &"fan5", &"black_hole", &"black_hole5", &"control_cards":
			game.prepare_control_debug(mode)
		&"fan_status":
			game.prepare_fan_status_debug()
		&"bomb", &"bomb5", &"arsenal":
			game.prepare_bomb_debug(mode)
		&"growth", &"equipment_combos":
			game.prepare_growth_debug(mode == &"equipment_combos")
		&"critical", &"critical5":
			game.prepare_critical_debug(5 if mode == &"critical5" else 1)
		&"stability":
			var test: Node = load("res://script/stability_test.gd").new()
			test.name = "StabilityTest"
			game.add_child(test)
			test.start()
	if mode in game.BALANCE_BUILDS:
		game.prepare_balance_duel(mode,duel_seed)
	if str(mode).begins_with("trial_"):
		game.prepare_trial_debug("shuo" if mode==&"trial_shuo_bolt" else str(mode).trim_prefix("trial_"))
	if mode in game.REVERSAL_BUILDS:
		var rule: int = reversal_practice.practice_rule if reversal_practice != null else game.reversal.RULE.SWAP
		game.prepare_reversal_sparring(1 + game.REVERSAL_BUILDS.find(mode), rule)
	if mode in game.GUARDIAN_BUILDS:
		game.counters = _practice_counters
		var kit: int = guardian_practice.selected_kit if guardian_practice != null else 0
		game.prepare_guardian_sparring(3 + game.GUARDIAN_BUILDS.find(mode), kit)
	if str(mode).begins_with("beast_"):
		game.prepare_beast_debug(int(str(mode).trim_prefix("beast_")))
	if _effects_trial and mode in EFFECTS_LAB.MODES:
		var lab := EFFECTS_LAB.new()
		lab.name = "EffectsLab"
		game.add_child(lab)
		lab.selected.connect(_launch_run, CONNECT_DEFERRED)
		lab.setup(game, mode)
	_starting_run = false
