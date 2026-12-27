extends CanvasLayer

signal reward_picked(reward_id: String)
signal next_stage_pressed

const CARD := preload("res://script/rest_card.gd")
const PREVIEW := preload("res://script/card_preview.gd")
const FORGE := preload("res://script/forge_inventory.gd")
const MAX_HP_BONUS := 120.0
const DEFENSE_BONUS := 0.15
const MOVE_SPEED_BONUS := 35.0
const COOLDOWN_SCALE := 0.8
const COUNT := 4
const REWARDS := {
	"max_hp": ["最大生命", "增加生命上限并回满", Color("ff8899")],
	"defense": ["减伤", "减少受到的伤害", Color("84caff")],
	"move_speed": ["移速", "提高基础移动速度", Color("70ecc7")],
	"cooldown": ["冲刺冷却", "枪械冷却同步缩短", Color("d2a6ff")],
	"regen_up": ["回复", "定时恢复生命", Color("83ec9d")],
	"lifesteal_up": ["吸血", "直接命中时吸血", Color("ff8eab")],
	"shield_up": ["玉佩", "每次击杀获得护盾", Color("7de6ea")],
	"monster_necklace": ["怪物项链", "每颗回血球的回复量", Color("ffcb7c")],
}

var _rng := RandomNumberGenerator.new()
var _picked := false
var _committed := false
var _selected_id := ""
var _buttons: Array[Button] = []
var next_button := Button.new()
var _title := Label.new()
var _subtitle := Label.new()
var _panel := Control.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 125
	visible = false
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color("051120dc")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_panel.draw.connect(_draw_header)
	for label in [_title,_subtitle]:
		_panel.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.modulate = CARD.GOLD
	_subtitle.modulate = Color("d3e6f4")
	for i in COUNT:
		var card := CARD.new()
		card.slot = i
		card.name = "Reward%d" % (i+1)
		card.pressed.connect(func(): _on_reward_pressed(card.get_meta("reward_id")))
		_panel.add_child(card)
		_buttons.append(card)
	next_button.name = "NextStage"
	next_button.disabled = true
	next_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	next_button.pressed.connect(_on_next_pressed)
	_panel.add_child(next_button)
	for state in ["disabled","normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"disabled":Color("182c40"),"normal":CARD.GOLD,"hover":Color("ffedab"),"pressed":Color("e9b452"),"focus":Color.TRANSPARENT}[state]
		style.border_color = Color("476078") if state == "disabled" else Color("fff1bc")
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		if state == "focus": style.set_expand_margin_all(4)
		next_button.add_theme_stylebox_override(state,style)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		next_button.add_theme_color_override(state,CARD.INK)
	next_button.add_theme_color_override("font_disabled_color",Color("9bb0c4"))
	get_viewport().size_changed.connect(_fit_to_viewport)

func _draw_ids() -> Array[String]:
	var player: Node = get_parent().player
	var pool: Array[String] = []
	for id: String in REWARDS:
		if id == "defense" and player.rest_defense_for(DEFENSE_BONUS) <= player.damage_reduction: continue
		if id == "cooldown" and player.rest_cooldown_for(COOLDOWN_SCALE) >= player.cooldown_scale: continue
		if id == "regen_up" and not get_parent().forge.enabled:
			var rank: int = player.regen_level
			if player.regen_amount_for(rank+1) <= player.regen_amount_for(rank) and player.regen_interval_for(rank+1) >= player.regen_interval_for(rank): continue
		pool.append(id)
	# Sample without replacement. Layout, translation and nested menus never
	# consume this RNG or alter the current four rewards.
	var hand: Array[String] = []
	for i in COUNT:
		hand.append(pool.pop_at(_rng.randi_range(0,pool.size()-1)))
	return hand

func open_hub() -> void:
	if visible: return
	_picked = false
	_committed = false
	_selected_id = ""
	var hand := _draw_ids()
	for i in COUNT:
		_buttons[i].disabled = false
		_buttons[i].set_meta("reward_id",hand[i])
	visible = true
	_refresh_reward_numbers()
	_refresh_selection()
	_fit_to_viewport()
	_buttons[0].grab_focus()
	for card in _buttons: card.reveal()

func close_hub() -> void:
	visible = false

func _reward_row(id: String) -> Dictionary:
	var game := get_parent()
	var p: Node = game.player
	match id:
		"max_hp": return CardNumbers.change("最大生命",p.max_player_health,p.max_player_health+MAX_HP_BONUS,"",false)
		"defense": return CardNumbers.change("减伤",p.damage_reduction*100,p.rest_defense_for(DEFENSE_BONUS)*100,"%",false)
		"move_speed": return CardNumbers.change("移速",p.effective_move_speed(),p.move_speed_for(p.SPEED+MOVE_SPEED_BONUS,p.growth_move_multiplier))
		"cooldown": return CardNumbers.change("冲刺冷却",p.dash_base_cooldown()*p.cooldown_scale,p.dash_base_cooldown()*p.rest_cooldown_for(COOLDOWN_SCALE),"s")
	if not game.forge.enabled:
		var rows: Array = PREVIEW.build(game,id).rows
		if id == "regen_up" and rows[0].before == rows[0].after: return rows[1]
		return rows[0]
	# Use the forge's actual power breakpoints, including the third-rank bonus.
	var rank := PREVIEW.rank_for(game,id)
	var before := FORGE.STATS.profile(game,id,rank,FORGE.power_for(rank),1.0)
	var after := FORGE.STATS.profile(game,id,rank+1,FORGE.power_for(rank+1),1.0)
	if id == "shield_up": return CardNumbers.change("每杀护盾",before.get("shield",0.0),after.shield,"",false)
	var scale: float = p.total_healing_multiplier()
	if id == "lifesteal_up": return CardNumbers.change("命中回复比例",before.get("percent",0.0)*scale*100,after.percent*scale*100,"%",false)
	var next_scale := scale
	if id == "regen_up" and game.equipment_panel.get_level("pickup_up") and game.equipment_panel.get_level("speed_up"):
		next_scale = p.healing_multiplier * FORGE.COMBOS.HEAL_MULTIPLIER
	return CardNumbers.change("每次回复" if id == "regen_up" else "每球回复",before.get("heal",0.0)*scale,after.heal*next_scale,"",false)

func _refresh_reward_numbers() -> void:
	if not visible: return
	_title.text = L10n.text("第 %d 关 · 通关奖励") % get_parent().spawner.stage
	next_button.text = L10n.text("确认奖励并进入下一关")
	for card in _buttons:
		var id: String = card.get_meta("reward_id")
		var data: Array = REWARDS[id]
		var row := _reward_row(id)
		var gear: Dictionary = get_parent().equipment_panel.EQUIP_DEFS
		var path: String = gear[id].icon if gear.has(id) else "res://rogge_art/rest/%s.png" % id
		var hint := L10n.text(data[1])
		if id == "regen_up" and row.unit == "s": hint = L10n.text("回复间隔")
		card.present(load(path),data[2],L10n.text(data[0]),row,hint)
	_panel.queue_redraw()

func _draw_header() -> void:
	var unit := _title.size.y/56.0
	var mid := _title.get_rect().get_center().round()
	var gap := _title.get_minimum_size().x/2 + unit*24
	var length := minf(unit*100,mid.x-gap-20*unit)
	var p := maxi(2,roundi(unit*3))
	for direction in [-1,1]:
		var edge := (mid+Vector2(direction*gap,0)).round()
		_panel.draw_rect(Rect2(edge+Vector2(0 if direction>0 else -length,0),Vector2(length,p)),Color("a88249"))
		for k in 3:
			var w := (3-absi(k-1)*2)*p
			_panel.draw_rect(Rect2(edge+Vector2(-w*0.5,(k-1)*p),Vector2(w,p)),CARD.GOLD)

func _fit_to_viewport() -> void:
	if not visible: return
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 8 or vp.y < 8: return
	var wide := vp.x >= vp.y*1.13
	var columns := 4 if wide else 2
	var ui := preload("res://script/boss_hud_layout.gd").display_scale(self)
	var u := minf(vp.x/900.0,vp.y/563.0) if wide else minf(vp.x/462.0,vp.y/837.0)
	u = minf(u,(vp.y-60*ui)/(484.0 if wide else 778.0))
	var gap := roundf(16*u)
	var w := floorf(minf((vp.x-48*u-(columns-1)*gap)/columns,(250 if wide else 272)*u))
	var h := roundf(278*u)
	var grid_h := h if wide else h*2+gap
	var span := Vector2(w*columns+gap*(columns-1),grid_h+206*u).round()
	_panel.size = span
	_panel.position = ((vp-span)/2+Vector2(0,16*u)).round()
	_panel.position.y = maxf(_panel.position.y,ceilf(50*ui))
	for i in COUNT:
		var card := _buttons[i]
		card.display_unit = ui
		card.position = Vector2((i%columns)*(w+gap),110*u+floori(float(i)/columns)*(h+gap)).round()
		card.size = Vector2(w,h)
		card._layout()
		card.focus_neighbor_left = _buttons[posmod(i-1,COUNT)].get_path()
		card.focus_neighbor_right = _buttons[(i+1)%COUNT].get_path()
		card.focus_neighbor_bottom = (_buttons[i+columns] if i+columns<COUNT else next_button).get_path()
		card.focus_neighbor_top = (_buttons[i-columns] if i>=columns else card).get_path()
	_title.size = Vector2(span.x,roundf(56*u))
	_subtitle.position = Vector2(0,roundf(55*u))
	_subtitle.size = Vector2(span.x,roundf(32*u))
	next_button.size = (Vector2(340,58)*u).round()
	next_button.size.y = maxf(next_button.size.y,minf(floorf(84*u),ceilf(40*ui)))
	next_button.position = Vector2((span.x-next_button.size.x)/2,span.y-next_button.size.y).round()
	UiFonts.apply_to_label(_title,roundi(34*u),true)
	UiFonts.apply_to_label(_subtitle,roundi(maxf(18*u,12*ui)))
	UiFonts.apply_to_button(next_button,roundi(maxf(21*u,14*ui)),true)
	_panel.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _committed or not event.pressed or event.echo: return
	if event.keycode < KEY_1 or event.keycode > KEY_4: return
	var focus := get_viewport().gui_get_focus_owner()
	if not focus or not _panel.is_ancestor_of(focus): return
	var card := _buttons[event.keycode - KEY_1]
	card.grab_focus()
	_on_reward_pressed(card.get_meta("reward_id"))
	get_viewport().set_input_as_handled()

func _on_reward_pressed(id: String) -> void:
	if _committed or not visible: return
	for card in _buttons:
		if card.get_meta("reward_id") != id: continue
		if _selected_id != id: AudioManager.play_juice("ready")
		_selected_id = id
		_picked = true
		_refresh_selection()
		return

func _refresh_selection() -> void:
	for card in _buttons:
		var selected: bool = card.get_meta("reward_id") == _selected_id
		card.set_pressed_no_signal(selected)
		if selected: next_button.focus_neighbor_top = card.get_path()
	next_button.disabled = not _picked or _committed
	_subtitle.text = L10n.text("已选中一张 · 确认后领取") if _picked else L10n.text("四选一 · 确认前可改选")
	if get_parent().spawner.stage == 1:
		_subtitle.text = _duel_preview(_selected_id)

func _duel_preview(choice: String) -> String:
	# Compare the selected reward at the current level. The next stage clears jade.
	var p: Node = get_parent().player
	var health: float = p.max_player_health + (MAX_HP_BONUS if choice == "max_hp" else 0.0)
	var defense: float = p.rest_defense_for(DEFENSE_BONUS) if choice == "defense" else p.damage_reduction
	var timing = load("res://shuo/timing.gd")
	var stats := preload("res://shuo/duel_stats.gd")
	var damage := stats.strike(timing.CLIPS[5].groups[0][2],timing.MELEE_SCALE[1],false,stats.stage_two_attack_scale(health,defense))
	var remaining := health - damage * (1.0 - defense)
	if remaining <= 0: return L10n.text("当前满血 · 朔二阶段不死斩首刀致命")
	return L10n.text("当前满血 · 朔二阶段不死斩首刀后剩 %d") % ceili(remaining)

func _on_next_pressed() -> void:
	if not _picked or _committed or not visible: return
	_committed = true
	for card in _buttons: card.disabled = true
	next_button.disabled = true
	AudioManager.play_upgrade()
	reward_picked.emit(_selected_id)
	next_stage_pressed.emit()
