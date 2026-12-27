extends Control

signal practice
const LOGO := [
	["########.", "#########","###...###","###...###","########.","#######..","###.###..","###..###.","###...###"],
	["..#####..",".#######.","###...###","###...###","###...###","###...###","###...###",".#######.","..#####.."],
	["..#######",".########","###......","###......","###.#####","###..####","###...###",".########","..######."],
	["########","########","###.....","###.....","#######.","###.....","###.....","########","########"]
]
const ICONS := {
	"StartButton": ["..#......","..##.....","..###....","..####...","..#####..","..####...","..###....","..##.....","..#......"],
	"Practice": ["#.......#","##.....##",".##...##.","..##.##..","...###...",".#.###.#.","..##.##..",".#.#.#.#.","#.......#"],
	"CodexButton": [".........","###...###","####.####","#..###..#","#..#.#..#","#..#.#..#","####.####","...###...","........."],
	"SettingButton": ["...###...",".#.###.#.","#########",".##...##.","###.#.###",".##...##.","#########",".#.###.#.","...###..."]
}
@onready var box: Control = $VBoxContainer
@onready var title: Label = $VBoxContainer/TitleLabel
@onready var controls: Label = $VBoxContainer/ControlsHint
var practice_button := Button.new()
var shuo_button := Button.new()
var demon_button := Button.new()
var lantern_button := Button.new()
var language := Button.new()
var mark := TextureRect.new()

func _ready() -> void:
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title.text = ""
	title.mouse_filter = MOUSE_FILTER_IGNORE
	mark.texture = _wordmark()
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	title.add_child(mark)
	mark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	practice_button.name = "Practice"
	practice_button.text = "战斗练习"
	box.add_child(practice_button)
	practice_button.pressed.connect(func(): practice.emit())
	shuo_button.name = "ShuoPursuit"
	shuo_button.text = "朔 · 追击"
	box.add_child(shuo_button)
	demon_button.name = "InnerDemon"
	demon_button.text = "心魔"
	box.add_child(demon_button)
	lantern_button.name = "LanternTrial"
	lantern_button.text = "弹幕试炼"
	lantern_button.visible = preload("res://script/lantern_trial.gd").supported()
	box.add_child(lantern_button)
	language.name = "Language"
	box.add_child(language)
	language.pressed.connect(func(): SettingsStore.set_language("en" if SettingsStore.language=="zh_CN" else "zh_CN"))
	SettingsStore.language_changed.connect(_refresh)
	controls.add_theme_color_override("font_color",Color("#c6e2ec"))
	controls.add_theme_color_override("font_outline_color", Color("#081932"))
	controls.add_theme_constant_override("outline_size",3)
	controls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)

func configure() -> void:
	box.get_node("CodexButton").text = "技能图鉴"
	for button in box.get_children():
		if not button is Button: continue
		if ICONS.has(button.name):
			var rows: Array = ICONS[button.name]
			var icon := Image.create(9,9,false,Image.FORMAT_RGBA8)
			for y in 9:
				for x in 9:
					if rows[y][x] == "#": icon.set_pixel(x,y,Color.WHITE)
			button.icon = ImageTexture.create_from_image(icon)
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style(button)
	box.move_child(practice_button,2)
	box.move_child(shuo_button,3)
	box.move_child(demon_button,4)
	box.move_child(lantern_button,5)
	_refresh(SettingsStore.language)
	box.get_node("StartButton").grab_focus()

static func _wordmark() -> ImageTexture:
	# Render the custom letterforms once. Amber bevels, dark extrusion, ivory tops.
	var result := Image.create(114,29,false,Image.FORMAT_RGBA8)
	var masks: Array[Rect2i] = []
	var origin := 5
	for letter in [0,1,2,2,3]:
		for y in 9:
			for x in LOGO[letter][y].length():
				if LOGO[letter][y][x] == "#":
					masks.append(Rect2i(origin+x*2-(y/3),3+y*2,2,2))
		origin += 22
	for rect in masks:
		result.fill_rect(Rect2i(rect.position-Vector2i(3,3),Vector2i(8,12)), Color("#061128"))
	for rect in masks:
		result.fill_rect(Rect2i(rect.position-Vector2i(2,2), Vector2i(6,10)), Color("#48223b"))
	for rect in masks:
		result.fill_rect(Rect2i(rect.position-Vector2i(1,1), Vector2i(4,7)), Color("#c35c32"))
	var ramp := ["#fffff2","#fffbd6","#fff5bf","#ffefaf","#ffe797","#ffd35f","#ffc349","#ffae35","#ff9432"]
	for rect in masks:
		result.fill_rect(rect,Color(ramp[(rect.position.y-3)/2]))
	for y in range(3,21):
		for x in range(2,112):
			if result.get_pixel(x,y).r > 0.98 and result.get_pixel(x,y-1).r < 0.98:
				result.set_pixel(x,y,Color("#ffffef"))
	return ImageTexture.create_from_image(result)

static func frame(background: Color, edge: Color, raised: bool = true) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = background
	skin.border_color = edge
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(6)
	skin.corner_detail = 1
	skin.anti_aliasing = false
	if raised:
		skin.shadow_color = Color("#031020")
		skin.shadow_size = 2
		skin.shadow_offset = Vector2(0,3)
	return skin

func _style(button: Button) -> void:
	var start := button.name == &"StartButton"
	var small := button == language or button.name == &"DebugButton"
	var fg := Color("#372436") if start else Color("#f1ffff")
	var edge := Color("#fff5b0") if start else Color("#5796a5")
	var bg := Color("#ffbe47") if start else Color("#0d3043ee")
	if small:
		bg = Color("#081f33cc")
		edge = Color("#53738399")
	button.texture_filter = TEXTURE_FILTER_NEAREST
	button.add_theme_stylebox_override("normal",frame(bg,edge,not small))
	button.add_theme_stylebox_override("hover",frame(bg.lightened(0.16),Color("#fff2b2")))
	button.add_theme_stylebox_override("pressed",frame(bg.darkened(0.14),edge,false))
	var focus := frame(Color.TRANSPARENT,Color("#ffefaa"),false)
	focus.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus",focus)
	for state in ["", "_hover", "_pressed", "_focus"]:
		button.add_theme_color_override("font"+state+"_color", fg)
		button.add_theme_color_override("icon"+state+"_color", fg if start else Color("#79f4dd"))

func _refresh(lang: String) -> void:
	language.text = "EN" if lang == "zh_CN" else "简体中文"
	_layout()

func _place(item: Control, center: Vector2, extent: Vector2, font_size: float) -> void:
	item.custom_minimum_size = extent.round()
	if item is Button:
		var primary := item.name == &"StartButton"
		UiFonts.apply_to_button(item,roundi(font_size),primary)
		item.add_theme_constant_override("icon_max_width",roundi(font_size))
		item.add_theme_constant_override("h_separation",roundi(font_size*0.55))
		if item.icon:
			var width := item.get_theme_font("font").get_string_size(L10n.text(item.text),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(font_size)).x
			var margin := maxf(2,roundf((extent.x-width-font_size*1.55)*0.5))
			for state in ["normal","pressed","hover"]:
				item.get_theme_stylebox(state).content_margin_left = margin
	elif item == controls:
		UiFonts.apply_to_label(item,roundi(font_size))
	item.size = extent.round()
	item.position = (center-item.size*0.5).round()

func _layout() -> void:
	if not is_node_ready() or not box.has_node("CodexButton"): return
	var ui := preload("res://script/boss_hud_layout.gd").display_scale(self)
	var tall := size.y > size.x*1.1
	var unit := minf(size.y/600.0, size.x/870.0)
	if tall: unit = minf(size.x/452.0,size.y/795.0)
	var mid := size.x * (0.5 if tall else 0.238)
	var y := minf(size.y*0.50,size.y-498*unit) if tall else size.y*0.195
	var w := 304*unit
	var h := maxf(46*unit, minf(44*ui,62*unit))
	var label := 18.0*unit
	_place(title,Vector2(mid,y),Vector2(385,99)*unit,0)
	var first := y+112*unit
	var gap := 12*unit
	var start_h := maxf(58*unit, h)
	_place(box.get_node("StartButton"),Vector2(mid,first),Vector2(w,start_h),24*unit)
	var second := first + (start_h+h)*0.5+gap
	_place(practice_button,Vector2(mid,second),Vector2(w,h),label+2*unit)
	var third := second+h+gap
	var trials := [shuo_button, demon_button]
	if lantern_button.visible: trials.append(lantern_button)
	var step := (w + gap) / trials.size()
	var trial_font := 14.0 * unit if trials.size() == 3 and SettingsStore.language == "en" else label
	for i in trials.size():
		_place(trials[i], Vector2(mid + (i - (trials.size()-1)*0.5)*step, third), Vector2(step-gap, h), trial_font)
	third += h+gap
	_place(box.get_node("CodexButton"),Vector2(mid-(w+gap)*0.25,third),Vector2((w-gap)/2,h),label)
	_place(box.get_node("SettingButton"),Vector2(mid+(w+gap)*0.25,third),Vector2((w-gap)/2,h),label)
	var touch := DisplayServer.is_touchscreen_available() or tall
	controls.text = "左侧摇杆移动   右侧冲刺" if touch else "↑ ↓ ← → 方向键移动   Shift 冲刺\nE 技能   Q 切换"
	var hint_h := (40 if touch else 62)*unit
	_place(controls,Vector2(mid,third+h/2+gap+hint_h/2),Vector2(410*unit,hint_h),16*unit)
	var corner := clampf(ui,unit*0.84,unit*1.32)
	_place(box.get_node("DebugButton"),size-Vector2(51,30)*corner,Vector2(76,38)*corner,13*corner)
	_place(language,Vector2(size.x-110*ui,28*ui),Vector2(78,40)*ui,14*ui)
