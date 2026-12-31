extends Node2D

# One 2-world-unit pixel grid for the entire pool. Damage and audio live in the controller.
const CAP := 8
const CELL := 80
const FRAMES := 10
const FPS := 30.0
const EDGE := Color("eb3f20ae")
const FLAME := Color("ff8422d9")
const HEAT := Color("ffda4bf4")
const CORE := Color("fff5b4")
const JETS := [Vector2(-19, -13), Vector2(-4, -19), Vector2(13, -12), Vector2(26, -3),
	Vector2(17, 12), Vector2(4, 21), Vector2(-12, 13), Vector2(-25, 4)]
const JET_WIDTH := [2, 5, 7, 6, 5, 4, 3, 2, 1, 0]
const HEART_WIDTH := [6, 11, 10, 8, 6, 4, 2, 1, 0, 0]

class Flash:
	var at := Vector2.ZERO
	var age := -1.0
	var small := false

static var _atlas: ImageTexture
var _slots: Array[Flash] = []

func _ready() -> void:
	z_as_relative = false
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(_bake())
	for i in CAP:
		_slots.append(Flash.new())
	set_physics_process(false)

func active_count() -> int:
	var count := 0
	for flash in _slots:
		if flash.age >= 0.0: count += 1
	return count

func reset() -> void:
	for flash in _slots:
		flash.age = -1.0
	set_physics_process(false)
	queue_redraw()

func burst(at: Vector2) -> void:
	_spawn(at, false)

func ignite(at: Vector2) -> void:
	_spawn(at, true)

func _spawn(at: Vector2, small: bool) -> void:
	var slot: Flash
	var free_slot: Flash
	var fading: Flash
	for flash in _slots:
		if flash.age < 0.0:
			if free_slot == null: free_slot = flash
			continue
		var merge := 14.0 if small and flash.small else 42.0
		if flash.at.distance_squared_to(at) < merge * merge:
			# Don't restart a live flash for every death in the same cluster.
			if small and not flash.small: return
			if small == flash.small and flash.age < 0.16: return
			slot = flash
		elif not small and (flash.small or flash.age >= 0.2):
			fading = flash
	if slot == null: slot = free_slot if free_slot != null else fading
	if slot == null: return
	slot.at = at.round()
	slot.age = 0.0
	slot.small = small
	set_physics_process(true)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if get_tree().paused: return
	var active := false
	var changed := false
	for flash in _slots:
		if flash.age < 0.0: continue
		var old := floori(flash.age * FPS)
		flash.age += delta
		var frame := floori(flash.age * FPS)
		if old != frame: changed = true
		if frame >= FRAMES:
			flash.age = -1.0
		else:
			active = true
	if changed: queue_redraw()
	if not active: set_physics_process(false)

func _draw() -> void:
	var inverse := global_transform.affine_inverse()
	for flash in _slots:
		if flash.age < 0.0: continue
		var f := floori(flash.age * FPS)
		var size := 24 if flash.small else CELL
		var origin := Vector2(f * CELL, CELL if flash.small else 0)
		var rect := Rect2(inverse * flash.at - Vector2.ONE * size, Vector2.ONE * size * 2)
		var tint := Color(1, 1, 1, 0.94 * (1.0 - smoothstep(4, FRAMES, f)))
		draw_texture_rect_region(_atlas, rect, Rect2(origin, Vector2.ONE * size), tint)

# Bake once before combat. Asymmetric, tapered tongues leave gaps between jets.
static func _tongue(img: Image, base: Vector2i, width: int, height: int, lean: int) -> void:
	for y in height:
		var t := float(y) / height
		var x := base.x + roundi(lean * t * t + sin(t * TAU) * width * 0.22)
		var radius := roundi(width * sqrt(1.0 - pow(maxf(0, 1.0 - t * 3), 2)) * (1.0 - t))
		img.fill_rect(Rect2i(x - radius, base.y - y, 2 * radius + 1, 1), EDGE)
		if radius > 0:
			img.fill_rect(Rect2i(x - radius + 1, base.y - y, 2 * radius - 1, 1), FLAME)
		if radius > 1 and t < 0.6:
			var core := floori(radius * (0.8 - t))
			img.fill_rect(Rect2i(x - core, base.y - y, 2 * core + 1, 1), HEAT)

static func _bake() -> Image:
	var img := Image.create(CELL * FRAMES, CELL + 24, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var center := Vector2i(f * CELL + 40, 40)
		var spark := Vector2i(f * CELL + 12, CELL + 12)
		var t := float(f) / (FRAMES - 1)
		var spread := 1.0 - pow(1.0 - t, 3)
		# Expanding fragments carry the radius. Their last sparks turn upward.
		for i in 19:
			var dir := Vector2.from_angle(i * 2.4 + 0.15)
			var distance := (0.25 + 0.75 * spread) * (37 - (i * 7) % 18)
			# Leave room for the two-pixel spark inside the 78-unit blast radius.
			var tip := Vector2i((dir * distance + Vector2.DOWN * (2 - 6 * t * t)).limit_length(36).round())
			var tail := maxi(1, roundi((12 - i % 7) * (1 - t)))
			for j in tail:
				var p := center + tip - Vector2i((dir * j).round())
				img.fill_rect(Rect2i(p, Vector2i.ONE * (2 if j < 2 else 1)), HEAT if j < 2 else FLAME)
			if i % 4 == 0:
				img.set_pixelv(spark + Vector2i(Vector2(tip) * 0.26), HEAT if f < 4 else FLAME)
		for i in JETS.size():
			var end: Vector2 = JETS[i]
			var size := maxi(0, JET_WIDTH[f] - (i * 3) % 4)
			if size == 0: continue
			var foot := end * spread + Vector2.DOWN * (size - 4 * t)
			var root := center + Vector2i(foot.round())
			_tongue(img, root, size, size * 2 + i % 3, roundi(end.x * size / 12))
			if f < 6:
				for j in 9 - f:
					var trail := root - Vector2i((end * 0.074 * j).round()) - Vector2i(0, size)
					img.fill_rect(Rect2i(trail, Vector2i.ONE * (2 if j < 4 else 1)), HEAT if j < 5 else FLAME)
		var w: int = HEART_WIDTH[f]
		_tongue(img, center + Vector2i(0, w - f), w, w * 2 + 5, 3)
		_tongue(img, spark + Vector2i(0, 5 - f), mini(5, w), mini(13, w + 4), 2)
		if f < 3:
			var half := 6 - f * 2
			img.fill_rect(Rect2i(center - Vector2i(half * 2, 1), Vector2i(half * 4, 3)), CORE)
			img.fill_rect(Rect2i(center - Vector2i(1, half), Vector2i(3, half * 2)), CORE)
	return img
