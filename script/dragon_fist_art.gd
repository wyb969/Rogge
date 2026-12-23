extends RefCounted

# Two depth passes on the same curve let the coils pass behind the player.
# Geometry is indexed by the combat clock; no RNG, particle nodes or tweens.
const LEFT := Color("55e5e0")
const RIGHT := Color("ff9436")
const GOLD := Color("ffdb66")
const CREAM := Color("fff4bf")
const TEAL := Color("7ff4d4")
const WHITE := GamePalette.HIT_FLASH_WHITE
const INK := GamePalette.INK
const BODY := preload("res://rogge_art/dragon/coil.png")
const CELL := Vector2(144,72)
const COLS := 13
const RATE := 30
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
	if behind:
		# Rhythmic wake on the floor, dim enough to preserve hostile tells.
		for i in 3:
			var start := head_angle+i*TAU/3
			c.draw_arc(p,radius+5+4*pulse,start,start+0.87,12,Color(GOLD,fade*(0.13+0.18*pulse)),1.5)
		for i in 10:
			var spark := p+Vector2.from_angle(i*2.4+t*1.1)*(radius+6+(i%3)*4)
			spark.y -= 13*fmod(t*1.5+i*0.37,1.0)
			_shine(c,spark,2.2+1.7*sin(t*8+i*2.1),Color(CREAM,fade*0.83),PI/2)
	# Two pre-baked depth slices. Use the same sample for the head's anchor
	# so it never detaches at a depth crossing. Punch recoil stays continuous.
	var frame := clampi(roundi(t*RATE),0,6*RATE-1)
	var time := float(frame)/RATE
	var pose_fade := smoothstep(0,0.22,time)*(1-smoothstep(5.57,6,time))
	var downbeat := pow(1.0-fmod(time,0.375)/0.375,3)
	var pose_radius := 42.0+3*downbeat+sin(time*3)*3+13*(1-pose_fade)
	var swell := 1.0+beat*2.0/pose_radius
	var region := Rect2(Vector2(frame%COLS,(frame/COLS)*2+int(not behind))*CELL,CELL)
	var origin := Vector2(72,58 if behind else 14)
	c.draw_texture_rect_region(BODY,Rect2(p-origin*swell,CELL*swell),region)
	head_angle = -0.92+time*TAU/1.5
	if (sin(head_angle)<0) != behind: return
	var neck := p+_coil(head_angle,time,pose_radius)*swell
	var tangent := _coil(head_angle+0.10,time,pose_radius)-_coil(head_angle-0.10,time,pose_radius)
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
