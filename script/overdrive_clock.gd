extends Node2D
## The countdown is a view of the encounter clock and does not own a timer.
## Update only when the displayed tenth or damage tier changes.
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const GOLD := GamePalette.COIN_GOLD
const HOT := GamePalette.TELEGRAPH_EDGE
const CREAM := GamePalette.WEATHER_SUN
var _clock := ""
var _power := ""
var _danger := false
var _pulse := 0.0
var _compact := false
var _ui := 1.0
var _tier := -1
var _tenth := -1

func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	_ui = LAYOUT.display_scale(self)
	var vp := get_viewport().get_visible_rect().size / _ui
	_compact = LAYOUT.header_top(self) > 14.0
	var offset := Vector2(92, 8) if _compact else Vector2(162, 57)
	position = (Vector2(vp.x - offset.x, offset.y) * _ui).round()
	queue_redraw()

func present(tier: int, seconds_since_boost: float) -> void:
	var tenth := clampi(100 - floori(seconds_since_boost * 10), 1, 100)
	if _tenth == tenth and _tier == tier: return
	_tier = tier
	_tenth = tenth
	_clock = "%04.1f" % (tenth * 0.1)
	_power = "×%d" % (1 << tier) if tier <= 12 else "×2^%d" % tier
	_danger = tenth <= 30
	_pulse = maxf(0, 1.0 - seconds_since_boost * 2.0) if tier > 0 else 0.0
	queue_redraw()

func _draw() -> void:
	var box := Vector2(84, 40) if _compact else Vector2(150, 26)
	draw_rect(Rect2(Vector2.ZERO, box * _ui), Color(GamePalette.INK, 0.9))
	var tint := HOT if _danger else CREAM
	var blade := GOLD.lerp(CREAM, _pulse)
	draw_rect(Rect2(Vector2.ZERO, Vector2(2, box.y) * _ui), tint)
	if _pulse > 0.0:
		draw_rect(Rect2(Vector2.ZERO, box * _ui), Color(GOLD, _pulse), false, 2 * _ui)
	var at := Vector2(10, 4 if _compact else 7)

	_block(at, 10, 2, tint)
	_block(at + Vector2(0, 10), 10, 2, tint)
	for i in 3:
		_block(at + Vector2(1 + i, 2 + i), 8 - 2 * i, 1, tint)
		_block(at + Vector2(1 + i, 9 - i), 8 - 2 * i, 1, tint)
	_block(at + Vector2(4, 5), 2, 2, tint)
	_number(at, _clock, tint)
	at = Vector2(10, 24) if _compact else Vector2(82, 7)
	for i in 7:
		_block(at + Vector2(9 - i, i), 3, 3, blade)
	_block(at + Vector2(1, 5), 2, 2, blade)
	_block(at + Vector2(6, 10), 2, 2, blade)
	_block(at + Vector2(0, 9), 3, 3, blade)
	_number(at, _power, blade)

func _block(at: Vector2, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2((at * _ui).round(), (Vector2(w, h) * _ui).ceil()), color)

func _number(at: Vector2, value: String, color: Color) -> void:
	var font := UiFonts.ui_bold()
	var sz := maxi(1, roundi(16 * _ui))
	var width := 50 * _ui
	while sz > 1 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width:
		sz -= 1
	var baseline := (font.get_ascent(sz) - font.get_descent(sz)) * 0.5
	var origin := ((at + Vector2(17, 6)) * _ui + Vector2(0, baseline)).round()
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, color)
