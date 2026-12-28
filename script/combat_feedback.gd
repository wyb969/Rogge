extends Node2D

const DEATH_STAINS := preload("res://script/death_stains.gd")
var death_stains: MultiMeshInstance2D
var impact_feedback: Node2D
var defeats := preload("res://script/monster_defeats.gd").new()

const MAX_SHARDS: = 128
const MAX_RINGS: = 16
const MAX_GHOSTS: = 8
const GHOST_LIFETIME := 0.22
const GHOST_OPACITY := 0.48
class GhostLayer:
	extends Node2D
	var feedback: Node2D
	func _draw() -> void:
		feedback._draw_ghosts(self)
var _ghost_layer: Node2D
const MAX_BURSTS_PER_FRAME: = 8
const BURSTS_PER_SECOND: = 42.0
enum Pulse { RING, CRITICAL, ELITE }
const CRIT_TICK := preload("res://assest/sounds/pulse/critical.wav")
const POPUP_HISTORY := 6
var _popup_centers := PackedVector2Array()
var _popup_expiry := PackedInt64Array()
var _popup_lanes := PackedInt32Array()
var _popup_index := 0
var _crit_audio := AudioStreamPlayer.new()
var _last_crit := -1000
# Each color describes one line (as in the weather renderer). Cache the
# direction and width at birth. The render loop never allocates a node or
# submits an individual draw command for a shard.
class Lines:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var count := 0
	var used := 0
	var width: float

	func _init(pixels: float) -> void:
		width = pixels

	func begin() -> void:
		used = 0
		if count == colors.size(): return
		points.resize(2*count)
		colors.resize(count)

class Shard:
	var p: Vector2
	var v: Vector2
	var axis: Vector2
	var left: float
	var life: float
	var color: Color
	var size: float
	var spark: bool
	var ballistic: bool
	var batch: Lines

var _thin := Lines.new(1.0)
var _thick := Lines.new(2.0)
var _chunks := Lines.new(4.0)
var _tips := Lines.new(2.0)
var _lines: Array[Lines] = [_thin, _thick, _chunks, _tips]
var shards: Array[Shard] = []
var rings: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var _free_shards: Array[Shard] = []
var _free_rings: Array[Dictionary] = []
var _free_ghosts: Array[Dictionary] = []
var suppressed: = 0
var _rng: = RandomNumberGenerator.new()
var _camera_motion: = preload("res://script/camera_motion.gd").new()
var _camera: Camera2D
var _origin: = Vector2.ZERO
var _shake: = 0.0
var _kick: = Vector2.ZERO
var _clock: = 0.0
var _tokens: = BURSTS_PER_SECOND
var _stamp: = 0
var _frame: = -1
var _in_frame: = 0
var _last_reward: = -1000

static func find(actor: Node) -> Node:
	if not actor.is_inside_tree(): return null
	var owner: = actor.get_parent()
	while owner != null:
		if owner.has_meta(&"rogge_feedback"):
			var reference: = owner.get_meta(&"rogge_feedback") as WeakRef
			if reference != null: return reference.get_ref()
		owner = owner.get_parent()
	return null

func _ready() -> void :
	add_to_group("combat_feedback")
	z_index = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	death_stains = DEATH_STAINS.new()
	death_stains.name = "DeathStains"
	add_child(death_stains)
	add_child(defeats)
	impact_feedback = preload("res://script/hit_feedback.gd").new()
	impact_feedback.name = "HitFeedback"
	add_child(impact_feedback)
	_ghost_layer = GhostLayer.new()
	_ghost_layer.name = "DashGhosts"
	_ghost_layer.feedback = self
	_ghost_layer.z_index = -7 # Below the hero, above ground ink.
	var silhouette := ShaderMaterial.new()
	silhouette.shader = preload("res://shaders/dash_ghost.gdshader")
	_ghost_layer.material = silhouette
	add_child(_ghost_layer)
	_popup_centers.resize(POPUP_HISTORY)
	_popup_expiry.resize(POPUP_HISTORY)
	_popup_lanes.resize(POPUP_HISTORY)
	AudioManager.configure_sfx(_crit_audio)
	_crit_audio.stream = CRIT_TICK
	_crit_audio.max_polyphony = 1
	_crit_audio.volume_db = -10
	add_child(_crit_audio)
	for _i in MAX_SHARDS:
		_free_shards.append(Shard.new())
	for _i in MAX_RINGS:
		_free_rings.append({"p": Vector2.ZERO, "color": Color.WHITE, "radius": 0.0, "life": 0.0, "left": 0.0, "kind": Pulse.RING})
	for _i in MAX_GHOSTS:
		_free_ghosts.append({"p": Vector2.ZERO, "scale": Vector2.ONE, "rotation": 0.0, "texture": null, "left": 0.0})
	_stamp = Time.get_ticks_msec()
	_camera = get_parent().get_node_or_null("Player/Camera2D")
	if _camera != null:
		_origin = _camera.offset
		_camera_motion.bind(_camera, get_parent().get_node("Player"))
	set_process(false)

func start() -> void :
	reset()
	impact_feedback.begin_run()
	_stamp = Time.get_ticks_msec()
	set_process(true)

func reset() -> void :
	if impact_feedback != null: impact_feedback.reset()
	if death_stains != null: death_stains.reset()
	defeats.reset()
	while not shards.is_empty(): _free_shards.append(shards.pop_back())
	for lines in _lines:
		lines.count = 0
		lines.used = 0
	_had_draw = false
	_had_ghosts = false
	while not rings.is_empty(): _free_rings.append(rings.pop_back())
	while not ghosts.is_empty():
		var ghost_image: Dictionary = ghosts.pop_back()
		ghost_image.texture = null
		_free_ghosts.append(ghost_image)
	_shake = 0
	_kick = Vector2.ZERO
	_tokens = BURSTS_PER_SECOND
	_in_frame = 0
	_last_reward = -1000
	_last_crit = -1000
	_crit_audio.stop()
	_popup_expiry.fill(0)
	_popup_index = 0
	suppressed = 0
	if is_instance_valid(_camera):
		_camera.offset = _origin
		_camera_motion.reset()
	queue_redraw()
	_ghost_layer.queue_redraw()
	set_process(false)

func _admit() -> bool:
	if not is_processing(): return false
	var frame: = Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_in_frame = 0
	if _in_frame >= MAX_BURSTS_PER_FRAME or _tokens < 1:
		suppressed += 1
		return false
	_in_frame += 1
	_tokens -= 1
	return true

func _burst(at: Vector2, direction: Vector2, tint: Color, count: int, speed: float, spark := false) -> void :
	var center := to_local(at)
	var radial := direction.is_zero_approx()
	var aim := _rng.randf() * TAU if radial else direction.angle()
	for i in mini(count, MAX_SHARDS - shards.size()):
		var angle: float
		# Separate the streaks instead of letting three random angles coincide.
		if spark:
			var spread := TAU * i / count if radial else lerpf(-1.04, 1.04, float(i) / maxi(1, count - 1))
			angle = aim + spread + _rng.randf_range(-0.17, 0.17)
		else:
			angle = aim + _rng.randf_range(-0.9, 0.9) if not radial else _rng.randf() * TAU
		var axis := Vector2.from_angle(angle)
		var duration: = _rng.randf_range(0.12, 0.24)
		var shard: Shard = _free_shards.pop_back()
		shard.spark = spark
		shard.ballistic = false
		shard.axis = axis
		shard.p = center + axis * 10.0 if spark else center
		shard.v = axis * _rng.randf_range(speed * (0.68 if spark else 0.4), speed)
		shard.left = duration
		shard.life = duration
		shard.color = tint
		shard.size = _rng.randf_range(1.0, 2.0)
		shard.batch = _thin if shard.size < 1.5 else _thick
		shard.batch.count += 1
		if spark: _tips.count += 1
		shards.append(shard)

# The two scripted defeat volleys keep their gravity and slow-motion timing.
# They share the 128-slot cap but do not compete for normal hit tokens.
func defeat_burst(at: Vector2, amount: int, tint: Color) -> void:
	if not is_processing(): return
	var center := to_local(at)
	for i in mini(amount, _free_shards.size()):
		var shard: Shard = _free_shards.pop_back()
		shard.ballistic = true
		shard.spark = false
		shard.p = center
		shard.v = Vector2.from_angle(_rng.randf()*TAU)*_rng.randf_range(120,320)
		shard.life = 0.55
		shard.left = shard.life
		shard.size = _rng.randf_range(3.0,7.0)
		shard.color = tint
		shard.batch = _chunks
		_chunks.count += 1
		shards.append(shard)

func _ring(at: Vector2, tint: Color, radius: float, life: float, kind := Pulse.RING) -> void :
	if rings.size() >= MAX_RINGS: return
	var ring: Dictionary = _free_rings.pop_back()
	ring.p = to_local(at)
	ring.color = tint
	ring.radius = radius
	ring.kind = kind
	ring.life = life
	ring.left = life
	rings.append(ring)

func orange_shockwave(at: Vector2) -> void:
	if not is_processing(): return
	_ring(at, Color("#ffaf52"), 80, 0.22)
	if _admit(): _burst(at, Vector2.ZERO, Color("#ffd88a"), 5, 120)

func spray(at: Vector2, direction: Vector2, tint: Color, count: int, speed: float) -> void :
	if _admit(): _burst(at, direction, tint, count, speed)

func hit(at: Vector2, direction: Vector2, heavy: bool = false) -> void :
	if not _admit(): return
	_burst(at, direction, GamePalette.MARKER_GOLD if heavy else GamePalette.WEATHER_SUN, 5 if heavy else 3, 238 if heavy else 172, true)
	if heavy: _ring(at, Color(1, 0.93, 0.78, 0.65), 19, 0.14)

# Track only the last few admitted popups, never the crowd. Alternate nearby
# numbers between left and right lanes so a quick double hit stays legible.
func register_popup(at: Vector2, critical: bool) -> int:
	if not is_processing(): return 0
	var now := Time.get_ticks_msec()
	var lane := 0
	for i in POPUP_HISTORY:
		var idx := (_popup_index + POPUP_HISTORY - 1 - i) % POPUP_HISTORY
		if now >= _popup_expiry[idx]: break
		if at.distance_squared_to(_popup_centers[idx]) < 576:
			lane = -1 if _popup_lanes[idx] > 0 else _popup_lanes[idx] + 1
			break
	_popup_centers[_popup_index] = at
	_popup_expiry[_popup_index] = now + 180
	_popup_lanes[_popup_index] = lane
	_popup_index = (_popup_index + 1) % POPUP_HISTORY
	if critical and now - _last_crit >= 155:
		_last_crit = now
		_ring(at, GamePalette.COIN_GOLD, 24, 0.165, Pulse.CRITICAL)
		# A tiny metallic overtone, never a second impact or a music duck.
		_crit_audio.play()
	return lane

func kill(at: Vector2, tint: Color, elite: bool = false) -> void :
	if not _admit(): return
	var edge := GamePalette.COIN_GOLD if elite else tint.clamp(Color.BLACK, Color.WHITE).lightened(0.12)
	_burst(at, Vector2.ZERO, edge, 9 if elite else 5, 282 if elite else 158, true)
	if elite:
		_ring(at, GamePalette.MARKER_GOLD, 33, 0.24, Pulse.ELITE)
	else:
		_ring(at, Color(0.84, 0.88, 0.83, 0.42), 16, 0.18)
	if elite: camera_impulse(1.8)
	AudioManager.play_juice("elite" if elite else "kill")

func dash(at: Vector2, direction: Vector2) -> void :
	if not _admit(): return
	_burst(at, - direction, Color(0.48, 0.78, 0.84), 6, 80)
	_ring(at, Color(0.65, 0.96, 1, 0.65), 23, 0.18)
	camera_impulse(0.7, direction)
	AudioManager.play_juice("dash")

func ghost(sprite: AnimatedSprite2D, world_at: Vector2 = Vector2.INF) -> void :
	if not is_processing() or ghosts.size() >= MAX_GHOSTS: return
	var texture: = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var ghost_image: Dictionary = _free_ghosts.pop_back()
	ghost_image.p = to_local(sprite.global_position if world_at == Vector2.INF else world_at)
	ghost_image.scale = sprite.global_scale * Vector2(-1 if sprite.flip_h else 1, 1)
	ghost_image.rotation = sprite.global_rotation - global_rotation
	ghost_image.texture = texture
	ghost_image.left = GHOST_LIFETIME
	ghosts.append(ghost_image)
	_ghost_layer.queue_redraw()

func pickup(at: Vector2, healing: bool = false) -> void :
	if not _admit(): return
	var color: = Color(0.45, 1, 0.65) if healing else Color(1, 0.87, 0.35)
	_burst(at, Vector2.UP, color, 3, 55)
	_ring(at, Color(color, 0.38), 10, 0.14)

func reward(at: Vector2, major: bool = false) -> void :
	var now: = Time.get_ticks_msec()
	if now - _last_reward < 400 or not _admit(): return
	_last_reward = now
	if not major: AudioManager.play_upgrade()
	_burst(at, Vector2.ZERO, Color(0.84, 0.88, 0.76), 14 if major else 8, 125)
	_ring(at, Color(0.7, 1, 0.9, 0.7), 75 if major else 48, 0.4)
	_ring(at, Color(1, 0.88, 0.48, 0.6), 53 if major else 32, 0.28)
	camera_impulse(2.2 if major else 1.0)

func hurt(at: Vector2, direction: Vector2, shielded: bool) -> void :

	camera_impulse(4.5 if not shielded else 2.5, - direction)
	if not _admit(): return
	_burst(at, direction, Color(1, 0.85, 0.35) if shielded else Color(1, 0.5, 0.45), 12, 115)

func camera_impulse(strength: float, direction: Vector2 = Vector2.ZERO) -> void :
	_shake = maxf(_shake, minf(strength, 5.0))
	_kick = (_kick + direction.limit_length() * 1.6).limit_length(2.4)

func _process(_delta: float) -> void :
	var now: = Time.get_ticks_msec()
	var dt: = clampf((now - _stamp) / 1000.0, 0, 0.05)
	_stamp = now
	_tokens = minf(BURSTS_PER_SECOND, _tokens + dt * BURSTS_PER_SECOND)
	_clock += dt
	_shake = move_toward(_shake, 0, dt * 19)
	_kick = _kick.lerp(Vector2.ZERO, 1.0 - exp( - dt * 20))
	if is_instance_valid(_camera):
		_camera_motion.tick(dt, get_tree().paused, SettingsStore.camera_shake)
		var vibration: = Vector2(sin(_clock * 91), sin(_clock * 117 + 1.8)) * _shake
		_camera.offset = _origin + (vibration + _kick).limit_length(6) * SettingsStore.camera_shake
	var drag := exp(-dt*8)
	var scaled := 0.0 if get_tree().paused else minf(_delta,0.05)
	var i: = shards.size() - 1
	while i >= 0:
		var shard: = shards[i]
		if shard.ballistic:
			shard.v.y += 420.0 * scaled
			shard.p += shard.v * scaled
			shard.left -= scaled
		else:
			shard.left -= dt
			shard.p += shard.v * dt
			shard.v *= drag
		if shard.left <= 0:
			shard.batch.count -= 1
			if shard.spark: _tips.count -= 1
			_free_shards.append(shard)
			shards[i] = shards.back()
			shards.pop_back()
		i -= 1
	_tick_small_pool(rings, _free_rings, dt)
	_tick_small_pool(ghosts, _free_ghosts, dt, true)
	var drawing := not shards.is_empty() or not rings.is_empty()
	if drawing or _had_draw: queue_redraw()
	_had_draw = drawing
	if not ghosts.is_empty() or _had_ghosts: _ghost_layer.queue_redraw()
	_had_ghosts = not ghosts.is_empty()

func _tick_small_pool(active: Array[Dictionary], idle: Array[Dictionary], dt: float, clear_texture: bool = false) -> void :
	var i: = active.size() - 1
	while i >= 0:
		var item: = active[i]
		item.left -= dt
		if item.left <= 0:
			if clear_texture: item.texture = null
			idle.append(item)
			active[i] = active.back()
			active.pop_back()
		i -= 1

var _had_draw: = false
var _had_ghosts := false
func _draw_ghosts(canvas: Node2D) -> void:
	for ghost_image in ghosts:
		var texture: Texture2D = ghost_image.texture
		canvas.draw_set_transform(ghost_image.p, ghost_image.rotation, ghost_image.scale)
		canvas.draw_texture(texture, - texture.get_size() * 0.5, GamePalette.alpha(GamePalette.PLAYER_ATTACK, ghost_image.left / GHOST_LIFETIME * GHOST_OPACITY))

func _draw() -> void :
	for ring in rings:
		var progress: float = 1.0 - ring.left / ring.life
		var color: Color = ring.color
		color.a *= 1.0 - progress
		var radius := lerpf(3 if ring.kind == Pulse.RING else 13, ring.radius, 1.0 - pow(1.0 - progress, 3))
		if ring.kind == Pulse.RING:
			draw_arc(ring.p, radius, 0, TAU, 24, color, 1.2, false)
		else:
			_draw_accent(ring.p, radius, color, ring.kind == Pulse.ELITE)
	if shards.is_empty(): return
	for lines in _lines: lines.begin()
	var tips := _tips.points
	var whites := _tips.colors
	var tip := 0
	for shard in shards:
		var color := shard.color
		color.a *= clampf(shard.left / shard.life * 1.5, 0, 1)
		var a: Vector2
		var b: Vector2
		if shard.spark:
			b = shard.p.round()
			a = (b - shard.axis * (1.0 + 4.0 * shard.size * color.a)).round()
			tips[2*tip] = b - Vector2.RIGHT
			tips[2*tip+1] = b + Vector2.RIGHT
			whites[tip] = Color(GamePalette.HIT_FLASH_WHITE,color.a)
			tip += 1
		elif shard.ballistic:
			var half := Vector2.RIGHT * (shard.size * 0.5)
			a = shard.p - half
			b = shard.p + half
		else:
			a = shard.p
			b = a - shard.axis*shard.size*2.2
		var batch := shard.batch
		var n := batch.used
		batch.points[2*n] = a
		batch.points[2*n+1] = b
		batch.colors[n] = color
		batch.used = n+1
	_tips.used = tip
	for lines in _lines:
		if lines.used > 0: draw_multiline_colors(lines.points,lines.colors,lines.width,false)

func _draw_accent(center: Vector2, radius: float, color: Color, elite: bool) -> void:
	# Open corners leave room for the silhouette and for nearby attack warnings.
	for i in 4:
		var angle := PI * 0.5 * i + (PI * 0.25 if elite else 0.0)
		var point := (center + Vector2.from_angle(angle) * radius).round()
		var span := roundf(1 + color.a * (5.0 if elite else 3.0))
		if elite: draw_arc(center, radius, angle - 0.4, angle + 0.4, 4, color, 2, false)
		draw_rect(Rect2(point - Vector2(span, 1), Vector2(2 * span, 2)), color)
		draw_rect(Rect2(point - Vector2(1, span), Vector2(2, 2 * span)), color)
		draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), Color(GamePalette.HIT_FLASH_WHITE, color.a))

func terrain_launch(direction: Vector2) -> void:
	camera_impulse(5.0,direction)

func terrain_landing() -> void:
	camera_impulse(2.7,Vector2.DOWN*0.45)
