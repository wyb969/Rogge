extends Node2D


@export var jump_delay: = 0.08
@export var line_lifetime: = 0.14
const MAX_VISIBLE_LINKS: = 8
# tools/bake_gun_chain.cjs packs shorter arcs into progressively tighter rows.
# Each row contains eight full-length poses, with the pulse arriving in pose 5.
const ARC := preload("res://assest/effect/gun_chain.png")
const POSES := 8
const SPANS := [144.0, 76.0, 38.0, 16.0, 0.0]
const CELLS := [
	Rect2(0, 0, 192, 80), Rect2(0, 80, 112, 64), Rect2(0, 144, 64, 48),
	Rect2(0, 192, 36, 32), Rect2(0, 224, 32, 32),
]
var hit_enemies: = {}
var pool_owner: WeakRef
var active: = false
var _current: Node2D
var _damage: = 0.0
var _remaining: = 0
var _range_squared: = 0.0
var _group: StringName = &"EnemyGroup"
var _jump_left: = 0.0
var _tail_left: = 0.0
var _axes: Array[Transform2D] = []
var _bands := PackedByteArray()
var _lives: = PackedFloat32Array()
var _next_link: = 0
var _rng: = RandomNumberGenerator.new()

func _ready() -> void :
	_rng.randomize()
	_lives.resize(MAX_VISIBLE_LINKS)
	_axes.resize(MAX_VISIBLE_LINKS)
	_bands.resize(MAX_VISIBLE_LINKS)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	hide()

func start_chain(first_enemy: Node2D, data: Dictionary) -> void :
	hit_enemies.clear()
	_lives.fill(0)
	_next_link = 0
	_current = first_enemy
	_damage = float(data.get("damage", 5))
	_remaining = maxi(0, int(data.get("chain_count", 3)))
	_range_squared = pow(float(data.get("chain_range", 180)), 2)
	_group = StringName(data.get("enemy_group", "EnemyGroup"))
	_jump_left = maxf(jump_delay, 0.001)
	_tail_left = line_lifetime
	active = true
	global_position = Vector2.ZERO
	if is_instance_valid(first_enemy): hit_enemies[first_enemy] = true
	show()
	set_process(true)
	_jump()
	queue_redraw()

func _jump() -> void :
	if _remaining <= 0 or not is_instance_valid(_current):
		_remaining = 0
		_tail_left = line_lifetime
		return
	var next: = CombatTargets.nearest(_current.global_position, _range_squared, hit_enemies, _group)
	if next == null:
		_remaining = 0
		_tail_left = line_lifetime
		return
	var from: = _current.global_position
	var to: = next.global_position
	draw_line_between(from, to)
	hit_enemies[next] = true
	_current = next
	_remaining -= 1
	if next.has_method("apply_hit"):
		next.apply_hit({"damage": _damage, "direction": (to - from).normalized(), "effect": "lightning", "hitstop": false, "source": self})
	if _remaining == 0: _tail_left = jump_delay + line_lifetime

func _process(delta: float) -> void :
	if not active or get_tree().paused: return
	var i: = 0
	while i < MAX_VISIBLE_LINKS:
		_lives[i] = maxf(0, _lives[i] - delta)
		i += 1
	var budget: = delta
	while _remaining > 0 and budget >= _jump_left:
		budget -= _jump_left
		_jump()
		_jump_left = maxf(jump_delay, 0.001)
	if _remaining > 0:
		_jump_left -= budget
	else:
		_tail_left -= budget
		if _tail_left <= 0:
			_finish()
			return
	queue_redraw()

func _finish() -> void :
	if not active: return
	active = false
	_current = null
	hit_enemies.clear()
	_lives.fill(0)
	set_process(false)
	hide()
	var owner: Object = pool_owner.get_ref() if pool_owner != null else null
	if owner != null and not owner.is_queued_for_deletion(): owner.recycle_chain_lightning(self)
	else: queue_free()

func find_nearest_enemy(from_pos: Vector2, search_range: float, enemy_group: StringName) -> Node2D:
	return CombatTargets.nearest(from_pos, search_range * search_range, hit_enemies, enemy_group)

func draw_line_between(start: Vector2, end: Vector2) -> void :
	var travel := end - start
	var length := travel.length()
	var band := 0
	if length < 6.0: band = 4
	elif length < 25.0: band = 3
	elif length < 54.0: band = 2
	elif length < 106.0: band = 1
	_bands[_next_link] = band
	var span: float = SPANS[band]
	if span == 0.0:
		# Overlapping bodies get one contact star, never a degenerate quad.
		_axes[_next_link] = Transform2D(0.0, start.lerp(end, 0.5))
	else:
		# Stretch along the strike only. Mirror one entire lash, never its
		# individual poses, to keep a stable bend with no gameplay RNG draws.
		var normal := travel.orthogonal() / length
		if _rng.randi() & 1: normal = -normal
		_axes[_next_link] = Transform2D(travel / span, normal, start)
	_lives[_next_link] = line_lifetime
	_next_link = (_next_link + 1) % MAX_VISIBLE_LINKS

func _pose(left: float) -> int:
	return clampi(floori((1.0 - left / maxf(line_lifetime, 0.001)) * POSES), 0, POSES - 1)

func _draw() -> void :
	# Positions were captured in world space at the instant of each hit.
	var world_to_local := global_transform.affine_inverse()
	for i in MAX_VISIBLE_LINKS:
		if _lives[i] <= 0.0: continue
		var band := _bands[i]
		var src: Rect2 = CELLS[band]
		src.position.x = src.size.x * _pose(_lives[i])
		var pivot := (src.size - Vector2(SPANS[band], 0.0)) * 0.5 + Vector2(0.5, 0.5)
		draw_set_transform_matrix(world_to_local * _axes[i])
		draw_texture_rect_region(ARC, Rect2(-pivot, src.size), src)
	draw_set_transform_matrix(Transform2D.IDENTITY)
