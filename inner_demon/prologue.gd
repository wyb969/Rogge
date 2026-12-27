extends CanvasLayer
## A paused, read-only view of the actual draw. The trial owns all equipment,
## pause and input state. Only the final confirmation releases the fight.
signal ready_to_fight

const HUD := preload("res://script/boss_hud_layout.gd")
const QUALITY := preload("res://script/card_quality_style.gd")
const MIRROR := preload("res://inner_demon/mirror.gdshader")
const WIND := preload("res://assest/sounds/pulse/ghost_dash.wav")
const CHIME := preload("res://assest/sounds/pulse/coin_soft.wav")
const NIGHT := Color("0a1020")
const ROSE := Color("ff9b9b")
const ICE := Color("92e3f6")
const GOLD := Color("ffd68d")
const PAPER := Color("fff4db")
const LIFT := 1.35
const FLIGHT := 0.84
const END := 4.25

var action_button := Button.new()
var _menu: CanvasLayer
var _screen := Control.new()
var _stage := Control.new()
var _sky := Control.new()
var _flight := Control.new()
var _hero := TextureRect.new()
var _other := TextureRect.new()
var _sound := AudioStreamPlayer.new()
var _frames: SpriteFrames
var _cards: Array[Dictionary] = []
var _slots: Array[Button] = []
var _prev := Button.new()
var _next := Button.new()
var _title := Label.new()
var _question := Label.new()
var _reply := Label.new()
var _count := Label.new()
var _detail := Label.new()
var _tip := Label.new()
var _return := Label.new()
var _time := 0.0
var _sent := false
var _done := false
var _selected := 0
var _landed := 0
var _ground := 0.0
var _span := 0.0
var _size := Vector2.ZERO
var _shelf := Rect2()
var _columns := 1
var _rows := 1
var _step := 52.0
var _pose: Texture2D
var _wind_played := false

func present(game: Node, stolen: Array[Dictionary]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 144
	if get_tree().current_scene != null:
		_menu = get_tree().current_scene.get_node_or_null("SessionMenu")
	_frames = game.player.animated_sprite_2d.sprite_frames
	for card in stolen:
		var item: Dictionary = game.equipment_panel.EQUIP_DEFS[card.id]
		_cards.append({"title": item.title, "level": card.level, "icon": load(item.icon)})
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.gui_input.connect(_background_input)
	_screen.draw.connect(func(): _screen.draw_rect(Rect2(Vector2.ZERO,_screen.size),NIGHT))
	_screen.add_child(_stage)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in [_sky, _hero, _other, _flight, _title, _question, _reply, _count, _detail, _tip, _return]:
		_stage.add_child(node)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.draw.connect(_draw_sky)
	_flight.draw.connect(_draw_flight)
	for sprite in [_hero,_other]:
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.material = game.player.animated_sprite_2d.material
	_other.material = ShaderMaterial.new()
	_other.material.shader = MIRROR
	_button(action_button, _advance)
	_button(_prev, _page.bind(-1))
	_button(_next, _page.bind(1))
	for arrow in [_prev,_next]:
		arrow.add_theme_stylebox_override("focus",GamePalette.neutral_surface(NIGHT,GOLD))
		arrow.add_theme_stylebox_override("hover",GamePalette.neutral_surface(NIGHT,ICE))
	_prev.text = "←"
	_next.text = "→"
	for i in _cards.size():
		var slot := Button.new()
		_slots.append(slot)
		_button(slot, _select.bind(i))
		slot.draw.connect(_draw_slot.bind(i))
		slot.mouse_entered.connect(_select.bind(i))
		slot.focus_entered.connect(_select.bind(i))
	add_child(_sound)
	game.get_node("/root/AudioManager").configure_sfx(_sound)
	_sound.volume_db = -10
	_screen.resized.connect(_layout)
	game.get_node("/root/SettingsStore").language_changed.connect(_layout)
	_layout()
	_pose_at_time()
	action_button.grab_focus()

func _button(button: Button, callback: Callable) -> void:
	_stage.add_child(button)
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _background_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		skip_intro()

func _advance() -> void:
	if _sent or (is_instance_valid(_menu) and _menu.visible): return
	if not _done:
		skip_intro()
		return
	_sent = true
	set_process(false)
	ready_to_fight.emit()

func skip_intro() -> void:
	if _done: return
	_time = END
	_wind_played = true
	_landed = _cards.size()
	_pose_at_time()

func _label(node: Label, value: String, x: float, y: float, w: float, px: int, tint: Color) -> void:
	node.text = value
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_color_override("font_color",tint)
	node.add_theme_color_override("font_outline_color",NIGHT)
	node.add_theme_constant_override("outline_size",3)
	var font := UiFonts.ui_bold()
	while px > 10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > w-6:
		px -= 1
	UiFonts.apply_to_label(node,px,true)
	node.size = Vector2(w,px+10)
	node.position = Vector2(x,y-node.size.y/2.0).round()

func _layout(_language := "") -> void:
	var vp := _screen.size
	if vp.x <= 0 or vp.y <= 0: return
	var ui := maxf(1.0,HUD.display_scale(_screen))
	var split := vp.x/vp.y > 1.42 and vp.y/ui < 490
	ui = minf(ui, minf(vp.x/540.0,vp.y/290.0) if split else minf(vp.x/320.0,vp.y/460.0))
	var area := vp/ui
	_stage.size = area
	_stage.scale = Vector2.ONE*ui
	# Keep a full-width cinema in portrait. On a short phone the gear moves
	# beside the scene, leaving full-sized tap targets and an uncovered stage.
	var panel := Rect2(0,0,minf(760,area.x),clampf(area.y*0.42,236,318))
	if split:
		panel = Rect2(area.x*0.5,0,area.x*0.5,area.y)
		_sky.size = Vector2(panel.position.x,area.y)
	else:
		panel.position = Vector2((area.x-panel.size.x)/2,area.y-panel.size.y)
		_sky.size = Vector2(area.x,panel.position.y)
	_flight.size = _sky.size
	_ground = _sky.size.y - clampf(_sky.size.y*0.25,70,94)
	_span = minf(_sky.size.x*0.265,minf(_ground*0.7,228))
	_size = Vector2(16,24)*maxf(2,roundf(minf(_span/25,_ground/65)))
	var px := 17 if _sky.size.x > 400 else 15
	_label(_title,L10n.text("心魔"),0,clampf(_ground*0.16,23,50),_sky.size.x,clampi(int(_ground/7),23,38),PAPER)
	_label(_question,L10n.text("心魔　拿走一半，你还剩什么？"),0,_ground+26,_sky.size.x,px,ROSE)
	_label(_reply,L10n.text("我　下一步，还是我来选。"),0,_ground+51,_sky.size.x,px,ICE)
	var width := panel.size.x
	var x := panel.position.x
	var y := panel.position.y + maxf(0,(panel.size.y-320)*0.5)
	var h := minf(320,panel.size.y)
	_label(_count,L10n.text("没有可夺走的装备") if _cards.is_empty() else L10n.text("夺走 %d 件 · 随机一半，单数向上取整") % _cards.size(),x,y+18,width,15,ROSE)
	_rows = 2 if h>=284 and _cards.size()>floori((width-12)/52) else 1
	_step = 52 if _rows==2 or h<264 else 60
	_columns = maxi(1,floori((width-12)/_step))
	var paged := _columns*_rows<_cards.size()
	if paged: _columns = maxi(1,floori((width-100)/_step))
	_shelf = Rect2(x,y+36,width,_step*_rows)
	for arrow in [_prev,_next]:
		arrow.size = Vector2(44,50)
		arrow.position = Vector2(x+4 if arrow==_prev else x+width-48,_shelf.get_center().y-25)
		UiFonts.apply_to_button(arrow,20,true)
		arrow.visible = paged and _done
	_label(_tip,L10n.text("冲刺穿过心魔，自动反击"),x,y+h-107,width,17,ICE)
	_label(_return,L10n.text("战斗结束后，装备全部归还。"),x,y+h-82,width,14,Color("b5bed1"))
	action_button.size = Vector2(minf(width-36,270),50)
	action_button.position = Vector2(panel.get_center().x-action_button.size.x/2,y+h-61).round()
	_style_action()
	_sky.queue_redraw()
	_select(_selected)

func _style_action() -> void:
	action_button.text = L10n.text("开战") if _done else L10n.text("跳过")
	UiFonts.apply_to_button(action_button,19,true)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var col := GOLD if _done else Color("28344a")
		if state=="hover": col = col.lightened(0.15)
		if "pressed" in state: col = col.darkened(0.16)
		var style := GamePalette.neutral_surface(col,PAPER if _done else Color("586781"))
		style.set_corner_radius_all(2)
		action_button.add_theme_stylebox_override(state,style)
		action_button.add_theme_color_override("font_"+state+"_color",NIGHT if _done else PAPER)
	var focus := GamePalette.neutral_surface(Color.TRANSPARENT,GOLD if _done else ICE)
	focus.draw_center = false
	focus.set_corner_radius_all(2)
	focus.set_expand_margin_all(3)
	action_button.add_theme_stylebox_override("focus",focus)
	action_button.add_theme_color_override("font_color",NIGHT if _done else PAPER)
	action_button.add_theme_color_override("font_focus_color",NIGHT if _done else PAPER)

func _page(direction: int) -> void:
	var capacity := _columns*_rows
	var pages := ceili(float(_slots.size())/capacity)
	_select(posmod(floori(float(_selected)/capacity)+direction,pages)*capacity)

func _select(index: int) -> void:
	_selected = index
	var capacity := _columns*_rows
	var start := index-index%capacity
	for i in _slots.size():
		var button := _slots[i]
		var local := i-start
		button.visible = local>=0 and local<capacity and (_done or i<_landed)
		if not button.visible: continue
		var col := local%_columns
		var count := mini(_slots.size()-i+col,_columns)
		button.size = Vector2.ONE*(_step-4)
		button.position = (_shelf.position+Vector2((_shelf.size.x-count*_step)/2+col*_step,floorf(float(local)/_columns)*_step)+Vector2(2,2)).round()
		button.queue_redraw()
	if _cards.is_empty(): return
	var item := _cards[index]
	var text := "%d/%d   ·   %s   +%d" % [index+1,_cards.size(),L10n.text(item.title),item.level]
	_label(_detail,text,_shelf.position.x,_shelf.end.y+15,_shelf.size.x,15,GOLD)
	_detail.visible = _done or index<_landed

func _draw_slot(i: int) -> void:
	var button := _slots[i]
	var col: Color = QUALITY.COLORS[QUALITY.tier_for(_cards[i].level)]
	var box := Rect2(Vector2.ZERO,button.size)
	button.draw_rect(box,NIGHT.lerp(col,0.19 if i==_selected else 0.065))
	button.draw_rect(box,GOLD if i==_selected else col.darkened(0.27),false,2)
	button.draw_texture_rect(_cards[i].icon,box.grow(-7),false)
	var text := "+%d" % _cards[i].level
	var at := Vector2(button.size.x-3-UiFonts.ui_bold().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,button.size.y-3)
	button.draw_string_outline(UiFonts.ui_bold(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,NIGHT)
	button.draw_string(UiFonts.ui_bold(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)

func _play(sample: AudioStream, pitch: float) -> void:
	if DisplayServer.get_name()=="headless": return
	_sound.stream = sample
	_sound.pitch_scale = pitch
	_sound.play()

func _start(i: int) -> float:
	return LIFT + i*minf(0.24,1.38/maxi(1,_cards.size()-1))

func _process(delta: float) -> void:
	if _frames == null or (is_instance_valid(_menu) and _menu.visible): return
	_time += delta
	_pose_at_time()

func _pose_at_time() -> void:
	if not _wind_played and _time>=0.25:
		_wind_played = true
		_play(WIND,0.76)
	var arrived := _landed
	while arrived<_cards.size() and _time>=_start(arrived)+FLIGHT: arrived+=1
	if arrived>_landed:
		_landed = arrived
		_select(arrived-1)
		if arrived%2==1: _play(CHIME,1.4-0.07*(arrived%7))
	if not _done and _time>=END:
		_done = true
		_selected = 0
		_layout()
	var center := _sky.size.x*0.5
	var split := smoothstep(0.18,1.02,_time)
	_hero.position = (Vector2(center-_span,_ground)-_size*Vector2(0.5,1)).round()
	_other.position = (_hero.position+Vector2(2*_span*split,-sin(split*PI)*_size.y*0.45)).round()
	_hero.size = _size
	_other.size = _size
	var idle := int(_time*3)%3
	_hero.texture = _frames.get_frame_texture(&"idle_right",idle)
	var casting := _time>=LIFT-0.2 and _landed<_cards.size()
	var pose := _frames.get_frame_texture(&"cast_left",1+int(_time*4)%2) if casting else _frames.get_frame_texture(&"idle_left",idle)
	if _pose != pose:
		_pose = pose
		_other.texture = pose
		if pose is AtlasTexture:
			var uv: Rect2 = pose.region
			var sheet: Vector2 = pose.atlas.get_size()
			_other.material.set_shader_parameter("frame_uv",Vector4(uv.position.x/sheet.x,uv.position.y/sheet.y,uv.end.x/sheet.x,uv.end.y/sheet.y))
	_other.modulate.a = smoothstep(0.18,0.46,_time)
	_question.modulate.a = smoothstep(0.72,1.13,_time)
	_reply.modulate.a = smoothstep(2.47,2.88,_time)
	_tip.modulate.a = smoothstep(2.86,3.4,_time)
	_return.modulate.a = _tip.modulate.a
	_count.modulate.a = smoothstep(1.25,1.65,_time)
	_flight.queue_redraw()

# The broken moon, distant peaks and two opposing ledges are static between resizes.
func _draw_sky() -> void:
	var w := _sky.size.x
	var mid := w/2.0
	var p := maxf(1.0,roundf(_ground/92))
	var horizon := _ground*0.83
	for i in 15:
		var tint := NIGHT.lerp(Color("48304b"),i/14.0)
		_sky.draw_rect(Rect2(0,i*horizon/15,w,horizon/15+1),tint)
	for i in 52:
		var star := Vector2(fposmod(i*131.77,w),fposmod(i*47.92,horizon))
		_sky.draw_rect(Rect2(star,Vector2.ONE*p),Color(PAPER,0.22+0.065*(i%5)))
	var moon := Vector2(mid,horizon*0.68).round()
	for r in [24,21,18]:
		_sky.draw_circle(moon,r*p,Color(ROSE,0.04))
	for row in range(-15,16):
		var edge := floorf(sqrt(240-row*row))
		var crack := roundf(sin(row*0.32)*1.5)
		for side in [-1,1]:
			var l := -edge if side<0 else crack+1
			var width := (edge+crack if side<0 else edge-crack-1)
			if width>0:
				_sky.draw_rect(Rect2(moon+p*Vector2(l,row+side),Vector2(width*p,p)),ICE.lerp(ROSE,0.14 if side<0 else 0.87))
	for layer_index in 3:
		var color := Color("322946").lerp(NIGHT,0.42*layer_index)
		for side in [-1,1]:
			var x := 0.0
			while x<mid:
				var h := absf(sin(x*0.013+side*layer_index))+0.42*absf(sin(x*0.052+layer_index))
				var y := floorf((horizon-(h*0.18-0.081*layer_index)*_ground)/p)*p
				var at := mid+x if side==1 else mid-x-4*p
				_sky.draw_rect(Rect2(at,y,p*4+1,_ground-y+2),color)
				x += p*4
	for side in [-1,1]:
		var tint := ICE if side<0 else ROSE
		var width := mid-_span*0.47
		var x := 0.0 if side<0 else w-width
		_sky.draw_rect(Rect2(x,_ground-2,width,5),tint.darkened(0.4))
		for i in 5:
			var start := x if side<0 else x+i*4*p
			_sky.draw_rect(Rect2(start,_ground+3+i*3*p,width-i*4*p,3*p),NIGHT.lerp(tint,0.18-i*0.04))
		_sky.draw_rect(Rect2(mid+side*_span-_size.x*0.62,_ground-2,_size.x*1.24,3),tint)
	_sky.draw_rect(Rect2(0,_sky.size.y-1,w,1),Color("3e354b"))

func _draw_flight() -> void:
	for i in 24:
		var side := -1.0 if i%2 else 1.0
		var age := fposmod(_time*(0.3+0.07*(i%4))+i*0.387,1.0)
		var mote := Vector2(_sky.size.x/2+side*(_span+sin(i*3.71+age*2)*_size.x),_ground-age*_size.y*1.5)
		var tint := ICE if side<0 else ROSE
		_flight.draw_rect(Rect2(mote.round(),Vector2(2,2+i%3)),Color(tint,sin(age*PI)*0.65))
	var hand := _hero.position+_size*Vector2(0.82,0.48)
	var target := _other.position+_size*Vector2(0.18,0.48)
	for i in range(maxi(0,_landed-3),_cards.size()):
		var f := (_time-_start(i))/FLIGHT
		if f<0: break
		if f>=1:
			var age := (f-1)*5
			if age<1: _flight.draw_arc(target,8+age*20,0,TAU,16,Color(ROSE,1-age),2)
			continue
		var bow := minf(_ground*0.32,_span*0.55)*(1.0-0.27*(i%3))
		var at := hand
		for step in 7:
			var u := clampf(f-(6-step)*0.034,0.0,1.0)
			at = hand.lerp(target,u)+Vector2.UP*bow*sin(u*PI)
			var size := 2+step
			_flight.draw_rect(Rect2(at.round()-Vector2.ONE*size*0.5,Vector2.ONE*size),Color(ICE.lerp(ROSE,u),step/8.0))
		var radius := roundf(6+12*sin(f*PI))
		var box := Rect2(at.round()-Vector2.ONE*radius,Vector2.ONE*radius*2)
		_flight.draw_rect(box.grow(2),ICE.lerp(ROSE,f))
		_flight.draw_rect(box,NIGHT)
		_flight.draw_texture_rect(_cards[i].icon,box.grow(-1),false)
