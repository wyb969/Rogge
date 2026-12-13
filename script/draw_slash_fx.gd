extends Node2D

const FLASH := preload("res://rogge_art/combat-fx/draw-slash/flash.png")
const IMPACT_TIME := 0.06
const CELL := 160
# On the original grid, the cutting edge reaches 71 pixels from the grip.
const EDGE_RADIUS := 71.0
const MAX_CONTACTS := 6
const FRAME_ENDS := [0.032, IMPACT_TIME, 0.08, 0.10, 0.126, 0.153, 0.181, 0.206, 0.231, 0.257, 0.286, 0.32]

var _age := 0.0
var _frame := 0
var _size := Vector2.ZERO
var _facing := 1.0
var _contacts := PackedVector2Array()

func _ready() -> void:
	z_index = 14
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clear()

func play(at: Vector2, radius: float, facing: float) -> void:
	global_position = at
	_contacts.clear()
	_age = 0.0
	_frame = 0
	_size = Vector2.ONE * (float(CELL) * radius / EDGE_RADIUS)
	_facing = -1.0 if facing < 0.0 else 1.0
	show()
	set_process(true)
	queue_redraw()

func contact(at: Vector2) -> void:
	if _contacts.size() >= MAX_CONTACTS: return
	var offset := to_local(at).limit_length(_size.x * EDGE_RADIUS / CELL)
	for prior in _contacts:
		if prior.distance_squared_to(offset) < 18.0 * 18.0: return
	_contacts.append(offset)
	queue_redraw()

func clear() -> void:
	_contacts.clear()
	hide()
	set_process(false)

func _process(delta: float) -> void:
	_age += delta
	if _age >= FRAME_ENDS[-1]:
		clear()
		return
	var previous := _frame
	while _age >= FRAME_ENDS[_frame]:
		_frame += 1
	if previous != _frame:
		queue_redraw()

func _draw() -> void:
	var region := Rect2((_frame % 4) * CELL, floori(_frame / 4.0) * CELL, CELL, CELL)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))
	draw_texture_rect_region(FLASH, Rect2(-_size * 0.5, _size), region)
	# The afterimage stays at the cut. Echo the blade's diagonal at actual hits.
	var t := clampf((_age - IMPACT_TIME) / 0.17, 0.0, 1.0)
	if t >= 1.0: return
	draw_set_transform(Vector2.ZERO)
	var axis := Vector2(0.93 * _facing, -0.36)
	var cross := axis.orthogonal() * (1.0 - t) * 7.0
	for p in _contacts:
		var start := p + axis * (26.0 * t - 13.0)
		var end := p + axis * (10.0 + 13.0 * t)
		draw_line(start, end, Color(GamePalette.PLAYER_CYAN, 0.65 * (1.0 - t)), 4.0)
		draw_line(start, end, Color(GamePalette.HIT_FLASH_WHITE, 1.0 - t), 1.8)
		draw_line(p - cross, p + cross, Color(GamePalette.HIT_FLASH_WHITE, 1.0 - t), 2.0)
