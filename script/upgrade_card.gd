extends PanelContainer

signal selected(upgrade_id: String)
var upgrade_id: String = ""
var hover_tween: Tween
var _press_at := Vector2.ZERO
var _tracking_press := false
var _dragged := false

const CARD_SIZE: = Vector2(190, 307.42)
const QUALITY := preload("res://script/card_quality_style.gd")
var stats_label: RichTextLabel
var forge_draft := false
var rarity_label: Label
var combo_label: Label
var _accent := GamePalette.PLAYER_CYAN
var _ui := 1.0
const COMBOS := preload("res://script/equipment_combos.gd")
var rarity_color := GamePalette.PLAYER_DAMAGE_WHITE

@onready var title_label: Label = $VBoxContainer / TitleLabel
@onready var desc_label: RichTextLabel = $VBoxContainer / DescLabel
@onready var icon: TextureRect = $VBoxContainer / Icon

func _ready() -> void :
	# Keep readable card panels after removing the old global recoloring theme.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var style := preload("res://script/painted_ui.gd").TIDE_ACCENT.duplicate()
	for side in ["left","right","top","bottom"]: style.set("content_margin_"+side,0)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	call_deferred("_init_pivot")

	mouse_entered.connect(_on_mouse_enter)
	mouse_exited.connect(_on_mouse_exited)

	_configure_labels()
	stats_label = RichTextLabel.new()
	stats_label.bbcode_enabled = true
	stats_label.fit_content = false
	stats_label.scroll_active = false
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$VBoxContainer.add_child(stats_label)
	rarity_label = Label.new()
	rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rarity_label.hide()
	$VBoxContainer.add_child(rarity_label)
	combo_label = Label.new()
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.add_theme_color_override("font_color", GamePalette.INK)
	combo_label.hide()
	$VBoxContainer.add_child(combo_label)

func _configure_labels() -> void :
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	L10n.title_overflow(title_label)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.custom_minimum_size.y = 40
	UiFonts.apply_to_label(title_label, 16)

	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_label.custom_minimum_size = Vector2(CARD_SIZE.x - 24.0, 0.0)
	desc_label.fit_content = false
	_style_description(14)

	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	$VBoxContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(data: Dictionary):
	upgrade_id = data["id"]
	forge_draft = data.has("tier")
	var tier := int(data.get("tier", -1))
	rarity_color = QUALITY.COLORS[clampi(tier, 0, 3)] if tier >= 0 else GamePalette.PLAYER_DAMAGE_WHITE
	var group: String = data.get("combo", "")
	_accent = COMBOS.color_for(group) if not group.is_empty() else data.get("rank_color", GamePalette.PLAYER_CYAN)
	combo_label.visible = not group.is_empty() or data.get("awakening",false)
	if combo_label.visible:
		var strip := StyleBoxFlat.new()
		strip.bg_color = _accent.lightened(0.38)
		strip.set_content_margin_all(0)
		combo_label.add_theme_stylebox_override("normal", strip)
		if data.get("awakening",false):
			combo_label.text = "Lv.9 " + L10n.text("觉醒")
		else:
			var title: String = COMBOS.PAIRS[group].title if COMBOS.PAIRS.has(group) else "激活组合"
			if group == "fists": title = COMBOS.FIST_TITLE
			if group == "sky_atlas": title = COMBOS.SUMMON_TITLE
			if group == "five_whips": title = COMBOS.WHIP_TITLE
			if group == "wildfire": title = COMBOS.WILDFIRE_TITLE
			combo_label.text = "+ " + L10n.text(title)
	rarity_label.visible = tier >= 0
	if tier >= 0:
		rarity_label.text = QUALITY.tier_name(tier)
		rarity_label.add_theme_color_override("font_color", rarity_color)
	title_label.add_theme_color_override("font_color", rarity_color)
	stats_label.add_theme_color_override("default_color", _accent.lightened(0.42))

	title_label.tooltip_text = L10n.text(str(data.get("title", "")))
	# Keep the rank comparison visible instead of truncating it after a long name.
	title_label.text = title_label.tooltip_text.split(" · ")[0]
	title_label.max_lines_visible = 1
	var tip := str(data.get("tip", data.get("short_desc", "")))
	tooltip_text = title_label.tooltip_text+"\n"+tip+"\n"+str(data.get("desc",""))
	desc_label.text = str(data.get("short_desc",CodexData.summary(upgrade_id)))
	stats_label.text = str(data.get("draft_line",CodexData.draft_line(upgrade_id,data.get("rows",[]))))
	stats_label.show()
	icon.texture = load(data["icon"])
	preload("res://script/visual_style.gd").style_icon(icon, upgrade_id)
	set_display_width(CARD_SIZE.x)

func _make_custom_tooltip(for_text: String) -> Object:
	return L10n.tooltip(for_text, self)

func set_display_width(width: float, ui_scale: float = 1.0, compact: bool = false) -> void:
	set_display_size(Vector2(width,CARD_SIZE.y*ui_scale),ui_scale,compact)

func set_display_size(dimensions: Vector2, ui: float, row_layout: bool) -> void:
	custom_minimum_size = dimensions
	size = dimensions
	pivot_offset = size*0.5
	_ui = ui
	var narrow := dimensions.x/ui < 160
	var padding := (6.0 if narrow else 12.0)*ui
	var text_width := dimensions.x-padding*2
	var icon_size := (40.0 if narrow else 72.0)*ui
	var title_height := (19.0 if narrow else 24.0)*ui
	var stat_height := (42.0 if forge_draft else 22.0) * ui
	# Reserve the same header space on every card so the artwork stays aligned.
	var ribbon := (18.0 if narrow else 22.0)*ui
	if combo_label.visible:
		var label_font := maxi(1,int((9 if narrow else 12)*ui))
		while label_font > int(7*ui) and UiFonts.ui_bold().get_string_size(combo_label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,label_font).x > text_width:
			label_font -= 1
		UiFonts.apply_to_label(combo_label,label_font,true)
		combo_label.position = Vector2(padding,7*ui)
		combo_label.size = Vector2(text_width,ribbon-3*ui)
	var body_height := minf((119 if narrow else 96)*ui,dimensions.y-ribbon-icon_size-title_height-stat_height-32*ui)
	var block_height := icon_size+8*ui+title_height+stat_height+8*ui+body_height
	var top := ribbon+maxf(8*ui,(dimensions.y-ribbon-block_height)*0.5)
	if rarity_label.visible:
		UiFonts.apply_to_label(rarity_label, int((9 if narrow else 12)*ui), true)
		rarity_label.position = Vector2(padding,4*ui+ribbon)
	var title_size := int((14 if narrow else 18)*ui)
	while title_size>int(8*ui) and UiFonts.ui_bold().get_string_size(title_label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,title_size).x>text_width: title_size-=1
	UiFonts.apply_to_label(title_label,title_size,true)
	for label in [title_label,desc_label,stats_label]: label.custom_minimum_size=Vector2.ZERO
	title_label.position=Vector2(padding,top+icon_size+8*ui)
	title_label.size=Vector2(text_width,title_height)
	stats_label.position=title_label.position+Vector2(0,title_height)
	stats_label.size=Vector2(text_width,stat_height)
	stats_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	UiFonts.apply_to_label(stats_label,int((9 if narrow else 12)*ui))
	stats_label.add_theme_font_override("normal_font",UiFonts.ui_bold())
	var stat_font:=int((12 if narrow else 15)*ui)
	while stat_font>int(8*ui) and UiFonts.ui_bold().get_multiline_string_size(stats_label.get_parsed_text(),HORIZONTAL_ALIGNMENT_LEFT,-1,stat_font).x>text_width: stat_font-=1
	stats_label.add_theme_font_size_override("normal_font_size",stat_font)
	desc_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc_label.position=stats_label.position+Vector2(0,stat_height+8*ui)
	desc_label.size=Vector2(text_width,body_height)
	desc_label.add_theme_constant_override("line_separation",maxi(1,int(ui)))
	_style_description(int((12 if narrow else 16)*ui))
	_fit_description.call_deferred(ui)
	icon.custom_minimum_size=Vector2.ZERO
	icon.size=Vector2.ONE*icon_size
	icon.position=Vector2((dimensions.x-icon_size)*0.5,top)
	queue_redraw()

func _draw() -> void:
	if not is_node_ready() or icon.texture == null: return
	var center := icon.get_rect().get_center()
	var radius := icon.size.x * 0.55
	var ink := Color(GamePalette.INK,0.46)
	draw_circle(center, radius, ink)
	draw_arc(center, radius, 0, TAU, 12, Color(_accent,0.48), 1.4*_ui)
	for side: int in [-1,1]:
		var point := center + Vector2.RIGHT*side*(radius+4*_ui)
		draw_line(point,Vector2(center.x+side*size.x*0.36,center.y),Color(_accent,0.52),_ui)
		draw_arc(point,2.5*_ui,0,TAU,4,_accent,1.5*_ui)
	var strip := stats_label.get_rect().grow(2*_ui)
	draw_rect(strip,ink)
	for corner: Vector2 in [strip.position, strip.end]:
		var sign_x := 1 if corner.x < size.x*0.5 else -1
		draw_line(corner, corner+Vector2.RIGHT*sign_x*12*_ui, _accent, _ui)

func _fit_description(ui: float) -> void:
	if not is_instance_valid(desc_label) or not is_equal_approx(ui, _ui): return
	var stat_size := stats_label.get_theme_font_size("normal_font_size")
	while stat_size>int(7*ui) and stats_label.get_content_height()>stats_label.size.y+1:
		stat_size-=1
		stats_label.add_theme_font_size_override("normal_font_size",stat_size)
	var font_size:=desc_label.get_theme_font_size("normal_font_size")
	while font_size>int(8*ui) and desc_label.get_content_height()>desc_label.size.y+1:
		font_size-=1
		_style_description(font_size)

func _on_selected_pressed():
	selected.emit(upgrade_id)

func _gui_input(event: InputEvent) -> void :
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _tracking_press and event.position.distance_to(_press_at) > 10.0:
			_dragged = true
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if event.pressed:
			_press_at = event.position
			_tracking_press = true
			_dragged = false
		else:
			var choose := _tracking_press and not _dragged and Rect2(Vector2.ZERO,size).has_point(event.position)
			_tracking_press = false
			if choose:
				selected.emit(upgrade_id)
				accept_event()

func _on_mouse_enter() -> void :
	play_hover_tween(Vector2(1.02, 1.02), Color(1.1, 1.1, 1.1), 0.12)

func _on_mouse_exited() -> void :
	play_hover_tween(Vector2.ONE, Color.WHITE, 0.12)

func play_hover_tween(target_scale: Vector2, target_color: Color, duration: float):
	if hover_tween != null and hover_tween.is_valid():
		hover_tween.kill()

	hover_tween = create_tween()
	hover_tween.set_trans(Tween.TRANS_BACK)
	hover_tween.set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(self, "scale", target_scale, duration)
	hover_tween.parallel().tween_property(self, "modulate", target_color, duration)

func _init_pivot():
	pivot_offset = size / 2.0

func _style_description(font_size: int) -> void:
	desc_label.add_theme_font_override("normal_font",UiFonts.ui())
	desc_label.add_theme_font_override("bold_font",UiFonts.ui_bold())
	desc_label.add_theme_font_size_override("normal_font_size",font_size)
	desc_label.add_theme_font_size_override("bold_font_size",font_size)
	desc_label.add_theme_color_override("default_color",rarity_color)
