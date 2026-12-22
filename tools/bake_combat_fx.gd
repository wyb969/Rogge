# godot --headless --script res://tools/bake_combat_fx.gd
# Rasterize the original 32-link dragon and mine metalwork at export resolution.
# No image access, curve tessellation or frame generation during gameplay.
extends SceneTree
const GOLD := Color("ffdb66")
const CREAM := Color("fff4bf")
const OCHRE := Color("bf6426")
const MANE := Color("b34525")
const OUTLINE := Color("422331")
const TEAL := Color("7ff4d4")
const HALF := Vector2i(144,72)
const COLS := 13
const RATE := 30
var tile: Image
var clipped := false

func _pixel(x: int, y: int, tint: Color) -> void:
	if x<0 or y<0 or x>=tile.get_width() or y>=tile.get_height():
		clipped = true
		return
	tile.set_pixel(x,y,tile.get_pixel(x,y).blend(tint))

func _line(a: Vector2, b: Vector2, tint: Color, width: float) -> void:
	var r := maxf(0.55,width*0.5)
	var low := (a.min(b)-Vector2.ONE*r).floor()
	var high := (a.max(b)+Vector2.ONE*r).ceil()
	for y in range(int(low.y),int(high.y)):
		for x in range(int(low.x),int(high.x)):
			var at := Vector2(x+0.5,y+0.5)
			if Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at)<=r*r:
				_pixel(x,y,tint)

func _ellipse(p: Vector2, size: Vector2, tint: Color) -> void:
	for y in range(floori(p.y-size.y),ceili(p.y+size.y)):
		for x in range(floori(p.x-size.x),ceili(p.x+size.x)):
			if ((Vector2(x+0.5,y+0.5)-p)/size).length_squared()<=1:
				_pixel(x,y,tint)

func _fin(a: Vector2,b: Vector2,c: Vector2,tint: Color) -> void:
	var low := a.min(b).min(c).floor()
	var high := a.max(b).max(c).ceil()
	for y in range(int(low.y),int(high.y)):
		for x in range(int(low.x),int(high.x)):
			if Geometry2D.point_is_inside_triangle(Vector2(x+0.5,y+0.5),a,b,c):
				_pixel(x,y,tint)

static func _coil(angle: float, time: float, radius: float) -> Vector2:
	var wave := sin(3*angle-time*5.6)
	return Vector2(cos(angle)*(radius+3*wave),sin(angle)*radius*0.69+wave*4.3+1.5)

func _body(t: float, behind: bool) -> void:
	var p := Vector2(72,58 if behind else 14)
	var fade := smoothstep(0,0.22,t)*(1-smoothstep(5.57,6,t))
	if fade < 0.005: return
	var pulse := pow(1.0-fmod(t,0.375)/0.375,3)
	var radius := 42.0+3*pulse+sin(t*3)*3+13*(1-fade)
	var head_angle := -0.92+t*TAU/1.5
	var span := 4.35*smoothstep(-0.07,0.54,t)*(1.0-smoothstep(5.44,6.16,t))
	const COUNT := 32
	var prev := p+_coil(head_angle-span,t,radius)
	for j in range(1,COUNT+1):
		var u := float(j)/COUNT
		var a := head_angle-(1.0-u)*span
		var at := p+_coil(a,t,radius)
		var delta := at-prev
		var last := prev
		prev = at
		if (sin(a)<0) != behind: continue
		var opacity := fade*(0.80 if behind else 0.95)
		var width := (0.65+2.6*smoothstep(0,0.54,u))*(0.8+0.2*fade)
		var axis := delta.normalized()
		var fin := Vector2(cos(a),sin(a)*1.8).normalized()
		var center := at.round()
		if j%2 == 0:
			var tip := center+fin*(width+3+(j%3))-axis*4
			_fin(center-axis*4,tip,center+axis*2,Color(MANE,opacity))
			_line(center,tip,Color(TEAL if j%6==0 else GOLD,opacity),1.4)
		_line(last,at,Color(OUTLINE,opacity),2*width+2)
		_ellipse(center,Vector2.ONE*(width+0.65),Color(OUTLINE,opacity))
		_line(last-axis*1.5,at,Color(OCHRE,opacity),width*1.86)
		_line(last-axis*1.5-fin,at-fin,Color(GOLD,opacity),width*1.08)
		_ellipse(center-fin*0.65,Vector2.ONE*width*0.72,Color(GOLD,opacity))
		if j%2==1:
			_line(center-fin*width*0.65-axis*1.5,center-fin*width*0.65+axis*1.5,Color(CREAM,opacity),1.6)
			_ellipse((center+fin*width*0.46).round()+Vector2.ONE,Vector2.ONE,Color(MANE,opacity))
	# The near scale overlaps the back of the next segment. Keep the small
	# red chevrons visible even when the curve turns towards the camera.
	for j in range(7,COUNT-2,2):
		var a := head_angle-(1.0-float(j)/COUNT)*span
		if (sin(a)<0) != behind: continue
		var at := (p+_coil(a,t,radius)).round()
		var axis := Vector2(-sin(a),cos(a)*0.69).normalized()
		var rim := axis.orthogonal()
		var scale_color := Color(MANE,fade*0.86)
		_line(at-rim*2,at+axis*1.5,scale_color,1)
		_line(at+axis*1.5,at+rim*2,scale_color,1)

func _mines() -> Image:
	# 32 glint phases, followed by the indicator and eight sizes of splash.
	var sheet := Image.create(8*36,5*28,false,Image.FORMAT_RGBA8)
	tile = Image.create(36,28,false,Image.FORMAT_RGBA8)
	var p := Vector2(18,14)
	for i in 32:
		tile.fill(Color(0,0,0,0))
		_ellipse(p+Vector2(0,5),Vector2(17,7.65),GamePalette.shadow(0.45))
		_ellipse(p,Vector2(15,10.2),GamePalette.INK)
		var center := p-Vector2(0,1.36)
		_ellipse(center,Vector2(13,8.84),GamePalette.UI_GREY_BORDER)
		_ellipse(center,Vector2(11.2,7.62),GamePalette.UI_GREY_DARK)
		var squash := Vector2(1,0.68)
		var phase := i*TAU/32
		for j in 8:
			_line(center+Vector2.from_angle(phase+j*1.4/8)*10*squash,center+Vector2.from_angle(phase+(j+1)*1.4/8)*10*squash,Color(GamePalette.UI_GREY_ACTIVE,0.9),1.5)
		_line(p+Vector2(-8,-4)*squash,p+Vector2(6,-7)*squash,Color(GamePalette.UI_GREY_ACTIVE,0.4),1)
		for j in 4:
			_ellipse(p+Vector2.from_angle(PI*0.25+j*PI*0.5)*9*squash,Vector2(1.4,1),GamePalette.UI_GREY_ACTIVE)
		sheet.blit_rect(tile,Rect2i(0,0,36,28),Vector2i(i%8*36,i/8*28))
	tile.fill(Color(0,0,0,0))
	_ellipse(p,Vector2.ONE*5,Color(GamePalette.ENEMY_RED,0.28))
	_ellipse(p,Vector2.ONE*2.8,GamePalette.ENEMY_RED)
	_ellipse(p-Vector2(0.7,0.8),Vector2.ONE*0.9,Color(GamePalette.HIT_FLASH_WHITE,0.7))
	sheet.blit_rect(tile,Rect2i(0,0,36,28),Vector2i(0,112))
	for r in range(1,9):
		var at := Vector2i(24+r*24,120)
		for side in [-1,1]:
			sheet.fill_rect(Rect2i(at+Vector2i(-r/2,roundi(side*r*0.4)),Vector2i(r,1)),Color.WHITE)
			sheet.fill_rect(Rect2i(at+Vector2i(side*r,0),Vector2i(2,1)),Color.WHITE)
	return sheet

func _init() -> void:
	var sheet := Image.create(HALF.x*COLS,HALF.y*2*ceili(6.0*RATE/COLS),false,Image.FORMAT_RGBA8)
	tile = Image.create(HALF.x,HALF.y,false,Image.FORMAT_RGBA8)
	for i in 6*RATE:
		for layer in 2:
			tile.fill(Color(0,0,0,0))
			_body(i/float(RATE),layer==0)
			if clipped:
				push_error("Coil exceeds its frame at %d, layer %d" % [i,layer])
				quit(1)
				return
			sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,HALF),Vector2i(i%COLS,(i/COLS)*2+layer)*HALF)
	var mines := _mines()
	if clipped or sheet.save_png("res://rogge_art/dragon/coil.png")!=OK or mines.save_png("res://rogge_art/environment-ui/field.png")!=OK:
		push_error("Failed to bake combat frames")
		quit(1)
		return
	print("BAKE OK ",sheet.get_size()," ",mines.get_size())
	quit()
