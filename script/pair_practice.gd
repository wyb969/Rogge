extends Control

signal play
signal cancelled
const COMBOS := preload("res://script/equipment_combos.gd")
const GEAR := preload("res://script/equipment_panel.gd").EQUIP_DEFS
const MENU := preload("res://script/summit_menu.gd")
const TIPS := ["移动瞄准反弹光弦", "黑洞消散时落雷", "冲刺引爆身后毒雾"]
var heading := Label.new()
var note := Label.new()
var back := Button.new()
var enter := Button.new()
var rows: Array[Panel] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for item in [heading, note, back, enter]:
		add_child(item)
	heading.text = "联动练习"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.text = "同时装备这三组技能，练习进度不计入存档。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate = Color("#c8e4ef")
	back.text = "返回"
	enter.text = "进入练习"
	for action in [back,enter]:
		var bg := Color("#163646") if action==back else Color("#126052")
		action.add_theme_stylebox_override("normal", MENU.frame(bg,Color("#8ed0ce")))
		action.add_theme_stylebox_override("hover", MENU.frame(bg.lightened(0.12),Color("#fff3b8")))
	enter.pressed.connect(func(): hide(); play.emit())
	back.pressed.connect(_close)
	for pair: Dictionary in COMBOS.PAIRS.values():
		var row := Panel.new()
		add_child(row)
		rows.append(row)
		row.add_theme_stylebox_override("panel",MENU.frame(Color("#0c2239ef"),pair.color))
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
		row.add_child(tip)
	resized.connect(_layout)

func open() -> void:
	show()
	_layout()
	enter.grab_focus()

func _close() -> void:
	hide()
	cancelled.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _layout() -> void:
	if not visible: return
	var ui := minf(size.y/505.0, size.x/352.0)
	var w := minf(532*ui,size.x-24*ui)
	var origin := (size-Vector2(w,410*ui))/2 + Vector2(0,14*ui)
	UiFonts.apply_to_label(heading,roundi(25*ui),true)
	heading.position = origin
	heading.size = Vector2(w,38*ui)
	UiFonts.apply_to_label(note,roundi(14*ui))
	note.position = origin+Vector2(0,40*ui)
	note.size = Vector2(w,41*ui)
	for i in rows.size():
		var row := rows[i]
		row.position = origin+Vector2(0,86+89*i)*ui
		row.size = Vector2(w,80*ui)
		for j in 2:
			row.get_child(j).size = Vector2.ONE*35*ui
			row.get_child(j).position = Vector2(10+39*j,22)*ui
		var title: Label = row.get_child(2)
		var tip: Label = row.get_child(3)
		UiFonts.apply_to_label(title,roundi(17*ui),true)
		UiFonts.apply_to_label(tip,roundi(14*ui))
		title.position = Vector2(96,10)*ui
		tip.position = Vector2(96,33)*ui
		tip.size = Vector2(w-104*ui,40*ui)
	for i in 2:
		var action: Button = [back,enter][i]
		UiFonts.apply_to_button(action,roundi(18*ui))
		action.position = origin+Vector2((w+12*ui)*0.5*i,362*ui)
		action.size = Vector2((w-12*ui)*0.5,48*ui)
