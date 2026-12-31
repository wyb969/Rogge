extends CanvasLayer
## Explicit web practice only. Each tab loads a fresh game so cooldowns, enemies,
## and collected loot never carry across tests or into the title screen.
signal selected(mode: StringName)
const MODES := [&"storm_demo", &"well_demo", &"fuel_demo", &"star_chain", &"rune_demo", &"relic_demo"]
const TITLES := ["雷暴", "黑洞", "油罐", "星轨", "符文", "圣水"]
const SKIN := preload("res://script/summit_menu.gd")
const HUD := preload("res://script/boss_hud_layout.gd")
var _buttons: Array[Button] = []

func setup(game: Node, mode: StringName) -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("diagnostic_ui")
	for i in MODES.size():
		var button := Button.new()
		var chosen: bool = mode == MODES[i]
		button.name = MODES[i]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.add_theme_stylebox_override("normal", SKIN.frame(Color("#ffd479") if chosen else Color("#0c1b30ed"),
			Color("#fff4c0") if chosen else Color("#448497")))
		button.add_theme_stylebox_override("hover", SKIN.frame(Color("#ffedb0") if chosen else Color("#244b66"), Color("#95e1f5")))
		button.add_theme_stylebox_override("pressed", SKIN.frame(Color("#345074"), Color.WHITE, false))
		for key in ["font_color", "font_hover_color"]:
			button.add_theme_color_override(key, Color("#372436") if chosen else Color("#ecfbfa"))
		button.pressed.connect(_switch.bind(MODES[i]))
		_buttons.append(button)
		add_child(button)
	get_viewport().size_changed.connect(_fit)
	get_node("/root/SettingsStore").language_changed.connect(_fit.unbind(1))
	_fit()
	if mode == &"star_chain": return
	game.weather.stop()
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.hand_weapon.start_unequipped()
	game.circle_weapon.start_unequipped()
	game.equipment_panel.reset_equipment(false)
	game.player.apply_rest_max_hp(600)
	game.player.full_heal()
	game.player.last_move_direction = Vector2.RIGHT
	game.level_manager.level_need_coin_number = 320
	var cards := {}
	match mode:
		&"storm_demo", &"well_demo":
			cards = {"black_hole": 5}
			if mode == &"storm_demo": cards["lightning_ring"] = 1
		&"fuel_demo":
			cards = {"echo_ember": 3, "molotov_up": 3, "banana_fan": 3}
		&"rune_demo":
			cards = {"rune_bolt": 3, "pulse_aura": 3, "poison_trail": 3, "wind_emblem": 1}
		&"relic_demo":
			cards = {"silver_knife": 2, "cross_blade": 2, "holy_water": 3}
	for id in cards:
		for rank in cards[id]: game._on_upgrade_selected(id)
	if mode == &"storm_demo": game.lightning_ring.strike_left = 1.15
	if mode == &"fuel_demo":
		game.molotov_controller.throw_timer = 1.55
		game.banana_fan._cooldown = 3.35
	# Use the longer axis for portrait play. Keep a clear corridor to the
	# first target, with flanking targets inside the gravity field.
	var vp := get_viewport().get_visible_rect().size
	var offsets := [Vector2(112,0),Vector2(147,-55),Vector2(157,50),
		Vector2(188,14),Vector2(118,74),Vector2(114,-84)]
	if vp.x < vp.y:
		for i in offsets.size(): offsets[i] = offsets[i].rotated(PI/2)
		game.player.last_move_direction = Vector2.DOWN
	game._spawn_control_targets(offsets, 540.0, 0.09)

func _switch(mode: StringName) -> void:
	if not get_tree().paused: selected.emit(mode)

func owns_pointer(point: Vector2) -> bool:
	for button in _buttons:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point): return true
	return false

func _fit() -> void:
	var ui := HUD.display_scale(self)
	var width := get_viewport().get_visible_rect().size.x / ui
	var step := minf(72.0, (width-12) / MODES.size())
	var x := (width - step * MODES.size()) * 0.5
	var y := 128.0 if width < 600 else 54.0
	if width >= 600:
		x = maxf(296.0, x)
		step = minf(step,(width-x-6)/MODES.size())
	for i in MODES.size():
		var button := _buttons[i]
		button.text = L10n.text(TITLES[i])
		UiFonts.apply_to_button(button, roundi(ui * (12 if step < 55 else 14)), true)
		button.size = Vector2(step-4,28 if width < 600 else 34) * ui
		button.position = Vector2(x + i*step, y) * ui
