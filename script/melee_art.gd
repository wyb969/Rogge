extends RefCounted

# World-space effects sampled from the combat clock, including pause and hit stop.
const SPRITES := {
	"twin_fangs":preload("res://rogge_art/melee/twin_fangs.png"),
	"star_maul":preload("res://rogge_art/melee/star_maul.png"),
	"cloud_pike":preload("res://rogge_art/melee/cloud_pike.png"),
}
const GRIP := {"twin_fangs":Vector2(6,10), "star_maul":Vector2(8,15), "cloud_pike":Vector2(10,10)}
const WHITE := GamePalette.HIT_FLASH_WHITE
const INK := GamePalette.INK
const MINT := Color("62f5e2")
const GOLD := Color("ffd06a")
const VIOLET := Color("baa5ff")

static func _weapon(c: Node2D, id: String, hand: Vector2, angle: float, scale: Vector2, alpha := 1.0) -> void:
	c.draw_set_transform(hand.round(), angle, scale)
	c.draw_texture(SPRITES[id], -GRIP[id], Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

static func _spark(c: Node2D, p: Vector2, size: float, tint: Color, angle := 0.0) -> void:
	if size < 1: return
	var along := Vector2.from_angle(angle)*size
	var across := along.orthogonal()
	for axis: Vector2 in [along, across*0.68]:
		var wing := axis.orthogonal()*0.19
		c.draw_colored_polygon(PackedVector2Array([p-axis, p+wing, p+axis, p-wing]), tint)

static func _arc(c: Node2D, origin: Vector2, end: float, sweep: float, reach: float, width: float, tint: Color) -> void:
	if absf(sweep) < 0.02 or width < 0.05: return
	var points := PackedVector2Array()
	points.resize(42)
	for i in 21:
		var k := i / 20.0
		var axis := Vector2.from_angle(end - sweep * (1-k))
		var r := reach*(0.76+0.24*k)
		points[i] = origin + axis*r
		points[41-i] = origin + axis*(r-width*(0.05+0.95*k))
	c.draw_colored_polygon(points, tint)

static func idle(c: Node2D, id: String, slot: int, p: Vector2, time: float) -> void:
	var side := -1.0 if slot == 1 else 1.0
	var drift := sin(time*4.2+slot)
	var hand := p+Vector2(side*15, 6 + 1.4*drift)
	var angle := -0.94 + 0.065*drift
	if slot == 2:
		angle += 1.38
	elif id == "cloud_pike":
		angle += 0.38
	if id == "twin_fangs" and slot == 0:
		_weapon(c, id, p+Vector2(-15,6-drift), -PI-angle, Vector2(0.72,-0.72))
	var size := 0.72 if id == "twin_fangs" else 0.64
	_weapon(c, id, hand, angle if side > 0 else -PI-angle, Vector2(size,side*size))

static func combo(c: Node2D, p: Vector2, chain: int, left: float) -> void:
	for i in chain:
		var at := (p+Vector2(10*i-5, -26)).round()
		var up := Vector2.UP * (4 + maxf(0.0, left-1.4)*18)
		var right := Vector2.RIGHT * 3
		c.draw_colored_polygon(PackedVector2Array([at-up, at-right, at+up, at+right]), INK)
		_spark(c, at, 4, Color(MINT if chain == 1 else WHITE, minf(1,left*5)), PI/2)

static func attack(c: Node2D, id: String, s: Dictionary, hand: Vector2) -> void:
	var time: float = s.age - s.windup
	var wind := clampf(s.age / s.windup, 0, 1)
	var out := clampf(time / (s.length - s.windup), 0, 1)
	match id:
		"twin_fangs": _slice(c,s,hand,time,out)
		"star_maul": _hammer(c,s,hand,wind,out)
		"cloud_pike": _thrust(c,s,hand,wind,out)

static func _slice(c: Node2D, s: Dictionary, hand: Vector2, time: float, out: float) -> void:
	var center: Vector2 = s.center.lerp(hand,smoothstep(0.34,1,out)) if s.done else hand
	var side: float = s.side
	var span := 4.75 if s.finish else 2.85
	var t := clampf((time+0.046)/(0.145 if s.finish else 0.094),0,1)
	var turn := smoothstep(0.0,1.0,t)
	var end: float = s.dir.angle()+side*(-1.46+span*turn+maxf(0.0,-time-0.046)*13)
	var sweep := side*span*minf(turn, (1-out)*1.45)
	var fade := 1.0 - smoothstep(0.50,1.0,out)
	var reach: float = s.reach
	var extent := smoothstep(0.0,0.29,t)*(1-smoothstep(0.58,1.0,out))
	var radius := lerpf(37,reach,extent)
	var scale := Vector2(1+0.24*extent,side)
	for i in (2 if s.finish else 1):
		var a := end+i*PI
		var axis := Vector2.from_angle(a)
		var tip := center+axis*radius
		if t > 0:
			_arc(c,center,a,sweep,radius,16,Color("2199be",0.44*fade))
			_arc(c,center,a,sweep,radius-1,9,Color(MINT,0.85*fade))
			_arc(c,center,a,sweep*0.9,radius,3.5,Color(WHITE,fade))
			_arc(c,center,a-side*0.26,sweep*0.75,radius+6,1.8,Color(MINT,fade))
			for j in 6:
				var r := radius+5+float((j*7)%12)*out
				var split := center+Vector2.from_angle(a-sweep*(j+1)/7.0)*r
				c.draw_rect(Rect2(split.round(),Vector2.ONE*(2+j%2)),Color(MINT,fade))
			_spark(c,tip,11*extent,Color(WHITE,fade),a)
		for j in [2,1,0]:
			var prev: float = a-sweep*0.072*j
			if j > 0 and t < 0.1: continue
			var grip := center+Vector2.from_angle(prev)*(radius-24*scale.x)
			_weapon(c,"twin_fangs",grip,prev+0.19*side,scale,1 if j==0 else 0.31/j)
	if not s.finish:
		_weapon(c,"twin_fangs",hand+Vector2(-15*side,5), -PI/2-side*0.64, Vector2(0.74,-side*0.74))

static func _hammer(c: Node2D, s: Dictionary, hand: Vector2, wind: float, out: float) -> void:
	var center: Vector2 = s.center
	var reach: float = s.reach
	var side := -1.0 if s.dir.x < 0 else 1.0
	var lift := smoothstep(0,0.65,wind)
	var slam := smoothstep(0.64,1.0,wind)
	var fade := 1.0 - out
	var recoil := sin(PI*sqrt(out))*13.0
	var settle := smoothstep(0.52,1,out)
	var start := hand + Vector2(14*side,4)
	var angle := lerpf(-0.89-1.12*lift,0.29,slam) - recoil*0.035
	var head := (start+Vector2.from_angle(angle)*30).lerp(center+Vector2(0,-5-recoil),slam)
	head = head.lerp(start+Vector2(15,-17),settle)
	angle = lerpf(angle,-0.94,settle)
	if side < 0:
		head.x -= (1-slam)*cos(angle)*60.0 + settle*30
		angle = -PI-angle
	if not s.done:
		# Four converging embers telegraph the fixed landing point to the player.
		for j in 4:
			var axis := Vector2.from_angle(j*PI/2+wind*0.8)
			var r := lerpf(reach,6,wind)
			c.draw_line(center+axis*r, center+axis*(r+9), Color(GOLD,wind), 2)
		c.draw_circle(center, 3+6*wind, Color(GOLD,0.5*wind))
		_spark(c,head+Vector2(8,-10),10*sin(PI*wind),WHITE)
		if slam > 0:
			_arc(c,center,side*slam-PI/2,1.35*side*slam,44,12,Color(GOLD,0.6))
	else:
		var radius := reach*(1.0-pow(1.0-out,5))
		c.draw_circle(center,reach,Color(GOLD,0.13*fade*fade))
		c.draw_arc(center,radius,0,TAU,32,Color(GOLD,fade),1.0+6*fade*fade)
		c.draw_arc(center,radius*0.9,0,TAU,32,Color(WHITE,fade),1.5)
		for i in 9:
			var axis := Vector2.from_angle(i*2.4+0.27)
			var length := radius*(0.56+(i%3)*0.17)
			var bend := center+axis*length*0.46+axis.orthogonal()*5
			var fissure := PackedVector2Array([center,bend,bend-axis.orthogonal()*6,center+axis*length])
			c.draw_polyline(fissure,Color(INK,fade),4)
			c.draw_polyline(fissure,Color(GOLD,fade*fade),1.5)
			var stone := center+axis*(4+length*1.12)-Vector2(0, sin(PI*out)*(19+i%4*7))
			var box := Rect2(stone.round(),Vector2.ONE*(3+i%3))
			c.draw_rect(box.grow(1),Color(INK,fade))
			c.draw_rect(box,Color(GOLD if i%2 else WHITE,fade))
		_spark(c,center,46*pow(fade,5),WHITE,0.18)
	var scale := Vector2(1+lift*0.15,side*(1.02+0.18*lift-0.45*slam*pow(fade,6)))*(1-0.36*settle)
	_weapon(c,"star_maul",head-Vector2.from_angle(angle)*27*scale.x,angle,scale)

static func _thrust(c: Node2D, s: Dictionary, hand: Vector2, wind: float, out: float) -> void:
	var center: Vector2 = s.center.lerp(hand,smoothstep(0.34,1,out)) if s.done else hand
	var axis: Vector2 = s.dir
	var normal := axis.orthogonal()
	var angle := lerp_angle(axis.angle(),-0.56,smoothstep(0.55,1,out))
	var reach: float = s.reach
	var lunge := smoothstep(0.48,1.0,wind)
	var retract := smoothstep(0.22,0.95,out)
	var fraction := lunge*(1.0-retract)
	var fade := 1.0-smoothstep(0.04,0.87,out)
	var slide := 11-23*smoothstep(0.0,0.53,wind)
	var grip := center+axis*lerpf(slide,reach-76,fraction)
	var settle := smoothstep(0.45,1,out)
	grip = grip.lerp(hand+Vector2(15,6),settle)
	var scale := Vector2(0.85+0.40*fraction,0.88+0.07*fraction).lerp(Vector2.ONE*0.64,settle)
	if lunge>0.01 and fade>0.01:
		var tip := center+axis*(reach*lunge)
		var base := center+axis*12
		for j in 2:
			var width := normal*(11-6*j)*fade
			if width.length_squared() < 0.01: break
			c.draw_colored_polygon(PackedVector2Array([base,tip-axis*21+width,tip+axis*5,tip-axis*21-width]),Color(VIOLET,fade*(0.32+0.26*j)))
		for j in 6:
			var flank := normal*(7+j*1.7)*(1 if j%2 else -1)
			c.draw_line(tip+flank-axis*(29+(j*17)%54)*fade,tip+flank-axis*(j*19%37),Color(WHITE if j%2 else VIOLET,fade),1.5)
		for ghost in [1,2]:
			_weapon(c,"cloud_pike",grip-axis*(ghost*14*fraction),angle,scale,0.22*fade)
	# Extend the shaft to the hand at full reach. Do not stretch the pixel tip.
	if fraction > 0.38:
		var socket := hand+axis*9
		var shaft := grip-socket
		if shaft.dot(axis)>5:
			c.draw_line(socket,grip,INK,5)
			c.draw_line(socket,grip,Color("6279a8"),2.3)
			c.draw_line(socket-normal,grip-normal,Color("bcd7ec"),1.0)
			for k in 3:
				var joint := socket+shaft*(k/3.0)
				c.draw_line(joint-normal*2,joint+normal*2,GOLD if k==0 else VIOLET,1.8)
	_weapon(c,"cloud_pike",grip,angle,scale)
	if s.done:
		var tip := center+axis*reach
		_spark(c,tip,fade*(25 if s.sweet else 11),VIOLET,angle+0.64)
		_spark(c,tip,fade*(20 if s.sweet else 9),WHITE,angle)
		if s.sweet:
			for i in 8:
				var ray := Vector2.from_angle(angle+i*TAU/8)
				c.draw_line(tip+ray*(5+out*27),tip+ray*(13+out*23),Color(WHITE,fade),2)
