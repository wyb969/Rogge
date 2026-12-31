extends Control
## The selected card absorbs the donors as the rank counter rises.
const QUALITY := preload("res://script/card_quality_style.gd")
const GOLD := Color("#ffcb6b")
const PEARL := Color("#fff4cc")
const INK := Color("#1a102a")
const ORCHID := Color("#d29fff")
const IMPACT := 0.7
const DURATION := 1.25

var age := 0.0
var _source: Vector2
var _weapon: Texture2D
var _feeds: Array[Texture2D] = []
var _levels: Array[int] = []
var _title := ""
var _base := 1
var _total := 1

func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func play(game: Node, selected: String, from: Vector2, rank: int) -> void:
	var defs: Dictionary = game.equipment_panel.EQUIP_DEFS
	_title = L10n.text(defs[selected].title)
	_source = from / size.max(Vector2.ONE)
	_weapon = load(defs[selected].icon)
	_total = rank
	_base = game.equipment_panel.get_level(selected)
	_feeds.clear()
	_levels.clear()
	for item in game.forge.cards:
		if item.id != selected:
			_feeds.append(load(defs[item.id].icon))
			_levels.append(item.level)
	age = 0
	show()
	queue_redraw()

func clear() -> void:
	hide()
	_weapon = null
	_feeds.clear()
	_levels.clear()

func _card(icon: Texture2D, tint: Color, large: bool) -> void:
	var body := Rect2(-36, -46, 72, 92)
	draw_rect(body.grow(3), INK)
	draw_rect(body, tint)
	draw_rect(body.grow(-3), Color("#362044"))
	draw_rect(body.grow(-7), tint.darkened(0.8))
	draw_rect(body.grow(-7), tint.darkened(0.43), false, 1.5)
	for x in [-1, 1]:
		for y in [-1, 1]:
			draw_rect(Rect2(27 * x - 3, 37 * y - 3, 6, 6), PEARL)
	draw_texture_rect(icon, Rect2(-25, -25, 50, 50), false)
	if large:
		for x in [-1, 1]:
			draw_line(Vector2(5 * x, -34), Vector2(18 * x, -34), tint, 2)
		draw_rect(Rect2(-2, -36, 4, 4), PEARL)

func _star(at: Vector2, s: float, tint: Color) -> void:
	draw_rect(Rect2(at - Vector2(s, s * 0.16), Vector2(2 * s, s * 0.32)), tint)
	draw_rect(Rect2(at - Vector2(s * 0.16, s), Vector2(s * 0.32, 2 * s)), tint)

func _draw() -> void:
	if not _weapon or _feeds.is_empty(): return
	var z := minf(1.55, minf(size.x / 350.0, size.y / 320.0))
	var mid := size * Vector2(0.5, 0.47)
	var since := maxf(0, age - IMPACT)
	var punch := exp(-11 * since) if age >= IMPACT else 0.0
	var center := mid + Vector2(3.0 * sin(since * 92.0), 6.0 * cos(since * 86.0)) * punch * z
	var bloom := smoothstep(0.0, 0.28, age)
	var rim: Color = QUALITY.COLORS[QUALITY.tier_for(_total)]
	draw_set_transform(center, 0, Vector2.ONE * z)

	# A single drawing pass handles the glow behind the selected card.
	for i in 4:
		draw_circle(Vector2.ZERO, 70.0 + 20 * i, Color(rim, 0.04 * bloom + 0.08 * punch))
	for i in 12:
		var theta := TAU * i / 12.0 + 0.65 * age
		var radius := 103.0 - 25.0 * smoothstep(0.16, IMPACT, age) + 20 * punch
		draw_arc(Vector2.ZERO, radius, theta, theta + 0.36, 10, Color(ORCHID, 0.4 * bloom), 1.5)
		draw_arc(Vector2.ZERO, radius - 4, -theta, -theta + 0.24, 7, Color(GOLD, 0.7 * bloom), 2)
		var at := Vector2.from_angle(theta - 0.08) * radius
		_star(at, (5 if i % 3 == 0 else 2) * bloom, PEARL)
	if age < IMPACT:
		for i in _feeds.size():
			var fraction := i / float(maxi(1, _feeds.size() - 1))
			var travel := smoothstep(0.08 + 0.21 * fraction, IMPACT - 0.21 * (1.0 - fraction), age)
			if travel >= 1.0: continue
			var theta := TAU * i / _feeds.size() - 0.42 + 1.36 * travel
			var r := (119.0 + 12.0 * sin(PI * travel)) * (1.0 - travel)
			var tint: Color = QUALITY.COLORS[QUALITY.tier_for(_levels[i])]
			var at := Vector2.from_angle(theta) * r
			var tail := Vector2.from_angle(theta - 0.16) * (r + 32 * travel)
			draw_set_transform(center, 0, Vector2.ONE * z)
			draw_line(tail, at, Color(tint, 0.55 * travel), 6)
			draw_line(tail, at, Color(PEARL, travel), 2)
			var factor := 0.47 * minf(1, sqrt(10.0 / _feeds.size())) * bloom * (1.0 - 0.46 * travel)
			if factor < 0.01: continue
			draw_set_transform(center + at * z, 0.25 * sin(theta) + travel * 0.8, Vector2.ONE * z * factor)
			_card(_feeds[i], tint, false)
	var catch := smoothstep(0.0, 0.22, age)
	var location := (_source * size).lerp(center, catch)
	var spring := 1.0 + 0.3 * exp(-8 * since) * cos(24 * since) if age >= IMPACT else 1.0 - 0.18 * smoothstep(0.48, IMPACT, age)
	var scale_card := Vector2(spring, 1.0 + (spring - 1.0) * 0.62) * (0.66 + 0.47 * catch)
	draw_set_transform(location, 0.1 * sin(catch * PI), z * scale_card)
	_card(_weapon, GOLD if age < IMPACT else rim, true)
	draw_set_transform(center, 0, Vector2.ONE * z)
	if age >= IMPACT:
		var expand := 1.0 - pow(1.0 - clampf(since / 0.43, 0, 1), 3)
		var alpha := 1.0 - expand
		draw_circle(Vector2.ZERO, 71.0 + 88.0 * expand, Color(PEARL, alpha), false, 4.0)
		draw_circle(Vector2.ZERO, 70.0 + 91.0 * expand, Color(rim, 0.44 * alpha))
		for i in 30:
			var dir := Vector2.from_angle(i * 2.4)
			var at := dir * (68 + expand * (45 + (i % 7) * 9))
			draw_line(at, at + dir * (26 * alpha), Color(GOLD, alpha), 2.0)
			_star(at, 6 * (1.0 - smoothstep(0.08, 0.54, since)), Color(PEARL, 1.0 - smoothstep(0.25, 0.55, since)))

	# Count each contribution when it reaches the target, up to the actual cap.
	var shown := _base
	for i in _levels.size():
		if age + 0.21 * (1 - i / float(maxi(1, _levels.size() - 1))) >= IMPACT:
			shown += _levels[i]
	var font := UiFonts.ui_bold()
	var rank := "Lv.%d" % mini(shown, _total)
	draw_rect(Rect2(-46, 35, 92, 24), INK)
	draw_rect(Rect2(-46, 35, 92, 24), GOLD if age < IMPACT else rim, false, 2)
	draw_string(font, Vector2(-46, 53), rank, HORIZONTAL_ALIGNMENT_CENTER, 92, 17, PEARL)
	var label_y := 126.0 + 11.0 * exp(-10 * since)
	var reveal := smoothstep(0.65, 0.82, age)
	draw_string_outline(font, Vector2(-165, label_y), _title, HORIZONTAL_ALIGNMENT_CENTER, 330, 20, 6, Color(INK, reveal))
	draw_string(font, Vector2(-165, label_y), _title, HORIZONTAL_ALIGNMENT_CENTER, 330, 20, Color(PEARL, reveal))
	draw_set_transform(Vector2.ZERO)
