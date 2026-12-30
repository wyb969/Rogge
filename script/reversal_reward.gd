extends CanvasLayer
## One choice from the full build. This never rolls, spends or consumes a draft.
signal claimed

const LAYOUT := preload("res://script/boss_hud_layout.gd")
const SKIN := preload("res://script/summit_menu.gd")
const QUALITY := preload("res://script/card_quality_style.gd")
const PREVIEW := preload("res://script/card_preview.gd")
const PAGE_SIZE := 6
const GOLD := Color("#ffdc82")

var suspended := false
var ids: Array[String] = []
var selected := ""
var cards: Array[Button] = []
var confirm := Button.new()
var previous := Button.new()
var next := Button.new()
var _shade := ColorRect.new()
var _title := Label.new()
var _hint := Label.new()
var _count := Label.new()
var _game: Node
var _page := 0
var _finished := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Cover the equipment bar and mobile inputs, leave SessionMenu above us.
	layer = 145
	hide()
	_shade.color = Color("#061326ea")
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label(_shade,_title,GOLD)
	_label(_shade,_hint,GamePalette.UI_TEXT)
	_label(_shade,_count,GamePalette.UI_TEXT)
	for i in PAGE_SIZE:
		var card := Button.new()
		_button(card,_pick.bind(i))
		cards.append(card)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(icon)
		_label(card,Label.new(),GamePalette.HIT_FLASH_WHITE)
		_label(card,Label.new(),GamePalette.PLAYER_CYAN)
	_button(previous,_turn.bind(-1))
	_button(next,_turn.bind(1))
	_button(confirm,_claim)
	confirm.add_theme_stylebox_override("normal",SKIN.frame(Color("#4a3723"),GOLD))
	confirm.add_theme_color_override("font_color",GOLD)
	get_viewport().size_changed.connect(_fit)
	get_node("/root/SettingsStore").language_changed.connect(_refresh.unbind(1))

func _button(button: Button, action: Callable) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	GamePalette.apply_neutral_button(button)
	# The HUD is measured in CSS pixels. Keep fixed theme padding from
	# truncating the page buttons when the viewport stretches on large screens.
	for style in ["normal","hover","pressed","disabled"]:
		button.get_theme_stylebox(style).set_content_margin_all(3)
	var focus := SKIN.frame(Color.TRANSPARENT,Color.WHITE,false)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus",focus)
	button.pressed.connect(action)
	_shade.add_child(button)

func _label(parent: Control, label: Label, tint: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.modulate = tint
	parent.add_child(label)

func open_reward(game: Node) -> void:
	if _game != null or _finished: return
	_game = game
	show()
	_reload()

func _eligible() -> Array[String]:
	var result: Array[String] = []
	# The draft API handles retired cards and the distinct normal / forge caps.
	for offer in _game.pause_menu.available_upgrades():
		var id := str(offer.id)
		if _game.equipment_panel.get_level(id) > 0 and id not in result:
			result.append(id)
	return result

func _reload() -> void:
	ids = _eligible()
	_page = 0
	selected = ""
	_refresh()
	if ids.is_empty(): confirm.grab_focus()
	else: cards[0].grab_focus()

func _can_choose() -> bool:
	return visible and not suspended and not _finished and is_instance_valid(_game) and not _game.is_queued_for_deletion()

func _turn(direction: int) -> void:
	if not _can_choose(): return
	var to := _page + direction
	if to < 0 or to * PAGE_SIZE >= ids.size(): return
	selected = ""
	_page = to
	_refresh()
	cards[0].grab_focus()

func _pick(index: int) -> void:
	if not _can_choose() or index < 0 or index >= cards.size() or not cards[index].visible: return
	selected = ids[_page * PAGE_SIZE + index]
	_refresh()

func _claim() -> void:
	if not _can_choose() or (not ids.is_empty() and (selected.is_empty() or selected not in ids)): return
	# Recheck after a nested pause or any other queued changes. Never award
	# a substitute, exceed the cap or apply a stale choice twice.
	var live := _eligible()
	if (selected.is_empty() and not live.is_empty()) or (not selected.is_empty() and selected not in live):
		_reload()
		return
	_finished = true
	hide()
	if not selected.is_empty():
		_game._on_upgrade_selected(selected,0)
	claimed.emit()

func _preview(id: String) -> String:
	var stat: String
	if _game.forge.enabled:
		stat = _game.forge.card_preview(id,0,true).get_slice("\n",1)
	else:
		stat = CodexData.draft_line(id,PREVIEW.build(_game,id).rows)
	return L10n.text(_game.equipment_panel.EQUIP_DEFS[id].title) + "  ·  " + stat

func _refresh() -> void:
	if not visible or not is_instance_valid(_game): return
	_title.text = L10n.text("反转胜利")
	_hint.text = L10n.text("选择一张已有卡片，直接升一级")
	if ids.is_empty(): _hint.text = L10n.text("没有可升级的卡片")
	elif not selected.is_empty(): _hint.text = _preview(selected)
	confirm.disabled = not ids.is_empty() and selected.is_empty()
	confirm.text = L10n.text("Continue") if ids.is_empty() else L10n.text("确认升级 +1")
	previous.text = L10n.text("上一页")
	next.text = L10n.text("下一页")
	_count.text = "%d / %d" % [_page + 1,ceili(ids.size()/float(PAGE_SIZE))]
	for control in [previous,next,_count]: control.visible = ids.size() > PAGE_SIZE
	previous.disabled = _page == 0
	next.disabled = (_page + 1) * PAGE_SIZE >= ids.size()
	for i in PAGE_SIZE:
		var index := _page * PAGE_SIZE + i
		var card := cards[i]
		card.visible = index < ids.size()
		if not card.visible:
			card.remove_meta(&"id")
			continue
		var id := ids[index]
		var def: Dictionary = _game.equipment_panel.EQUIP_DEFS[id]
		var rank: int = _game.equipment_panel.get_level(id)
		var tint: Color = QUALITY.COLORS[QUALITY.tier_for(rank+1)] if _game.forge.enabled else GamePalette.PLAYER_CYAN
		var chosen := id == selected
		var edge := GOLD if chosen else tint.darkened(0.34)
		var fill := Color("#483626") if chosen else Color("#0b2138")
		card.add_theme_stylebox_override("normal",SKIN.frame(fill,edge))
		card.add_theme_stylebox_override("hover",SKIN.frame(fill.lightened(0.10),GOLD if chosen else tint))
		card.set_meta(&"id",id)
		var icon: TextureRect = card.get_child(0)
		icon.texture = load(def.icon)
		preload("res://script/visual_style.gd").style_icon(icon,id)
		card.get_child(1).text = L10n.text(def.title)
		card.get_child(2).text = "Lv.%d → %d" % [rank,rank+1]
		card.get_child(2).modulate = tint
	_fit()

func _place(label: Label, at: Vector2, area: Vector2, px: float) -> void:
	var n := maxi(1,roundi(px))
	var font := UiFonts.ui_bold()
	while n > 1 and (font.get_height(n)>area.y or font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,n).x>area.x-2):
		n -= 1
	UiFonts.apply_to_label(label,n,true)
	label.position = at.round()
	label.size = area.round()

func _fit() -> void:
	if not visible or not is_instance_valid(_game): return
	var ui := LAYOUT.display_scale(self)
	var vp := get_viewport().get_visible_rect().size
	var safe_top := 50*ui
	var height := vp.y-safe_top
	var cols := 3 if vp.x >= 560*ui or height < 335*ui else 2
	var amount := mini(PAGE_SIZE, ids.size() - _page*PAGE_SIZE)
	var rows := ceili(amount/float(cols))
	var w := minf((760 if cols==3 else 498)*ui,vp.x-24*ui)
	var gap := 10*ui
	var head := (46 if height < 245*ui else (54 if height < 350*ui else 78))*ui
	var cell := Vector2((w-gap*(cols-1))/cols,minf(158*ui,(height-head-70*ui-gap*(rows-1))/maxi(1,rows)))
	var h := head+rows*cell.y+maxi(0,rows-1)*gap+58*ui
	var top := safe_top+(height-h)*0.5
	_place(_title,Vector2(0,top),Vector2(vp.x,head*0.46),minf(26*ui,head*0.36))
	_place(_hint,Vector2(12*ui,top+head*0.46),Vector2(vp.x-24*ui,head*0.46),minf(16*ui,head*0.24))
	for i in amount:
		var card := cards[i]
		var row := floori(i/float(cols))
		var row_count := mini(amount-row*cols,cols)
		var x := vp.x*0.5-((row_count-1)*gap+row_count*cell.x)*0.5+(i%cols)*(cell.x+gap)
		card.position = Vector2(x,top+head+row*(cell.y+gap)).round()
		card.size = cell.round()
		var icon: TextureRect = card.get_child(0)
		var side := cell.y < 108*ui and cell.x > 128*ui
		var size_px := minf(66*ui,cell.y-16*ui if side else cell.y*0.41)
		if side: size_px = minf(size_px,cell.x*0.29)
		icon.size = Vector2.ONE*roundf(size_px)
		icon.position = Vector2(9*ui,(cell.y-size_px)*0.5).round() if side else Vector2((cell.x-size_px)*0.5,cell.y*0.07).round()
		var left := (size_px+12*ui) if side else 4*ui
		var line := minf(25*ui,cell.y*(0.39 if side else 0.23))
		var area := Vector2(cell.x-left-4*ui,line)
		var at := Vector2(left,cell.y*0.5-line if side else (cell.y+size_px)*0.5-line)
		_place(card.get_child(1),at,area,minf(17*ui,line*0.76))
		_place(card.get_child(2),at+Vector2.DOWN*line,area,minf(15*ui,line*0.7))
	var footer := minf(w,460*ui)
	var y := top+h-44*ui
	var first := (vp.x-footer)*0.5
	_place(_count,Vector2(first+footer*0.216,y),Vector2(footer*0.166,44*ui),14*ui)
	for button in [previous,next,confirm]:
		UiFonts.apply_to_button(button,roundi(minf(15*ui,footer*0.042)),true)
		button.size = Vector2(footer*(0.378 if button==confirm else 0.216),44*ui).round()
	previous.position = Vector2(first,y).round()
	next.position = Vector2(first+footer*0.382,y).round()
	confirm.position = Vector2(first+footer*0.622 if previous.visible else (vp.x-confirm.size.x)*0.5,y).round()
