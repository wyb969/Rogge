extends Node2D

const EDGE := preload("res://rogge_art/combat-fx/draw-slash/edge.png")
const IMPACT_TIME := 0.06
const MAX_CONTACTS := 6

# The first two frames wait for physics. Sample the draw densely until the
# blade closes at +33 ms, then let the trailing light drain off the same arc.
const FRAME_ENDS := [0.032, IMPACT_TIME, 0.064, 0.072, 0.080, 0.089, 0.102,
	0.118, 0.135, 0.153, 0.172, 0.193, 0.219, 0.320]
# tools/bake_draw_slash.cjs. Each cell includes padding outside the hit radius.
const LARGE_CELL := 512
const SMALL_CELL := 256
const LARGE_TIP := 220.0
const SMALL_TIP := 103.0
const SMALL_ROW := 1536
const HAND_ORIGIN := Vector2(1024, 1792)
const HAND_SIZE := Vector2(144, 80)
const HAND_DEST := Rect2(-32.4, -21.6, 86.4, 48)
const SPARK_ROW := 1952

var _age := 0.0
var _frame := 0
var _radius := 0.0
var _facing := 1.0
var _released := false
var _impact_frame := -1
var _contacts := PackedVector2Array()
var _blade := Sprite2D.new()
var _cell := SMALL_CELL
var _contact_size := 0.0

func _ready() -> void:
	# The hero stays legible over the blade. The hilt and hit sparks sit above
	# combatants but below health bars. Reuse one sprite for every cast.
	z_index = 10
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_blade.z_as_relative = false
	_blade.z_index = 3
	_blade.texture = EDGE
	_blade.region_enabled = true
	_blade.region_filter_clip_enabled = true
	add_child(_blade)
	clear()

func _fit(radius: float) -> void:
	if is_equal_approx(_radius, radius): return
	_radius = radius
	_cell = SMALL_CELL if radius < 200.0 else LARGE_CELL
	var tip := SMALL_TIP if _cell == SMALL_CELL else LARGE_TIP
	_blade.scale = Vector2.ONE * (radius / tip)
	_contact_size = 96.0 * minf(1.08, 0.44 + radius / 462.0) * 0.73

func _region(index: int) -> Rect2:
	var columns := 8 if _cell == SMALL_CELL else 4
	var y := SMALL_ROW if _cell == SMALL_CELL else 0
	return Rect2(index % columns * _cell, y + floori(float(index) / columns) * _cell, _cell, _cell)

func play(at: Vector2, radius: float, facing: float) -> void:
	global_position = at
	_contacts.clear()
	_fit(radius)
	_age = 0.0
	_frame = 0
	_released = false
	_facing = -1.0 if facing < 0.0 else 1.0
	_blade.flip_h = _facing < 0.0
	_blade.hide()
	show()
	set_process(true)
	queue_redraw()

func release_cut() -> void:
	_released = true
	_impact_frame = Engine.get_process_frames()
	_age = IMPACT_TIME
	_frame = 2
	_blade.region_rect = _region(0)
	_blade.show()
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
	_blade.hide()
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
	if previous != _frame:
		_blade.region_rect = _region(_frame - 2)
		queue_redraw()
	if _age >= 0.219:
		if _age >= 0.275: _blade.hide()
		queue_redraw()

func _draw() -> void:
	var mirror := Vector2(_facing, 1)
	draw_set_transform(Vector2.ZERO, 0.0, mirror)
	var at := HAND_ORIGIN + Vector2(_frame % 7, floori(_frame / 7.0)) * HAND_SIZE
	var alpha := 1.0 - smoothstep(0.205, 0.300, _age)
	draw_texture_rect_region(EDGE, HAND_DEST, Rect2(at, HAND_SIZE), Color(1, 1, 1, alpha))
	if not _released or _frame >= 13: return
	var index := mini(6, roundi((_age - IMPACT_TIME) / 0.024))
	var region := Rect2(1024 + index * 96, SPARK_ROW, 96, 96)
	var extent := Vector2.ONE * _contact_size
	for point in _contacts:
		draw_texture_rect_region(EDGE, Rect2(point * mirror - extent * 0.5, extent), region)
