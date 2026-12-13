extends Control

signal play
signal melee(id: String)
signal cancelled

const COMBOS := preload("res://script/equipment_combos.gd")
const GEAR := preload("res://script/equipment_panel.gd").EQUIP_DEFS
const MENU := preload("res://script/summit_menu.gd")
const TIPS := ["移动瞄准反弹光弦", "黑洞消散时落雷", "冲刺引爆身后毒雾"]
const WEAPONS := {
	"twin_fangs": [Color("83f3d7"), "贴身连中两刀，第三刀旋斩四周。", "间隔超过1.5秒就会断连。"],
	"star_maul": [Color("ffbe74"), "蓄力0.28秒，砸地震退普通怪。", "落点锁定，敌人跑开就会砸空。"],
	"cloud_pike": [Color("cdb7ff"), "直刺贯穿，最远1/3枪程伤害翻倍。", "攻击很窄，小心两侧。"]
}

const DRAGON := {
	"left_fist": [Color("69ece5"), "青色直拳，出拳快。", "贴近敌人，抢先出手。"],
	"right_fist": [Color("ffab66"), "橙色重拳，震退敌人。", "第12拳重击收尾。"],
	"dragon_amp": [Color("ffdb75"), "每18秒奏响《降龙十八掌》。", "近战+30%，游龙6秒升至+50%。"]
}

var melee_tab := Button.new()
var dragon_tab := Button.new()
var dragon_cards: Array[Weapon] = []
var rhythm := Rhythm.new()
var pair_tab := Button.new()
var note := Label.new()
var back := Button.new()
var enter := Button.new()
var rows: Array[Panel] = []
var weapons: Array[Weapon] = []
var selected := 0

# Twelve cells show the left/right cadence, including a heavier finisher.
# No combat clock or sound triggers are touched while previewing the combo.
class Rhythm extends Panel:
	const FISTS := preload("res://script/dragon_fists.gd")
	var caption := Label.new()
	var track: Rect2
	var clock := 0.0
	var beat := 0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel",MENU.frame(Color("0c2239fa"),Color("b3834e")))
		caption.text = "近身时每6秒触发12记交替连拳。"
		caption.modulate = Color("fff4c1")
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(caption)
		visibility_changed.connect(_restart)
		_restart()

	func _restart() -> void:
		set_process(is_visible_in_tree())
		clock = 0.0
		beat = 0
		queue_redraw()

	func _process(delta: float) -> void:
		clock = fmod(clock + delta,FISTS.BURST_PERIOD)
		var next := mini(FISTS.BURST_COUNT,floori(clock/FISTS.STEP))
		if beat != next:
			beat = next
			queue_redraw()

	func _draw() -> void:
		var step := track.size.x/FISTS.BURST_COUNT
		var height := track.size.y
		var center := track.get_center().y
		for i in FISTS.BURST_COUNT:
			var tint: Color = DRAGON.left_fist[0] if i%2 == 0 else DRAGON.right_fist[0]
			if i > beat: tint = tint.darkened(0.66)
			var bar_h := height*(1.0 if i == FISTS.BURST_COUNT-1 or i == beat else 0.58)
			var cell := Rect2(track.position.x+step*(i+0.1),center-bar_h/2,step*0.8,bar_h)
			cell = Rect2(cell.position.round(),cell.size.round())
			draw_rect(cell,tint)
			if i == beat: draw_rect(cell.grow(1),Color.WHITE,false,2)

# Draw the swatch only on size or button state changes. The check keeps the
# chosen weapon distinct from keyboard focus, including in grayscale.
class Weapon extends Button:
	var id: String
	var accent: Color
	var art: Rect2
	var pixel: float
	var sprite := TextureRect.new()
	var title := Label.new()
	var perk := Label.new()
	var risk := Label.new()
	var bounce: Tween

	func _draw() -> void:
		if pixel <= 0: return
		var p := pixel
		var ink := Color("091b30")
		var lit := is_hovered() or has_focus()
		var edge := accent if button_pressed else ink.lerp(accent,0.7 if lit else 0.35)
		draw_rect(Rect2(0,p,size.x,size.y+p),Color("031020"))
		draw_rect(Rect2(Vector2.ZERO,size),edge)
		draw_rect(Rect2(Vector2.ZERO,size).grow(-p),ink.lerp(accent,0.12 if button_pressed else 0.04))
		# Stepped light behind the sprite and a few glints off the bevel.
		draw_set_transform(art.position,0,art.size / Vector2(56,36))
		for y in 9:
			draw_rect(Rect2(0,y*4,56,4),ink.lerp(accent,0.12 + y*0.021))
		for i in 9:
			draw_rect(Rect2(25-i*2,2*i,6+i*4,36-i*4),Color(accent,0.048))
		draw_set_transform(Vector2.ZERO)
		var inset := 0.11 if art.size.x < art.size.y else 0.2
		for offset: Vector2 in [Vector2(0.13,inset),Vector2(0.87,1-inset)]:
			var pos := (art.position+art.size*offset).round()
			draw_rect(Rect2(pos-3*Vector2.ONE*p,Vector2(6,6)*p),Color(accent,0.2))
			draw_rect(Rect2(pos-2*Vector2.ONE*p,Vector2(4,4)*p),accent)
			draw_rect(Rect2(pos-Vector2(3,1)*p,Vector2(6,2)*p),accent)
			draw_rect(Rect2(pos-Vector2(1,4)*p,Vector2(2,8)*p),accent)
			draw_rect(Rect2(pos-Vector2.ONE*p,Vector2(2,2)*p),Color.WHITE)
		if button_pressed:
			var origin := Vector2(size.x-12*p,2*p)
			draw_rect(Rect2(origin,Vector2(10,10)*p),Color("ffcd68"))
			for i in 7:
				var point := Vector2(i+1,6-abs(i-2))
				draw_rect(Rect2(origin+point*p,Vector2(2,2)*p),ink)
		if lit:
			for x in [0.0,size.x-6*p]:
				draw_rect(Rect2(x,0,6*p,p),Color.WHITE)
				draw_rect(Rect2(x,size.y-p,6*p,p),Color.WHITE)
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO,size).grow(1.5*p),Color("ffefaa"),false,p)

	func flash() -> void:
		if bounce: bounce.kill()
		sprite.scale = Vector2.ONE * 0.9
		bounce = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bounce.tween_property(sprite,"scale",Vector2.ONE,0.24)

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var modes := ButtonGroup.new()
	melee_tab.text = "近战练习"
	dragon_tab.text = "双拳练习"
	pair_tab.text = "联动练习"
	for tab in [melee_tab,dragon_tab,pair_tab]:
		tab.toggle_mode = true
		tab.button_group = modes
		tab.pressed.connect(_switch_mode.bind(tab))
	back.text = "返回"
	enter.text = "进入练习"
	for action in [melee_tab,dragon_tab,pair_tab,back,enter]:
		add_child(action)
		action.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var primary: bool = action == enter
		var bg := Color("ffbe47") if primary else Color("0d3043")
		var edge := Color("fff5b0") if primary else Color("5796a5")
		var down := Color("17665d") if action.toggle_mode else bg.darkened(0.12)
		action.add_theme_stylebox_override("normal",MENU.frame(bg,edge))
		action.add_theme_stylebox_override("hover",MENU.frame(bg.lightened(0.12),Color("fff3b8")))
		for state in ["pressed","hover_pressed"]:
			action.add_theme_stylebox_override(state,MENU.frame(down,Color("88f9db") if action.toggle_mode else edge))
		var focus := MENU.frame(Color.TRANSPARENT,Color("ffefaa"),false)
		focus.set_expand_margin_all(3)
		action.add_theme_stylebox_override("focus",focus)
		for state in ["","_hover","_pressed","_hover_pressed","_focus"]:
			action.add_theme_color_override("font"+state+"_color",Color("372436") if primary else Color("f1ffff"))
	enter.pressed.connect(_launch)
	back.pressed.connect(_close)
	add_child(note)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.clip_text = true
	note.add_theme_constant_override("outline_size",3)
	note.add_theme_color_override("font_outline_color",Color("081932"))
	_build_weapons(WEAPONS,weapons,true)
	_build_weapons(DRAGON,dragon_cards,false)
	add_child(rhythm)
	_build_pairs()
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)

func _build_weapons(items: Dictionary, cards: Array[Weapon], selectable: bool) -> void:
	var group := ButtonGroup.new()
	for id: String in items:
		var card := Weapon.new()
		card.id = id
		card.accent = items[id][0]
		card.toggle_mode = true
		if selectable:
			card.button_group = group
			card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			card.pressed.connect(_select.bind(cards.size()))
		else:
			card.button_pressed = true
			card.focus_mode = FOCUS_NONE
			card.mouse_filter = MOUSE_FILTER_IGNORE
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			card.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		card.sprite.texture = load(GEAR[id].icon)
		card.sprite.texture_filter = TEXTURE_FILTER_NEAREST
		card.sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.sprite.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(card.sprite)
		card.title.text = GEAR[id].title
		card.title.modulate = card.accent
		card.perk.text = items[id][1]
		card.risk.text = items[id][2]
		card.risk.modulate = Color("ffb69d") if selectable else card.accent.lightened(0.35)
		for label in [card.title,card.perk,card.risk]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.clip_text = true
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_constant_override("line_spacing",0)
			label.mouse_filter = MOUSE_FILTER_IGNORE
			card.add_child(label)
		cards.append(card)
		add_child(card)

func _build_pairs() -> void:
	for pair: Dictionary in COMBOS.PAIRS.values():
		var row := Panel.new()
		add_child(row)
		rows.append(row)
		row.add_theme_stylebox_override("panel",MENU.frame(Color("0c2239ef"),pair.color))
		for id in pair.members:
			var icon := TextureRect.new()
			icon.texture = load(GEAR[id].icon)
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.texture_filter = TEXTURE_FILTER_NEAREST
			icon.tooltip_text = GEAR[id].title
			row.add_child(icon)
		var title := Label.new()
		title.text = pair.title
		title.modulate = pair.color.lightened(0.3)
		row.add_child(title)
		var tip := Label.new()
		tip.text = TIPS[rows.size()-1]
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.clip_text = true
		tip.add_theme_constant_override("line_spacing",0)
		row.add_child(tip)

func open(melee_first := false) -> void:
	show()
	_switch_mode(melee_tab if melee_first else pair_tab)

func open_dragon() -> void:
	show()
	_switch_mode(dragon_tab)

func _switch_mode(tab: Button) -> void:
	tab.button_pressed = true
	if tab == melee_tab:
		note.text = "选一把武器，练习进度不计入存档。"
	elif tab == dragon_tab:
		note.text = "双拳和音响同时装备，练习进度不计入存档。"
	else:
		note.text = "同时装备这三组技能，练习进度不计入存档。"
	for row in rows: row.visible = tab == pair_tab
	for card in weapons: card.visible = tab == melee_tab
	for card in dragon_cards: card.visible = tab == dragon_tab
	rhythm.visible = tab == dragon_tab
	weapons[selected].button_pressed = true
	_layout()
	enter.focus_neighbor_top = enter.get_path_to(weapons[selected] if tab == melee_tab else tab)
	enter.grab_focus()

func _select(index: int) -> void:
	selected = index
	weapons[selected].flash()
	enter.focus_neighbor_top = enter.get_path_to(weapons[selected])
	enter.grab_focus()

func _launch() -> void:
	hide()
	if melee_tab.button_pressed:
		melee.emit(weapons[selected].id)
	elif dragon_tab.button_pressed:
		melee.emit("dragon")
	else:
		play.emit()

func _close() -> void:
	hide()
	cancelled.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _layout() -> void:
	if not is_visible_in_tree() or weapons.size() != WEAPONS.size(): return
	var physical := preload("res://script/boss_hud_layout.gd").display_scale(self)
	# Use display pixels on phones. Preserve room for a complete card when
	# the window shrinks below a normal phone in either orientation.
	var wide := size.x / physical >= 544 or size.y / physical < 440
	var minimum := Vector2(544,306) if wide else Vector2(320,514)
	var ui := minf(maxf(physical,minf(size.x/1100,size.y/760)),minf(size.x/minimum.x,size.y/minimum.y))
	var space := size / ui
	var compact := space.y < 420
	var gap := 8.0 if compact else 12.0
	var w := minf(822 if wide and not pair_tab.button_pressed else 540,space.x-24)
	var header := 42.0 if compact else 48.0
	var help_h := 28.0 if compact else 46.0
	# Fullscreen lives at the top right. Narrow layouts start below it.
	var toolbar := physical / ui
	var top := maxf(gap,56*toolbar - (header+help_h if wide else 0.0))
	var content_h := minf(348 if wide else 416,space.y-2*header-help_h-2*gap-top)
	var total := header*2 + help_h + content_h + gap
	var y := maxf(top,(space.y-total)*0.5)
	var buttons_w := minf(w,space.x - (124*toolbar if y < 52*toolbar else 24))
	var tabs := [melee_tab,dragon_tab,pair_tab]
	var tabs_w := minf(640,buttons_w)
	var width := (tabs_w-2*gap)/3.0
	var tab_size := roundi(17*ui)
	var minimum_size := roundi(10*ui)
	for tab: Button in tabs:
		while tab_size>minimum_size and UiFonts.ui_bold().get_string_size(L10n.text(tab.text),HORIZONTAL_ALIGNMENT_LEFT,-1,tab_size).x > (width-6)*ui:
			tab_size -= 1
	for i in tabs.size():
		var tab: Button = tabs[i]
		var x := (space.x-tabs_w)*0.5+i*(width+gap)
		UiFonts.apply_to_button(tab,tab_size,true)
		tab.position = (Vector2(x,y)*ui).round()
		tab.size = (Vector2(width,header)*ui).round()
	buttons_w = minf(500,buttons_w)
	var half := (buttons_w-gap)*0.5
	for i in 2:
		var action: Button = [back,enter][i]
		var x := (space.x-buttons_w)*0.5 + i*(half+gap)
		UiFonts.apply_to_button(action,roundi((16 if compact else 18)*ui),action == enter)
		action.position = (Vector2(x,y+total-header)*ui).round()
		action.size = (Vector2(half,header)*ui).round()
	UiFonts.apply_to_label(note,roundi(minf(14,w/23)*ui))
	note.position = (Vector2((space.x-buttons_w)*0.5,y+header)*ui).round()
	note.size = (Vector2(buttons_w,help_h)*ui).round()
	var origin := Vector2((space.x-w)*0.5,y+header+help_h)
	if not pair_tab.button_pressed:
		var cards := weapons
		if dragon_tab.button_pressed:
			cards = dragon_cards
			var strip_h := (32.0 if compact else 44.0) if wide else 56.0
			content_h -= gap + strip_h
			rhythm.position = ((origin + Vector2(0,content_h+gap))*ui).round()
			rhythm.size = (Vector2(w,strip_h)*ui).round()
			var caption_size := Vector2(w*0.60,strip_h) if wide else Vector2(w,strip_h*0.58)
			UiFonts.apply_to_label(rhythm.caption,roundi(minf(15,caption_size.x/23)*ui),true)
			rhythm.caption.size = (caption_size*ui).round()
			rhythm.track = Rect2(Vector2(w*0.61,8)*ui,Vector2(w*0.36,strip_h-16)*ui) if wide else Rect2(Vector2(w*0.13,31)*ui,Vector2(w*0.74,15)*ui)
			rhythm.queue_redraw()
		for i in cards.size():
			var extent := Vector2((w-2*gap)/3,content_h) if wide else Vector2(w,(content_h-2*gap)/3)
			var offset := Vector2((extent.x+gap)*i,0) if wide else Vector2(0,(extent.y+gap)*i)
			var card := cards[i]
			card.position = ((origin+offset)*ui).round()
			card.size = (extent*ui).round()
			_layout_weapon(card,ui,wide)
	else:
		_layout_pairs(origin,w,(content_h-2*gap)/3,gap,ui)

func _layout_weapon(card: Weapon, ui: float, wide: bool) -> void:
	var extent := card.size / ui
	var art_w := extent.x if wide else minf(extent.x*0.27,extent.y)
	var art_h := extent.y if not wide else floorf(extent.y*(0.4 if extent.y < 224 else 0.49))
	if wide and dragon_tab.button_pressed: art_h = minf(art_h,maxf(42,extent.y-110))
	card.pixel = maxf(1,roundf(ui*2))
	card.art = Rect2(Vector2.ZERO,Vector2(art_w,art_h)*ui).grow(-2*card.pixel)
	var icon_size := minf(128,minf(art_h,art_w)-8)
	card.sprite.size = (Vector2.ONE*icon_size*ui).round()
	card.sprite.pivot_offset = card.sprite.size*0.5
	card.sprite.position = (card.art.get_center()-card.sprite.pivot_offset).round()
	card.accessibility_name = L10n.text(card.title.text)
	card.accessibility_description = L10n.text(card.perk.text)+" "+L10n.text(card.risk.text)
	var text_w: float = extent.x - (18 if wide else art_w+16)
	var text_h: float = extent.y - (art_h if wide else 0)
	var start := Vector2(9,art_h) if wide else Vector2(art_w+6,0)
	var font := minf(15,minf(text_w/13.3,text_h/8.2))
	var heading := 1.3*font
	if TranslationServer.get_locale().begins_with("zh"):
		font = minf(font,maxf(12,text_w/17.5))
	for label in [card.title,card.perk,card.risk]:
		var title: bool = label == card.title
		UiFonts.apply_to_label(label,roundi(ui*(heading if title else font)),title)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if wide else HORIZONTAL_ALIGNMENT_LEFT
		var h: float = text_h*(0.28 if title else 0.36)
		label.position = (start*ui).round()
		label.size = (Vector2(text_w,h)*ui).round()
		start.y += h
	card.queue_redraw()

func _layout_pairs(origin: Vector2, w: float, h: float, gap: float, ui: float) -> void:
	var icon := minf(46,minf(h*0.62,w*0.106))
	var dx := 20 + icon*2
	var font := minf(15,minf((w-dx-12)/17,h*0.235))
	for i in rows.size():
		var row := rows[i]
		row.position = ((origin+Vector2(0,(h+gap)*i))*ui).round()
		row.size = (Vector2(w,h)*ui).round()
		for j in 2:
			row.get_child(j).size = (Vector2.ONE*icon*ui).round()
			row.get_child(j).position = (Vector2(8+(icon+4)*j,(h-icon)*0.5)*ui).round()
		var title: Label = row.get_child(2)
		var tip: Label = row.get_child(3)
		UiFonts.apply_to_label(title,roundi(font*1.24*ui),true)
		UiFonts.apply_to_label(tip,roundi(font*ui))
		title.position = (Vector2(dx,h*0.16)*ui).round()
		tip.position = (Vector2(dx,h*0.48)*ui).round()
		tip.size = (Vector2(w-dx-10,h*0.46)*ui).round()
