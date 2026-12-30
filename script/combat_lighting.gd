extends Node2D

const MAX_BULLETS: = 64
const MAX_DRONES: = 16
const BULLET_LIGHTS: = 8
const BEAM_LIGHTS: = 4
const ORB_LIGHTS: = 8
const MAX_SHADOWS: = 64
const MAX_FLASHES: = 8
const MAX_RINGS: = 6
const PLAYER_FOOT := Vector2(0, 17)
const PLAYER_GROUND_RATIO := 22.0 / 24.0
const MOB_GROUND_RATIO := 30.0 / 32.0
const POSE_GROUND_RATIO := 45.0 / 48.0
const ENEMY: = preload("res://script/enemy_shell.gd")
const INK: = Color(0.015, 0.025, 0.035)
const CYAN: = Color(0.48, 0.87, 1)
const GOLD: = Color(1, 0.82, 0.48)
static var _texture: GradientTexture2D
static var _additive: CanvasItemMaterial
var _bullets: Array[Node2D] = []
var _drones: Array[Node2D] = []
var _orbs: Array[Node2D] = []
var _cells: Array[Vector2i] = []
var _shadows: Array[Node2D] = []
var _shadow_sprites: Array[Node2D] = []
var _shadow_sizes: = PackedVector2Array()
var _shadow_feet: = PackedFloat32Array()
var _shadow_ratios := PackedFloat32Array()
var _flashes: Array[Dictionary] = []
var _shadow_count: = 0
var _boss_count := 0
var _orb_count: = 0
var _flash_slot: = 0
var _refresh_left: = 0.0
var _running: = false
var _bounds: = Rect2()
var _canvas: = Transform2D.IDENTITY
var _shadow_alpha: = 0.24
var _emission: = 1.0
var light_quads_last: = 0
var beams_last: = 0
var rings_last: = 0
var shadows_last: = 0
var _fields: Array[Node2D] = []
@onready var game: Node = get_parent()

class Field:
	extends Node2D
	var owner_light: Node2D
	var kind: = 0
	func _draw() -> void : owner_light.draw_field(self, kind)

static func find(actor: Node) -> Node:
	var feedback: = preload("res://script/combat_feedback.gd").find(actor)
	return feedback.get_parent().get("combat_lighting") if feedback != null else null

static func glow_texture() -> Texture2D:
	if _texture == null:
		var gradient: = Gradient.new()
		gradient.offsets = PackedFloat32Array([0, 0.22, 0.55, 1])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
		_texture = GradientTexture2D.new()
		_texture.width = 64
		_texture.height = 64
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(1, 0.5)
		_texture.gradient = gradient
	return _texture

var _shadow_budget := MAX_SHADOWS

func _ready() -> void :
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		_shadow_budget = 16
	glow_texture()
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_orbs.resize(ORB_LIGHTS)
	_cells.resize(ORB_LIGHTS)
	_shadows.resize(MAX_SHADOWS)
	_shadow_sprites.resize(MAX_SHADOWS)
	_shadow_sizes.resize(MAX_SHADOWS)
	_shadow_feet.resize(MAX_SHADOWS)
	_shadow_ratios.resize(MAX_SHADOWS)
	for _i in MAX_FLASHES: _flashes.append({"at": Vector2.ZERO, "direction": Vector2.RIGHT, "anchor": null, "left": 0.0})
	for kind in 3:
		var field: = Field.new()
		field.kind = kind
		field.owner_light = self
		field.z_index = [-8, -6, -1][kind]
		if kind == 2: field.material = _additive
		add_child(field)
		_fields.append(field)
	reset()

func register_bullet(actor: Node2D) -> void :
	if _bullets.size() < MAX_BULLETS: _bullets.append(actor)
func register_drone(actor: Node2D) -> void :
	if _drones.size() < MAX_DRONES: _drones.append(actor)
func unregister(actor: Node2D) -> void :
	_bullets.erase(actor)
	_drones.erase(actor)

func reset() -> void :
	_running = false
	_bullets.clear()
	_drones.clear()
	clear_flashes()
	_flash_slot = 0
	light_quads_last = 0
	beams_last = 0
	rings_last = 0
	shadows_last = 0
	_shadow_count = 0
	_boss_count = 0
	_orb_count = 0
	for i in MAX_SHADOWS:
		_shadows[i] = null
		_shadow_sprites[i] = null
	for i in ORB_LIGHTS: _orbs[i] = null
	for field in _fields:
		field.hide()
		field.queue_redraw()
	set_process(false)

func clear_flashes() -> void :
	for flash in _flashes:
		flash.left = 0.0
		flash.anchor = null

func begin_run() -> void :
	_running = true
	_refresh_left = 0
	for field in _fields: field.show()
	set_process(true)

func muzzle(at: Vector2, direction: Vector2, anchor: Node2D = null) -> void :
	if not _running: return
	var flash: = _flashes[_flash_slot]
	flash.at = at
	flash.direction = direction
	flash.anchor = anchor
	flash.left = 0.1
	_flash_slot = (_flash_slot + 1) % MAX_FLASHES

func _visible(actor) -> bool:
	return is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.is_visible_in_tree() and _bounds.has_point(_canvas * actor.global_position)

func _cache_shadow(actor: Node2D, feet: float, ratio: float, radius: Vector2) -> void:
	_shadow_sprites[_shadow_count] = actor.sprite_2d
	_shadows[_shadow_count] = actor
	_shadow_sizes[_shadow_count] = radius
	_shadow_feet[_shadow_count] = feet
	_shadow_ratios[_shadow_count] = ratio
	_shadow_count += 1

func _cache_boss(actor: Node2D) -> void:
	# Shuo and the mirror draw their own bodies and contact marks.
	if actor.shadow_foot_y == 0.0 or actor.is_dying or not actor.is_in_group(&"EnemyGroup"): return
	var size := Vector2(24, 7)
	if actor.fight_stage == 1: size = Vector2(33, 9)
	elif actor.fight_stage == 2: size = Vector2(32, 9)
	var scale_y := absf(actor.global_scale.y)
	_cache_shadow(actor, actor.shadow_foot_y * scale_y, POSE_GROUND_RATIO if actor.poses != null else 1.0, size * scale_y)

func _player_casts() -> bool:
	var sprite: AnimatedSprite2D = game.player.animated_sprite_2d
	# Boarding keeps the sprite visible for stuns but excludes its render layer.
	return sprite.visibility_layer != 0 and sprite.is_visible_in_tree() and not game.player._atlas_held()

func _shadow_opacity(i: int) -> float:
	var actor := _shadows[i]
	if not _visible(actor) or actor.summon_grip != null: return 0.0
	var sprite := _shadow_sprites[i]
	if not is_instance_valid(sprite) or not sprite.visible or sprite.visibility_layer == 0: return 0.0
	if actor is ENEMY and actor.archetype == EnemyData.Archetype.DASHER and (actor.is_dashing or actor.dash_windup > 0): return 0.0
	return sprite.modulate.a

func _refresh_sources() -> void :
	_orb_count = 0
	for orb in game._healing_actors:
		if not _visible(orb) or orb.collected: continue
		var cell: = Vector2i((orb.global_position / 48).floor())
		var duplicate: = false
		for i in _orb_count:
			if _cells[i] == cell: duplicate = true;break
		if duplicate: continue
		_orbs[_orb_count] = orb
		_cells[_orb_count] = cell
		_orb_count += 1
		if _orb_count == ORB_LIGHTS: break
	_shadow_count = 0
	# At most two active guardians. Reserve their places in the existing
	# budget before filling it with the horde; the ice pass uses this order too.
	var bosses: Array = game.spawner._active_bosses
	_boss_count = bosses.size()
	for boss in bosses:
		if _visible(boss): _cache_boss(boss)
		if _shadow_count == _shadow_budget: return
	var examined: = 0
	for entry in CombatTargets._entries:
		examined += 1
		if examined > 192: break
		var actor: Node2D = entry.actor
		if not CombatTargets._live(entry, &"EnemyGroup") or not game.is_ancestor_of(actor) or not _visible(actor): continue
		if actor is ENEMY:
			var unit := absf(actor.global_scale.y)
			if actor.has_method("configure_guardian"):
				_cache_shadow(actor, 10.0 * unit, POSE_GROUND_RATIO, Vector2(14, 4) * unit)
			else:
				# EnemyShell already draws an authored contact stamp under each
				# sprite, including airborne bodies. Only add the cast silhouette.
				_cache_shadow(actor, 10.5 * unit, MOB_GROUND_RATIO, Vector2.ZERO)
		elif "shadow_foot_y" in actor and not bosses.has(actor):
			_cache_boss(actor)
		if _shadow_count == _shadow_budget: break

func _process(delta: float) -> void :
	if not _running or get_tree().paused: return
	_bounds = get_viewport().get_visible_rect().grow(90)
	_canvas = get_viewport().get_canvas_transform()
	var weather: Node = game.weather
	var daylight: float = weather.daylight if weather.running else 1.0
	var cloud: float = weather._weights[1] if weather.running else 0.0
	_shadow_alpha = lerpf(0.72, 0.88, daylight) * lerpf(1.0, 0.82, cloud)
	_emission = lerpf(1.2, 0.85, daylight)
	_refresh_left -= delta
	if _refresh_left <= 0 or _boss_count != game.spawner._active_bosses.size():
		_refresh_left = 0.1
		_refresh_sources()
	for flash in _flashes:
		flash.left = maxf(0, flash.left - delta)
		if flash.left == 0: flash.anchor = null
	for field in _fields: field.queue_redraw()

func _halo(canvas: Node2D, at: Vector2, size: Vector2, color: Color) -> void :
	canvas.draw_texture_rect(_texture, Rect2(at - size, size * 2), false, color)
	light_quads_last += 1

func draw_field(canvas: Node2D, kind: int) -> void :
	if not _running: return
	if kind == 0:
		shadows_last = 0
		var weather_light: Node = game.weather.lighting
		var casting: bool = weather_light.sun_amount > 0.001 or weather_light.rain_amount > 0.001
		if _player_casts():
			var player_feet: Vector2 = game.player.global_position + PLAYER_FOOT
			if weather_light.sun_amount > 0.001:
				weather_light.project_sprite(canvas, game.player.animated_sprite_2d, player_feet, false, 1.0, PLAYER_GROUND_RATIO)
			var player_lift: float = game.player.terrain_impulse.height_ratio()
			_halo(canvas, player_feet, Vector2(14, 5)*lerpf(1,0.65,player_lift), GamePalette.shadow(_shadow_alpha*lerpf(1,0.55,player_lift)))
			shadows_last += 1
		for i in _shadow_count:
			var contact := _shadow_sizes[i] != Vector2.ZERO
			if not contact and not casting: continue
			var opacity := _shadow_opacity(i)
			if opacity <= 0: continue
			var actor := _shadows[i]
			var feet := actor.global_position + Vector2(0, _shadow_feet[i])
			if casting:
				weather_light.project_sprite(canvas, _shadow_sprites[i], feet, true, opacity, _shadow_ratios[i])
			if contact:
				var lift: float = actor.terrain_impulse.height_ratio()
				_halo(canvas, feet, _shadow_sizes[i]*lerpf(1,0.65,lift), GamePalette.shadow(_shadow_alpha * opacity * lerpf(1,0.55,lift)))
			shadows_last += 1
		var flying: = 0
		for drone in _drones:
			if not _visible(drone): continue
			_halo(canvas, drone.global_position + Vector2(0, 12), Vector2(8, 2.5), GamePalette.shadow(_shadow_alpha * 0.6 * drone.modulate.a))
			shadows_last += 1
			flying += 1
			if flying == BEAM_LIGHTS: break
		return
	if kind == 1: light_quads_last = 0
	var bullets: = 0
	for actor in _bullets:
		if not _visible(actor): continue
		var p: = actor.global_position
		var scale_light: = clampf(absf(actor.global_scale.x) / 0.4, 0.75, 1.8)
		if kind == 1:
			_halo(canvas, p, Vector2(16, 10) * scale_light, Color(1, 0.82, 0.47, 0.11 * _emission))
		else:
			var dir: Vector2 = actor.velocity.normalized()
			canvas.draw_set_transform(p, dir.angle())
			_halo(canvas, Vector2.ZERO, Vector2(13, 5) * scale_light, Color(1, 0.9, 0.65, 0.22))
			canvas.draw_line(Vector2(-7, 0), Vector2(4, 0), Color(1, 0.98, 0.85, 0.7), 1.1, false)
			canvas.draw_set_transform(Vector2.ZERO)
		bullets += 1
		if bullets == BULLET_LIGHTS: break
	var beams: = 0
	for actor in _drones:
		if not _visible(actor) or actor.laser_time_left <= 0 or not actor.laser_line.visible: continue
		var a: Vector2 = actor.laser_line.get_point_position(0)
		var b: Vector2 = actor.laser_line.get_point_position(1)
		canvas.draw_line(a, b, Color(CYAN, 0.065 * _emission if kind == 1 else 0.16), 15 if kind == 1 else 6, false)
		_halo(canvas, b, Vector2.ONE * (17 if kind == 1 else 8), Color(CYAN, 0.12 if kind == 1 else 0.24))
		beams += 1
		if beams == BEAM_LIGHTS: break
	beams_last = beams
	for i in _orb_count:
		if not _visible(_orbs[i]): continue
		var actor: = _orbs[i]
		if actor.collected: continue
		_halo(canvas, actor.global_position, Vector2.ONE * (23 if kind == 1 else 12), Color(0.16, 0.95, 0.43, (0.16 * _emission if kind == 1 else 0.2) * actor.modulate.a))
	for flash in _flashes:
		if flash.left <= 0: continue
		var at: Vector2 = flash.anchor.global_position if is_instance_valid(flash.anchor) else flash.at
		var strength: float = flash.left / 0.1
		_halo(canvas, at, Vector2.ONE * (27 if kind == 1 else 11), Color(GOLD, strength * (0.14 if kind == 1 else 0.48)))
		if kind == 2:
			var dir: Vector2 = flash.direction
			canvas.draw_line(at - dir * 3, at + dir * 10, Color(1, 0.97, 0.8, strength * 0.8), 2, false)
	if kind == 2: _draw_rings(canvas)

func _ring_glow(canvas: Node2D, at: Vector2, radius: float, color: Color, alpha: float) -> void :
	canvas.draw_arc(at, radius, 0, TAU, 40, Color(color, alpha * 0.07), 8, false)
	canvas.draw_arc(at, radius, 0, TAU, 40, Color(color, alpha * 0.2), 3, false)
	canvas.draw_arc(at, radius, 0, TAU, 40, Color(color, alpha * 0.6), 1, false)

func _draw_rings(canvas: Node2D) -> void :
	rings_last = 0
	for pulse in game.variety._pulses:
		if pulse.left <= 0 or not _bounds.has_point(_canvas * pulse.at): continue
		_ring_glow(canvas, pulse.at, pulse.radius, CYAN if pulse.wind else GOLD, pulse.left / 0.32)
		rings_last += 1
		if rings_last == MAX_RINGS: return
	for ring in game.combat_feedback.rings:
		if not _bounds.has_point(_canvas * ring.p): continue
		var t: float = 1 - ring.left / ring.life
		_ring_glow(canvas, ring.p, lerpf(3, ring.radius, 1 - pow(1 - t, 3)), ring.color, (1 - t) * 0.5)
		rings_last += 1
		if rings_last == MAX_RINGS: return
