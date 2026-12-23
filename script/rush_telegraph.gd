extends RefCounted
## C is the live charge. Other designs are opt-in practice routes.

enum Style { CHEVRONS = 1, RETICLE, RAILS, LANCE }
const DARK := Color("#220c1a")
const TRACK := Color("#ff674e")
const RED := Color("#ff2446")
const EMBER := Color("#ff6844")
const WHITE := Color("#fff5dc")

static func _bars(canvas, points: PackedVector2Array, color: Color, width: float) -> void:
	canvas.draw_multiline(points, DARK, width + 3.0)
	canvas.draw_multiline(points, color, width)

static func _arrow_marks(canvas, a: Vector2, dir: Vector2, side: Vector2, length: float,
		half: float, progress: float, hot: Color, locked: bool) -> int:
	var count := clampi(floori(length / 62.0), 1, 6)
	var pitch := length / float(count)
	var width := minf(half * 0.5, 26.0)
	var depth := minf(pitch * 0.38, 24.0)
	var marks := PackedVector2Array()
	var tips := PackedVector2Array()
	var phase := fposmod(1.65 * progress + 0.8 * progress * progress, 1.0)
	for i in count:
		var d := pitch * i + depth + (pitch - depth - 5.0) * phase
		var tip := a + dir * d
		var left := tip - dir * depth + side * width
		var right := tip - dir * depth - side * width
		marks.append_array(PackedVector2Array([left, tip, tip, right]))
		tips.append_array(PackedVector2Array([tip.lerp(left, 0.6), tip, tip, tip.lerp(right, 0.6)]))
	_bars(canvas, marks, hot, 11.0 if locked else 7.0)
	canvas.draw_multiline(tips, WHITE if locked else Color("#ffb28a"), 4.0 if locked else 2.5)
	return 3

static func _sight(canvas, a: Vector2, b: Vector2, dir: Vector2, side: Vector2, length: float,
		half: float, progress: float, hot: Color, locked: bool) -> int:
	var r := minf(half * 0.64, 36.0) * (1.0 - smoothstep(0.0, 0.82, progress) * 0.42)

	var rim := PackedVector2Array()
	for j in 25:
		rim.append(b + Vector2.from_angle(j * TAU / 24.0) * r)
	canvas.draw_line(a, b, Color(RED, 0.3), 17.0)
	canvas.draw_line(a, b, hot, 6.0)
	canvas.draw_line(a, b, WHITE, 1.9 if locked else 1.2)
	canvas.draw_polyline(rim, DARK, 6.5)
	canvas.draw_polyline(rim, hot, 3.5)
	var sight := PackedVector2Array()
	for axis in [dir, -dir, side, -side]:
		sight.append(b + axis * (r - 5.0))
		sight.append(b + axis * (r + 10.0))
	var tip := a + dir * minf(length - r - 5.0, 18.0 + (length - 18.0) * progress)
	sight.append_array(PackedVector2Array([tip - dir * 13.0 + side * 11.0, tip, tip, tip - dir * 13.0 - side * 11.0]))
	_bars(canvas, sight, WHITE if locked else hot, 3.4)
	canvas.draw_circle(b, 6.5, hot)
	canvas.draw_circle(b, 3.0, WHITE)
	return 9

# A compact tell reuses the same geometry with one draw call per feature.
# Keep tracks full length even when a slow reduces the motion of the heads.
static func rails(canvas, a: Vector2, b: Vector2, safe_half: float, progress: float,
		locked: bool, compact := false, flow_scale := 1.0) -> int:
	var length := a.distance_to(b)
	if length < 1.0 or safe_half <= 0.0: return 0
	var dir := (b - a) / length
	var side := dir.orthogonal()
	var t := clampf(progress, 0.0, 1.0)
	var hot := RED.lerp(EMBER, smoothstep(0.87, 1.0, t)) if locked else TRACK
	var scale := minf(1.0, minf(safe_half / 50.0, length / 36.0))
	var half := safe_half - 2.0 * scale
	var travel := t * clampf(flow_scale, 0.0, 1.0)
	var tracks := PackedVector2Array()
	var lit := PackedVector2Array()
	var teeth := PackedVector2Array()
	var heads := PackedVector2Array()
	var count := clampi(floori(length / 32.0), 2, 8 if compact else 13)
	var pitch := length / count
	for s in [-1.0, 1.0]:
		var n := side * float(s)
		var base := a + n * (half - 8.0 * scale)
		tracks.append(base)
		tracks.append(base + dir * (length - scale))
		lit.append(base)
		lit.append(base + dir * maxf(scale, length * travel))
		for j in count:
			var start := base + dir * (pitch * (j + 0.1)) - n * (7.0 * scale)
			teeth.append(start)
			teeth.append(start + dir * minf(14.0, pitch * 0.61) - n * (13.0 * scale))
		var cursor := base + dir * (18.0 * scale + (length - 20.0 * scale) * travel)
		var tip := cursor - n * (13.5 * scale)
		heads.append(cursor - dir * (15.0 * scale) + n * (2.0 * scale))
		heads.append(tip)
		heads.append(tip)
		heads.append(cursor - dir * (15.0 * scale) - n * (29.0 * scale))
	var head_color := WHITE if locked else hot
	var slim := compact or scale < 0.55
	if slim:
		canvas.draw_multiline(tracks, Color("#b21c35"), maxf(1.4, 8.0 * scale))
	else:
		_bars(canvas, tracks, Color("#9a1632"), 8.0 * scale)
	canvas.draw_multiline(teeth, Color(hot, 0.8), maxf(1.1, 5.5 * scale))
	canvas.draw_multiline(lit, hot, maxf(1.6, 7.5 * scale))
	canvas.draw_multiline(lit, WHITE if locked else Color("#ffb090"), maxf(0.85, 2.3 * scale))
	if slim:
		canvas.draw_multiline(heads, head_color, maxf(1.45, 5.0 * scale))
		return 5
	_bars(canvas, heads, head_color, 5.0 * scale)
	return 7

static func _lance(canvas, a: Vector2, b: Vector2, dir: Vector2, side: Vector2,
		length: float, half: float, progress: float, hot: Color, locked: bool) -> int:
	var wing := minf(half * 0.74, 49.0)
	var shoulder := b - dir * minf(length * 0.46, 75.0)
	var neck := shoulder + dir * minf(length * 0.2, 23.0)
	var tail := a + dir * 5.0
	var body := PackedVector2Array([tail - side * 4, neck - side * 13, shoulder - side * wing, b,
			shoulder + side * wing, neck + side * 13, tail + side * 4])
	var outline := body.duplicate()
	outline.append(body[0])
	canvas.draw_colored_polygon(body, Color(hot, 0.78 if locked else 0.43))
	canvas.draw_polyline(outline, DARK, 6.0)
	canvas.draw_polyline(outline, hot, 3.0)
	var tip := a.lerp(b, progress)
	var core := PackedVector2Array([a, tip - side * 5, tip + dir * 13, tip + side * 5])
	canvas.draw_colored_polygon(core, WHITE if locked else EMBER)
	var crest := b - dir * 9.0
	var fins := PackedVector2Array([shoulder + dir * 19 - side * (wing * 0.62), crest, crest, shoulder + dir * 19 + side * (wing * 0.62)])
	canvas.draw_multiline(fins, WHITE if locked else Color("#ffb185"), 5.0)
	return 5

static func paint(canvas, style: int, hull: PackedVector2Array,
		a: Vector2, b: Vector2, safe_half: float, progress: float, locked: bool) -> int:
	if hull.size() < 3 or a.distance_squared_to(b) < 1.0: return 0
	if style == Style.RAILS:
		return rails(canvas, a, b, safe_half, progress, locked)
	var length := a.distance_to(b)
	var dir := a.direction_to(b)
	var side := dir.orthogonal()
	var half := maxf(1.0, safe_half - 2.0)
	var t := clampf(progress, 0.0, 1.0)
	var hot := RED.lerp(EMBER, smoothstep(0.87, 1.0, t)) if locked else TRACK
	match style:
		Style.CHEVRONS: return _arrow_marks(canvas, a, dir, side, length, half, t, hot, locked)
		Style.RETICLE: return _sight(canvas, a, b, dir, side, length, half, t, hot, locked)
		Style.LANCE: return _lance(canvas, a, b, dir, side, length, half, t, hot, locked)
	return 0
