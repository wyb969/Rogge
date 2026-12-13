extends RefCounted

# Two depth passes on the same curve let the coils pass behind the player.
# Geometry is indexed by the combat clock; no RNG, particle nodes or tweens.
const LEFT := Color("55e5e0")
const RIGHT := Color("ff9436")
const GOLD := Color("ffdb66")
const CREAM := Color("fff4bf")
const OCHRE := Color("bf6426")
const MANE := Color("b34525")
const OUTLINE := Color("422331")
const TEAL := Color("7ff4d4")
const WHITE := GamePalette.HIT_FLASH_WHITE
const INK := GamePalette.INK
const HEAD := preload("res://rogge_art/dragon/dragon_head.png")
const AMP := preload("res://rogge_art/dragon/dragon_amp-icon.png")
const GLOVES := {
	"left_fist":preload("res://rogge_art/dragon/left_fist.png"),
	"right_fist":preload("res://rogge_art/dragon/right_fist.png")
}

static func _shine(c: Node2D, p: Vector2, size: float, color: Color, angle: float) -> void:
	if size < 1.0: return
	var arm := Vector2.from_angle(angle)*size
	for i in 2:
		var wing := arm.orthogonal()*0.19
		c.draw_colored_polygon(PackedVector2Array([p-arm,p+wing,p+arm,p-wing]),color)
		arm = arm.orthogonal()*0.72

static func _coil(angle: float, time: float, radius: float) -> Vector2:
	var wave := sin(3*angle-time*5.6)
	return Vector2(cos(angle)*(radius+3*wave),sin(angle)*radius*0.69+wave*4.3+1.5)

static func dragon(c: Node2D, p: Vector2, t: float, behind: bool, beat: float) -> void:
	var fade := smoothstep(0,0.22,t)*(1-smoothstep(5.57,6,t))
	if fade < 0.005: return
	var pulse := pow(1.0-fmod(t,0.375)/0.375,3)
	var radius := 42.0+3*pulse+beat*2.0+sin(t*3)*3+13*(1-fade)
	var head_angle := -0.92+t*TAU/1.5
	var span := 4.35*smoothstep(-0.07,0.54,t)*(1.0-smoothstep(5.44,6.16,t))
	if behind:
		# Rhythmic wake on the floor, dim enough to preserve hostile tells.
		for i in 3:
			var start := head_angle+i*TAU/3
			c.draw_arc(p,radius+5+4*pulse,start,start+0.87,12,Color(GOLD,fade*(0.13+0.18*pulse)),1.5)
		for i in 10:
			var spark := p+Vector2.from_angle(i*2.4+t*1.1)*(radius+6+(i%3)*4)
			spark.y -= 13*fmod(t*1.5+i*0.37,1.0)
			_shine(c,spark,2.2+1.7*sin(t*8+i*2.1),Color(CREAM,fade*0.83),PI/2)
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
			c.draw_colored_polygon(PackedVector2Array([center-axis*4,tip,center+axis*2]),Color(MANE,opacity))
			c.draw_line(center,tip,Color(TEAL if j%6==0 else GOLD,opacity),1.4)
		c.draw_line(last,at,Color(OUTLINE,opacity),2*width+2)
		c.draw_circle(center,width+0.65,Color(OUTLINE,opacity))
		c.draw_line(last-axis*1.5,at,Color(OCHRE,opacity),width*1.86)
		c.draw_line(last-axis*1.5-fin,at-fin,Color(GOLD,opacity),width*1.08)
		c.draw_circle(center-fin*0.65,width*0.72,Color(GOLD,opacity))
		if j%2==1:
			c.draw_line(center-fin*width*0.65-axis*1.5,center-fin*width*0.65+axis*1.5,Color(CREAM,opacity),1.6)
			c.draw_rect(Rect2((center+fin*width*0.46).round(),Vector2(2,2)),Color(MANE,opacity))
	# The near scale overlaps the back of the next segment. Keep the small
	# red chevrons visible even when the curve turns towards the camera.
	for j in range(7,COUNT-2,2):
		var a := head_angle-(1.0-float(j)/COUNT)*span
		if (sin(a)<0) != behind: continue
		var at := (p+_coil(a,t,radius)).round()
		var axis := Vector2(-sin(a),cos(a)*0.69).normalized()
		var rim := axis.orthogonal()
		var scale_color := Color(MANE,fade*0.86)
		c.draw_line(at-rim*2,at+axis*1.5,scale_color,1)
		c.draw_line(at+axis*1.5,at+rim*2,scale_color,1)
	if (sin(head_angle)<0) != behind: return
	var neck := p+_coil(head_angle,t,radius)
	var tangent := _coil(head_angle+0.10,t,radius)-_coil(head_angle-0.10,t,radius)
	var scale := 0.88 + 0.10*pulse + 0.06*beat
	var flip := 1.0 if tangent.x>=0 else -1.0
	var angle := clampf(atan2(tangent.y,absf(tangent.x)),-0.95,0.95)*flip
	c.draw_set_transform(neck.round(),angle,Vector2(flip*scale,scale))
	c.draw_texture(HEAD,Vector2(-9,-14),Color(1,1,1,fade))
	_shine(c,Vector2(14,-3),2+3*pulse,Color(TEAL,fade),0)
	c.draw_set_transform(Vector2.ZERO)

static func music(c: Node2D, at: Vector2, time: float) -> void:
	# A short amp flourish at the opening chord, away from the health bar.
	if time>1.10: return
	var f := smoothstep(0,0.08,time)*(1.0-smoothstep(0.66,1.10,time))
	var p := (at+Vector2(0,-40-13*time)).round()
	var beat := pow(1.0-fmod(time,0.375)/0.375,2)
	var size := 16+4*beat
	c.draw_texture_rect(AMP,Rect2(p-Vector2.ONE*size/2,Vector2.ONE*size),false,Color(1,1,1,f))
	for i in 2:
		for j in 2:
			c.draw_arc(p,12+j*4+3*(1-beat),i*PI-0.44,i*PI+0.44,6,Color(GOLD,f*(0.85-0.24*j)),1.6)

static func _glove(c: Node2D, id: String, pos: Vector2, angle: float, size: Vector2, alpha := 1.0) -> void:
	var tex: Texture2D = GLOVES[id]
	if cos(angle)<0: size.y *= -1
	c.draw_set_transform(pos.round(),angle,size)
	c.draw_texture(tex,-tex.get_size()/2,Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

static func idle(c: Node2D, p: Vector2, id: String, time: float) -> void:
	var side := -1.0 if id=="left_fist" else 1.0
	var bob := sin(time*6+side)
	var angle := -PI/2+side*(1.03+0.07*bob)
	_glove(c,id,p+Vector2(side*16,3+1.5*bob),angle,Vector2.ONE*0.75)

static func meter(c: Node2D, p: Vector2, cooldown: float, remaining: int, time: float) -> void:
	var charge := clampf(1-cooldown/6.0,0,1)
	var at := (p+Vector2(-17,16)).round()
	var lit := 12-remaining if remaining else floori(charge*12+0.0001)
	for i in 12:
		var tint := LEFT if i%2==0 else RIGHT
		var top := 2.0 if i==lit-1 and remaining else 0.0
		var box := Rect2(at+Vector2(i*3,-top),Vector2(2,2+top))
		c.draw_rect(box.grow(1),Color(INK,0.80))
		c.draw_rect(box,Color(tint,1.0 if i<lit else 0.26))
	if charge>=1.0:
		_shine(c,at+Vector2(34,1),3.0+sin(time*8),CREAM,0)

static func punch(c: Node2D, at: Vector2, id: String, s: Dictionary, dragon_active: bool) -> void:
	var side := 1.0 if s.heavy else -1.0
	var color := RIGHT if s.heavy else LEFT
	var axis: Vector2 = s.dir
	var normal := axis.orthogonal()
	var angle := axis.angle()
	var wind := clampf(s.age/s.windup,0,1)
	var out := clampf((s.age-s.windup)/(s.duration-s.windup),0,1)
	var fade := 1.0-smoothstep(0.1,0.87,out)
	var pull := smoothstep(0,0.50,wind)
	var snap := smoothstep(0.43,1.0,wind)
	var recoil := smoothstep(0.13,0.90,out)
	var thrust := snap*(1-recoil)
	var power := 1.42 if s.final else (1.08 if s.heavy else 0.93)
	var home := at+Vector2(side*16,3)
	var origin := at+normal*side*7
	var cocked := origin-axis*(4 if s.burst else 12)
	var fist := home.lerp(cocked,pull)
	var end: Vector2 = at+axis*(s.reach-9*power)+normal*side*2
	if s.landed: end = end.lerp(s.impact,0.58)
	fist = fist.lerp(end,snap).lerp(home,recoil)
	var face := lerp_angle(-PI/2+side*1.0,angle,pull*(1-recoil))
	if thrust>0.05:
		var trailing := fist-axis*6
		var core := normal*(3.0+power*2)*fade
		var tail := origin+axis*4
		if core.length_squared()>0.1 and (trailing-tail).dot(axis)>2:
			c.draw_colored_polygon(PackedVector2Array([tail,trailing+core,fist,trailing-core]),Color(color,0.57*fade))
		for j in 4:
			var offset := normal*(6+j*2)*(1 if j%2 else -1)
			c.draw_line(tail+offset*0.6+axis*(j*3),fist+offset,Color(WHITE if j==1 else color,0.8*fade),2.0 if j==0 else 1.0)
		for j in [2,1]:
			var echo: Vector2 = fist.lerp(origin,0.23*j)+normal*side*j*2
			_glove(c,id,echo,angle,Vector2(1.05,0.84)*power,0.38*fade/j)
	var stretch := Vector2(1.15-0.36*out,0.87+0.19*out)*power
	_glove(c,id,fist,face,Vector2.ONE.lerp(stretch,thrust)*(0.75+0.25*thrust))
	if not s.landed: return
	var hit: Vector2 = s.impact
	var blast := 1.0-out
	var accent := GOLD if dragon_active else color
	if (s.heavy and not s.burst) or s.final:
		var ring := lerpf(5,44 if s.final else 25,1-pow(blast,4))
		c.draw_arc(hit,ring,0,TAU,24,Color(accent,blast*0.85),1.0+blast*3.5)
		if s.final: c.draw_arc(hit,ring*0.77,0,TAU,24,Color(CREAM,blast),2.5)
	for i in (12 if s.final else 6):
		var ray := Vector2.from_angle(angle+i*2.4+s.step*0.7)
		var start := hit+ray*(4+sqrt(out)*12*power)
		c.draw_line(start,start+ray*(5+(i%4)*3)*blast*power,Color(accent if i%2 else WHITE,blast),1+i%2)
	_shine(c,hit,17*blast*blast*power,Color(color,fade),angle+0.82)
	_shine(c,hit,12*blast*blast*power,Color(WHITE,fade),angle)
