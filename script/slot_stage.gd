extends Control

# A single 480 x 300 pixel stage. Cabinet poses are baked, reels are live
# equipment sprites. The owning lottery supplies the clock and the prizes.
signal pulled
const ART := preload("res://assest/slot/cabinets.png")
const FX := preload("res://assest/slot/festival.png")
const STYLE := preload("res://script/visual_style.gd")
const SOUND := preload("res://script/slot_sound.gd")
const CENTER := [229, 231, 240]
const HEIGHT := [148, 148, 152]
const SPAN := [237, 250, 233]
const FACE := [Rect2(190,94,78,108), Rect2(190,90,82,116), Rect2(202,102,76,98)]
const BUTTON := [Rect2(168,213,122,40), Rect2(170,214,122,40), Rect2(182,201,116,53)]
const ORDER := [[0,1,2,3], [0,2,1], [1,0,2]]
const TIMES := [[1.02,1.47,2.06,2.48], [0.92,1.41,2.01,2.48], [0.97,1.34,1.83]]
const HUE := [Color("ffdb75"), Color("76fff0"), Color("ffb9ff")]
const PRISM := [Color("ff5970"),Color("ffc343"),Color("fff790"),Color("68ffc2"),Color("60dfff"),Color("b994ff"),Color("ff87e7")]
const CARD_TEXT := Color("fff7d9")
var skin := 0
var icons: Array[TextureRect] = []
var frames: Array[TextureRect] = []
var _neighbors: Array[TextureRect] = []
var _labels: Array[Label] = []
var _ranks: Array[Label] = []
var banner: TextureRect
var title: Label
var start: Button
var again: Button
var _sound := SOUND.new()
var _strips: Array = []
var _ends: Array[float] = []
var _empty: Texture2D
var _overlay: Control
var _pool_icons := {}
var _slot_count := 3
var _clock := 0.0
var _spin_start := 0.0
var _age := -1.0
var _step := 0.0
var _tick := 0.0
var _running := false
var _prizes: Array = []
var _tier := -1
var _pull := 0.0
var _grip := 0.0
var _drag := -2
var _travel := 0.0
var _detent := 0
var _landed := 0
var _impact := 0.0
var _kick := 0.0
var _from := 0.0
var _hover := false
var duration := 0.0

static func _src(cell: int, rect: Rect2, fx := false) -> Rect2:
	var cols := 3 if fx else 4
	return Rect2(rect.position + Vector2((cell % cols) * 480, floori(float(cell) / cols) * 300), rect.size)

func _sprite(parent: Node) -> TextureRect:
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func _caption(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiFonts.ui())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color("1f102d"))
	label.add_theme_color_override("font_color", CARD_TEXT)
	parent.add_child(label)
	return label

func _action() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(118,38)
	button.size = button.custom_minimum_size
	button.add_theme_font_override("font", UiFonts.ui())
	button.add_theme_constant_override("outline_size", 3)
	button.add_theme_color_override("font_outline_color", Color("2a0c2b"))
	button.add_theme_color_override("font_color", CARD_TEXT)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_child(button)
	return button

func build(capacity: int) -> void:
	set_process_input(false)
	texture_filter = TEXTURE_FILTER_NEAREST
	size = Vector2(480,300)
	add_child(_sound)
	for i in capacity:
		var card := _sprite(self)
		card.clip_contents = true
		frames.append(card)
		icons.append(_sprite(card))
		_neighbors.append(_sprite(card))
		_labels.append(_caption(card, 12))
		_ranks.append(_caption(card, 12))
		_ranks[i].text = "+1"
		_ranks[i].add_theme_color_override("font_color", Color("ffdf65"))
	banner = _sprite(self)
	banner.size = Vector2(240,43)
	title = _caption(banner, 14)
	start = _action()
	again = _action()
	again.add_theme_font_size_override("font_size", 13)
	_overlay = Control.new()
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_foreground.bind(_overlay))
	add_child(_overlay)

func fit() -> void:
	var bounds := get_viewport_rect().size
	scale = Vector2.ONE * minf(bounds.x / 480.0, bounds.y / 300.0)
	position = ((bounds - size * scale) * 0.5).round()
	queue_redraw()

func _region(cell: int, clip: Rect2, fx := false) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = FX if fx else ART
	tex.region = _src(cell, clip, fx)
	tex.filter_clip = true
	return tex

func _style(button: Button, tex: Texture2D) -> void:
	for key in ["normal","hover","pressed","disabled","hover_pressed"]:
		var surface := StyleBoxTexture.new()
		surface.texture = tex
		surface.modulate_color = Color.WHITE
		if key == "hover": surface.modulate_color = Color(1.23,1.2,1.19)
		if key == "disabled" and button == again: surface.modulate_color = Color(0.48,0.48,0.55)
		if key in ["pressed","hover_pressed"]:
			surface.modulate_color = Color(0.85,0.85,0.85)
			surface.expand_margin_top = -3.0
		button.add_theme_stylebox_override(key, surface)

func reset(which: int, pool: Array) -> void:
	skin = which
	_clock = 0
	_step = 0
	_age = -1
	_tier = -1
	_impact = 0
	_kick = 0
	_pull = 0
	_drag = -2
	_running = false
	_prizes = []
	_sound.hush()
	_hover = false
	_pool_icons.clear()
	for card in pool:
		_pool_icons[card.id] = load(card.icon)
	_slot_count = 3
	_empty = _region(21 + skin, Rect2(30,107,50,50))
	var frame := _region(21 + skin, FACE[skin])
	for i in frames.size():
		frames[i].texture = frame
		frames[i].visible = i < 3
		frames[i].modulate = Color.WHITE
		_labels[i].hide()
		_ranks[i].hide()
		_neighbors[i].hide()
		_place(i, false)
	banner.hide()
	banner.texture = _region(6 + skin, Rect2(CENTER[skin]-120,252,240,43), true)
	again.hide()
	again.disabled = true
	again.position = Vector2(CENTER[skin]-122,213)
	_style(again, _region(6,Rect2(289,108,122,40),true))
	_style(start, _region(21+skin, BUTTON[skin]))
	start.text = L10n.text("开始")
	start.add_theme_font_size_override("font_size", 16)
	start.disabled = false
	start.size = Vector2(118,53 if skin == 2 else 38)
	start.position = Vector2(CENTER[skin]-59,201 if skin == 2 else 213)
	mouse_default_cursor_shape = CURSOR_ARROW
	set_process_input(true)
	_layout(0)
	_refresh()

func _place(i: int, compact: bool) -> void:
	var dims: Vector2 = FACE[skin].size
	if compact: dims.x = 56 if skin == 0 else 60
	frames[i].size = dims
	frames[i].pivot_offset = dims * 0.5
	var side := minf(52, dims.x-16)
	for icon in [icons[i], _neighbors[i]]:
		icon.size = Vector2.ONE * side
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.pivot_offset = icon.size * 0.5

func sleep() -> void:
	set_process_input(false)
	_drag = -2
	_running = false
	_sound.hush()
	_hover = false
	_pool_icons.clear()
	_strips.clear()

func spin(cards: Array) -> void:
	_running = true
	mouse_default_cursor_shape = CURSOR_ARROW
	set_process_input(false)
	_spin_start = _clock
	_tick = 0
	_drag = -2
	_from = _pull
	_slot_count = cards.size()
	_prizes = cards
	_ends.clear()
	_strips.clear()
	var keys := _pool_icons.keys()
	# Retired practice rewards are legal stops but never enter normal strips.
	for card in cards:
		if not card.is_empty() and not _pool_icons.has(card.id):
			_pool_icons[card.id] = load(card.icon)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in _slot_count:
		var index: int = [0,3,1,2].find(i) if skin == 1 and _slot_count == 4 else ORDER[skin].find(i)
		_ends.append(TIMES[skin][index])
		var strip: Array = []
		for j in roundi(_ends[i] * (7 if skin == 1 else 10)):
			strip.append("" if keys.is_empty() else keys[rng.randi_range(0,keys.size()-1)])
		strip.append(cards[i].get("id",""))
		_strips.append(strip)
		frames[i].show()
		_place(i, _slot_count == 4)
	captions(cards)
	_landed = 0
	duration = _ends.max() + 0.22
	start.disabled = true
	start.text = ""
	_sound.play(skin,"release")
	_layout(0)
	_refresh()

func _center(label: Label, x: float, y: float, limit: float) -> void:
	label.reset_size()
	var natural := label.get_combined_minimum_size()
	label.size = natural
	label.scale = Vector2(minf(1.0, limit / maxf(natural.x, 1)), 1)
	label.position = (Vector2(x,y) - natural * label.scale * 0.5).round()

func captions(cards: Array) -> void:
	for i in cards.size():
		if cards[i].is_empty(): continue
		_labels[i].text = L10n.text(cards[i].title)
		var dims := frames[i].size
		_center(_labels[i],dims.x*0.5,dims.y-26,dims.x-6)
		_center(_ranks[i],dims.x*0.5,dims.y-13,dims.x-6)
	_center(title,120,20,112)

func finish(cards: Array, hits: int, group: String) -> void:
	_running = false
	_age = 0
	_impact = 1.0
	_pull = 0.0
	_tier = 4 if group != "" else mini(hits,3)
	_prizes = cards
	_slot_count = cards.size()
	for i in frames.size():
		frames[i].visible = i < _slot_count
		_neighbors[i].hide()
		if frames[i].visible: _place(i, _slot_count == 4)
	captions(cards)
	if _tier == 4:
		banner.show()
		_sound.play(skin,"set")
	elif _tier > 0:
		_sound.play(skin,"win",_tier-1)
	else:
		_sound.play(skin,"miss")
	start.disabled = false
	start.add_theme_font_size_override("font_size", 14)
	if skin != 2: start.position.x = CENTER[skin]+4
	_layout(duration)
	_refresh()

func _refresh() -> void:
	queue_redraw()
	_overlay.queue_redraw()

func advance(delta: float, spin_time: float) -> void:
	_clock += delta
	_step += delta
	if _age >= 0: _age += delta
	var lively := _running or _drag != -2 or (_age >= 0 and _age < 1.55)
	if not lively and _step < 0.055: return
	_impact = maxf(0,_impact-_step*6)
	_step = 0
	if _running:
		_pull = lerpf(_from,1.0,smoothstep(0,0.15,spin_time)) * (1.0-smoothstep(0.17,0.42,spin_time))
		_tick -= delta
		if _tick <= 0 and spin_time < duration-0.24:
			_sound.play(skin,"tick", mini(2,floori(spin_time*1.35)))
			_tick = 0.067 + 0.05*spin_time
		for i in _slot_count:
			if spin_time >= _ends[i] and spin_time - delta < _ends[i]:
				_impact = 1.0
				_sound.play(skin,"dry" if _prizes[i].is_empty() else "stop", _landed)
				_landed += 1
	elif _drag == -2: _pull = move_toward(_pull, 0, delta*7)
	_layout(spin_time)
	_refresh()

func _icon(view: TextureRect, id: String) -> void:
	var tex: Texture2D = _pool_icons.get(id)
	if view.texture != tex:
		view.texture = tex
		STYLE.style_icon(view, id)

func _layout(t: float) -> void:
	var slam := _impact * sin(_impact*PI*2)
	_kick = roundf((1.8 if _tier != 4 else 4.5)*slam)
	var cx: int = CENTER[skin]
	var rest := _age >= 0
	if banner.visible:
		var u := maxf(0,_age-0.17)
		banner.position = Vector2(cx-120,252+roundf(52*exp(-9*u)*cos(16*u)))
		banner.modulate.a = smoothstep(0.16,0.32,_age)
	if skin == 2:
		var chew := smoothstep(0,0.14,t)*(1.0-smoothstep(0.53,0.92,t)) if _running else 0.0
		start.position.y = roundf(201+_pull*41-chew*19)
		start.size.y = 53+roundf(chew*8)
	for i in _slot_count:
		var p := frames[i]
		var age := t-_ends[i] if _running else (1.0 if rest else -2.0)
		var stopped := age >= 0
		var bounce := sin(age*PI/0.22) if age >= 0 and age < 0.22 else 0.0
		var x: float = cx + float(SPAN[skin])/_slot_count*(i-(_slot_count-1)*0.5)
		var y := float(HEIGHT[skin]) + _kick
		var sx := 1.0+0.11*bounce
		var sy := 1.0-0.16*bounce
		var rot := 0.0
		var offset := -11.0 if stopped else 0.0
		var dim: bool = stopped and _prizes[i].is_empty()
		var icon := icons[i]
		var other := _neighbors[i]
		other.hide()
		if skin != 0: y += sin(_clock*3+i*1.5)*1.7
		if _running and age < 0:
			var strip: Array = _strips[i]
			var n: int = strip.size()-1
			# Constant speed through the center, quadratic brake into the final symbol.
			var left := -age
			var turns: float = n*(left-0.23 if left>0.46 else left*left/0.92)/(_ends[i]-0.23)
			var step: float = n-turns
			var key := clampi(roundi(step),0,n)
			_icon(icon,strip[key])
			if skin == 0:
				offset = (step-key)*82.0 - 11*smoothstep(-0.17,0,age)
				var next := key + (1 if offset >= 0 else -1)
				if next >= 0 and next <= n:
					_icon(other,strip[next])
					other.position = ((p.size-other.size)*0.5 + Vector2(0,offset-signf(offset)*82)).round()
					other.show()
			elif skin == 1:
				sx *= maxf(0.045,absf(cos(PI*step)))
				y += sin(PI*step)*6
				offset = -11*smoothstep(-0.17,0,age)
			else:
				var u := smoothstep(-0.54,0,age)
				var flight := sin(u*PI)
				var bite := smoothstep(0.04,0.25,t)*(1.0-u)
				x += (cx-x)*bite*0.71 + (i-1)*11*flight
				y += bite*(5+sin(t*21+i)*16)-49*flight
				sx *= 1-bite*0.51+flight*0.18
				sy *= 1-bite*0.57+flight*0.13
				rot = bite*sin(i+t*9)*0.39 + flight*(0.28 if i != 1 else -0.29)
				offset = -11*u
		elif _running:
			_icon(icon,_prizes[i].get("id",""))
		if stopped:
			if dim:
				icon.texture = null
				icon.material = null
				other.texture = _empty
				other.material = null
				other.position = ((p.size-other.size)*0.5).round()
				other.show()
				offset = 0
			var lift := clampf((_age-i*0.075-0.16)/0.32,0,1)
			y += (5 if dim else -8)*sin(PI*lift)
			y += bounce*4
		p.modulate = Color("9889ac") if dim else Color.WHITE
		_labels[i].visible = stopped and not dim
		_ranks[i].visible = stopped and not dim
		icon.position = ((p.size-icon.size)*0.5 + Vector2(0,offset)).round()
		icon.scale = Vector2.ONE*(0.81 if stopped else 1.0)
		p.position = (Vector2(x,y)-p.size*0.5).round()
		p.scale = Vector2(sx,sy)
		p.rotation = rot

func _knob() -> Vector2:
	if skin == 0:
		var a := -1.395+2.68*_pull
		return Vector2(384+cos(a)*43,166+sin(a)*72)
	if skin == 1: return Vector2(383+sin(_clock*2)*3,123+_pull*73+sin(_clock*3)*2)
	return Vector2(240,231+_pull*41)

func _input(event: InputEvent) -> void:
	if _running or _age >= 0 or not is_visible_in_tree(): return
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
	var device: int = -1 if mouse else event.index
	var p: Vector2 = (event.position-position)/scale
	if event is InputEventMouseMotion and _drag == -2:
		_hover = _knob().distance_to(p) < 26
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hover else CURSOR_ARROW
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			var area := Vector2(62,31) if skin == 2 else Vector2(29,32)
			if _drag != -2 or not Rect2(_knob()-area,area*2).has_point(p): return
			_drag = device
			_grip = p.y
			_travel = 0
			_detent = 0
			_sound.play(skin,"press")
		elif _drag == device:
			_drag = -2
			if not event.canceled and (_travel < 5 or _pull >= 0.46):
				pulled.emit()
			else: _sound.play(skin,"cancel")
		else: return
	elif _drag == device:
		_travel = maxf(absf(p.y-_grip),_travel)
		_pull = clampf((p.y-_grip)/float([125,73,41][skin]),0,1)
		var tooth := floori(_pull*3.25)
		if tooth > _detent:
			_detent = tooth
			_sound.play(skin,"ratchet",tooth)
	else: return
	get_viewport().set_input_as_handled()

func _art(cell: int, clip: Rect2, at: Rect2, tint := Color.WHITE, fx := false) -> void:
	draw_texture_rect_region(FX if fx else ART,at,_src(cell,clip,fx),tint)

func _draw() -> void:
	var full := Rect2(0,0,480,300)
	var bg := Rect2(-position/scale, get_viewport_rect().size/scale).grow(2)
	draw_rect(bg,Color("100d20"))
	var extent := maxf(1.0,maxf((bg.size.x-4)/480,(bg.size.y-4)/300))
	var cover := Rect2((size-size*extent)*0.5,size*extent)
	_art(skin,full,cover)
	if _tier >= 3:
		var w := maxf(0,_age-(0.2 if _tier==4 else 0.0))
		var zoom := smoothstep(0,0.28,w)
		if _tier == 4: draw_rect(bg,Color(0.07,0.01,0.13,(1-zoom)*0.52))
		var pad := 10+5*sin(w*4)
		_art(skin+(3 if _tier==4 else 0),full,full.grow(pad),Color(1,1,1,zoom*(0.82 if _tier == 4 else 0.58)),true)
	elif _tier == 0: draw_rect(bg,Color(0.06,0.12,0.25,0.58))
	elif _tier == 1:
		var x := _winner(0).x
		draw_rect(bg,Color(0.03,0.02,0.12,0.28))
		draw_colored_polygon(PackedVector2Array([Vector2(x-12,0),Vector2(x+12,0),Vector2(x+67,217),Vector2(x-67,217)]), Color(0.98,0.8,0.44,0.29))
	var beam: Color = HUE[skin]
	for i in 20:
		var v := fposmod(i*0.618+_clock*0.07,1.0)
		var p := Vector2(fposmod(41+i*193.0,480)+sin(i+_clock)*6,276-v*250)
		draw_rect(Rect2(p.round(),Vector2.ONE*(1+i%3)),Color(beam,sin(v*PI)*0.8))
	var pose := 1 if _running else 0
	if _age >= 0: pose = [2,3,3,4,5][_tier]
	var tip := _knob().round()
	if skin == 0:
		_art(21,Rect2(355,146,39,41),Rect2(355,146,39,41))
		var hinge := Vector2(384,166)
		draw_line(hinge,tip,Color("2a0d27"),10)
		draw_line(hinge,tip,Color("b15b32"),6)
		draw_line(hinge-Vector2.ONE,tip-Vector2.ONE,Color("ffed9b"),3)
		draw_circle(hinge,7,Color("541e2c"))
		draw_circle(hinge,5,Color("ffc04d"))
		_art(21,Rect2(373,76,38,38),Rect2(tip-Vector2(19,19),Vector2(38,38)))
	elif skin == 1:
		draw_line(Vector2(379,0),tip,Color("0d273e"),5)
		draw_line(Vector2(379,0),tip,Color("f8bc58"),2)
		_art(22,Rect2(361,99,44,49),Rect2(tip-Vector2(22,24),Vector2(44,49)))
	var squash := 0.0
	if _running and skin==2: squash = 26*smoothstep(0,0.15,_clock-_spin_start)*(1.0-smoothstep(0.45,0.68,_clock-_spin_start))
	if skin==2 and _pull>0:
		draw_rect(Rect2(192,199,96,8+41*_pull), Color("d33363"))
	var dy := _kick + roundf(sin(_clock*3)*1.4 + (4 if skin==2 else 2)*_pull)
	_art(3+pose*3+skin,full,Rect2(0,dy+squash,480,300-squash))
	if not _running and _age<0 and _drag==-2:
		var arrow := tip+Vector2(14 if skin==0 else 0,30+3*sin(_clock*5))
		for j in 5:
			draw_rect(Rect2(arrow.x-6+j,arrow.y+j,13-2*j,2),HUE[skin] if _hover else CARD_TEXT)


func _winner(n: int) -> Vector2:
	for i in _prizes.size():
		if not _prizes[i].is_empty():
			if n==0: return frames[i].get_rect().get_center()
			n -= 1
	return Vector2.ZERO

func _star(canvas: Control, point: Vector2, radius: float, color: Color) -> void:
	if radius < 0.65: return
	canvas.draw_rect(Rect2(point-Vector2(1,radius),Vector2(2,radius*2)),color)
	canvas.draw_rect(Rect2(point-Vector2(radius,1),Vector2(radius*2,2)),color)
	if radius>3: canvas.draw_rect(Rect2(point-Vector2.ONE*1.6,Vector2.ONE*3.2),Color.WHITE)

func _foreground(c: Control) -> void:
	var cx: int = CENTER[skin]
	if _running:
		for i in 3:
			var p := start.position+start.size*0.5+Vector2((i-1)*13,0)
			c.draw_circle(p,3.5,Color("411432"))
			c.draw_circle(p-Vector2(0,1),2.5 if sin(_clock*13-i*1.4)>0 else 1.5,CARD_TEXT)
	if skin==0:
		for i in 13:
			var v := maxf(0.0, sin(_clock*(17 if _running else 5)+i*0.86))
			_star(c,Vector2(111+i*20,206+_kick),v*3.6,CARD_TEXT)
	else:
		for i in 5:
			_star(c,Vector2(cx+(i-2)*57,76+sin(i*7+_clock)*5),sin(i+_clock*3)*3.9,HUE[skin])
	if _tier < 0: return
	if _tier == 0:
		for i in 2:
			var p := Vector2(120+181*i,10+sin(_age*4+i)*3)
			c.draw_texture_rect_region(FX,Rect2(p,Vector2(64,69)),_src(6,Rect2(58,11,64,69),true))
		for i in 18:
			var p := Vector2(126+180*(i%2)+fposmod(13*i,54),62+fposmod(31*i+_age*95,156))
			c.draw_line(p,p+Vector2(-1,6),Color(0.49,0.8,1,0.69),1.2)
		return
	if _tier == 2:
		var a := _winner(0)+Vector2(0,-49)
		var b := _winner(1)+Vector2(0,-49)
		for i in 22:
			var v := float(i)/21
			var p := a.lerp(b,v)-Vector2(0,sin(v*PI)*17)
			c.draw_circle(p,2.4+sin(_age*8-v*6),HUE[skin])
	for i in _slot_count:
		if _prizes[i].is_empty(): continue
		var rect := frames[i].get_rect().grow(-2)
		var color: Color = Color("ffdf6a") if _tier>=3 else HUE[skin]
		if _tier==4: color = PRISM[(i*3+floori(_age*8))%7]
		c.draw_rect(rect,Color(color,0.91),false,1.6)
		_star(c,rect.position,4+sin(_age*6+i)*2,color)
		_star(c,rect.end,4-sin(_age*6+i)*2,color)
		if _tier==1:
			for j in 9:
				var angle := j*TAU/9+_age*1.6
				_star(c,rect.get_center()+Vector2(cos(angle)*39,sin(angle)*54),2+sin(_age*8+j),CARD_TEXT)
	if _tier<3: return
	var big := _tier==4
	var u := _age-(0.19 if big else 0.0)
	if u<0: return
	# Analytic bursts with a fixed cost. No particle nodes or per-spin tweens.
	for j in (64 if big else 33):
		var life := fposmod(u*(0.41+(j%7)*0.029)-float(j%11)*0.015,1.0)
		var side := -1 if (j%2)==0 else 1
		var p := Vector2(cx+side*(84+fposmod(41*j,134)*life+sin(9*life+j)*20),
			212-life*(686+fposmod(173*j,370))+790*life*life)
		if p.y<0 or p.y>300: continue
		if big:
			c.draw_rect(Rect2(p.round(),Vector2(2+absf(cos(life*18+j))*4,4)),PRISM[j%7])
		else:
			var dims := Vector2(5+8*absf(sin(life*20+j)),14)
			c.draw_texture_rect_region(FX,Rect2(p,dims),_src(6,Rect2(62,122,14,16),true))
		if j%5==0: _star(c,p+Vector2(5,-4),3,CARD_TEXT)
