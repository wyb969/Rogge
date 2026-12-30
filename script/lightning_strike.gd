extends Node2D

const GOLD := Color(1.0, 0.78, 0.22)
const VIOLET := Color(0.58, 0.51, 1.0)
const LIFETIME := 0.46
const SKY := preload("res://assest/effect/sky_bolts.png")
# See tools/bake_sky_bolts.cjs. The main arc pivots at the impact pixel;
# branches start exactly at the two intervening nodes in every pose.
const MAIN := Rect2(-64.5, -208.5, 128, 240)
const FORK := Rect2(-32.5, -6.5, 64, 96)
const FULL_BOLTS := 12
var tint := GOLD
var age := 0.0
var bolts: Array[Dictionary] = []
var _targets: Array[Vector2] = []
var _rng := RandomNumberGenerator.new()
var _palette_y := 0

func setup(targets: Array[Vector2], color: Color) -> void:
	_targets = targets.duplicate()
	tint = color
	_palette_y = 720 if tint == VIOLET else 0

func _ready() -> void:
	add_to_group("lightning_fx")
	z_index = 30
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	# Spread the largest arcs across the cast. Every target keeps an impact even
	# in a dense horde. Damage was already applied by the caster, never by art.
	var count := _targets.size()
	for i in count:
		var end := to_local(_targets[i])
		var full := count <= FULL_BOLTS or (i * FULL_BOLTS) % count < FULL_BOLTS
		var height := _rng.randf_range(166, 219) if full else _rng.randf_range(62, 108)
		var tilt := _rng.randf_range(-0.24, 0.24)
		var mirror := -1.0 if _rng.randf() < 0.5 else 1.0
		var frames: Array[Dictionary] = []
		for beat in 3:
			var lean: float = tilt + [0.0, 0.091, -0.075][beat] * mirror
			var start := end + Vector2.UP.rotated(lean) * height
			frames.append(_make_frame(start, end, mirror, full))
		bolts.append({"end":end, "delay":_rng.randf_range(0, 0.055), "frames":frames, "full":full})
	_targets.clear()
	queue_redraw()

func _make_frame(start: Vector2, end: Vector2, mirror: float, full: bool) -> Dictionary:
	var trunk := PackedVector2Array([start, start.lerp(end, 1.0/3.0), start.lerp(end, 2.0/3.0), end])
	var axis := (end - start) / 192.0
	var across := axis.orthogonal().normalized() * mirror
	var width := _rng.randf_range(0.68, 0.88) if full else 0.42
	var main := Transform2D(across * width, axis, end)
	var branches: Array[Transform2D] = []
	if full:
		for j in [1, 2]:
			var side := 1.0 if j == 1 else -1.0
			var fork := (across * side * _rng.randf_range(19, 42) + axis * _rng.randf_range(20, 49)) / 80.0
			branches.append(Transform2D(fork.orthogonal() * side, fork, trunk[j]))
	return {"trunk":trunk, "main":main, "branches":branches}

func _process(delta: float) -> void:
	age += delta
	if age >= LIFETIME:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	for bolt in bolts:
		var t: float = age - bolt.delay
		if t < 0.0: continue
		var beat := 0 if t < 0.095 else (1 if t < 0.19 else 2)
		var phase := t / 0.095 - beat if beat < 2 else (t - 0.19) / 0.225
		var cel := clampi(int(phase * 4.0), 0, 3)
		var opacity := (1.0 - smoothstep(0.18, 0.4, t)) * (1.0 if bolt.full else 0.72)
		if opacity <= 0.0: continue
		var row := _palette_y + beat * 240
		var shape: Dictionary = bolt.frames[beat]
		draw_set_transform_matrix(shape.main)
		draw_texture_rect_region(SKY, MAIN, Rect2(128 * cel, row, 128, 240), Color(Color.WHITE, opacity))
		for branch in shape.branches:
			draw_set_transform_matrix(branch)
			draw_texture_rect_region(SKY, FORK, Rect2(512 + 64 * cel, row, 64, 96), Color(Color.WHITE, opacity * 0.8))
	draw_set_transform_matrix(Transform2D.IDENTITY)
