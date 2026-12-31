extends Node

const HUD_LAYOUT := preload("res://script/boss_hud_layout.gd")

signal completed(kind: String, passed: bool, settle: bool)
const ENEMY: = preload("res://scenes/trial_enemy.tscn")
const HORDE := preload("res://script/wooden_trial.gd")
const TITLES := {"power": "力量试炼", "speed": "速度试炼", "wooden": "木头人挑战", "shuo": "月桥决斗", "demon": "心魔"}
enum TrialFlow{IDLE, INTRO, ACTIVE, RESULT, DONE, FALLING}
const RULES: = {
	"demon": "心魔会随机夺走一半装备，按原等级使用，效果不变。\n冲刺穿过心魔，或冲刺躲开它本体的红区招式，都能自动反击。\n每招只能反击一次。心魔半血后会加速。\n战斗结束后归还全部装备，每次再战都会重新抽取。",
	"shuo": "击败鸣雷将 · 朔。保留本局装备和神兽技能。\n朔的生命随装备提升，连击时防御增强。朔的攻击随你的生命上限和减伤提升。\n距离过远时朔会加速追击。等红区锁定再绕背。\n不死斩会再斩一次，别急着回到刀路上。\n雷箭落地后会引雷，留在圈内会麻痹 1 秒。\n破防值满 24 点，朔虚弱 2 秒。持续伤害不计。\n拔刀斩加 3 点，激光每束加 1 点。鬼印伤害翻倍。\n远射伤害较低，虚弱条亮度降低后远射加成结束。",
	"wooden": "目标：原地抵挡 60 秒怪潮，活下来即通过。\n移动和冲刺锁定，自动攻击与装备效果保留。\n可点击左侧神兽技能治疗、清场或防御。\n每 20 秒增强一波，击杀仍会掉落补给。\n开始与重试都会补满生命，说明页不计时。",
	"power": "目标：60 秒内击败重甲机械章鱼。\n它移动较慢、血量很高，会用激光锁定你。\n听到锁定音，留意红色瞄准线和准星。\n最后一段预警方向固定：横移或冲刺躲激光。\n说明页不计时，准备好后点击开始。\n卡片和已获得的神兽技能均可使用。", 
	"speed": "目标：击败近身瞬移的巫刃术士。\n它瞬移到你身边后，0.5 秒内发起扇形斩击。\n红色预警期间按 Shift / DASH 冲刺避开。\n成功冲刺躲斩后，才有 1.5 秒反击窗口。\n屏障关闭时攻击无效，耐心等下一轮。\n本关不限总时间，卡片与神兽技能均可使用。"
}
var flow: = TrialFlow.IDLE
var kind: = "power"
var elapsed: = 0.0
var results: Dictionary = {}
var enemy: Node2D
var game: Node
var player: Node
var _token: = 0
var _passed: = false
var _result_reason := ""
var _modal: CanvasLayer
var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _icon: TextureRect
var _body: Label
var _body_scroll: ScrollContainer
var _actions: VBoxContainer
var _hud: CanvasLayer
var _clock: Label
var start_button: Button
var retry_button: Button
var continue_button: Button
var settle_button: Button
var lantern_button: Button
var _lantern_cleared := false
signal lantern_requested
var horde: Node2D
var _duel_scene: PackedScene
var demon_loadout := preload("res://script/inner_demon_loadout.gd").new()
var demon_prologue: CanvasLayer
var _pilot: RefCounted
var _duel_breaks := 0
var _duel_percent := 0
var _watch_button: Button
var _reroll_button: Button

func _ready() -> void :
	set_physics_process(false)
	process_physics_priority = -10
	game = get_parent()
	player = game.get_node("Player")
	_build_ui()
	horde = HORDE.new()
	horde.name = "WoodenHorde"
	add_child(horde)
	get_viewport().size_changed.connect(_fit)

func active_fight() -> bool:
	return flow == TrialFlow.ACTIVE

func blocks_rewards() -> bool:
	return flow in [TrialFlow.INTRO, TrialFlow.ACTIVE, TrialFlow.FALLING, TrialFlow.RESULT]

# The practice duel shares its actor with the campaign, but ends on its own.
func next_trial(current: String) -> String:
	match current:
		"speed": return "wooden"
		"wooden": return "shuo"
		"shuo": return "demon" if results.has("wooden") else ""
		_: return ""

func begin(value: String) -> void :
	if blocks_rewards() or not RULES.has(value):
		return
	kind = value
	_lantern_cleared = false
	# Keep the large duel atlases off the title screen and early waves.
	if kind == "shuo" and _duel_scene == null:
		_duel_scene = load("res://shuo/encounter.tscn")
	flow = TrialFlow.INTRO
	elapsed = 0
	game.spawner._rest_open = true
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner._clear_minions()
	player.clear_jade_shield()
	game.spawner_ui.hide()
	_set_controls(false)
	get_node("/root/AudioManager").play_game_bgm(game.spawner.stage)
	if kind == "demon":
		_open_demon_prologue()
		return
	if _sparring():
		_sparring_menu()
		return
	_show_modal(L10n.text(TITLES[kind]) + L10n.text(" · 挑战说明"), L10n.text(RULES[kind]))
	start_button = _button(L10n.text("开始试炼"), start_attempt)
	_fit()
	get_tree().paused = true
	start_button.grab_focus()

func _open_demon_prologue() -> void:
	if kind != "demon" or is_instance_valid(demon_prologue): return
	if flow == TrialFlow.RESULT and not _passed:
		game.beast_powers.reset_for_rematch()
	elif flow != TrialFlow.INTRO:
		return
	flow = TrialFlow.INTRO
	get_tree().paused = true
	_modal.hide()
	game.clear_run_objects()
	game.variety.clear_combat_effects()
	demon_loadout.split(game)
	player.player_health = player.max_player_health
	player.full_heal()
	player.reset_dash()
	demon_prologue = load("res://inner_demon/prologue.gd").new()
	add_child(demon_prologue)
	demon_prologue.ready_to_fight.connect(start_attempt, CONNECT_ONE_SHOT)
	demon_prologue.present(game, demon_loadout.stolen)

func _close_demon_prologue() -> void:
	if is_instance_valid(demon_prologue):
		demon_prologue.hide()
		demon_prologue.queue_free()
		demon_prologue = null

func _sparring() -> bool:
	return kind=="shuo" and game.diagnostic_mode=="balance_random"

func _duel_summary() -> String:
	return L10n.text("%.1f 秒 · 破防 %d 次 · 朔剩余 %d%%") % [elapsed, _duel_breaks, _duel_percent]

func _failure_text() -> String:
	if kind == "shuo":
		return _duel_summary() + "\n\n" + L10n.text("保留等级和装备，双方满血再战。\n重置冲刺和神兽技能冷却。")
	return L10n.text(_result_reason) + L10n.text("\n卡片与神兽技能会保留。\n重试会回复生命，并重置冲刺。\n也可以放弃本次试炼，按下方选项继续。")

func _practice_text() -> void:
	var header := L10n.text("月桥决斗 · 27 级")
	if flow==TrialFlow.RESULT:
		header += L10n.text(" · 通过") if _passed else L10n.text(" · 未通过")
	var lines := PackedStringArray()
	if flow==TrialFlow.RESULT:
		lines.append(_duel_summary())
	var stats := preload("res://shuo/duel_stats.gd").new()
	stats.configure(game)
	lines.append(L10n.text("生命 %d · 减伤 %d%% · 移速 %d · 朔生命 %d") % [roundi(player.max_player_health),roundi(player.damage_reduction*100),roundi(player.effective_move_speed()),roundi(stats.health*game.run_difficulty.health_scale)])
	var items := PackedStringArray()
	for card in game.forge.cards:
		items.append("%s +%d" % [L10n.text(game.equipment_panel.EQUIP_DEFS[card.id].title),card.level])
	lines.append("   ".join(items))
	lines.append("")
	lines.append(L10n.text("朔会加速追击。等红区锁定再变向，破防后有 2 秒反击。"))
	_title.text = header
	_body.text = "\n".join(lines)

func _sparring_menu() -> void:
	_show_modal("","")
	_practice_text()
	var play := HBoxContainer.new()
	var options := HBoxContainer.new()
	_actions.add_child(play)
	_actions.add_child(options)
	start_button = _button(L10n.text("手动挑战"),start_attempt,play)
	if flow==TrialFlow.RESULT: retry_button = start_button
	_watch_button = _button(L10n.text("自动对战"),_watch,play)
	_reroll_button = _button(L10n.text("换一套装备"),_reroll,options)
	_button(L10n.text("返回主页"),get_tree().current_scene._on_game_end_ui_main_menu_pressed,options)
	_fit()
	get_tree().paused = true
	start_button.grab_focus()

func _reroll() -> void:
	if _sparring() and flow in [TrialFlow.INTRO, TrialFlow.RESULT]:
		get_tree().current_scene._launch_run(&"balance_random")

func _watch() -> void:
	if not _sparring() or flow not in [TrialFlow.INTRO, TrialFlow.RESULT]: return
	start_attempt()
	_set_controls(false)
	_pilot = preload("res://shuo/sparring.gd").new()
	set_physics_process(true)

func _physics_process(_delta: float) -> void:
	if _pilot!=null and active_fight() and not get_tree().paused:
		_pilot.step(game,enemy)

func start_attempt() -> void :
	if flow != TrialFlow.INTRO and flow != TrialFlow.RESULT:
		return
	if kind == "demon":
		if flow != TrialFlow.INTRO or not is_instance_valid(demon_prologue): return
		_close_demon_prologue()
	var retrying_shuo := kind == "shuo" and flow == TrialFlow.RESULT and not _passed
	_cleanup_enemy()
	_token += 1
	elapsed = 0
	Engine.time_scale = 1.0
	_passed = false
	flow = TrialFlow.ACTIVE
	game.spawner._boss_fight_active = true
	game.clear_run_objects()
	game.variety.clear_combat_effects()
	player.player_health = player.max_player_health
	player.full_heal()
	player.reset_dash()
	# A rematch starts fresh. First entry keeps current cooldowns.
	if retrying_shuo or _sparring():
		game.beast_powers.reset_for_rematch()
	game.damage_flash.reset()
	var mobile: = get_node("/root/MobileInput")
	mobile.clear_move()
	mobile.clear_dash()
	_modal.hide()
	_hud.show()
	if kind == "wooden":
		player.set_movement_locked(true)
		horde.begin(game)
	else:
		match kind:
			"shuo": enemy = _duel_scene.instantiate()
			"demon": enemy = load("res://inner_demon/boss.tscn").instantiate()
			_: enemy = ENEMY.instantiate()
		enemy.configure_trial(kind, self)
		enemy.set_player(player)
		enemy.add_to_group("EnemyGroup")
		enemy.boss_defeated.connect(_on_enemy_defeated.bind(_token))
		game.add_child(enemy)
		enemy.apply_difficulty_health(game.run_difficulty.health_scale)
		if kind not in ["shuo", "demon"]:
			var view: Rect2 = player.get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
			var body: Sprite2D = enemy.sprite_2d
			var margin: Vector2 = (body.get_rect().size * body.global_scale.abs() * 0.5 + Vector2(8, 8)).min(view.size * 0.49)
			enemy.global_position = (player.global_position + Vector2(-115, -40)).clamp(view.position + margin, view.end - margin)
			enemy.reset_physics_interpolation()
	get_node("/root/AudioManager").play_boss_bgm(4 if kind == "power" else 5)
	get_tree().paused = false
	_set_controls(kind != "wooden")
	_update_clock()

func _process(delta: float) -> void :
	if flow != TrialFlow.ACTIVE or get_tree().paused:
		return
	if player.player_health <= 0:
		player_fell()
		return

	var active_delta: = delta / maxf(Engine.time_scale, 0.001)
	elapsed += active_delta
	game.spawner.run_seconds += active_delta
	game.spawner._sync_run_clock()
	_update_clock()
	if kind == "wooden":
		if elapsed >= 60.0:
			_finish(true, "")
		else:
			horde.advance(active_delta, elapsed)
	elif kind == "power" and elapsed >= 60:
		fail(L10n.text("时间已到：需要在 60 秒内完成击杀。"))

func _on_enemy_defeated(token: int) -> void :
	if token != _token or flow != TrialFlow.ACTIVE:
		return
	if kind == "power" and elapsed > 60:
		fail(L10n.text("时间已到：本次未在限时内完成。"))
		return
	game.spawner.enemy_killed_num += 1
	_finish(true, "")

func fail(reason: String) -> void :
	if flow != TrialFlow.ACTIVE:
		return
	_finish(false, reason)

func player_fell() -> void:
	if not active_fight(): return
	# Close the attempt at impact. Keep the arena visible until the fall ends.
	flow = TrialFlow.FALLING
	var attempt := _token
	_stop_pilot()
	_set_controls(false)
	if is_instance_valid(enemy):
		enemy.remove_from_group(&"EnemyGroup")
		if kind == "demon" and is_instance_valid(enemy.arsenal): enemy.arsenal.close()
	elif kind == "wooden":
		# Retire live targets before lingering attacks or burns can grant more kills.
		for actor in get_tree().get_nodes_in_group(&"wooden_trial_enemy"):
			if actor.get_parent() == game:
				actor.remove_from_group(&"EnemyGroup")
				actor.set_physics_process(false)
	if not await game.play_death_beat(): return
	if flow != TrialFlow.FALLING or attempt != _token: return
	_finish(false, L10n.text("生命耗尽：未能抵挡本次怪潮。") if kind == "wooden" else L10n.text("生命耗尽：这次试炼未通过。"))

func _finish(passed: bool, reason: String) -> void :
	_result_reason=reason
	if kind == "shuo" and is_instance_valid(enemy):
		_duel_breaks = enemy.breaks
		_duel_percent = ceili(100.0 * enemy.boss_current_health / enemy.health_max_value)
	flow = TrialFlow.RESULT
	Engine.time_scale = 1.0
	game.spawner._boss_fight_active = false
	_passed = passed
	_token += 1
	_cleanup_enemy()
	if kind == "demon":
		game.clear_run_objects()
		game.variety.clear_combat_effects()
		demon_loadout.restore(game)
	player.clear_jade_shield()
	_hud.hide()
	_set_controls(false)
	get_node("/root/AudioManager").play_game_bgm(game.spawner.stage)
	if _sparring():
		_sparring_menu()
		return
	var name_text: String = L10n.text(TITLES[kind])
	_show_modal(name_text + (L10n.text(" · 通过") if passed else L10n.text(" · 未通过")), _result_text())
	if passed and kind == "demon" and lantern_requested.has_connections():
		lantern_button = _button(L10n.text("进入弹幕挑战"), _request_lantern)
	if not passed:
		if kind == "demon":
			retry_button = _button(L10n.text("再战心魔"), _open_demon_prologue)
		else:
			retry_button = _button(L10n.text("继续挑战朔") if kind == "shuo" else L10n.text("重试试炼"), start_attempt)
		if kind in ["shuo", "demon"]: _style_rematch()
	if kind == "power":
		continue_button = _button(L10n.text("继续休整") if passed else L10n.text("放弃本次试炼 · 继续主线"), _continue.bind(false))
	else:
		match next_trial(kind):
			"wooden":
				continue_button = _button(L10n.text("进入木头人挑战") if passed else L10n.text("放弃本次试炼 · 进入木头人挑战"), _continue.bind(false))
			"shuo":
				continue_button = _button(L10n.text("进入月桥决斗") if passed else L10n.text("放弃本次试炼 · 进入月桥决斗"), _continue.bind(false))
			"demon":
				continue_button = _button(L10n.text("进入心魔") if passed else L10n.text("放弃本次试炼 · 进入心魔"), _continue.bind(false))
			_:
				continue_button = _button(L10n.text("进入自由试炼") if passed else L10n.text("放弃本次试炼 · 进入自由试炼"), _continue.bind(false))
				settle_button = _button(L10n.text("通关结算") if passed else L10n.text("放弃本次试炼 · 通关结算"), _continue.bind(true))
	_fit()
	get_tree().paused = true
	if lantern_button != null:
		lantern_button.grab_focus()
	else:
		(continue_button if passed else retry_button).grab_focus()

func _request_lantern() -> void:
	if flow == TrialFlow.RESULT and kind == "demon" and _passed:
		lantern_requested.emit()

func return_from_lantern(cleared: bool) -> void:
	if flow != TrialFlow.RESULT or kind != "demon" or not is_instance_valid(lantern_button): return
	_lantern_cleared = _lantern_cleared or cleared
	_body.text = _result_text()
	(settle_button if _lantern_cleared else lantern_button).grab_focus()

func _continue(settle: bool) -> void :
	if flow != TrialFlow.RESULT:
		return
	flow = TrialFlow.DONE
	results[kind] = {"passed": _passed, "seconds": elapsed}
	if kind == "demon" and _lantern_cleared:
		results["lantern"] = {"passed": true, "seconds": 60.0}
	_modal.hide()
	_hud.hide()
	player.player_health = player.max_player_health
	player.full_heal()
	game.spawner_ui.show()
	get_tree().paused = false
	_set_controls(true)
	completed.emit(kind, _passed, settle)

func _stop_pilot() -> void:
	if _pilot!=null:
		set_physics_process(false)
		_pilot.stop()
		_pilot = null

func _cleanup_enemy(restore_world := true) -> void :
	_stop_pilot()
	player.set_movement_locked(false)
	if is_instance_valid(horde): horde.stop()
	if is_instance_valid(enemy):
		if enemy.has_method("close_arena"): enemy.close_arena(restore_world)
		enemy.remove_from_group("EnemyGroup")
		enemy.remove_from_group("trial_enemy")
		enemy.set_physics_process(false)
		enemy.queue_free()
	enemy = null
	for shot in get_tree().get_nodes_in_group("enemy_projectile"):
		if is_instance_valid(shot):
			shot.queue_free()

func reset() -> void :
	flow = TrialFlow.IDLE
	_token += 1
	_cleanup_enemy(false)
	_close_demon_prologue()
	demon_loadout.restore(game)
	_modal.hide()
	_hud.hide()

func _set_controls(showing: bool) -> void :
	var main: = get_tree().current_scene
	if main != null and main.get("mobile_controls") != null:
		if showing:
			main.mobile_controls.show_controls()
		else:
			main.mobile_controls.hide_controls()

func _build_ui() -> void :
	_hud = CanvasLayer.new()
	_hud.layer = 45
	add_child(_hud)
	_clock = Label.new()
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	_clock.add_theme_constant_override("outline_size", 5)
	UiFonts.apply_to_label(_clock, 24, true)
	_hud.add_child(_clock)
	_hud.hide()
	_modal = CanvasLayer.new()
	_modal.layer = 136
	_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal)
	var dim: = ColorRect.new()
	dim.color = Color(0.015, 0.025, 0.045, 0.95)
	_modal.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: = CenterContainer.new()
	_modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	var style: = StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.055, 0.09)
	style.border_color = Color(0.55, 0.78, 0.94)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_panel.add_child(_box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_title)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.add_child(_icon)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_scroll = ScrollContainer.new()
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_body_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_body)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	_box.add_child(_actions)
	_modal.hide()
	_fit()

func _show_modal(title: String, body: String) -> void :
	start_button = null
	retry_button = null
	continue_button = null
	settle_button = null
	lantern_button = null
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	_title.text = title
	_body.text = body
	var icons := {
		"power": "res://rogge_art/pixel-bosses/trials/clockwork_octopus.png",
		"speed": "res://rogge_art/pixel-bosses/trials/blink_wizard.png",
		"wooden": "res://assest/sprites/trials/wooden_dummy.svg",
		"shuo": "res://shuo/art/crest.png",
	}
	_body_scroll.scroll_vertical = 0
	_icon.modulate = Color.WHITE
	if kind == "demon":
		var hero: AnimatedSprite2D = player.animated_sprite_2d
		_icon.texture = hero.sprite_frames.get_frame_texture(hero.animation, 0)
		_icon.modulate = Color(1.0, 0.58, 0.60, 0.78)
	else:
		_icon.texture = load(icons[kind])
	_modal.show()

func _button(text_value: String, callback: Callable, row: HBoxContainer = null) -> Button:
	var button: = Button.new()
	button.text = text_value
	button.pressed.connect(callback)
	if row:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		L10n.button_overflow(button)
		row.add_child(button)
	else:
		_actions.add_child(button)
	return button

func _update_clock() -> void :
	_clock.text = "%.1f" % maxf(0,60-elapsed) if kind in ["wooden","power"] else ""

func _fit() -> void :
	if not is_instance_valid(_panel):
		return
	var vp: = get_viewport().get_visible_rect().size
	var scale_ui: = maxf(1, vp.x / 450) if vp.y > vp.x else 1.0
	var compact := vp.y < 520.0
	var width: = minf(vp.x - 48, 620 * scale_ui)
	_panel.custom_minimum_size.x = width
	_title.custom_minimum_size.x = width - 36
	_body.custom_minimum_size.x = 0
	_body_scroll.custom_minimum_size.x = width - 36
	var reserved: float = 28 + 64 * scale_ui + (36 if compact else 64) * scale_ui + 40 + maxf(1, _actions.get_child_count()) * (48 * scale_ui + 8)
	_body_scroll.custom_minimum_size.y = clampf(vp.y - 48 - reserved, 60 * scale_ui, 210 * scale_ui)
	UiFonts.apply_to_label(_title, int((22 if compact else 26) * scale_ui), true)
	UiFonts.apply_to_label(_body, int((14 if compact else 16) * scale_ui))
	_icon.custom_minimum_size = Vector2.ONE * (36 if compact else 64) * scale_ui
	for button in _actions.find_children("*","Button",true,false):
		button.custom_minimum_size.y = 48 * scale_ui
		var rematch := kind in ["shuo", "demon"] and button == retry_button and not _sparring()
		UiFonts.apply_to_button(button, int((19 if rematch else 17) * scale_ui), rematch)
	var hud_ui: float=HUD_LAYOUT.display_scale(self)
	_clock.position = Vector2(vp.x-(HUD_LAYOUT.SIDE_MARGIN+48)*hud_ui,(HUD_LAYOUT.header_top(self)+80)*hud_ui)
	_clock.size = Vector2(48*hud_ui,HUD_LAYOUT.STATUS_ROW_HEIGHT*hud_ui)
	UiFonts.apply_to_label(_clock,int(14*hud_ui),true)

func refresh_language() -> void:
	if kind == "demon" and is_instance_valid(enemy): enemy.refresh_language()
	if _sparring() and flow in [TrialFlow.INTRO,TrialFlow.RESULT]:
		_practice_text()
		return
	if flow == TrialFlow.INTRO:
		_title.text=L10n.text(TITLES[kind])+L10n.text(" · 挑战说明")
		_body.text=L10n.text(RULES[kind])
	elif flow == TrialFlow.RESULT:
		_title.text=L10n.text(TITLES[kind])+(L10n.text(" · 通过") if _passed else L10n.text(" · 未通过"))
		_body.text = _result_text()

func _result_text() -> String:
	if kind == "demon":
		if _passed:
			if _lantern_cleared: return L10n.text("弹幕挑战通过！三幕千灯，平安渡过。")
			return L10n.text("你赢了，不吃电脑屏幕了这次") + "\n\n" + L10n.text("装备已归还。")
		return L10n.text("心魔：还要再来吗？\n我：嗯。这次，我先看清你。") + "\n\n" + L10n.text("装备已归还。") + "\n" + L10n.text("每次再战，心魔都会重新抽取一半装备。")
	if not _passed: return _failure_text()
	match kind:
		"speed": return L10n.text("成功抓住冲刺反击的时机，击败巫刃术士！\n接下来是木头人挑战：原地抵挡 60 秒怪潮。\n保留全部装备与神兽技能，准备好后继续。")
		"wooden": return L10n.text("成功抵挡 60 秒怪潮，移动与冲刺已恢复。\n下一站是月桥决斗。保留全部装备和神兽技能。\n累计 24 点破防值，让朔陷入 2 秒虚弱。")
		"shuo":
			if next_trial(kind) == "demon":
				return L10n.text("击败了鸣雷将 · 朔！用时 %.1f 秒。\n下一战，直面心魔。它会夺走你一半的装备。") % elapsed
			return L10n.text("击败了鸣雷将 · 朔！用时 %.1f 秒。\n可以通关结算，或带着本局装备继续自由试炼。") % elapsed
		_: return L10n.text("成功击败试炼敌人！\n用时 %.1f 秒。\n继续后进入休整区，保留当前全部构筑。") % elapsed

func _style_rematch() -> void:
	_body_scroll.scroll_vertical = 0
	GamePalette.apply_neutral_button(retry_button)
	retry_button.add_theme_stylebox_override("focus", GamePalette.neutral_surface(GamePalette.UI_GREY_DARK, GamePalette.PLAYER_CYAN))
