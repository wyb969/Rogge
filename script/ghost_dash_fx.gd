extends Node2D

const PHANTOM := preload("res://rogge_art/combat-fx/ghost-dash/phantom.png")
const CUT_LIFE := 0.18
const MAX_CUTS := 10
var _cuts := PackedVector2Array()
var _cut_times := PackedFloat64Array()
const TRAIL_LIFE := 0.24
const MAX_SEGMENTS := 32

var _starts := PackedVector2Array()
var _ends := PackedVector2Array()
var _distances := PackedFloat32Array()
var _born := PackedFloat64Array()
var width_scale := 1.0
var _first := 0
var _count := 0
var _clock := 0.0
var _run_distance := 0.0

func _ready() -> void:
	z_index = 18
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_starts.resize(MAX_SEGMENTS)
	_ends.resize(MAX_SEGMENTS)
	_distances.resize(MAX_SEGMENTS)
	_born.resize(MAX_SEGMENTS)
	set_process(false)

func clear() -> void:
	_cuts.clear()
	_cut_times.clear()
	_first = 0
	_count = 0
	_clock = 0.0
	_run_distance = 0.0
	set_process(false)
	queue_redraw()

func trail_segment(start: Vector2, finish: Vector2) -> void:
	var length := start.distance_to(finish)
	if length <= 0.01: return
	if _count == 0: _run_distance = 0.0
	var index := (_first + _count) % MAX_SEGMENTS
	if _count == MAX_SEGMENTS:
		_first = (_first + 1) % MAX_SEGMENTS
	else:
		_count += 1
	_starts[index] = to_local(start)
	_ends[index] = to_local(finish)
	_born[index] = _clock
	_distances[index] = _run_distance
	_run_distance += length
	set_process(true)
	queue_redraw()

func sever(at: Vector2) -> void:
	if _cuts.size() >= MAX_CUTS: return
	var local := to_local(at)
	for prior in _cuts:
		if prior.distance_squared_to(local) < 144.0: return
	_cuts.append(local)
	_cut_times.append(_clock)
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	_clock += delta
	while _count > 0 and _clock - _born[_first] >= TRAIL_LIFE:
		_first = (_first + 1) % MAX_SEGMENTS
		_count -= 1
	while not _cut_times.is_empty() and _clock - _cut_times[0] >= CUT_LIFE:
		_cut_times.remove_at(0)
		_cuts.remove_at(0)
	if _count == 0 and _cuts.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	for i in _count:
		var index := (_first + i) % MAX_SEGMENTS
		_draw_segment(index, clampf((_clock - _born[index]) / TRAIL_LIFE, 0.0, 1.0))
	if _count:
		draw_set_transform(Vector2.ZERO)
	for i in _cuts.size():
		var f := clampi(floori((_clock - _cut_times[i]) * 6.0 / CUT_LIFE), 0, 5)
		var area := Rect2(_cuts[i] - Vector2(32, 32), Vector2(64, 64))
		draw_texture_rect_region(PHANTOM, area, Rect2(f * 64, 48, 64, 64))
	var marks: Dictionary = get_parent().marks
	for id in marks:
		var entry: Dictionary = marks[id]
		if entry.controlled and is_instance_valid(entry.actor):
			draw_mark(entry.actor, entry.age, 1.0)

func _draw_segment(index: int, progress: float) -> void:
	var travel := _ends[index] - _starts[index]
	var distance := travel.length()


	var fade := 1.0 - smoothstep(0.12, 1.0, progress)
	var width := 36.0 * width_scale * (0.4 + 0.6 * fade)
	var rise := Vector2.UP * (11.0 + 4.0 * progress)
	var fringe := smoothstep(0.0, 48.0, _distances[index] + distance * 0.66)
	var x := fposmod(_distances[index], 384.0)
	draw_set_transform(_starts[index] + rise, travel.angle())
	draw_texture_rect_region(PHANTOM, Rect2(0, -width * 0.5, distance + 0.5, width),
		Rect2(x, 0, minf(384.0, distance + 0.5), 40), Color(Color.WHITE, (0.22 + 0.57 * fringe) * fade))
	if index == (_first + _count - 1) % MAX_SEGMENTS:
		var f := mini(5, floori(progress * 6.0))


		var size := 62.0 * minf(1.23, width_scale)
		var at := _ends[index] - travel.normalized() * 19.0 + Vector2.UP * (32.0 + 5.0 * progress)
		draw_set_transform(at, 0.0, Vector2(-1.0 if travel.x < 0.0 else 1.0, 1.0))
		draw_texture_rect_region(PHANTOM, Rect2(-size * 0.5, -size * 0.5, size, size),
			Rect2(384 + f * 64, 48, 64, 64), Color(Color.WHITE, fade))

static func mark_opacity(age: float, duration: float) -> float:
	var t := clampf(age / maxf(duration, 0.001), 0.0, 1.0)
	return smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.65, 1.0, t))

func draw_mark(actor: Node2D, age: float, duration: float) -> void:
	var alpha := mark_opacity(age, duration)
	if alpha <= 0.0: return
	var crown := actor.global_position - Vector2(0, 12)
	var sprite: Node2D = actor.get("sprite_2d")
	if sprite is AnimatedSprite2D:
		var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if texture: crown = sprite.to_global(sprite.offset - Vector2(0, texture.get_height() * 0.5))
	elif sprite is Sprite2D and sprite.texture:
		var rect: Rect2 = sprite.get_rect()
		crown = sprite.to_global(rect.position + Vector2(0.5 * rect.size.x, 0))
	var drift := 1.0 + 2.0 * sin(PI * age / duration)
	var at := to_local(crown) - Vector2(9, 20 + drift)
	var frame := floori(age * 16.0) & 7
	draw_texture_rect_region(PHANTOM, Rect2(at.round(), Vector2(18, 20)),
		Rect2(frame * 28, 116, 28, 32), Color(Color.WHITE, alpha))
