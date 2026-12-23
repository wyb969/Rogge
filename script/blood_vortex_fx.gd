extends Node2D

const VORTEX := preload("res://rogge_art/combat-fx/blood-vortex/undertow.png")
const CLEAVE := preload("res://rogge_art/combat-fx/blood-vortex/finisher.png")
const VORTEX_CELL := Vector2(240, 160)
const CLEAVE_CELL := Vector2(240, 192)
const COLUMNS := 6
const LOOP := 18
const CUT_TIME := 0.36

var _age := 0.0
var _duration := 1.0
var _pulse_age := -10.0
var _cut_age := -1.0
var _radius := 1.0
var _length := 1.0
var _heading := Vector2.RIGHT
var _frame := 0
var _last_cut_frame := -1

func _ready() -> void:
	z_index = 12
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clear()

func begin(at: Vector2, heading: Vector2, length: float, max_radius: float) -> void:
	global_position = at
	_heading = heading.normalized() if not heading.is_zero_approx() else Vector2.RIGHT
	_radius = max_radius
	_length = length
	_age = 0.0
	_frame = 0
	_cut_age = -1.0
	_pulse_age = -10.0
	show()
	set_process(false)
	queue_redraw()

func advance(age: float, duration: float) -> void:
	_age = age
	_duration = duration
	var frame := floori(age * 27.0) % LOOP
	if frame != _frame:
		_frame = frame
		queue_redraw()

func pulse() -> void:
	_pulse_age = _age
	queue_redraw()

func finish() -> void:
	_cut_age = 0.0
	_last_cut_frame = 0
	set_process(true)
	queue_redraw()

func clear() -> void:
	_cut_age = -1.0
	set_process(false)
	hide()

func _process(delta: float) -> void:
	_cut_age += delta
	if _cut_age >= CUT_TIME:
		clear()
		return
	var frame := floori(_cut_age * 12.0 / CUT_TIME)
	if frame != _last_cut_frame:
		_last_cut_frame = frame
		queue_redraw()

func _stamp(sheet: Texture2D, frame: int, size: Vector2, tint := Color.WHITE) -> void:
	var cell := VORTEX_CELL if sheet == VORTEX else CLEAVE_CELL
	var region := Rect2(Vector2(frame % COLUMNS, floori(frame / float(COLUMNS))) * cell, cell)
	draw_texture_rect_region(sheet, Rect2(-size * 0.5, size), region, tint)

func _draw() -> void:
	var angle := _heading.angle()
	# Mirror the left-facing sword so its finishing stroke still kicks upward.
	var mirror := Vector2.ONE
	if _heading.x < 0.0:
		angle = (-_heading).angle()
		mirror.x = -1.0
	draw_set_transform(Vector2.ZERO, angle, mirror)
	# Atlas coordinates run from the sword (-length/2) to the lip (+length/2).

	var size := Vector2(_length, _radius * 160.0 / 70.0)
	if _cut_age >= 0.0:
		_stamp(CLEAVE, mini(11, _last_cut_frame), Vector2(_length, _length * 0.8))
		return
	var beat := 1.0 - smoothstep(0.0, 0.17, _age - _pulse_age)
	var fade_in := smoothstep(0.0, 0.095, _age)
	var release := smoothstep(_duration - 0.15, _duration, _age)
	_stamp(VORTEX, _frame, size, Color(1.0, 1.0 + 0.65 * beat + release,
		1.0 + 0.45 * beat, (0.3 + 0.68 * fade_in) * (1.0 - release * 0.58)))
