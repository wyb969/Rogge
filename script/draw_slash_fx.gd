extends Node2D

const EDGE := preload("res://rogge_art/combat-fx/draw-slash/edge.png")
const IMPACT_TIME := 0.06
const MAX_CONTACTS := 6

const FRAME_ENDS := [0.032, IMPACT_TIME, 0.076, 0.092, 0.109, 0.128, 0.146,
	0.165, 0.185, 0.205, 0.227, 0.25, 0.281, 0.32]
const CELL := Vector2(624, 184)
const TIP := 285.0
var _age := 0.0
var _frame := 0
var _radius := 0.0
var _facing := 1.0
var _released := false
var _impact_frame := -1
var _contacts := PackedVector2Array()
var _blade := Rect2()

func _ready() -> void:
	z_index = 14
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clear()

func _fit(radius: float) -> void:
	if is_equal_approx(_radius, radius): return
	_radius = radius


	var sx := radius / TIP
	var sy := clampf(0.42 + 0.58 * sx, 0.5, 1.1)
	_blade = Rect2(-312.0 * sx, -102.0 * sy, CELL.x * sx, CELL.y * sy)

func play(at: Vector2, radius: float, facing: float) -> void:
	global_position = at
	_contacts.clear()
	_fit(radius)
	_age = 0.0
	_frame = 0
	_released = false
	_facing = -1.0 if facing < 0.0 else 1.0
	show()
	set_process(true)
	queue_redraw()

func release_cut() -> void:

	_released = true
	_impact_frame = Engine.get_process_frames()
	_age = IMPACT_TIME
	_frame = 2
	queue_redraw()

func contact(at: Vector2) -> void:
	if _contacts.size() >= MAX_CONTACTS: return
	var offset := to_local(at).limit_length(_radius)
	for prior in _contacts:
		if prior.distance_squared_to(offset) < 18.0 * 18.0: return
	_contacts.append(offset)
	queue_redraw()

func clear() -> void:
	_contacts.clear()
	_released = false
	hide()
	set_process(false)

func _process(delta: float) -> void:
	if not _released:
		_age += delta
		if _frame == 0 and _age >= FRAME_ENDS[0]:
			_frame = 1
			queue_redraw()
		return
	if Engine.get_process_frames() == _impact_frame: return
	_age += delta
	if _age >= FRAME_ENDS[-1]:
		clear()
		return
	var previous := _frame
	while _age >= FRAME_ENDS[_frame]:
		_frame += 1
	if previous != _frame: queue_redraw()

func _draw() -> void:
	var mirror := Vector2(_facing, 1)
	draw_set_transform(Vector2.ZERO, 0.0, mirror)

	draw_texture_rect_region(EDGE, Rect2(-36, -34, 84, 68), Rect2(_frame * 84, 1104, 84, 68))
	if not _released: return
	var f := _frame - 2
	draw_texture_rect_region(EDGE, _blade, Rect2(Vector2(f % 2, f >> 1) * CELL, CELL))
	if f >= 9: return
	var index := mini(6, floori((_age - IMPACT_TIME) * 41.0))
	var region := Rect2(index * 68, 1172, 68, 68)
	for point in _contacts:

		draw_texture_rect_region(EDGE, Rect2(point * mirror - Vector2(28, 28), Vector2(56, 56)), region)
