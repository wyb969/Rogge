extends RefCounted
## A stolen card is converted to one hostile cast. All lanes, circles and
## sectors are locked once in world coordinates, then shared by art and damage.
const ART := preload("res://script/danger_art.gd")
const HOT := Color("ff335e")
const WHITE := Color("fff4d9")
const GOLD := Color("ffcd91")
enum Shape { SWEEP, LANE, DASH, BLAST, RING, WARD }
var shape := Shape.SWEEP
var id: String
var rank: int
var icon: Texture2D
var origin: Vector2
var aim: Vector2
var radius := 0.0
var inner := 0.0
var half_angle := 0.0
var starts := PackedVector2Array()
var ends := PackedVector2Array()
var windup := 0.6
var damage_scale := 1.0
var guard := 0.0
var heal := 0.0

func _init(card: Dictionary, defs: Dictionary) -> void:
	id = card.id
	rank = maxi(1,card.level)
	if defs.has(id): icon = load(defs[id].icon)
	match id:
		"ghost_dash","speed_up","wind_emblem","portal_gun","poison_trail": shape = Shape.DASH
		"gun_up","air_cannon","drone_up","rune_bolt","silver_knife","cross_blade","kienzan", \
		"small_light","cloud_pike","ice_wave","kamehameha","critical_glasses": shape = Shape.LANE
		"bomb","holy_water","molotov_up","black_hole","star_maul","big_light","lightning_ring", \
		"errand_box","echo_ember","freeze_up": shape = Shape.BLAST
		"circle_up","draw_slash","pulse_aura","solar_flare","micro_cell","dragon_amp": shape = Shape.RING
		"shield_up","regen_up","monster_necklace","lifesteal_up","pickup_up": shape = Shape.WARD
		_: shape = Shape.SWEEP
	var power := 1.0 - exp(-0.18 * (rank-1))
	damage_scale = 0.92 + 0.34 * power
	match shape:
		Shape.LANE:
			radius = 11.0 + 4.0 * power
			if id in ["kamehameha","ice_wave","air_cannon","kienzan"]:
				radius += 10.0
				windup = 0.72
			if id == "critical_glasses":
				damage_scale *= 1.28
				windup = 0.78
		Shape.DASH:
			radius = 16.0 + 5.0 * power
			windup = 0.55 if id == "speed_up" else 0.64
		Shape.BLAST:
			radius = 39.0 + 9.0 * power
			windup = 0.78
			if id in ["star_maul","bomb","big_light","black_hole"]:
				radius += 12.0
				damage_scale *= 1.12
		Shape.SWEEP:
			radius = 91.0 + 17.0 * power
			half_angle = 1.18
			if id in ["light_thorn","thorn_whip","blood_vortex"]:
				half_angle = 0.72
				radius += 45.0
			if id == "banana_fan": half_angle = 1.7
			if id == "right_fist": damage_scale *= 1.16
			if id == "left_fist": windup = 0.5
		Shape.RING,Shape.WARD:
			radius = 88.0 + 14.0 * power
			windup = 0.8
			if id in ["circle_up","pulse_aura","pickup_up","dragon_amp"]:
				inner = 44.0
				radius += 35.0
			if shape == Shape.WARD:
				damage_scale *= 0.70
				guard = (0.44 if id=="shield_up" else 0.24) + 0.14*power
				if id in ["lifesteal_up","monster_necklace","regen_up"]:
					heal = 0.012 + 0.01*power

func preferred_distance() -> float:
	match shape:
		Shape.LANE: return 88.0 if id=="cloud_pike" else 138.0
		Shape.DASH: return 109.0
		Shape.BLAST: return 92.0 if id=="star_maul" else 128.0
		_: return 68.0 if inner>0.0 else radius*0.48

func lock(at: Vector2, target: Vector2) -> void:
	origin = at
	aim = at.direction_to(target)
	if aim.is_zero_approx(): aim = Vector2.RIGHT
	var side := aim.orthogonal()
	starts.clear()
	ends.clear()
	match shape:
		Shape.DASH:
			_lane(at,at+aim*clampf(at.distance_to(target)+59,116,246))
		Shape.LANE:
			var reach := 180.0 if id=="cloud_pike" else 356.0
			_lane(at,at+aim*reach)
			if id == "drone_up":
				for signum in ([-1,1] if rank>=6 else ([-1] if rank>=4 else [])):
					var wing: Vector2 = side * 66.0 * signum
					_lane(at+wing,at+wing+aim*reach)
			elif id == "cross_blade":
				_lane(target-side*96,target+side*96)
			elif id in ["rune_bolt","silver_knife"] or (id=="gun_up" and rank>=3):
				var spread := 0.43 if id=="silver_knife" else 0.53
				_lane(at,at+aim.rotated(spread)*reach)
				_lane(at,at+aim.rotated(-spread)*reach)
		Shape.BLAST:
			starts.append(target)
			if id in ["lightning_ring","errand_box","echo_ember","freeze_up"]:
				starts.append(target+side*radius*2.5)
				if rank>=3: starts.append(target-side*radius*2.5)
		_: starts.append(at)

func _lane(a: Vector2,b: Vector2) -> void:
	starts.append(a)
	ends.append(b)

func contains(point: Vector2) -> bool:
	for i in starts.size():
		var d := point-starts[i]
		match shape:
			Shape.LANE,Shape.DASH:
				var axis := ends[i]-starts[i]
				var along := d.dot(axis)
				if along>=0 and along<=axis.length_squared() and absf(d.cross(axis))<=radius*axis.length(): return true
			Shape.SWEEP:
				if d.length()<=radius and (d.is_zero_approx() or absf(aim.angle_to(d))<=half_angle): return true
			_:
				if d.length()>=inner and d.length()<=radius: return true
	return false

func paint(c: Node2D,t: float,released: bool) -> void:
	var alpha := 1.0-t if released else 1.0
	var hot := Color(HOT,alpha)
	var core := Color(WHITE,alpha)
	for i in starts.size():
		var a := c.to_local(starts[i])
		match shape:
			Shape.LANE,Shape.DASH:
				var b := c.to_local(ends[i])
				if not released:
					ART.lane(c,a,b,radius,t,true,true)
					if id=="drone_up":
						c.draw_circle(a,8,ART.INK)
						c.draw_texture_rect(icon,Rect2(a-Vector2.ONE*8,Vector2.ONE*16),false)
				else:
					c.draw_line(a,b,Color(HOT,0.48*alpha),radius*2)
					c.draw_line(a,b,hot,7)
					c.draw_line(a,b,core,2)
					c.draw_circle(a.lerp(b,t),radius*0.6,core)
			Shape.SWEEP:
				if not released: ART.sector(c,a,radius,aim.angle(),half_angle,t)
				else:
					var angle := aim.angle()-half_angle
					var stop := angle+half_angle*2
					c.draw_arc(a,radius*0.87,angle,stop,36,hot,radius*0.24)
					c.draw_arc(a,radius*0.96,angle,stop,36,core,3)
					c.draw_line(a,a+Vector2.from_angle(lerpf(angle,stop,t))*radius,core,3)
			_:
				if not released: ART.circle(c,a,radius,t,inner)
				else:
					c.draw_arc(a,radius,0,TAU,60,hot,6)
					c.draw_arc(a,lerpf(inner+1.0,radius,t),0,TAU,60,core,3)
					for j in 8:
						var ray := Vector2.from_angle(j*PI/4)
						c.draw_line(a+ray*lerpf(inner,radius,0.6),a+ray*radius,hot,2)
				if shape == Shape.WARD and not released:
					c.draw_arc(a,26,-PI/2,-PI/2+TAU*t,36,GOLD,3)
				if id=="circle_up":
					for j in 3:
						var p := a+Vector2.from_angle(j*TAU/3+t*PI)*(radius+inner)*0.5
						c.draw_texture_rect(icon,Rect2(p-Vector2.ONE*9,Vector2.ONE*18),false,Color(Color.WHITE,alpha))
