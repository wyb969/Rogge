extends Control
## Opt-in sparring selector. Portraits reuse the game's pixel atlases.
signal chosen(mode: StringName)
signal back

const SKIN := preload("res://script/summit_menu.gd")
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const COUNTER := preload("res://script/guardian_counter_ui.gd")
const KITS := ["五连鞭","天穹机甲","星火燎原"]
const TITLES := COUNTER.TITLES
const TIPS := ["回潮时换道","落雷前变向","留意侧翼俯冲","内外圈交替"]
const ART := [["tide"],["thunder"],["wind-ranged","wind-melee"],["aegis"]]
const HUES := [Color("#65d0e9"),Color("#f7cd64"),Color("#aec6ff"),Color("#ff9560")]
const RULE := preload("res://script/fate_symbols.gd")
const QUICK_PICKS := RULE.REWARDS + RULE.RISKS
const PICKS := [-1, RULE.SWAP, RULE.TIME, RULE.ALL_IN, RULE.SUMMON, RULE.ELEMENT, RULE.CONTROL, RULE.DISTANCE] + QUICK_PICKS
var rewards: Array[Button] = []
var practice_rule := RULE.SWAP
var reverse_mode := false
var selected_kit := 0
const SKILLS := preload("res://script/reversal_controls.gd").SKILLS
var portraits := ART
var cards: Array[Button] = []
var _counters: Array = []
var _immunity := 0
var headline: Label
var loadout: Control
var tip: Label
var exit_button := Button.new()

func _label(host: Control, value: String, tint := Color.WHITE) -> Label:
	var item := Label.new()
	item.text = L10n.text(value)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.clip_text = true
	item.modulate = tint
	host.add_child(item)
	return item

func _style(btn: Button, tint: Color) -> void:
	btn.add_theme_stylebox_override("normal",SKIN.frame(Color("#0b2138"),tint.darkened(0.32)))
	btn.add_theme_stylebox_override("hover",SKIN.frame(Color("#16374b"),tint))
	btn.add_theme_stylebox_override("pressed",SKIN.frame(Color("#16374b"),Color.WHITE,false))
	var focus := SKIN.frame(Color.TRANSPARENT,Color("#ffe9a1"),false)
	focus.set_expand_margin_all(3)
	btn.add_theme_stylebox_override("focus",focus)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(btn)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#051324e8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	headline = _label(self,"神兽对决",Color("#fff1c3"))
	tip = _label(self,"半血后免控，蓝盾破碎时增伤25%。",Color("#d6edf8"))
	var hues := HUES
	var titles := TITLES
	if reverse_mode:
		var selector := Button.new()
		selector.name = "ChangeRule"
		_style(selector, GamePalette.COIN_GOLD)
		selector.pressed.connect(_switch_rule.bind(1))
		selector.gui_input.connect(_kit_keys)
		loadout = selector
		for kind in QUICK_PICKS:
			var reward := Button.new()
			reward.name = "Reward%d" % kind
			_style(reward, RULE.HUES[kind])
			var stamp := TextureRect.new()
			stamp.texture = RULE.stamp(kind)
			stamp.texture_filter = TEXTURE_FILTER_NEAREST
			stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			stamp.mouse_filter = MOUSE_FILTER_IGNORE
			reward.add_child(stamp)
			_label(reward, RULE.NAMES[kind])
			reward.pressed.connect(_pick_reward.bind(kind))
			rewards.append(reward)
		portraits = [["lizard"],["knight"]] + ART
		titles = ["狂奔巨蜥","钢铁骑士"] + TITLES
		hues = [Color("#adeb9b"),Color("#f4c287")] + HUES
	else:
		var switcher := Button.new()
		switcher.name = "ChangeKit"
		_style(switcher,GamePalette.PLAYER_CYAN)
		switcher.pressed.connect(_switch_kit.bind(1))
		switcher.gui_input.connect(_kit_keys)
		loadout = switcher
	for i in portraits.size():
		var card := Button.new()
		card.name = ("Reverse%d" % (i+1)) if reverse_mode else ("Guardian%d" % (i+3))
		_style(card,hues[i])
		cards.append(card)
		_label(card,titles[i],hues[i])
		var detail: String = TIPS[i] if not reverse_mode else L10n.text(SKILLS[i][0]) + "  ·  " + L10n.text(SKILLS[i][1])
		_label(card,detail,Color("#d3e2e9"))
		for id in portraits[i]:
			var portrait := TextureRect.new()
			var atlas: SpriteFrames = load("res://rogge_art/bosses/%s/animations.tres" % id)
			portrait.texture = atlas.get_frame_texture(&"idle",0)
			portrait.texture_filter = TEXTURE_FILTER_NEAREST
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait.mouse_filter = MOUSE_FILTER_IGNORE
			card.add_child(portrait)
		card.pressed.connect(_pick.bind(i))
		if not reverse_mode:
			_label(card,"",COUNTER.RESIST)
			_label(card,"")
	_style(exit_button,Color("#81a8bd"))
	exit_button.text = L10n.text("返回主菜单")
	exit_button.pressed.connect(func(): hide(); back.emit())
	resized.connect(_layout)
	if reverse_mode:
		SettingsStore.language_changed.connect(_refresh_rules)
		_refresh_rules()
	else:
		SettingsStore.language_changed.connect(_refresh_counters)
		_refresh_counters()
	_layout()

func _pick_reward(kind: int) -> void:
	practice_rule = -1 if practice_rule == kind else kind
	_refresh_rules()

func _switch_rule(step: int) -> void:
	practice_rule = PICKS[posmod(PICKS.find(practice_rule) + step, PICKS.size())]
	_refresh_rules()

func _refresh_rules(_language := "") -> void:
	headline.text = L10n.text("命运转盘")
	var label := L10n.text("随机") if practice_rule == -1 else L10n.text(RULE.NAMES[practice_rule])
	loadout.text = L10n.text("%s · 切换机制") % label
	for i in rewards.size():
		var kind: int = QUICK_PICKS[i]
		var selected := practice_rule == kind
		var fill := Color("195040") if selected else Color("0d2933")
		if kind in RULE.RISKS: fill = Color("6e3836") if selected else Color("37242b")
		var rim := Color("ffdf84") if selected else Color("407377")
		rewards[i].add_theme_stylebox_override("normal", SKIN.frame(fill,rim))
		rewards[i].add_theme_stylebox_override("hover", SKIN.frame(fill.lightened(0.1),Color("ffdf84")))
		rewards[i].get_child(1).text = L10n.text(RULE.NAMES[kind])
		rewards[i].get_child(1).modulate = Color("ffdf84") if selected else Color("defdfa")
	var locked := practice_rule >= 0 and practice_rule < RULE.SWAP
	for i in cards.size():
		cards[i].disabled = locked and i < 2
		cards[i].modulate = Color("777684") if cards[i].disabled else Color.WHITE
		cards[i].get_child(1).text = (L10n.text(SKILLS[i][0]) + "  ·  " + L10n.text(SKILLS[i][1])) if practice_rule == RULE.SWAP else L10n.text("第 %d 关") % (i + 1)
	match practice_rule:
		RULE.SWAP: tip.text = L10n.text("化身首领，击败对手后选一张卡升一级。")
		RULE.TIME: tip.text = L10n.text("每过 10 秒，首领伤害翻倍")
		RULE.ALL_IN: tip.text = L10n.text("选一张卡继承全部等级，战后归还原卡")
		RULE.ORANGE: tip.text = L10n.text("全卡觉醒，冲刺试试橙色震波")
		RULE.LAST_STAND: tip.text = L10n.text("练习从半血开始，回血时增伤随之回落")
		RULE.LUCK: tip.text = L10n.text("直接通关，连升 6 级并选卡")
		RULE.DRAGON: tip.text = L10n.text("命中后生命低于 8% 的敌人会被处决")
		RULE.SPEED: tip.text = L10n.text("练习自带 2 级移速，伤害提高 60%")
		RULE.RAGNAROK: tip.text = L10n.text("每 3 秒收起一张装备，每级叠加 10% 伤害，保留最后一张")
		RULE.MUTUAL: tip.text = L10n.text("敌我一击必杀，护盾挡不住，冲刺可以躲")
		-1: tip.text = L10n.text("点选机制，再选首领。再次点选恢复随机")
		_: tip.text = L10n.text("属性克制仅在四神兽战生效")
	_layout()

func _switch_kit(step: int) -> void:
	selected_kit = posmod(selected_kit + step,KITS.size())
	loadout.text = L10n.text("15级 · %s · 切换装备") % L10n.text(KITS[selected_kit])

func _kit_keys(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var step := -1 if event.is_action_pressed("ui_left") else 1
		if reverse_mode: _switch_rule(step)
		else: _switch_kit(step)
		loadout.accept_event()

func set_counters(kinds: Array, immunity: int) -> void:
	if reverse_mode or kinds.size() != 4: return
	_counters = kinds.duplicate()
	_immunity = immunity
	_refresh_counters()

func _refresh_counters(_language := "") -> void:
	if cards.size() != 4: return
	tip.text = L10n.text("半血后免控，蓝盾破碎时增伤25%。")
	_switch_kit(0)
	for i in cards.size():
		var card := cards[i]
		card.get_child(0).text = L10n.text(TITLES[i])
		var resist: Label = card.get_child(-2)
		var effect: Label = card.get_child(-1)
		resist.visible = not _counters.is_empty()
		effect.visible = resist.visible
		if not resist.visible: continue
		var kind: int = _counters[i]
		var pair := COUNTER.rule(kind,_immunity)
		card.tooltip_text = L10n.text(TIPS[i])
		card.get_child(1).text = L10n.text(COUNTER.NAMES[kind])
		card.get_child(1).modulate = GamePalette.WEATHER_SUN
		resist.text = pair[0]
		effect.text = pair[1]
		effect.modulate = COUNTER.effect_color(kind)
	_layout()

func open(selected := 0) -> void:
	if not reverse_mode: _switch_kit(0)
	show()
	_layout()
	cards[2 if cards[selected].disabled else selected].grab_focus()

func _pick(i: int) -> void:
	if not is_visible_in_tree() or cards[i].disabled: return
	hide()
	chosen.emit(StringName("reversal_%d" % (1+i)) if reverse_mode else StringName("guardian_%d" % (3+i)))

func _place(label: Label, at: Vector2, bounds: Vector2, font: float, bold := false) -> void:
	UiFonts.apply_to_label(label,maxi(1,roundi(font)),bold)
	label.position = at.round()
	label.size = bounds.round()

func _layout() -> void:
	if cards.size() != portraits.size() or size.x < 1.0: return
	var ui := LAYOUT.display_scale(self)
	var cols := 4 if size.x >= 560*ui and size.x >= 1.22*size.y else 2
	if reverse_mode and cols == 4: cols = 3
	var rows := cards.size() / cols
	var w := minf(size.x-28*ui,(850.0 if cols>=3 else 486.0)*ui)
	var h := minf(size.y-12*ui,(440.0 if cols==4 else (760.0 if reverse_mode else 650.0))*ui)
	var top := (size.y-h)*0.5
	var start := (size.x-w)*0.5
	var text_scale := minf(ui,h/(423.0 if reverse_mode else 292.0))
	var gap := 10*text_scale
	var header := 86 * text_scale
	if reverse_mode:
		var reward_gap := minf(8*text_scale, w*0.014)
		# Wrap the two new high-risk picks with the rewards on narrow phones.
		var split := w < 480 * ui and size.y > 460 * ui
		var columns := 4 if split else rewards.size()
		var reward_width := (w - reward_gap * (columns - 1)) / columns
		var reward_height := maxf(44 * ui, (54.0 if split else 62.0) * text_scale)
		var tile_scale := reward_height / 62.0
		for i in rewards.size():
			var item := rewards[i]
			var row := i / columns
			var count := mini(columns, rewards.size() - row * columns)
			var column := i % columns + (columns - count) * 0.5
			item.position = Vector2(start + (reward_width+reward_gap)*column,top+header+row*(reward_height+reward_gap)).round()
			item.size = Vector2(reward_width,reward_height).round()
			var icon := item.get_child(0) as TextureRect
			icon.size = Vector2.ONE * roundf(30*tile_scale)
			icon.position = Vector2((item.size.x-icon.size.x)*0.5,5*tile_scale).round()
			var title: Label = item.get_child(1)
			var kind: int = QUICK_PICKS[i]
			var full := L10n.text(RULE.NAMES[kind])
			var width := UiFonts.ui_bold().get_string_size(full,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(11*text_scale)).x
			title.text = full if width < item.size.x - 4*ui else L10n.text(RULE.COMPACT[kind])
			COUNTER.fit_text(title, Rect2(0,35*tile_scale,item.size.x,23*tile_scale),14*tile_scale,true)
		header += reward_height + gap
		if split: header += reward_height + reward_gap
	var card_size := Vector2((w-(cols-1)*gap)/cols,(h-header-84*text_scale-(rows-1)*gap)/rows)
	_place(headline,Vector2(0,top),Vector2(size.x,36*text_scale),24*text_scale,true)
	UiFonts.apply_to_button(loadout, roundi(14 * text_scale), true)
	loadout.size = Vector2(minf(w, 316 * ui), 40 * text_scale).round()
	loadout.position = Vector2((size.x - loadout.size.x) * 0.5, top + 38 * text_scale).round()
	for i in cards.size():
		var card := cards[i]
		card.size = card_size.round()
		card.position = Vector2(start+(i%cols)*(card_size.x+gap),top+header+(i/cols)*(card_size.y+gap)).round()
		var font := minf(text_scale,card_size.x/147.0)
		if reverse_mode: font = minf(font,card_size.y/112.0)
		var footer := 61.0*font
		if _counters.is_empty():
			_place(card.get_child(0),Vector2(0,card_size.y-footer),Vector2(card_size.x,27*font),17*font,true)
			_place(card.get_child(1),Vector2(0,card_size.y-33*font),Vector2(card_size.x,23*font),12*font)
		else:
			font = minf(font,card_size.y/126.0)
			footer = 94*font
			var box := Rect2(5*font,card_size.y-footer,card_size.x-10*font,26*font)
			COUNTER.fit_text(card.get_child(0),box,17*font,true)
			box.position.y += box.size.y
			box.size.y = 19*font
			for line in [1,-2,-1]:
				COUNTER.fit_text(card.get_child(line),box,12*font,line == 1)
				box.position.y += box.size.y
		var twin: bool = portraits[i].size()==2
		var side := minf(card_size.x*(0.60 if twin else 0.90),(card_size.y-footer-4*font)/(1.14 if twin else 1.0))
		for n in portraits[i].size():
			var sprite: TextureRect = card.get_child(n+2)
			sprite.size = Vector2.ONE*side
			sprite.position = (Vector2(card_size.x,card_size.y-footer)-sprite.size)*0.5
			if twin: sprite.position += Vector2(side*0.29,side*0.07)*(2*n-1)
	COUNTER.fit_text(tip,Rect2(8*ui,top+h-78*text_scale,size.x-16*ui,25*text_scale),13*text_scale)
	UiFonts.apply_to_button(exit_button,roundi(14*text_scale),true)
	exit_button.size = Vector2(140,42)*text_scale
	exit_button.position = Vector2((size.x-exit_button.size.x)*0.5,top+h-exit_button.size.y-2*text_scale)
