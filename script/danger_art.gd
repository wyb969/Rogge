extends RefCounted
## Shared world-space attack tells. Callers pass a normalized clock and the actual
## hit bounds. The outline stays fixed, only the interior markings wind up.
## Every method returns the number of CanvasItem drawing commands issued.

const INK := Color(GamePalette.INK, 0.91)
const HOT := GamePalette.TELEGRAPH_EDGE
const GOLD := GamePalette.ENEMY_AMBER
const LIGHT := Color("#fff4d8")
const FILL := GamePalette.TELEGRAPH_FILL
const RAIL := GamePalette.ENEMY_RED

static func edge(t: float, locked := true) -> Color:
	if not locked: return GOLD.lerp(LIGHT,0.24 * t)
	return HOT.lerp(LIGHT, 0.12 + 0.70 * smoothstep(0.76, 1.0, t))

static func _shade(t: float, locked := true) -> Color:
	return Color(FILL if locked else GOLD, (0.12 + 0.14 * t * t) if locked else 0.09)

static func _outline(c: CanvasItem, loop: PackedVector2Array, t: float, locked: bool) -> void:
	c.draw_polyline(loop, INK, 4.0)
	c.draw_polyline(loop, edge(t,locked), 1.7)

static func _bars(c: CanvasItem, lines: PackedVector2Array, tint: Color, width := 2.0) -> int:
	if lines.is_empty(): return 0
	c.draw_multiline(lines,INK,width+2)
	c.draw_multiline(lines,tint,width)
	return 2

# Hollow, moving chevrons are confined to the attack volume. One segmented
# line per layer keeps the cost independent of the length of a boss charge.
static func _flow(c: CanvasItem, a: Vector2, b: Vector2, half: float, t: float, locked: bool, compact: bool) -> int:
	var span := a.distance_to(b)
	if span < 12: return 0
	var f := (b-a)/span
	var n := f.orthogonal()
	var h := minf(half*0.63, 5.0 if compact else 11.0)
	var count := clampi(int(span/(44 if compact else 60)),1,7)
	var stride := span / count
	var motion := fposmod(1.0 - (1.0 - t)*(1.0 - t) + t*0.55,1.0)
	var marks := PackedVector2Array()
	for i in count:
		var center := a + f*(stride*i + maxf(6.0,h) + (stride-maxf(10.0,h+4.0))*motion)
		var tail := center-f*h*0.76
		marks.append(tail+n*h)
		marks.append(center)
		marks.append(center)
		marks.append(tail-n*h)
	var hot := edge(t,locked)
	c.draw_line(a,b,Color(hot,0.4),1.0)
	var calls := 1 + _bars(c,marks,LIGHT.lerp(hot,0.42),1.7 if compact else 2.5)
	# A pair of bright ticks travels from the launch point to the end cap.
	var ticks := PackedVector2Array()
	var tip := a.lerp(b,t)
	for signum in [-1.0,1.0]:
		var rail := tip + n*float(signum)*(half-2)
		ticks.append(rail - f*minf(span*t,6.0 if compact else 13.0))
		ticks.append(rail)
	if t > 0.01:
		c.draw_multiline(ticks,LIGHT,2.0)
		calls += 1
	return calls

# Share the exact round end caps between guidance, active beams and cached lanes.
static func capsule_points(a: Vector2, b: Vector2, half: float, count := 14) -> PackedVector2Array:
	var angle := (b-a).angle()
	var points := PackedVector2Array()
	for i in count+1:
		points.append(b + Vector2.from_angle(angle - PI/2 + PI*i/count)*half)
	for i in count+1:
		points.append(a + Vector2.from_angle(angle + PI/2 + PI*i/count)*half)
	return points

static func lane(c: CanvasItem, a: Vector2, b: Vector2, half: float, t: float, locked := true, compact := false, flow_scale := 1.0) -> int:
	if half <= 0.0: return 0
	if a.distance_squared_to(b)<1.0: return circle(c,a,half,t)
	t = clampf(t,0.0,1.0)
	var count := (10 if half >= 20 else 6) if compact else 14
	var points := capsule_points(a, b, half, count)
	var loop := points.duplicate()
	loop.append(points[0])
	# A slow can expire mid-charge. Only the moving marks reflect its current
	# speed, the outside contour still covers the whole possible path.
	var flow_end := a.lerp(b, clampf(flow_scale, 0.0, 1.0))
	var calls := sweep(c,points,loop,a,flow_end,half,t,locked,compact)
	if not compact:
		var angle := (b-a).angle()
		var cap := minf(half*0.52, 9.0)
		c.draw_arc(b,cap,angle,angle+TAU,5,INK,4)
		c.draw_arc(b,cap,angle,angle+TAU,5,LIGHT,2)
		calls += 2
	return calls

static func sweep(c: CanvasItem, polygon: PackedVector2Array, outline: PackedVector2Array, a: Vector2, b: Vector2, half: float, t: float, locked: bool, compact := false) -> int:
	t = clampf(t,0.0,1.0)
	c.draw_colored_polygon(polygon,_shade(t,locked))
	_outline(c,outline,t,locked)
	var calls := 3 + _flow(c,a,b,half,t,locked,compact)
	if not compact and a.distance_squared_to(b)>64.0:
		var d := a.direction_to(b)
		var n := d.orthogonal()
		var tracks := PackedVector2Array()
		for s in [-1,1]:
			var side := n*float(s)*(half-4)
			tracks.append(a+side)
			tracks.append(b+side)
		c.draw_multiline(tracks,Color(edge(t,locked),0.48),1.0)
		calls += 1
	return calls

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

static func sector(c: CanvasItem, center: Vector2, radius: float, angle: float, half_angle: float, t: float) -> int:
	if radius <= 0.0 or half_angle <= 0.0: return 0
	if half_angle >= PI-0.001: return circle(c,center,radius,t)
	t = clampf(t,0.0,1.0)
	var lo := angle-half_angle
	var hi := angle+half_angle
	var steps := clampi(ceili(half_angle*16),12,48)
	var shape := PackedVector2Array([center])
	for i in steps+1:
		shape.append(center+Vector2.from_angle(lerpf(lo,hi,float(i)/steps))*radius)
	c.draw_colored_polygon(shape,_shade(t))
	shape.append(center)
	_outline(c,shape,t,true)
	var wing := radius*(0.2+0.77*t*t)
	c.draw_arc(center,wing,lo,hi,steps,Color(HOT,0.32),minf(8,wing*0.3))
	c.draw_arc(center,wing,lo,hi,steps,LIGHT,1.6)
	var ticks := PackedVector2Array()
	for i in 5:
		var d := Vector2.from_angle(lerpf(lo,hi,i*0.25))
		ticks.append(center+d*(radius-minf(radius*0.2,9 if i%2==0 else 5)))
		ticks.append(center+d*radius)
	return 5+_bars(c,ticks,edge(t),2)
