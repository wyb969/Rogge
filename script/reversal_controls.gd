extends CanvasLayer
## Pointer ownership is independent of the move stick. Do not synthesize
## player skill actions, even on browsers that emulate mouse on touch.
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const GOLD := Color("#ffda80")
const INK := Color("#07121f")
const CORAL := Color("#ff9186")
const SKILLS := [
	["疾冲","折返连冲"], ["连斩","冲锋斩"], ["潮涌","回潮"], ["雷跃","雷印"], ["风刃","俯冲"], ["滚击","熔岩环"]
]
const TINT := [Color("#95e3e9"),Color("#ffc479")]
var duel: Node
var canvas := Control.new()
var zones: Array[Rect2] = [Rect2(),Rect2()]
var _touch := {}
var _ui := 1.0
var _font := 1.0
var _age := 0.0

func bind(owner_duel: Node) -> void:
	duel = owner_duel
	layer = 103
	add_to_group(&"reversal_buttons")
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	_ui = LAYOUT.display_scale(self)
	var vp := get_viewport().get_visible_rect().size
	var size := Vector2(minf(103*_ui,vp.x*0.245),clampf(vp.y*0.125,50*_ui,66*_ui))
	_font = minf(_ui,size.x/86.0)
	for i in 2:
		zones[i] = Rect2(vp - Vector2(13,19)*_ui - size - Vector2((size.x+7*_ui)*(1-i),0),size)

func _process(delta: float) -> void:
	if duel == null: return
	if not get_tree().paused: _age += delta
	elif duel.fighting(): release_inputs()
	canvas.queue_redraw()

func owns_pointer(pos: Vector2) -> bool:
	return visible and duel.fighting() and not get_tree().paused and (zones[0].has_point(pos) or zones[1].has_point(pos))

func release_inputs() -> void:
	_touch.clear()

func held(i: int) -> bool:
	return _touch.find_key(i) != null or Input.is_physical_key_pressed(KEY_Q if i==0 else KEY_E) or (i==0 and Input.is_key_pressed(KEY_SPACE))

func _input(event: InputEvent) -> void:
	if duel == null or not visible or get_tree().paused or not duel.fighting(): return
	if event is InputEventKey:
		if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed: return
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key not in [KEY_SPACE,KEY_Q,KEY_E]: return
		duel.request(1 if key==KEY_E else 0)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT):
		var id: int = event.index if event is InputEventScreenTouch else -1
		if event.pressed:
			if not owns_pointer(event.position): return
			var slot := 0 if zones[0].has_point(event.position) else 1
			_touch[id] = slot
			duel.request(slot)
		elif not _touch.erase(id): return
	else: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: release_inputs()

func _text(value: String, at: Vector2, px: float, tint: Color, width := 0.0) -> void:
	var font := UiFonts.ui_bold()
	var n := maxi(1,roundi(px))
	var size := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,n)
	if width > 0 and size.x > width:
		n = maxi(1,floori(n*width/size.x))
		size = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,n)
	var p := (at+Vector2(-size.x*0.5,(font.get_ascent(n)-font.get_descent(n))*0.5)).round()
	canvas.draw_string_outline(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,n,maxi(2,roundi(_ui*3)),INK)
	canvas.draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,n,tint)

func _tag(body: Node2D, label: String, color: Color, lift: float) -> void:
	var p := body.get_global_transform_with_canvas().origin
	var top := p.y-lift
	if top < 32*_ui: top = p.y + lift*0.8
	p = Vector2(clampf(p.x,29*_ui,canvas.size.x-29*_ui),clampf(top,17*_ui,canvas.size.y-18*_ui))
	_text(label,p,13*_ui,color)
	var tip := p + Vector2.DOWN*11*_ui * (1 if top < body.get_global_transform_with_canvas().origin.y else -1)
	var d := Vector2.UP * (1 if tip.y < body.get_global_transform_with_canvas().origin.y else -1)
	var wing := Vector2.RIGHT*5*_ui
	canvas.draw_colored_polygon(PackedVector2Array([tip-wing,tip+wing,tip-d*5*_ui]),color)

func _paint() -> void:
	if duel == null or not is_instance_valid(duel.pilot): return
	if not duel.fighting():
		if duel.mode == duel.Mode.LOST:
			# The shared veil already frames the fallen pilot.
			_text(L10n.text("首领战败"),canvas.size*Vector2(0.5,0.79),24*_ui,CORAL)
		elif duel.mode == duel.Mode.WON:
			canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color(INK,0.56))
			_text(L10n.text("反转胜利"),canvas.size*0.5,28*_ui,GOLD)
		return
	if get_tree().paused: return
	var camera := get_viewport().get_camera_2d()
	if not camera: return
	var zoom := camera.zoom.y
	var guard: bool = duel.braced(duel.pilot)
	_tag(duel.pilot,L10n.text("你 · 霸体") if guard else L10n.text("你"),GOLD,(91 if duel.stage>=3 else 75)*zoom+13*_ui)
	_tag(duel.game.player,L10n.text("对手 AI"),CORAL,31*zoom+11*_ui)
	for i in 2:
		var box := zones[i]
		var left: float = duel.cooldown[i]
		var tinted: Color = TINT[i].darkened(0.4 if left>0 else 0.0)
		canvas.draw_rect(box,Color(INK,0.88))
		if held(i): canvas.draw_rect(box,Color(TINT[i],0.23))
		if i==1 and duel.guard_left>0:
			canvas.draw_rect(Rect2(box.position,Vector2(box.size.x*duel.guard_left/duel.BREAKOUT,box.size.y)),Color(GOLD,0.25))
		canvas.draw_rect(box,tinted,false,2*_ui)
		var line := Rect2(box.position+Vector2(4*_ui,box.size.y-6*_ui),Vector2(box.size.x-8*_ui,3*_ui))
		line.size.x *= 1.0 - left/duel.COOLDOWNS[duel.stage-1][i]
		canvas.draw_rect(line,TINT[i])
		var key := "Q" if i==0 else L10n.text("E · 解控")
		_text(("%.1f" % left) if left>0 else key,box.get_center()-Vector2(0,box.size.y*0.22),14*_font,tinted,box.size.x-8*_ui)
		_text(L10n.text(SKILLS[duel.stage-1][i]),box.get_center()+Vector2(0,box.size.y*0.12),16*_font,Color.WHITE,box.size.x-8*_ui)
	if _age < 4.5:
		var hint := L10n.text("摇杆移动 · 按住出招") if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") else L10n.text("WASD 移动 · 按住 Q / E 出招")
		_text(hint,Vector2((zones[0].position.x+zones[1].end.x)*0.5,zones[0].position.y-14*_ui),13*_font,GOLD,zones[0].size.x*2)
