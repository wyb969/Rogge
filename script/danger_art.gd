extends RefCounted
## Shared world-space attack tells. Callers pass a normalized clock and the actual
## hit bounds. Directional cues are open. Only circular hazards draw a perimeter.
## Every method returns the number of CanvasItem drawing commands issued.

const INK := Color(GamePalette.INK, 0.91)
const HOT := GamePalette.TELEGRAPH_EDGE
const GOLD := GamePalette.ENEMY_AMBER
const LIGHT := Color("#fff4d8")
const FILL := GamePalette.TELEGRAPH_FILL
const RUSH_ART := preload("res://script/rush_telegraph.gd")

static func edge(t: float, locked := true) -> Color:
	if not locked: return GOLD.lerp(LIGHT,0.24 * t)
	return HOT.lerp(LIGHT, 0.12 + 0.70 * smoothstep(0.76, 1.0, t))

static func _shade(t: float, locked := true) -> Color:
	return Color(FILL if locked else GOLD, (0.12 + 0.14 * t * t) if locked else 0.09)

static func _bars(c: CanvasItem, lines: PackedVector2Array, tint: Color, width := 2.0) -> int:
	if lines.is_empty(): return 0
	c.draw_multiline(lines,INK,width+2)
	c.draw_multiline(lines,tint,width)
	return 2

# Geometry for reach queries. Never stroke a collision capsule as a tell.
static func capsule_points(a: Vector2, b: Vector2, half: float, count := 14) -> PackedVector2Array:
	var angle := (b-a).angle()
	var points := PackedVector2Array()
	for i in count+1:
		points.append(b + Vector2.from_angle(angle - PI/2 + PI*i/count)*half)
	for i in count+1:
		points.append(a + Vector2.from_angle(angle + PI/2 + PI*i/count)*half)
	return points

static func lane(c, a: Vector2, b: Vector2, half: float, t: float, locked := true, compact := false, flow_scale := 1.0) -> int:
	return RUSH_ART.rails(c, a, b, half, t, locked, compact, flow_scale)

static func circle(c: CanvasItem, center: Vector2, radius: float, t: float, inner := 0.0) -> int:
	if radius <= 0 or radius <= inner: return 0
	t = clampf(t,0.0,1.0)
	var n := clampi(ceili(radius*0.68),24,72)
	var rim := edge(t)
	var calls := 3
	if inner > 0.0:
		# A ring's safe interior is always transparent, including while charging.
		c.draw_arc(center,(radius+inner)*0.5,0,TAU,n,_shade(t),radius-inner)
		c.draw_arc(center,inner,0,TAU,n,INK,4)
		c.draw_arc(center,inner,0,TAU,n,rim,1.8)
		calls += 2
	else:
		c.draw_circle(center,radius,_shade(t))
	c.draw_arc(center,radius,0,TAU,n,INK,4.5)
	c.draw_arc(center,radius,0,TAU,n,rim,1.8)
	var width := radius-inner
	var pulse := smoothstep(0.0,1.0,t)
	if width>9:
		var ring := lerpf(inner+width*0.28,radius-3.0,pulse)
		c.draw_arc(center,ring,0,TAU,n,Color(HOT,0.18+0.20*t),minf(6,width*0.20))
		c.draw_arc(center,ring,0,TAU,n,Color(LIGHT,0.38+0.58*t),1.3)
		calls += 2
	# Four notches clock into a cross. The thin exterior arc counts down
	# clockwise, leaving an empty track at the moment of impact.
	var marks := PackedVector2Array()
	for i in 4:
		var d := Vector2.from_angle(i*PI/2 + (1-pulse)*PI*0.25)
		marks.append(center+d*(radius-minf(width*0.35,8.0)))
		marks.append(center+d*(radius+2))
	calls += _bars(c,marks,LIGHT,2.5)
	if radius > 13 and t < 0.99:
		c.draw_arc(center,radius+3.5,-PI/2+TAU*t,TAU-PI/2,n,Color(GOLD,0.86),1.5)
		calls += 1
	if inner <= 0 and radius > 16:
		var r := minf(6.0, radius*0.16)
		c.draw_arc(center,r,0,TAU,5,INK,3.5)
		c.draw_arc(center,r,0,TAU,5,rim,1.75)
		calls += 2
	return calls

# Both arcs stay open at the flanks. Short slanted marks announce the reach
# without connecting back to the origin or shading the entire wedge.
static func sector(c, center: Vector2, radius: float, angle: float, half_angle: float, t: float) -> int:
	if radius <= 0.0 or half_angle <= 0.0: return 0
	if half_angle >= PI - 0.001: return circle(c, center, radius, t)
	t = clampf(t, 0.0, 1.0)
	var lo := angle - half_angle
	var hi := angle + half_angle
	var steps := clampi(ceili(half_angle * 16), 12, 48)
	var wing := radius * (0.28 + 0.68 * t * t)
	var hot := RUSH_ART.RED.lerp(RUSH_ART.EMBER, t)
	c.draw_arc(center, radius * 0.88, lo, hi, steps, Color(hot, 0.54), 2.5)
	c.draw_arc(center, wing, lo, hi, steps, Color(hot, 0.83), minf(7, wing * 0.3))
	c.draw_arc(center, wing, lo, hi, steps, LIGHT, 1.6)
	var ticks := PackedVector2Array()
	var count := clampi(ceili(half_angle * radius / 14.0), 5, 15)
	for i in count:
		var d := Vector2.from_angle(lerpf(lo, hi, (i + 0.5) / count))
		var tip := center + d * radius
		ticks.append(tip - d * minf(radius * 0.17, 11.0) + d.orthogonal() * 4.0)
		ticks.append(tip)
	c.draw_multiline(ticks, edge(t), 2.4)
	return 4

static func slash(c: CanvasItem, radius: float, angle: float, half_angle: float) -> void:
	var start := angle - half_angle
	var end := angle + half_angle
	c.draw_arc(Vector2.ZERO, radius * 0.88, start, end, 33, Color(HOT, 0.48), 5.0)
	c.draw_arc(Vector2.ZERO, radius - 3.0, start, end, 33, Color(HOT, 0.80), 7.0)
	c.draw_arc(Vector2.ZERO, radius, start, end, 33, LIGHT, 2.25)
