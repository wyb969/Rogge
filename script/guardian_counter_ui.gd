extends CanvasLayer
## One shared view per encounter, including the two falcons. The encounter
## supplies the roll. Resizing, translation and reopening never change it.
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const TITLES := ["潮汐巨象","雷鬃狮王","苍风双隼","熔岩玄龟"]
const NAMES := ["召唤克制","元素克制","控制克制","距离克制"]
const IMMUNITY := ["火焰免疫","冰霜免疫","雷电免疫"]
const RESIST := GamePalette.HURT_FLASH_RED
const WEAKNESS := Color("#91e4ff")

var panel := ColorRect.new()
var heading := Label.new()
var resist := Label.new()
var effect := Label.new()
var _stage := 0
var _kind := -1
var _immunity := 0
var _preview := false
var _coin := false

static func rule(kind: int, immunity: int, compact := false) -> Array:
	match kind:
		0: return [L10n.text("召唤物 −30%"),L10n.text("冷兵器") + " +30%" if compact else L10n.text("冷兵器 +30%")]
		1: return [L10n.text(IMMUNITY[immunity]),L10n.text("无属性 +100%")]
		2: return [L10n.text("控制无效"),L10n.text("每次回血 5%") if compact else L10n.text("每次控制或摔击回血 5%")]
		_: return [L10n.text("远程 −30%") if compact else L10n.text("投射物和激光 −30%"),L10n.text("近战 +30%")]

static func effect_color(kind: int) -> Color:
	return GamePalette.HEAL_TEXT if kind == 2 else WEAKNESS

static func fit_text(item: Label, box: Rect2, height: float, bold := false) -> void:
	var font := UiFonts.ui_bold() if bold else UiFonts.ui()
	var px := maxi(1,roundi(height))
	var width := floorf(box.size.x)-2
	while px>1 and font.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
		px -= 1
	UiFonts.apply_to_label(item,px,bold)
	item.position = box.position.round()
	item.size = box.size.round()

func _ready() -> void:
	hide()
	panel.color = Color(GamePalette.INK,0.88)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	for item: Label in [heading,resist,effect]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.clip_text = true
		panel.add_child(item)
	heading.modulate = GamePalette.WEATHER_SUN
	resist.modulate = RESIST
	get_viewport().size_changed.connect(_layout)

func clear() -> void:
	_kind = -1
	hide()

func present(stage: int, kind: int, immunity: int, preview: bool, coin := false) -> void:
	if stage < 3 or stage > 6 or kind < 0 or kind >= NAMES.size() or (kind == 1 and (immunity < 0 or immunity >= IMMUNITY.size())):
		clear()
		return
	if visible and _stage == stage and _kind == kind and _immunity == immunity and _preview == preview and _coin == coin:
		return
	_stage = stage
	_kind = kind
	_immunity = immunity
	_preview = preview
	_coin = coin
	layer = 116 if coin else 91
	show()
	refresh_language()

func refresh_language() -> void:
	if _kind < 0: return
	heading.text = L10n.text(TITLES[_stage-3]) + "  ·  " + L10n.text(NAMES[_kind])
	effect.modulate = effect_color(_kind)
	_layout()

func _layout() -> void:
	if _kind < 0: return
	var ui := LAYOUT.display_scale(self)
	var vp := get_viewport().get_visible_rect().size / ui
	var stacked := not _preview and vp.x < 600
	var pair := rule(_kind,_immunity,stacked)
	resist.text = pair[0]
	effect.text = pair[1]
	# Match reversal_coin's safe area. Never cover the last line of its
	# tails caption, even on a shallow landscape phone.
	var coin_unit := minf(1.55,minf(vp.x/320.0,(vp.y-50.0)/280.0))
	var clearance := (vp.y-50.0)*0.5 - 116.0*coin_unit
	heading.visible = _preview and (not _coin or clearance >= 48)
	var width := minf(vp.x-24.0,330.0)
	var height := 40.0 if heading.visible else 24.0
	var at := Vector2.ZERO
	if _coin:
		height = minf(height,clearance-2.0)
		at = Vector2((vp.x-width)*0.5,vp.y-(height+clearance)*0.5)
	elif stacked:
		# Above the stage clock, to the right of the 128px toolbar.
		width = minf(155,vp.x*0.5-76)
		height = 40.0
		at = Vector2(vp.x-width-8,8)
	elif _preview:
		# Use the vacant boss row for the six-second warning.
		width = minf(width,vp.x-604) if vp.x >= 832 else width
		height = 36.0
		at = Vector2((vp.x-width)*0.5,56 if vp.x >= 832 else LAYOUT.header_top(self)+109)
	else:
		# Keep both health bars unobstructed, even for the falcons.
		width = 276
		at = Vector2(vp.x-width-12,57)
	panel.position = (at*ui).round()
	panel.size = (Vector2(width,height)*ui).round()
	var row := height*0.5 if stacked or heading.visible else height
	var px := minf(14 if _preview else 12,row*0.74)*ui
	if heading.visible:
		fit_text(heading,Rect2(0,0,width*ui,row*ui),px,true)
	if stacked:
		fit_text(resist,Rect2(0,0,width*ui,row*ui),px)
		fit_text(effect,Rect2(0,row*ui,width*ui,row*ui),px)
	else:
		var y := (height-row)*ui
		var line := (width-12)*ui
		var font := UiFonts.ui()
		var a := font.get_string_size(resist.text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(px)).x
		var b := font.get_string_size(effect.text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(px)).x
		var ratio := a/maxf(1,a+b)
		var left := line*ratio
		fit_text(resist,Rect2(4*ui,y,left,row*ui),px)
		fit_text(effect,Rect2(left+8*ui,y,line-left,row*ui),px)
