extends CenterContainer

signal chosen(index: int)
signal cancelled

const HEROES := preload("res://script/hero_roster.gd")
const EQUIPMENT := preload("res://script/equipment_panel.gd")
const CODEX := preload("res://script/codex_data.gd")
const MENU := preload("res://script/summit_menu.gd")
const ACCENTS := [Color("ffce71"), Color("73efda"), Color("ffa381"), Color("d5b4ff")]

var grid := GridContainer.new()
var cards: Array[Button] = []
var portraits: Array[TextureRect] = []
var names: Array[Label] = []
var perks: Array[Label] = []
var summaries: Array[Label] = []
var icons: Array[TextureRect] = []
var back := Button.new()
var title := Label.new()
var _box := VBoxContainer.new()
var _time := 0.0

# A miniature landscape behind each original hero. Only redrawn on a change
# of size or button state. This does not sample the run's random stream.
class Banner extends Button:
	var hero: int
	var accent: Color
	var horizon: float
	var pixel: float
	const INK := Color("08192b")

	func _draw() -> void:
		if pixel <= 0 or size.x < 8: return
		var lit := has_focus() or is_hovered()
		var edge := accent if lit else INK.lerp(accent, 0.46)
		var p := pixel
		draw_rect(Rect2(0,p,size.x,size.y+p), Color("020b17"))
		draw_rect(Rect2(Vector2.ZERO,size),edge)
		draw_rect(Rect2(p,p,size.x-2*p,size.y-2*p),INK.lerp(accent,0.10 if lit else 0.025))
		if horizon < p * 8: return
		var pane := Rect2(2*p,2*p,size.x-4*p,horizon-2*p)
		var sky := INK.lerp(accent,0.24 if lit else 0.15)
		# Map one 64 x 40 scene to the available portrait area.
		draw_set_transform(pane.position,0,pane.size / Vector2(64,40))
		for k in 5:
			draw_rect(Rect2(0,8*k,64,8),sky.lerp(accent,0.11*k))
		for k in 8:
			draw_rect(Rect2(12+k,k+5,16-k*2,16-k*2),Color(accent,0.08))
		for y in range(-6,7):
			var w := roundi(sqrt(40-y*y))
			draw_rect(Rect2(19-w,12+y,w*2,1),accent)
		for i in 7:
			draw_rect(Rect2(6+i*8,3+(i*17+hero*3)%14,1,1),Color.WHITE)
		for i in 16:
			var h := 10+roundi(5*sin(i*0.71+hero))
			draw_rect(Rect2(i*4,40-h,4,h),sky)
		var near := INK.lerp(sky,0.41)
		match hero:
			0: # Pines
				for x in [5,14,49,57]:
					for y in 5:
						draw_rect(Rect2(x-y-1,14+x%7+y*3,2+y*2,4),near)
					draw_rect(Rect2(x-1,29,2,9),near)
			1: # Windswept ridges
				for i in 9:
					draw_rect(Rect2(4+6*i,10+(i*5)%12,10,1),Color(accent,0.5))
					var h := 4 + floori(absf(i-4)*3)
					draw_rect(Rect2(7*i,40-h,8,h),near)
			2: # Workshop chimneys
				for x in [4,13,45,54]:
					var y: int = 14+(x*5)%13
					draw_rect(Rect2(x,y,6,40-y),near)
					draw_rect(Rect2(x-1,y,8,2),near)
					draw_rect(Rect2(x+2,y+4,2,2),accent)
					draw_rect(Rect2(x+2,y+8,2,2),accent)
			3: # Crescent and star clusters
				for y in range(-5,6):
					var w := roundi(sqrt(32-y*y))
					draw_rect(Rect2(22-w,11+y,w*2,1),sky)
				for x in [6,17,47,56]:
					var y: int = 8+(x*5)%16
					draw_rect(Rect2(x-2,y,5,1),accent)
					draw_rect(Rect2(x,y-3,1,7),accent)
		draw_rect(Rect2(0,34,64,6),near)
		draw_rect(Rect2(18,33,28,2),INK)
		draw_rect(Rect2(23,32,18,4),INK)
		draw_set_transform(Vector2.ZERO)
		if lit:
			for x in [p,size.x-5*p]:
				draw_rect(Rect2(x,p,4*p,p),GamePalette.HIT_FLASH_WHITE)
			draw_rect(Rect2(size.x*0.35,size.y-2*p,size.x*0.30,p),accent)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title.add_theme_color_override("font_color", GamePalette.WEATHER_SUN)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color("041322"))
	_box.add_child(title)
	_box.add_child(grid)
	for i in HEROES.TITLES.size():
		var card := Banner.new()
		card.hero = i
		card.accent = ACCENTS[i]
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal","focus","hover","pressed","hover_pressed"]:
			card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		cards.append(card)
		grid.add_child(card)
		for collection in [portraits,icons]:
			var icon := TextureRect.new()
			card.add_child(icon)
			collection.append(icon)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portraits[i].texture = HEROES.FRAMES[i].get_frame_texture(&"idle_right", 0)
		icons[i].texture = load(EQUIPMENT.EQUIP_DEFS[HEROES.START_CARDS[i]].icon)
		for collection in [names,perks,summaries]:
			var label := Label.new()
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.clip_text = true
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_constant_override("line_spacing", 0)
			card.add_child(label)
			collection.append(label)
		perks[i].modulate = ACCENTS[i]
		summaries[i].modulate = Color("c3d6df")
		card.pressed.connect(func(): chosen.emit(i))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus"]:
		var bg := Color("163646") if state == "normal" else Color("1b4356")
		var edge := Color("8ed0ce") if state == "normal" else GamePalette.WEATHER_SUN
		back.add_theme_stylebox_override(state,MENU.frame(bg,edge))
	_box.add_child(back)
	back.pressed.connect(func(): cancelled.emit())
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())

func open(selected: int) -> void:
	show()
	_time = 0
	title.text = L10n.text("选择角色")
	back.text = L10n.text("返回")
	for i in cards.size():
		var id: String = HEROES.START_CARDS[i]
		names[i].text = L10n.text(HEROES.TITLES[i])
		perks[i].text = L10n.text(EQUIPMENT.EQUIP_DEFS[id].title)
		summaries[i].text = CODEX.summary(id)
		portraits[i].texture = HEROES.FRAMES[i].get_frame_texture(&"idle_right", 0)
		cards[i].accessibility_name = names[i].text + ", " + L10n.text("初始能力：%s") % perks[i].text
		cards[i].accessibility_description = summaries[i].text
	_layout()
	cards[selected].grab_focus()

func _process(delta: float) -> void:
	_time += delta
	var cycle := fmod(_time,3.6)
	for i in cards.size():
		var clip := &"idle_right"
		var frame := int((maxf(0,_time-0.4) + i*0.10)*1.9) % 3
		if (cards[i].has_focus() or cards[i].is_hovered()) and cycle >= 1.5 and cycle < 1.94:
			clip = &"cast_right"
			frame = int((cycle-1.5)*9.0)
		portraits[i].texture = HEROES.FRAMES[i].get_frame_texture(clip,frame)

func _layout() -> void:
	if not is_visible_in_tree() or cards.size() != HEROES.TITLES.size(): return
	var ui := maxf(0.1, preload("res://script/boss_hud_layout.gd").display_scale(self))
	var available := size / ui
	var compact := available.y < 390
	grid.columns = 4 if available.x >= 680 or (compact and available.x >= 500) else 2
	var rows := 1 if grid.columns == 4 else 2
	var gap := 8 if available.x < 700 else 12
	var w := floorf(minf(maxf(220,available.x*0.18),(available.x-24-gap*(grid.columns-1))/grid.columns))
	var room := available.y - (120 if compact else 164)
	var zh := TranslationServer.get_locale().begins_with("zh")
	var h := floorf(minf(w*(1.42 if zh else 1.64),(room-gap*(rows-1))/rows))
	var show_summary := h >= (188 if zh else 244) and w >= 141
	var short_card := h < 152
	_box.add_theme_constant_override("separation", roundi((7 if compact else 16)*ui))
	grid.add_theme_constant_override("h_separation", roundi(gap*ui))
	grid.add_theme_constant_override("v_separation", roundi(gap*ui))
	var title_size := minf(18 if compact else 26, (available.x-118)/12 if not zh else 26.0)
	UiFonts.apply_to_label(title, roundi(title_size*ui), true)
	UiFonts.apply_to_button(back, roundi(16*ui))
	back.custom_minimum_size = Vector2(148,40)*ui
	for i in cards.size():
		var card := cards[i] as Banner
		var detail_h := (48 if zh else 84) if show_summary else 0
		var name_h := 32 if short_card else (40 if zh else 52)
		var icon := 16 if short_card else (22 if h < 255 else 28)
		var foot := 5 if short_card else 18
		var split := h < 104
		var gutter := 30 if split else 0
		var art_h := float(h - detail_h - name_h - icon - foot)
		if split: art_h = (h-name_h-icon)*0.5
		card.custom_minimum_size = (Vector2(w,h)*ui).round()
		card.pixel = maxf(1,roundf(2*ui))
		card.horizon = 0.0 if split else art_h*ui
		card.queue_redraw()
		portraits[i].position = Vector2(0,2*ui)
		portraits[i].size = (Vector2(gutter+4,h-4) if split else Vector2(w,art_h-4))*ui
		var name_size := 10.0 if split else clampf(w*(0.105 if zh else 0.077),11,18)
		UiFonts.apply_to_label(names[i], roundi(name_size*ui), true)
		names[i].position = Vector2(gutter+4,art_h)*ui
		names[i].size = Vector2(w-gutter-8,name_h)*ui
		var perk_size := 10.0 if split else clampf(w*(0.09 if zh else 0.075),10,16)
		UiFonts.apply_to_label(perks[i], roundi(perk_size*ui))
		var text_w := ceilf(perks[i].get_theme_font("font").get_string_size(perks[i].text,HORIZONTAL_ALIGNMENT_LEFT,-1,perks[i].get_theme_font_size("font_size")).x)+2
		var pad := ((w+gutter)*ui - text_w - (icon+5)*ui)*0.5
		icons[i].position = Vector2(pad,(art_h+name_h)*ui)
		icons[i].size = Vector2.ONE*icon*ui
		perks[i].position = icons[i].position + Vector2((icon+5)*ui,0)
		perks[i].size = Vector2(text_w,icon*ui)
		summaries[i].visible = show_summary
		if show_summary:
			var body_size := roundi(clampf(w*(0.083 if zh else 0.062),11,15)*ui)
			UiFonts.apply_to_label(summaries[i],body_size)
			var line_width := (w-16)*ui
			if zh:
				# Keep the Chinese ability phrase intact on each line.
				var columns := 9.5 if HEROES.START_CARDS[i] == "rune_bolt" else 7.5
				line_width = minf(line_width,body_size*columns)
			summaries[i].position = Vector2((w*ui-line_width)*0.5,(h-detail_h-10)*ui)
			summaries[i].size = Vector2(line_width,detail_h*ui)

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()
