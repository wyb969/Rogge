extends RefCounted
## Only the two innate, counterable actions. Stolen cards run independently.
const ART := preload("res://script/danger_art.gd")
const HOT := Color("ff335e")
const WHITE := Color("fff4d9")
enum Shape { SWEEP, DASH }
var shape := Shape.SWEEP
var origin: Vector2
var aim: Vector2
var end: Vector2
var landing := 0.0
var radius := 91.0
var half_angle := 1.18
var windup := 0.60

func _init(dash: bool) -> void:
	if dash:
		shape = Shape.DASH
		radius = 16.0
		windup = 0.64

func preferred_distance() -> float:
	return 109.0 if shape == Shape.DASH else 43.0

func lock(at: Vector2, target: Vector2, pass_distance := 0.0) -> void:
	origin = at
	aim = at.direction_to(target)
	if aim.is_zero_approx(): aim = Vector2.RIGHT
	var reach := pass_distance if pass_distance > 0 else clampf(at.distance_to(target)+59,116,246)
	end = at+aim*reach

func contains(point: Vector2) -> bool:
	var d := point-origin
	if shape == Shape.SWEEP:
		return d.length()<=radius and (d.is_zero_approx() or absf(aim.angle_to(d))<=half_angle)
	if landing>0: return point.distance_to(end)<=landing
	var along := d.dot(aim)
	return along>=0 and along<=origin.distance_to(end) and absf(d.cross(aim))<=radius

func paint(c: Node2D,t: float,released: bool) -> void:
	var alpha := 1.0-t if released else 1.0
	var hot := Color(HOT,alpha)
	var core := Color(WHITE,alpha)
	var a := c.to_local(origin)
	if shape == Shape.DASH:
		var b := c.to_local(end)
		if landing>0:
			c.draw_circle(b,landing,Color(HOT,0.12*alpha))
			c.draw_arc(b,landing,0,TAU,40,hot,2)
		if not released:
			ART.lane(c,a,b,radius,t,true,true)
		else:
			c.draw_line(a,b,Color(HOT,0.48*alpha),radius*2)
			c.draw_line(a,b,hot,7)
			c.draw_line(a,b,core,2)
			c.draw_circle(a.lerp(b,t),radius*0.6,core)
	elif not released:
		ART.sector(c,a,radius,aim.angle(),half_angle,t)
	else:
		var angle := aim.angle()-half_angle
		var stop := angle+half_angle*2
		c.draw_arc(a,radius*0.87,angle,stop,36,hot,radius*0.24)
		c.draw_arc(a,radius*0.96,angle,stop,36,core,3)
		c.draw_line(a,a+Vector2.from_angle(lerpf(angle,stop,t))*radius,core,3)
