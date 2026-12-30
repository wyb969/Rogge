extends CanvasLayer
## One paused encounter, one clock. No game actors, hitboxes or timers are
## spawned by this view. All marks are in seconds on the stereo cue.
signal finished

const LAKE := preload("res://assest/reversal/dusk.png")
const AUDIO := preload("res://assest/reversal/soul_crossing.wav")
const BOSSES: Array[SpriteFrames] = [
	preload("res://rogge_art/bosses/lizard/animations.tres"),
	preload("res://rogge_art/bosses/knight/animations.tres"),
	preload("res://rogge_art/bosses/tide/animations.tres"),
	preload("res://rogge_art/bosses/thunder/animations.tres"),
	preload("res://rogge_art/bosses/wind-ranged/animations.tres"),
	preload("res://rogge_art/bosses/aegis/animations.tres"),
]
const WING := preload("res://rogge_art/bosses/wind-melee/animations.tres")
const END := 4.25
const STARTLE := [0.38, 0.51]
const POP := [1.21, 1.31]
const CROSS := 2.13
# ARRIVE is indexed by spirit, not by the body it enters.
const ARRIVE := [2.91, 3.05]
const HUE := [Color("51f4ff"), Color("ffab56")]
const EDGE := [Color("167dc9"), Color("e34a51")]
const LIGHT := [Color("dcffff"), Color("fff3ce")]
const NIGHT := Color("090928")
const GROUND := 450.0
var suspended := false:
	set(value):
		suspended = value
		if _sound != null: _sound.stream_paused = value
var _panel: Control
var _sound: AudioStreamPlayer
var _age := 0.0
var _glow: Texture2D
var _cast: Array[Figure] = []
var _wing: Figure
var _feet := [Vector2.ZERO, Vector2.ZERO]
var _height := [124.0, 166.0]
var _unit := 1.0
var _origin := Vector2.ZERO
var _width := 960.0
var _top := 0.0
var _bottom := 540.0
var _scale := 1.0

class Figure:
	var poses: Array[Texture2D] = []
	var spirit: Texture2D
	var anchor: Vector2
	var height: float

	func _init(frames: SpriteFrames, player: bool) -> void:
		var names := ["idle_right","hurt_right","cast_right"] if player else ["idle","hurt","phase_shift"]
		for clip in names:
			poses.append(frames.get_frame_texture(clip, 0))
		var source := poses[0].get_image()
		if source.is_compressed(): source.decompress()
		var bounds := source.get_used_rect()
		anchor = Vector2(bounds.get_center().x, bounds.end.y)
		height = bounds.size.y
		# Preserve the actual costume and silhouette. Colour only the occupied
		# pixels, giving the outermost pixels a thin, bright rim.
		var img := source.get_region(bounds)
		img.convert(Image.FORMAT_RGBA8)
		var base := Color("07528f") if player else Color("bc2b29")
		var bright := Color("e1ffff") if player else Color("fff6db")
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 0.1: continue
				var p := Vector2i(x, y) + bounds.position
				var rim := false
				for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if not bounds.has_point(p + dir) or source.get_pixelv(p + dir).a < 0.1:
						rim = true
						break
				img.set_pixel(x, y, bright if rim else base.lerp(bright, minf(1.0, 0.12 + 1.2*c.get_luminance())))
		spirit = ImageTexture.create_from_image(img)

func _ready() -> void:
	layer = 155
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	hide()
	_panel = Control.new()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(func(): paint(_panel, _panel.size, _age))
	_sound = AudioStreamPlayer.new()
	get_node("/root/AudioManager").configure_sfx(_sound)
	_sound.stream = AUDIO
	_sound.volume_db = -4.5
	add_child(_sound)

func prepare(stage: int, hero_frames: SpriteFrames) -> void:
	_cast = [Figure.new(hero_frames, true), Figure.new(BOSSES[stage-1], false)]
	_wing = Figure.new(WING, false) if stage == 5 else null
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var k := maxf(0.0, 1.0 - Vector2(x-31.5, y-31.5).length()/32.0)
			img.set_pixel(x, y, Color(Color.WHITE, k*k*(3.0-2.0*k)))
	_glow = ImageTexture.create_from_image(img)

func play(stage: int, hero_frames: SpriteFrames) -> void:
	prepare(stage, hero_frames)
	_age = 0
	_sound.play()
	_sound.stream_paused = suspended
	show()
	set_process(true)
	_panel.queue_redraw()

func stop() -> void:
	set_process(false)
	hide()
	_sound.stop()

func _process(delta: float) -> void:
	if suspended or not is_processing(): return
	# Sound plays at real speed even when a hit stop overlaps the toss.
	_age += delta / maxf(Engine.time_scale, 0.001)
	# Catch up after a dropped web frame without depending on audio being
	# enabled or advancing in a muted/headless session.
	if DisplayServer.get_name() != "headless" and _sound.playing:
		var played := _sound.get_playback_position()
		if played > _age + 0.085: _age = played
	if _age >= END:
		stop()
		finished.emit()
		return
	get_node("/root/AudioManager").focus_sfx(0.14)
	_panel.queue_redraw()

func _transform(p: Object, position := Vector2.ZERO, angle := 0.0, scale := Vector2.ONE) -> void:
	p.draw_set_transform(_origin + position*_unit, angle, scale*_unit)

func _bloom(p: Object, at: Vector2, radii: Vector2, c: Color) -> void:
	if c.a > 0.005:
		p.draw_texture_rect(_glow, Rect2(at-radii,radii*2.0), false, c)

func _spark(p: Object, at: Vector2, length: float, c: Color) -> void:
	if length < 0.4: return
	var h := length*0.17
	p.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0,-length), at + Vector2(h,-h), at + Vector2(length*0.72,0),
		at + Vector2(h,h), at + Vector2(0,length), at + Vector2(-h,h),
		at + Vector2(-length*0.72,0), at + Vector2(-h,-h)]), c)

func paint(p: Object, bounds: Vector2, t: float) -> void:
	if bounds.x < 1.0 or bounds.y < 1.0: return
	# Compose on a 540-unit stage. In portrait, extend the sky and foreground
	# rather than squeezing either figure or cropping the flight.
	_width = maxf(452.0, 540.0*bounds.x/bounds.y)
	var extra := (bounds.y*_width/bounds.x - 540.0)
	_top = -extra*0.78
	_bottom = 540.0 + extra*0.22
	_scale = minf(1.0, _width/660.0)
	var separation := minf(258.0, _width*0.247)
	# Reserve space for the partner's extended wings during the double take.
	if _wing != null: separation = minf(separation, _width*0.5-207.0*_scale)
	for i in 2:
		_feet[i] = Vector2(_width*0.5 + (2*i-1)*separation, GROUND)
		_height[i] = (129.0 if i == 0 else 164.0)*_scale
	var zoom := 1.018 + 0.038*smoothstep(0.0,1.12,t) - 0.042*smoothstep(1.18,2.2,t) + 0.03*smoothstep(2.64,3.68,t)
	_unit = zoom*bounds.x/_width
	_origin = bounds*0.5 - Vector2(_width*0.5,(_top+_bottom)*0.5)*_unit
	for mark in ARRIVE:
		var hit: float = t-mark
		if hit >= 0.0 and hit < 0.22:
			_origin += Vector2(sin(hit*120),-cos(hit*84))*4.0*exp(-hit*15.0)*_unit
	_transform(p)
	_landscape(p,t)
	_meteor(p,t)
	for i in 2: _actor(p,i,t)
	for i in 2: _stream(p,i,t)
	for i in 2: _spirit(p,i,t)
	for i in 2: _impact(p,i,t)
	_foreground(p,t)
	p.draw_set_transform(Vector2.ZERO)
	var fade := 1.0-smoothstep(0.0,0.30,t) + smoothstep(3.74,END-0.03,t)
	if fade > 0.0: p.draw_rect(Rect2(Vector2.ZERO,bounds), Color(NIGHT,fade))

func _landscape(p: Object, t: float) -> void:
	var w := maxf(_width,960.0)
	var x := (_width-w)*0.5
	# The central 960 x 540 is also the landscape crop of the tall painting.
	var top := minf(-540.0, _top)
	var bottom := maxf(700.0, _bottom)
	if top == -540.0 and bottom == 700.0:
		p.draw_texture_rect(LAKE, Rect2(x,top,w,1240), false)
	else:
		p.draw_texture_rect_region(LAKE, Rect2(x,top,w,-top), Rect2(0,0,960,540))
		p.draw_texture_rect_region(LAKE, Rect2(x,0,w,540), Rect2(0,540,960,540))
		p.draw_texture_rect_region(LAKE, Rect2(x,540,w,bottom-540), Rect2(0,1080,960,160))
	for j in 22:
		var glint := Vector2(fposmod(j*137.81,_width), _top+12.0+fposmod(j*37.17,127.0-_top))
		var light := pow(maxf(0,cos(t*2.8 + j*7.4)),4)
		_spark(p,glint,light*(2+j%4),Color("dbe7ff",light))
	# Broken, horizontal reflections stay on the lake.
	for j in 33:
		var phase := j*11.7+t*3.4
		var y := 311.0 + fposmod(j*17.96,105.0)
		var offset := cos(j*13.1)*(y-270.0)*0.74 + 9.0*sin(phase*0.4)
		var a := 0.5+0.5*cos(phase)
		var pos := Vector2(x+w*0.463+offset,y+sin(phase))
		p.draw_rect(Rect2(pos.round(),Vector2(2+12*a,1+j%2)), Color("ffebb0",0.65*a))

	# Cool the water and sky while the two luminous silhouettes cross the sun.
	var dusk := smoothstep(0.94,1.58,t)*(1.0-smoothstep(2.57,3.04,t))
	if dusk > 0:
		p.draw_rect(Rect2(0,_top,_width,_bottom-_top),Color(NIGHT,0.21*dusk))
		_bloom(p,Vector2(_width*0.5,253),Vector2(290,167),Color("332051",0.35*dusk))

func _foreground(p: Object, t: float) -> void:
	for j in 22:
		var pos := Vector2(fposmod(j*193.79,_width)+sin(t*1.2+j)*12, 386+fposmod(j*35.93,135.0)-14.0*sin(t*1.8+j*43.2))
		var a := 0.46+0.45*cos(2.7*t+j*3.58)
		_bloom(p,pos,Vector2.ONE*(6+j%7),Color("ff9b4c",a*0.4))
		p.draw_rect(Rect2(pos.round(),Vector2.ONE*(1+j%3)),Color("ffef90",a))

func _comet_path(u: float) -> Vector2:
	return Vector2((1.065 - 1.034*u)*_width, _top*0.76 - 16.0 + (108.0-_top*0.55)*u + 47.0*u*u)

func _meteor(p: Object, t: float) -> void:
	var u := (t-0.94)/1.80
	if u <= 0.0 or u > 1.45: return
	var strength := smoothstep(0.0,0.18,u)*(1.0-smoothstep(0.78,1.16,u))
	var head := _comet_path(u)
	var tail := 1.0-smoothstep(0.8,1.45,u)
	for strand in 2:
		var tint := Color("70ceff") if strand == 0 else Color("ff82b0")
		var points := PackedVector2Array()
		for j in 25:
			var k := j/24.0
			var point := _comet_path(u - k*0.72)
			point.y += k*(10.0*sin(k*7.0+1.2*t)+24.0*strand-6.0)
			points.append(point)
		p.draw_polyline(points, Color(tint,tail*0.13), 14.0)
		p.draw_polyline(points, Color(tint,tail*0.38), 5.0)
		for j in 24:
			var k := 1.0-j/24.0
			p.draw_line(points[j],points[j+1], Color(tint.lightened(0.7),k*tail), 0.6+2.8*k)
	for j in 18:
		var lag := fposmod(j*0.127 + u*0.23, 0.5)
		var tip := _comet_path(u-lag)
		var a := (1.0-lag*2.0)*tail
		tip.y += lag*(54.0*sin(j*1.83)+32.0)
		p.draw_line(tip, tip+Vector2(6+j%4,-2)*a,Color("ffdfcf",a),1.5)
		if j%4 == 0: _spark(p,tip,4.2*a,Color.WHITE)
	if strength > 0.0:
		_bloom(p,head,Vector2(94,78),Color("49a5ff",0.55*strength))
		_bloom(p,head,Vector2(38,38),Color("b4ffff",0.94*strength))
		_bloom(p,head,Vector2(104,5),Color("c3fcff",strength))
		_spark(p,head,29.0*strength,Color.WHITE)
		p.draw_circle(head, 5.5*strength, Color.WHITE)
		_bloom(p,Vector2(head.x,361),Vector2(43,49),Color("98d9ff",0.19*strength))
		for j in 9:
			var at := Vector2(head.x+9.0*sin(3.17*j+t*9),322.0+j*8.0)
			p.draw_rect(Rect2(at,Vector2(8+j%3*5,2)),Color("bcfbff",strength*0.54))

# A positive strain lengthens the figure. Keeping its feet as the pivot makes
# the landing compress into the ground, then spring back without skating.
static func _spring(elapsed: float, decay: float, speed: float) -> float:
	if elapsed < 0.0: return 0.0
	return exp(-decay*elapsed)*sin(speed*elapsed)

func _actor(p: Object, i: int, t: float) -> void:
	var f := _cast[i]
	var face := 1.0 if i == 0 else -1.0
	var startled: float = t-STARTLE[i]
	var pop: float = t-POP[i]
	var landing: float = t-ARRIVE[1-i]
	var h: float = _height[i]
	var feet: Vector2 = _feet[i]
	var shake := smoothstep(-0.03,0.03,startled)*(1.0-smoothstep(0.27,0.51,startled))
	var pull := smoothstep(-0.42,-0.02,pop)
	var hollow := smoothstep(-0.025,0.16,pop)*(1.0-smoothstep(-0.025,0.06,landing))
	var filled := smoothstep(-0.035,0.07,landing)
	var strain := 0.019*sin(t*5.6+float(i)) + _spring(startled,8.0,33.0)*0.20
	strain += 0.12*pull*(1.0-smoothstep(-0.045,0.06,pop)) - 0.135*hollow
	strain -= _spring(pop,9.0,26.0)*0.31 + _spring(landing,6.7,25.5)*0.49
	var lift := maxf(0.0, _spring(startled,7.2,18.0))*31.0
	lift += maxf(0.0,-_spring(landing,6.7,25.5))*72.0
	var jitter := sin(86.0*startled)*shake
	var at := feet + Vector2(5.2*jitter - face*shake*5.0,-lift-absf(jitter)*2.5)*_scale
	var tilt := face*(-0.12*shake-0.09*(pull-hollow-filled)+0.13*hollow+0.035*jitter + 0.12*_spring(landing,5.0,24.0))
	var shape := Vector2(face/(1.0+strain*0.80),1.0+strain)
	var restless := shake > 0.05 or (pop>=0 and landing < 0.085)
	var pose := 1 if restless else (2 if landing >= 0.085 and landing<0.40 else 0)
	var hue: Color = HUE[1-i] if filled > 0 else HUE[i]
	var energy := maxf(0.0,pull-hollow-filled) + filled*(1.0-0.54*smoothstep(0.15,0.5,landing))
	_bloom(p,feet+Vector2.DOWN*2,Vector2(h*0.83,17),Color("06071c",0.94))
	_bloom(p,feet+Vector2.UP*h*0.61,Vector2.ONE*h*0.98,Color(hue,energy*0.44))
	var body_color := Color.WHITE.lerp(Color("716382"),hollow*0.80)
	if i == 1 and _wing != null:
		# In the paired stage the other falcon remains on its partner's flank.
		_draw_pose(p,_wing,pose,at+Vector2(0.49*h,-0.03*h),tilt*0.7,shape,h*0.62,body_color.darkened(0.18))
		at.x -= h*0.13
	_draw_pose(p,f,pose,at,tilt,shape,h,body_color)
	if shake > 0.04:
		_surprise(p, at+Vector2(face*h*0.09,-h*shape.y-35.0*_scale),face,shake,startled)
	if landing > 0.0:
		# After the rebound each body visibly carries the other's light.
		var heart := at + Vector2(face*0.07*h,-0.54*h*shape.y).rotated(tilt)
		var pulse := 1.0+0.14*cos(landing*14.0)
		_bloom(p,heart,Vector2.ONE*46*pulse*_scale,Color(hue,0.76))
		_spark(p,heart,16.0*pulse*_scale,LIGHT[1-i])
		_bloom(p,feet,Vector2(108,9)*_scale,Color(hue,0.9))
		for j in 8:
			var k := fposmod(landing*0.83+j*0.37,1.0)
			var pos := feet+Vector2(cos(k*3.0+j*1.57)*h*0.54,-k*h*1.28)
			_spark(p,pos,5.5*sin(PI*k)*_scale,Color(hue,0.9))

func _draw_pose(p: Object, f: Figure, pose: int, at: Vector2, tilt: float, shape: Vector2, height: float, color: Color) -> void:
	var texture := f.poses[pose]
	_transform(p,at,tilt,shape*(height/f.height))
	p.draw_texture_rect(texture,Rect2(-f.anchor,texture.get_size()),false,color)
	_transform(p)

func _surprise(p: Object, at: Vector2, face: float, amount: float, elapsed: float) -> void:
	var pop := 1.0 + 0.52*_spring(elapsed,7.5,29.0)
	_transform(p,at,0.09*face+0.10*sin(65*elapsed),Vector2.ONE*amount*pop*_scale)
	for pad in [3, 0]:
		var c := NIGHT if pad else Color("ffed93")
		p.draw_rect(Rect2(-5,-19,10,23).grow(pad), c)
		p.draw_rect(Rect2(-4,10,8,8).grow(pad), c)
	p.draw_rect(Rect2(-3,-17,3,13),Color.WHITE)
	for side in [-1,1]:
		var a := Vector2(side*15,-10)
		p.draw_line(a,Vector2(side*25,-21),NIGHT,7.0)
		p.draw_line(a,Vector2(side*25,-21),Color("fff1ba"),3.5)
	_transform(p)

func _chest(i: int) -> Vector2:
	return _feet[i] + Vector2(0.0,-0.53*_height[i])

func _path(i: int, t: float) -> Vector2:
	var from := _chest(i)
	var dest := _chest(1-i)
	var pop: float = t-POP[i]
	var left: float = ARRIVE[i]-t
	var face := 1.0 if i == 0 else -1.0
	var altitude := (183.0 if i == 0 else 165.0) + _top*0.20
	# Stretch the tether first. At release its stored tension carries the
	# spirit past hover height, followed by a short downward recoil.
	var takeoff := 0.34*smoothstep(-0.41,0.0,pop) + 0.66*smoothstep(-0.075,0.17,pop)
	takeoff += 0.32*_spring(pop-0.08,8.6,24)
	var u := 0.0
	if t < CROSS:
		u = 0.5*(1.0-cos(PI*0.5*clampf((pop-0.18)/(CROSS-POP[i]-0.18),0.0,1.0)))
	else:
		u = 0.5 + 0.5*sin(PI*0.5*clampf((t-CROSS)/(ARRIVE[i]-0.24-CROSS),0.0,1.0))
	var start := from.lerp(Vector2(from.x,altitude),takeoff)
	start.x += face*17.0*sin(takeoff*PI)
	var end := Vector2(dest.x, 188.0 + _top*0.16 - 20*(1.0-smoothstep(0.17,0.34,left)))
	var at := start.lerp(end,u)
	at.y += (-38 if i == 0 else 88)*sin(PI*u)
	if left < 0.20:
		var dive := 1.0-maxf(left/0.20,0.0)
		at = at.lerp(dest,dive*dive)
	return at

func _stream(p: Object, i: int, t: float) -> void:
	var pop: float = t-POP[i]
	var left: float = ARRIVE[i]-t
	if pop < -0.38 or left < -0.19: return
	var here := _path(i,t)
	var pull := smoothstep(-0.38,-0.04,pop)*(1.0-smoothstep(0.0,0.155,pop))
	if pull > 0.01:
		var foot := _chest(i)
		_bloom(p,foot,Vector2.ONE*89.0,Color(HUE[i],pull*0.7))
		var bottom := foot.lerp(here,smoothstep(0.0,0.155,pop))
		var mid := bottom.lerp(here,0.5)
		var side := Vector2(17*pull,0)
		p.draw_colored_polygon(PackedVector2Array([bottom-side,mid-0.2*side,here-side,here+side,mid+0.2*side,bottom+side]),Color(HUE[i],0.5*pull))
		p.draw_line(bottom,here,Color(LIGHT[i],pull),4.0)
	if pop < -0.05: return
	var a := smoothstep(-0.05,0.13,pop)*(1.0-smoothstep(0.0,0.19,-left))
	var path := PackedVector2Array()
	for j in 17:
		var k := j/16.0
		var spot := _path(i,t-k*0.36)
		spot.y += sin(12*k+t*11.0)*8.0*k
		path.append(spot)
	p.draw_polyline(path,Color(EDGE[i],a*0.36),19.0*_scale)
	for j in 16:
		var k := 1.0-j/16.0
		p.draw_line(path[j],path[j+1],Color(HUE[i],k*a*0.84), (2.0+10.0*k)*_scale)
		p.draw_line(path[j],path[j+1],Color(LIGHT[i],k*a), (0.5+3.0*k)*_scale)
	for j in 17:
		var k := fposmod(t*1.72 + j*0.173,1.0)
		var at := _path(i,t-0.42*k)+Vector2(cos(j*2.3),sin(j*1.73))*k*40.0
		_spark(p,at, (2+j%5)*(1.0-k)*a, LIGHT[i])
	if absf(t-CROSS) < 0.27 and i == 1:
		var pulse := 1.0-smoothstep(0.0,0.26,absf(t-CROSS))
		var center := Vector2(_width*0.5,204.0 + _top*0.18)
		_bloom(p,center,Vector2(130,26),Color("ffccfb",pulse*0.81))
		_spark(p,center,24.0*pulse,Color.WHITE)

func _spirit(p: Object, i: int, t: float) -> void:
	var pop: float = t-POP[i]
	var left: float = ARRIVE[i]-t
	if pop <= -0.4 or left <= -0.04: return
	var at := _path(i,t)
	var a := smoothstep(-0.40,-0.08,pop)*smoothstep(-0.04,0.06,left)
	var f := _cast[i]
	var hue: Color = HUE[i]
	var face := 1.0 if i == 0 else -1.0
	var take := smoothstep(-0.39,0.12,pop)
	var height := lerpf(_height[i],(85.0 if i == 0 else 93.0)*_scale,take)
	var stretch := 0.42*exp(-36.0*pop*pop) + 0.35*_spring(pop,6.5,28.0)
	stretch += 0.74*(1.0-smoothstep(0.0,0.19,left)) - 0.16*exp(-130.0*(left-0.23)*(left-0.23))
	var angle := face*(0.22*exp(-8.0*(t-CROSS)*(t-CROSS))+0.05*sin(t*11.0))
	var shape := Vector2(face/(1+stretch*0.79),1+stretch)
	var size := f.spirit.get_size()
	var rect := Rect2(-size*0.5,size)
	_bloom(p,at,Vector2(1.0,1.1)*height*1.23,Color(EDGE[i],0.54*a))
	_bloom(p,at,Vector2.ONE*height*0.96,Color(hue,0.77*a))
	for j in [2,1,0]:
		var center := _path(i, t-j*0.043)
		_transform(p,center,angle,shape*(height/size.y)*(1.0-0.065*j))
		p.draw_texture_rect(f.spirit,rect,false,Color(Color.WHITE,a*(0.96 if j == 0 else 0.19/j)))
	_transform(p)
	_bloom(p,at,Vector2.ONE*height*0.54,Color(LIGHT[i],0.18*a))
	for j in 4:
		var rad := t*4.1+j*PI/2
		var orbit := at + Vector2(cos(rad)*0.67,sin(rad)*0.55)*height
		_spark(p,orbit,a*(4.5+2.8*cos(rad*1.7)),LIGHT[i])

func _impact(p: Object, i: int, t: float) -> void:
	var into_body: bool = t > CROSS
	var dt: float = t-(ARRIVE[i] if into_body else POP[i])
	if dt < 0.0 or dt >= 0.54: return
	var who := 1-i if into_body else i
	var center := _chest(who)
	var strength := (1.0 if into_body else 0.67)*_scale
	var radius := (1.0-exp(-8.0*dt))*strength
	var shine := exp(-dt*10)
	var alpha := 1.0-smoothstep(0.05,0.54,dt)
	var hue: Color = HUE[i]
	_bloom(p,center,Vector2.ONE*191*strength,Color(hue,shine*0.93))
	_bloom(p,center,Vector2.ONE*120*strength,Color(Color.WHITE,shine))
	_bloom(p,center,Vector2(242,14)*strength,Color(LIGHT[i],shine))
	_spark(p,center,86.0*shine*strength,Color.WHITE)
	if dt > 0.004 and dt < 0.36:
		var k := 1.0-dt/0.36
		_transform(p,center,0,Vector2(1,0.89))
		p.draw_circle(Vector2.ZERO,136.0*radius,Color(LIGHT[i],k),false,1.0+3.0*k)
		_transform(p)
		if into_body:
			_transform(p,_feet[who],0,Vector2(1,0.136))
			p.draw_circle(Vector2.ZERO,177.0*radius,Color(hue,k),false,4.5*k+1.0)
			_transform(p)
	for j in 24:
		var v := Vector2.from_angle(TAU*j/24.0+0.14*cos(j*2.09))
		if v.y > 0.0: v.y *= 0.52
		var at := center+v*(39+radius*(58+(j*71)%91))
		at.y += (dt*dt*191-57*dt)*strength
		var end := at + v*shine*62*strength
		p.draw_line(at,end,Color(hue,alpha),1+j%3)
		_spark(p,end,(3+j%7)*alpha*strength,LIGHT[i])
