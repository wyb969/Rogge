extends Control
## Opt-in sparring selector. Portraits reuse the game's pixel atlases.
signal chosen(mode: StringName)
signal back

const SKIN := preload("res://script/summit_menu.gd")
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const TITLES := ["潮汐巨象","雷鬃狮王","苍风双隼","熔岩玄龟"]
const TIPS := ["回潮时换道","落雷前变向","留意侧翼俯冲","内外圈交替"]
const ART := [["tide"],["thunder"],["wind-ranged","wind-melee"],["aegis"]]
const HUES := [Color("#65d0e9"),Color("#f7cd64"),Color("#aec6ff"),Color("#ff9560")]
var reverse_mode := false
const SKILLS := preload("res://script/reversal_controls.gd").SKILLS
var portraits := ART
var cards: Array[Button] = []
var headline: Label
var loadout: Label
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
	loadout = _label(self,"15级 · 五连鞭套装 · 自选对手",Color("#bdd9ed"))
	tip = _label(self,"半血后免控，蓝盾破碎时增伤25%。",Color("#d6edf8"))
	var hues := HUES
	var titles := TITLES
	if reverse_mode:
		headline.text = L10n.text("首领反转")
		loadout.text = L10n.text("练习必出反面 · 正式冒险正反各半")
		tip.text = L10n.text("化身首领，击败对手后选一张卡升一级。")
		portraits = [["lizard"],["knight"]] + ART
		titles = ["狂奔巨蜥","钢铁骑士"] + TITLES
		hues = [Color("#adeb9b"),Color("#f4c287")] + HUES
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
	_style(exit_button,Color("#81a8bd"))
	exit_button.text = L10n.text("返回主菜单")
	exit_button.pressed.connect(func(): hide(); back.emit())
	resized.connect(_layout)
	_layout()

func open(selected := 0) -> void:
	show()
	_layout()
	cards[selected].grab_focus()

func _pick(i: int) -> void:
	if not is_visible_in_tree(): return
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
	var card_size := Vector2((w-(cols-1)*gap)/cols,(h-156*text_scale-(rows-1)*gap)/rows)
	_place(headline,Vector2(0,top),Vector2(size.x,36*text_scale),24*text_scale,true)
	_place(loadout,Vector2(0,top+36*text_scale),Vector2(size.x,24*text_scale),14*text_scale)
	for i in cards.size():
		var card := cards[i]
		card.size = card_size.round()
		card.position = Vector2(start+(i%cols)*(card_size.x+gap),top+72*text_scale+(i/cols)*(card_size.y+gap)).round()
		var font := minf(text_scale,card_size.x/147.0)
		if reverse_mode: font = minf(font,card_size.y/112.0)
		var footer := 61.0*font
		_place(card.get_child(0),Vector2(0,card_size.y-footer),Vector2(card_size.x,27*font),17*font,true)
		_place(card.get_child(1),Vector2(0,card_size.y-33*font),Vector2(card_size.x,23*font),12*font)
		var twin: bool = portraits[i].size()==2
		var side := minf(card_size.x*(0.60 if twin else 0.90),(card_size.y-footer-4*font)/(1.14 if twin else 1.0))
		for n in portraits[i].size():
			var sprite: TextureRect = card.get_child(n+2)
			sprite.size = Vector2.ONE*side
			sprite.position = (Vector2(card_size.x,card_size.y-footer)-sprite.size)*0.5
			if twin: sprite.position += Vector2(side*0.29,side*0.07)*(2*n-1)
	_place(tip,Vector2(0,top+h-78*text_scale),Vector2(size.x,25*text_scale),13*text_scale)
	UiFonts.apply_to_button(exit_button,roundi(14*text_scale),true)
	exit_button.size = Vector2(140,42)*text_scale
	exit_button.position = Vector2((size.x-exit_button.size.x)*0.5,top+h-exit_button.size.y-2*text_scale)
