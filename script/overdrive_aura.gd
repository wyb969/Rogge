extends Node2D
## One reusable aura under each boss, redrawn at most 24 times per second.
## Show the first ring after the first completed 10-second interval.
const HOT := GamePalette.TELEGRAPH_EDGE
const FIRE := GamePalette.ENEMY_ORANGE
const GOLD := GamePalette.COIN_GOLD
const CORE := GamePalette.WEATHER_SUN
const HZ := 24
var _time := 0.0
var _tier := 0
var _tint := GOLD
var _arc := PackedVector2Array()
var _tick := -1

func _ready() -> void:
	z_index = 2
	_arc.resize(13)

func anchor(body: Node2D) -> void:
	body.add_child(self)
	position.y = body.shadow_foot_y
	var zoom: float = body.poses.stride / (12.0 * body.scale.x)
	scale = Vector2.ONE * clampf(zoom / 3.05, 0.72, 1.18)

func present(tier: int, seconds_since_boost: float) -> void:
	var tick := floori(seconds_since_boost * HZ)
	if tick == _tick and tier == _tier: return
	_tick = tick
	_time = seconds_since_boost
	_tier = tier
	_tint = GOLD.lerp(HOT, clampf((tier - 1) * 0.36, 0, 1))
	visible = tier > 0
	if visible: queue_redraw()

func _draw() -> void:
	if _tier <= 0: return
	var strength := minf(1.0, (_tier - 1) * 0.25)
	var surge := pow(maxf(0.0, 1.0 - _time / 0.54), 2.0)
	var speed := 2.4 + strength * 1.6
	var orbit := _time * speed
	var radius := 58.0 + 2.5 * sin(orbit * 2.0) + 7.0 * surge
	for i in 3:
		var a := orbit + i * TAU / 3
		_streak(radius, -2, a, 1.73, 4.0, _tint)
		_streak(radius - 9, -8, -a, 1.18, 2.0, CORE)

	var count := 12 + mini(6, _tier * 2)
	for i in count:
		var life := fposmod(i * 0.618 + _time * (0.74 + (i % 4) * 0.09), 1.0)
		var phi := i * 3.7 + life * 1.4
		var at := (_point(radius - 3.0, phi) - Vector2(0, life * (77 + i % 5 * 10))).round()
		var alpha := sin(life * PI)
		var h := 4.0 + floorf((4 + i % 3 * 2) * alpha)
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(6, h + 6)), Color(FIRE, 0.23 * alpha))
		draw_rect(Rect2(at, Vector2(3, h)), Color(_tint, alpha))
		draw_rect(Rect2(at, Vector2(3, 3)), Color(CORE, alpha))

	for side in [-1, 1]:
		for i in 2:
			var u := fposmod(_time * 0.96 + i * 0.5, 1.0)
			var center := Vector2(side * radius, -18 - u * 56).round()
			var c := Color(_tint, sin(u * PI))
			for step in 4:
				draw_rect(Rect2(center + Vector2(-step * 2, step * 2), Vector2(3, 4)), c)
				draw_rect(Rect2(center + Vector2(step * 2, step * 2), Vector2(3, 4)), c)
	if surge > 0.0:
		var ray_count := 12
		for i in ray_count:
			var phi := i * TAU / ray_count
			var dir := Vector2.from_angle(phi)
			var at := Vector2(0, -45) + dir * (46 + 50 * (1 - surge))
			var tip := at + dir * (12.0 + 38.0 * surge)
			draw_line(at, tip, Color(HOT, surge), 7.0)
			draw_line(at, tip, Color(CORE, surge), 3.0)

func _point(r: float, a: float) -> Vector2:
	return Vector2(cos(a) * r, sin(a) * r * 0.28)

func _streak(radius: float, y: float, angle: float, length: float, width: float, color: Color) -> void:
	for i in 13:
		_arc[i] = (_point(radius, angle + length * i / 12.0) + Vector2(0, y)).round()
	draw_polyline(_arc, Color(FIRE, 0.26), width + 5)
	draw_polyline(_arc, color, width)
	draw_rect(Rect2(_arc[12] - Vector2(2, 2), Vector2(5, 5)), CORE)
