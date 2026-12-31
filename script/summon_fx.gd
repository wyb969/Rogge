extends RefCounted
## Render only the controller's snapshots. No physics queries, per-enemy timers,
## scene nodes or particle spawns. The shield markers have a fixed draw budget.
const METER := preload("res://script/meter_paint.gd")
const ART := preload("res://script/summon_art.gd")
const SHEET := preload("res://assest/summon/effects.png")
const GLOW := Rect2(392,44,80,80)
const RING := Rect2(320,192,160,160)
const SIGHT := Rect2(443,140,30,30)
const FLASH := Rect2(386,135,52,40)
const BROKEN := Rect2(434,3,14,14)
const PULLED := Rect2(454,3,14,14)
const PLUS := Rect2(434,21,14,14)
const HOT := Color("ff5268")
const GOLD := Color("ffb339")
const MINT := Color("63efbb")
const CYAN := Color("50dbff")
const LIME := Color("ccfc62")
const BODY := [GOLD,CYAN,MINT]
const BAR_Y := [62,66,54]
const MARK_LIMIT := 14


static func _sprite(c: Node2D, source: Rect2, center: Vector2, size: Vector2, tint: Color) -> void:
	c.draw_texture_rect_region(SHEET, Rect2(center - size * 0.5, size), source, tint)


static func _ring(c: Node2D, center: Vector2, radius: float, tint: Color) -> void:
	if radius > 1.0 and tint.a > 0.01:
		_sprite(c, RING, center, Vector2.ONE * (radius * 2.10), tint)


static func _ranges(c: Node2D, t: float, hostile: bool) -> void:
	var tank: RefCounted = c.bots[0]
	var halo: RefCounted = c.bots[2]
	if tank.hp > 0:
		var r: float = tank.data.range
		var at: Vector2 = tank.pos
		var amber := HOT if hostile else GOLD
		c.draw_arc(at,r,0,TAU,60,Color(amber,0.30),1.0)
		var pulse := fposmod(t * 0.54,1.0)
		for j in 6:
			var dir := Vector2.from_angle(j * TAU / 6 - t * 0.11)
			var point := at + dir * (r - 9.0 * pulse)
			var tail := point + dir * 5.0
			var half := dir.orthogonal() * 3.5
			var edge := Color(amber,0.58)
			c.draw_line(tail-half,point,edge,1.5)
			c.draw_line(tail+half,point,edge,1.5)
	if halo.hp > 0:
		var at: Vector2 = halo.pos
		var r: float = halo.data.range
		var green := HOT if hostile else MINT
		c.draw_arc(at,r,0,TAU,64,Color(green,0.27),1.0)
		for j in 4:
			var p := at + Vector2.from_angle(j * PI * 0.5 + t * 0.08) * (r-7.0)
			_sprite(c,PLUS,p,Vector2(8,8),Color(green,0.70))
		for j in 4:
			if j == 2 or (j == 3 and not c.piloting): continue
			if j < 3 and c.bots[j].hp <= 0: continue
			var to: Vector2 = c._origin if j == 3 else c.bots[j].pos
			if at.distance_squared_to(to) > r*r: continue
			c.draw_line(at,to,Color(green,0.33),1.0)
			var marker := at.lerp(to,fposmod(t * 1.25 + j * 0.33,1.0))
			_sprite(c,GLOW,marker,Vector2(10,10),green)
			c.draw_rect(Rect2(marker-Vector2.ONE,Vector2(2,2)),Color.WHITE)


static func _markers(c: Node2D, hostile: bool) -> void:
	if c.bots[0].hp <= 0: return
	var source := BROKEN if c.bots[0].data.shred > 0 else PULLED
	var tone := Color(1.4,0.42,0.48) if hostile else Color.WHITE
	var count: int = mini(MARK_LIMIT,c._drawn.size())
	for j in count:
		# A target can die between the taunt snapshot and this draw. Check
		# the untyped value before assigning a possibly freed object to Node2D.
		if not is_instance_valid(c._drawn[j]): continue
		var target: Node2D = c._drawn[j]
		if not target.is_inside_tree() or target.is_queued_for_deletion(): continue
		if target.get(&"summon_taunter") != c: continue
		var point := target.global_position - Vector2(0,41 if hostile else 30)
		_sprite(c,source,point,Vector2(10,10),tone)


static func _aim(c: Node2D, t: float, hostile: bool) -> void:
	var lance: RefCounted = c.bots[1]
	if lance.hp <= 0 or c._aim_left <= 0: return
	var start: Vector2 = lance.pos + ART.lance_muzzle(lance.lv,lance.aim,t)
	var end: Vector2 = lance.pos + lance.aim * float(lance.data.range) - c.ARM
	var col := HOT if hostile else CYAN
	var charge := 1.0 - clampf(c._aim_left/0.35,0,1)
	c.draw_line(start,end,Color(col,0.11 if not hostile else 0.21),lance.data.width)
	c.draw_line(start,end,Color(col,0.42+charge*0.43),1.0)
	_sprite(c,GLOW,start,Vector2.ONE*(12+charge*25),Color(col,0.5+charge*0.5))
	_ring(c,start,16.0-11.0*charge,col)


static func _units(c: Node2D, t: float, hostile: bool) -> void:
	for i in 3:
		var bot: RefCounted = c.bots[i]
		if bot.hp <= 0: continue
		var at: Vector2 = bot.pos
		ART.draw_unit(c,i,bot.lv,at,bot.aim,t,bot.walking,0.0,-1.0,hostile)
		var col: Color = HOT if hostile else BODY[i]
		if bot.shield > 0:
			_ring(c,at - Vector2(0,21),40.0,Color(col,0.61 + 0.23 * sin(t * 12)))
		if bot.hurt > 0:
			_sprite(c,FLASH,at - Vector2(0,20),Vector2(29,21),Color(1,1,1,bot.hurt/0.12))
		# Compact above-body meter, no controls or labels. Warn before retirement.
		var bar := (at - Vector2(15,BAR_Y[i]+2)).round()
		if bot.life < 1.7:
			col.a = 0.55 + 0.45 * cos(t*16.0)
		var ratio := clampf(bot.hp/float(bot.data.hp),0,1)
		METER.draw_compact(c, Rect2(bar,Vector2(30,6)), ratio, col, 3, HOT if hostile else Color.TRANSPARENT)
	if not c.piloting: return
	var feet: Vector2 = c._origin
	if c.board_age >= 0.0:
		c.board_art.draw(c,feet,c.game.player.animated_sprite_2d,c.board_age,c.rank)
		return
	var age: float = c._age
	ART.draw_unit(c,3,c.rank,feet,c._facing,t,c._walking,c._flight,age,hostile)
	var accent := HOT if hostile else LIME
	if c._flight > 0.0:
		_sprite(c,RING,feet,Vector2(80,27),Color(accent,0.7))
	if age < 0: return
	var hand := feet + ART.grip_offset(age)
	var wind: float = ART.STATS.GRAB_WIND
	var wrist: Vector2 = feet + ART.FRAMES.GRIP[ART._grip_frame(age)]
	# Close the sub-frame gap between the metal gauntlet and its moving socket.
	if wrist.distance_squared_to(hand) > 4.0:
		c.draw_line(wrist, hand, Color("18293d"), 10.0)
		c.draw_line(wrist, hand, Color("a6c0c9"), 6.0)
		c.draw_line(wrist, hand, accent, 2.0)
	if ART.looking(age):
		var eye := feet + ART.FRAMES.VISOR
		var glint := sin(PI * smoothstep(0.07, 0.32, age - ART.STATS.LOOK_START))
		_sprite(c,GLOW,eye,Vector2(16,10)*(1.0+glint),Color(accent,0.8))
		if glint > 0.0:
			c.draw_line(eye-Vector2(7,0)*glint,eye+Vector2(15,0)*glint,Color(1,1,1,glint),1.8)
			c.draw_line(eye-Vector2(0,6)*glint,eye+Vector2(0,6)*glint,Color(1,1,1,glint),1.4)
	elif age < wind:
		var contact: Vector2 = c._from.lerp(hand,ART.pull(age))
		c.draw_line(hand,contact,Color(accent,0.55),4.0)
		c.draw_line(hand,contact,Color.WHITE,1.0)
	else:
		# Sample the same hand poses as the captive; the wake never catches up
		# with a different time base on slow displays.
		var last := hand
		for k in 6:
			var p := feet + ART.grip_offset(maxf(wind, age - float(k+1)*0.014))
			if p != last:
				c.draw_line(last,p,Color(accent,0.36-0.06*k),10.0-1.6*k)
				c.draw_line(last,p,Color(1,1,0.92,0.75-0.13*k),2.2-0.31*k)
			last = p
	_sprite(c,GLOW,hand,Vector2(24,24),Color(accent,0.72))


static func _rockets(c: Node2D, t: float, hostile: bool) -> void:
	var source := Rect2(391,19 if hostile else 1,28,16)
	var trail := Color("ff4a61") if hostile else Color("ff933d")
	for r in c._pool:
		if not r.flying: continue
		var dir: Vector2 = r.dir
		var at: Vector2 = r.pos - Vector2(0,r.height)
		var tail := at - dir*6.0
		var end := at - dir*(25.0 + 3.0*sin(t*47.0+r.age*23.0))
		c.draw_line(r.pos-dir*4.0,r.pos+dir*4.0,Color(0,0,0,0.34),2.3)
		c.draw_line(tail,end,Color(trail,0.55),3.4)
		c.draw_line(tail,tail.lerp(end,0.63),Color("fff9b7"),1.8)
		c.draw_set_transform(at,dir.angle())
		_sprite(c,source,Vector2.ZERO,Vector2(21,12),Color.WHITE)
		c.draw_set_transform(Vector2.ZERO)


# The controller owns the fixed 28 slots and their lifetimes. Crack and
# explosion sprites cut the particles, sparks and debris down to one quad.
static func _pulse(c: Node2D, p: RefCounted, hostile: bool) -> void:
	var fade := clampf(p.left/p.duration,0,1)
	var u := 1.0-fade
	var col: Color = p.color
	var at: Vector2 = p.at
	var r: float = p.radius
	var frame := mini(7,int(u*8))
	match p.kind:
		&"beam", &"cannon":
			var end: Vector2 = p.end
			c.draw_line(at,end,Color(col,0.20*fade),r*1.28)
			c.draw_line(at,end,Color(col,0.82*fade),r*(0.42+0.36*fade))
			c.draw_line(at,end,Color(1,1,0.92,fade),maxf(1.3,r*0.32*fade))
			_sprite(c,FLASH,at,Vector2(50,33)*fade,Color(1,1,1,fade))
		&"blast":
			_ring(c,at,r*(1-fade*fade*fade),Color(col,fade*0.82))
			var fire := Rect2((frame%4)*80,192+floori(frame*0.25)*80,80,80)
			var tint := Color(1.0,0.50,0.65) if hostile else Color.WHITE
			_sprite(c,fire,at-Vector2(0,7),Vector2.ONE*r*1.3,Color(tint,minf(1,fade*2)))
		&"land", &"slam", &"final":
			var last: bool = p.kind == &"final"
			if last and not hostile: col = Color("ffcf59")
			var crack := Rect2((frame%4)*96,floori(frame*0.25)*96,96,96)
			var tint := Color.WHITE.lerp(col,0.48)
			_sprite(c,crack,at,Vector2.ONE*r*(1.82 if last else 1.46),Color(tint,fade))
			_ring(c,at,r*(1.0-fade*fade*fade),Color(col,fade))
			if p.kind != &"land" and u < 0.42:
				# Ground shear fans outward under the flattening body. Fixed
				# two-sided spray, no new emitters or timers.
				var a := u / 0.42
				var spread := r * (0.32 + 0.64 * (1.0 - (1.0-a)*(1.0-a)))
				_sprite(c,FLASH,at,Vector2(2.1*spread, (1.0-a)*25.0),Color(tint,0.90*(1.0-a)))
				for sign_x in 2:
					var x := -1.0 if sign_x == 0 else 1.0
					var tip := at + Vector2(x*spread, -sin(a*PI)*r*0.12)
					c.draw_line(tip-Vector2(x*18.0*(1.0-a),0),tip,Color(col,1.0-a),3.0)
					if last:
						var chip := tip + Vector2(-x*9.0,-sin(a*PI)*r*0.24)
						c.draw_line(chip,chip+Vector2(x*5,-3),Color(1.0,0.92,0.59,1.0-a),3.0)
			if last: _ring(c,at,r*(1.0-fade*fade),Color(1.0,0.92,0.59,fade*0.64))
		&"heal":
			c.draw_arc(at,maxf(1,r*u),0,TAU,54,Color(col,0.54*fade),1.8)
		&"siphon":
			var spark := at.lerp(p.end,1.0-fade*fade)
			c.draw_line(at,p.end,Color(col,fade*0.38),3)
			_sprite(c,GLOW,spark,Vector2.ONE*20,Color(col,fade))
			_sprite(c,PLUS,spark,Vector2.ONE*r*3,col)
		&"plus":
			_sprite(c,PLUS,at-Vector2(0,28*u),Vector2.ONE*2*r,Color(col,minf(1,fade*2)))
		&"spawn":
			_sprite(c,RING,at,Vector2(2,0.83)*r*(1-fade*fade),Color(col,fade))
			_sprite(c,GLOW,at-Vector2(0,14),Vector2(30,72)*fade,Color(col,fade))
		&"warn":
			if not c._warned: return
			var origin: Vector2 = c._origin
			c.draw_arc(origin,r,0,TAU,56,Color(HOT,0.88),2.0)
			c.draw_arc(origin,r*(0.62+0.38*u),0,TAU,56,Color(HOT,0.65),1.3)
			_sprite(c,SIGHT,origin-Vector2(0,66),Vector2.ONE*(38-16*u),HOT)


static func paint(c: Node2D) -> void:
	if not c._running: return
	var now: float = c._now
	var hostile: bool = c.hostile
	_ranges(c,now,hostile)
	_units(c,now,hostile)
	_aim(c,now,hostile)
	for p in c._fx:
		if p.left > 0.0: _pulse(c,p,hostile)
	_rockets(c,now,hostile)
	_markers(c,hostile)
