extends Node2D
# One bounded draw layer and one candidate query per physics tick for all three weapons.
const IDS := ["silver_knife", "cross_blade", "holy_water"]
const MAX_LEVEL := 5
const MAX_SHOTS := 32
const MAX_POOLS := 8
const TICK := 0.5
const LIGHTING := preload("res://script/combat_lighting.gd")
const ARC := preload("res://script/arc_motion.gd")
const KNIFE := preload("res://assest/sprites/silver_knife.svg")
const CROSS := preload("res://assest/sprites/cross_blade.svg")
const CYAN := GamePalette.PLAYER_CYAN
const SHINE := GamePalette.HIT_FLASH_WHITE
const SPLASH_TIME := 0.28
const KNIFE_SPEED := 430.0
const CROSS_SPIN := 14.0
var _drop := PackedVector2Array([Vector2(0,-3), Vector2(2,-1), Vector2(0,5), Vector2(-2,-1)])
var _wake := PackedVector2Array([Vector2(-1,0), Vector2(0,-1), Vector2(0,1)])
var _wake_tints := PackedColorArray([Color(CYAN,0), Color(CYAN,0.7), Color(SHINE,0.75)])
var forged_stats: Dictionary = {}
var levels := {"silver_knife":0, "cross_blade":0, "holy_water":0}
var cooldowns := {"silver_knife":0.0, "cross_blade":0.0, "holy_water":0.0}
var shots: Array[Dictionary] = []
var pools: Array[Dictionary] = []
var candidates: Array[Node2D] = []
var casts := 0
var hits := 0
const MAX_WATER_HITS := 24
var water_hits: Array[Dictionary] = []
var _water_hit_slot := 0
var _water_tick := 0.0
var _generation := 0
@onready var game: Node = get_parent()

static func stats_for(id: String, rank: int) -> Dictionary:
	var step := clampi(rank, 1, MAX_LEVEL) - 1
	match id:
		"silver_knife": return {"damage":16.0+6.0*step,"count":1+floori(float(step)/2.0),"range":300.0+30.0*step,"interval":1.15-0.1*step}
		"cross_blade": return {"damage":24.0+8.0*step,"count":1,"range":180.0+25.0*step,"interval":2.8-0.25*step}
		_: return {"dps":10.0+5.0*step,"radius":48.0+8.0*step,"duration":3.0,"interval":4.5-0.4*step}

func _ready() -> void:
	z_index = 9
	for i in MAX_SHOTS:
		shots.append({"active":false,"kind":"","at":Vector2.ZERO,"previous":Vector2.ZERO,"origin":Vector2.ZERO,"direction":Vector2.RIGHT,"age":0.0,"life":1.0,"range":0.0,"damage":0.0,"returning":false,"hit_ids":{},"previous_age":0.0})
	for i in MAX_POOLS:
		pools.append({"active":false,"at":Vector2.ZERO,"age":0.0,"radius":0.0,"dps":0.0,"duration":3.0,"flash":0.0})
	for i in MAX_WATER_HITS: water_hits.append({"at":Vector2.ZERO,"left":0.0})
	reset()

func upgrade(id: String) -> void:
	if not levels.has(id): return
	levels[id] = mini(int(levels[id])+1,MAX_LEVEL)
	cooldowns[id] = minf(float(cooldowns[id]),0.3)
	set_physics_process(true)

func clear_combat_effects() -> void:
	_generation += 1
	for shot in shots:
		shot.active = false
		shot.hit_ids.clear()
	for pool in pools: pool.active = false
	for hit in water_hits: hit.left = 0.0
	candidates.clear()
	_water_tick = 0.0
	for id in IDS: cooldowns[id] = 0.3
	set_process(false)
	queue_redraw()

func set_forged_stats(id: String, rank: int, stats: Dictionary) -> void:
	if not levels.has(id): return
	if levels[id] == 0: cooldowns[id] = 0.3
	levels[id] = rank
	if rank > 0: forged_stats[id] = stats
	else:
		forged_stats.erase(id)
		for shot in shots:
			if shot.kind == id:
				shot.active = false
				shot.hit_ids.clear()
		if id == "holy_water":
			for pool in pools: pool.active = false
	if levels.values().all(func(value): return value == 0):
		clear_combat_effects()
		set_physics_process(false)
	else: set_physics_process(true)

func reset() -> void:
	forged_stats.clear()
	clear_combat_effects()
	for id in IDS: levels[id] = 0
	casts = 0
	hits = 0
	set_physics_process(false)

func _active() -> bool:
	return game.variety._battle_active()

func cast(id: String) -> bool:
	if not levels.has(id) or levels[id] <= 0 or not _active(): return false
	var stats: Dictionary = forged_stats[id] if forged_stats.has(id) else stats_for(id,levels[id])
	var origin: Vector2 = game.player.global_position
	var target: Node2D = CombatTargets.nearest_for(game, origin, 380.0*380.0)
	if target == null or not game.is_ancestor_of(target): return false
	if id == "holy_water":
		for pool in pools:
			if pool.active: continue
			pool.active = true
			pool.at = origin + (target.global_position-origin).limit_length(260.0)
			pool.age = 0.0
			pool.flash = 0.0
			pool.radius = stats.radius
			pool.dps = stats.dps
			pool.duration = stats.duration
			_finish_cast(id,stats.interval)
			return true
		return false
	var direction: Vector2 = origin.direction_to(target.global_position)
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	var count: int = int(stats.count)
	var spawned := 0
	for shot in shots:
		if shot.active: continue
		var spread := (float(spawned)-float(count-1)*0.5)*0.14
		shot.active = true
		shot.kind = id
		shot.origin = origin
		shot.at = origin
		shot.previous = origin
		shot.direction = direction.rotated(spread)
		shot.age = 0.0
		shot.previous_age = 0.0
		shot.life = float(stats.range)/KNIFE_SPEED if id == "silver_knife" else 1.4
		shot.range = stats.range
		shot.damage = stats.damage
		shot.returning = false
		shot.hit_ids.clear()
		spawned += 1
		if spawned >= count: break
	if spawned == 0: return false
	_finish_cast(id,stats.interval)
	return true

func _finish_cast(id: String, interval: float) -> void:
	cooldowns[id] = interval
	casts += 1
	set_process(true)
	AudioManager.attacks.cast(id)

func _live(actor: Node2D) -> bool:
	return is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.has_method("apply_hit") and (not actor.has_method("vulnerable") or actor.vulnerable()) and (not "health" in actor or actor.health > 0) and (not "boss_current_health" in actor or actor.boss_current_health > 0)

func _physics_process(delta: float) -> void:
	if not _active():
		clear_combat_effects()
		return
	for id in IDS:
		if levels[id] <= 0: continue
		cooldowns[id] -= delta
		if cooldowns[id] <= 0 and not cast(id): cooldowns[id] = 0.2
	var bounds := Rect2(game.player.global_position,Vector2.ZERO)
	var active := false
	for shot in shots:
		if shot.active:
			bounds = bounds.expand(shot.origin).expand(shot.at)
			active = true
	for pool in pools:
		if pool.active:
			bounds = bounds.expand(pool.at)
			active = true
	if not active:
		set_process(water_hits.any(func(hit): return hit.left > 0.0))
		queue_redraw()
		return
	candidates.clear()
	CombatTargets.fill_in_bounds(bounds.grow(450.0),game,candidates)
	var generation := _generation
	for shot in shots:
		if not shot.active: continue
		shot.previous = shot.at
		shot.previous_age = shot.age
		shot.age = minf(shot.age+delta,shot.life)
		shot.at = _position_at(shot,shot.age)
		# Split a low-FPS step at the turn so outbound/return can each hit once.
		if shot.kind == "cross_blade" and not shot.returning and shot.age >= shot.life*0.5:
			var tip := _position_at(shot,shot.life*0.5)
			_sweep(shot,shot.previous,tip)
			if generation != _generation: return
			shot.hit_ids.clear()
			shot.returning = true
			_sweep(shot,tip,shot.at)
		else: _sweep(shot,shot.previous,shot.at)
		if generation != _generation: return
		if shot.age >= shot.life: shot.active = false
	_water_tick += delta
	if _water_tick >= TICK:
		# No catch-up burst after a hitch, and overlapping pools use only the strongest DPS.
		_water_tick = fmod(_water_tick,TICK)
		for actor in candidates:
			if not _live(actor): continue
			var dps := 0.0
			for pool in pools:
				if pool.active and pool.age < pool.duration and actor.global_position.distance_squared_to(pool.at) <= pool.radius*pool.radius:
					dps = maxf(dps,pool.dps)
					pool.flash = 0.22
			if dps > 0:
				water_hits[_water_hit_slot].at = actor.global_position
				water_hits[_water_hit_slot].left = SPLASH_TIME
				_water_hit_slot = (_water_hit_slot+1)%MAX_WATER_HITS
				actor.apply_hit({"damage":dps*TICK,"direction":Vector2.ZERO,"source":self,"from_status":true,"visual_effect":&"holy_water"})
				hits += 1
				if generation != _generation: return
	for pool in pools:
		if not pool.active: continue
		pool.age += delta
		if pool.age >= pool.duration: pool.active = false

func _position_at(shot: Dictionary, age: float) -> Vector2:
	var t: float = clampf(age/shot.life,0.0,1.0)
	var distance: float = shot.range * (t if shot.kind == "silver_knife" else sin(PI*t))
	return shot.origin+shot.direction*distance

func _sweep(shot: Dictionary, from: Vector2, to: Vector2) -> void:
	var generation := _generation
	for actor in candidates:
		if not _live(actor): continue
		var id := actor.get_instance_id()
		if shot.hit_ids.has(id): continue
		var nearest := Geometry2D.get_closest_point_to_segment(actor.global_position,from,to)
		if nearest.distance_squared_to(actor.global_position) > 26.0*26.0: continue
		shot.hit_ids[id] = true
		actor.apply_hit({"attack":shot.kind, "impact_sound":&"steel","damage":shot.damage,"direction":shot.direction * (-1 if shot.returning else 1),"source":self})
		hits += 1
		if generation != _generation: return

func _process(delta: float) -> void:
	for pool in pools: pool.flash = maxf(0.0,float(pool.flash)-delta)
	for hit in water_hits: hit.left = maxf(0.0,float(hit.left)-delta)
	queue_redraw()

func _draw() -> void:
	for pool in pools:
		if pool.active: _draw_pool(pool)
	for hit in water_hits:
		if hit.left > 0: _draw_splash(to_local(hit.at), 1.0 - hit.left / SPLASH_TIME)
	var fraction := Engine.get_physics_interpolation_fraction()
	for shot in shots:
		if not shot.active: continue
		# The blade and its short trail sample the same flight as the sweep.
		var age := ARC.render_age(shot.previous_age, shot.age, fraction)
		var pos := to_local(_position_at(shot, age))
		if shot.kind == "silver_knife":
			_draw_knife(pos, shot.direction.angle(), age)
		else:
			_draw_cross(shot, pos, age)
	draw_set_transform(Vector2.ZERO)

func _draw_knife(at: Vector2, angle: float, age: float) -> void:
	var length := minf(age * KNIFE_SPEED, 38.0)
	if length > 0.0:
		draw_set_transform(at, angle, Vector2(length, 4.0))
		draw_polygon(_wake, _wake_tints)
		draw_set_transform(at + Vector2.from_angle(angle).orthogonal() * 3.0, angle, Vector2(length * 0.72, 1.0))
		draw_polygon(_wake, _wake_tints)
	# The source icon points to the upper right.
	draw_set_transform(at, angle + 0.91)
	draw_texture(KNIFE, Vector2(-16,-16))
	var gleam := fposmod(age * 4.0, 1.0)
	draw_set_transform(at, angle)
	var glint := Vector2(lerpf(-5.0, 13.0, gleam), -1.5)
	draw_texture_rect(LIGHTING.glow_texture(), Rect2(glint - Vector2(6,9), Vector2(12,18)), false, Color(SHINE, sin(gleam * PI)))

func _draw_cross(shot: Dictionary, at: Vector2, age: float) -> void:
	# Sample the real outbound/return curve so echoes gather at the turn,
	# then switch sides without a velocity sign change or a separate timer.
	for i in range(2, 0, -1):
		var behind := age - i * 0.035
		if behind <= 0: continue
		draw_set_transform(to_local(_position_at(shot, behind)), behind * CROSS_SPIN)
		draw_texture(CROSS, Vector2(-16,-16), Color(CYAN, 0.34 / i))
	var turn := 1.0 - smoothstep(0.0, 0.18, absf(age - shot.life * 0.5))
	draw_set_transform(at, age * CROSS_SPIN)
	draw_texture_rect(LIGHTING.glow_texture(), Rect2(-28,-28,56,56), false, Color(CYAN, 0.55 + turn * 0.4))
	for i in 4:
		var tip := i * PI * 0.5
		draw_arc(Vector2.ZERO, 14.0, tip - 1.1, tip, 8, Color(CYAN, 0.55), 3.5)
		draw_arc(Vector2.ZERO, 14.0, tip - 0.55, tip, 5, Color(SHINE, 0.76), 1.4)
	draw_texture(CROSS, Vector2(-16,-16))
	draw_circle(Vector2.ZERO, 2.0 + turn * 2.0, SHINE)

func _draw_pool(pool: Dictionary) -> void:
	var at := to_local(pool.at)
	var radius: float = pool.radius
	var age: float = pool.age
	var fade := minf(age * 5.0, 1.0) * minf((pool.duration - age) * 3.0, 1.0)
	var flash: float = pool.flash / 0.22
	draw_set_transform(at)
	draw_circle(Vector2.ZERO, radius, Color(CYAN, 0.15 * fade))
	draw_texture_rect(LIGHTING.glow_texture(), Rect2(-radius,-radius,radius*2,radius*2), false, Color(CYAN, (0.16 + 0.18 * flash) * fade))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(CYAN, 0.62 * fade), 1.5)
	# Foam traces the actual damage boundary. A hit sends a fresh ripple outward.
	for i in 3:
		var angle := age * 1.3 + TAU * i / 3.0
		draw_arc(Vector2.ZERO, radius - 2.0, angle, angle + 0.76, 10, Color(SHINE, 0.74 * fade), 1.6)
		var wave := fposmod(age * 0.7 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, radius * wave, -angle, 4.6 - angle, 24, Color(CYAN, (1.0 - wave) * 0.58 * fade), 1.5)
	if flash > 0.0:
		draw_arc(Vector2.ZERO, radius * (1.0 - 0.63 * flash), 0, TAU, 32, Color(SHINE, flash * fade), 2.5)
	for i in 6:
		var t := fposmod(age * 1.5 + i * 0.38, 1.0)
		var axis := Vector2.from_angle(i * TAU / 6.0 + age * 0.55)
		var start := at + axis * radius * (0.76 + t * 0.16)
		_draw_drop(start + Vector2.UP * t * 12.0, axis.x * 0.3, 0.8 + flash * 0.4, sin(t * PI) * fade)

func _draw_splash(at: Vector2, t: float) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0,0.4))
	draw_arc(Vector2.ZERO, 6.0 + 21.0 * t, 0, TAU, 20, Color(CYAN, 1.0 - t), 2.5)
	# Stagger the spray without consuming combat RNG. Each drop follows its
	# own velocity from lift-off through the apex and back to the pool.
	var phase := at.x * 0.35 + at.y * 0.12
	for i in 5:
		var drift := sin(phase + i * 2.4)
		var u := (t - 0.06 * (1.0 + drift)) * 1.13
		if u <= 0.0 or u >= 1.0: continue
		var side := float(i - 2)
		var span := side * 12.0 + drift * 3.5
		var lift := 28.0 - absf(side) * 5.0 + drift * 4.5
		var offset := Vector2(side * 2.2 + span * u, -4.0 * lift * u * (1.0 - u))
		var velocity := Vector2(span, 4.0 * lift * (2.0 * u - 1.0))
		_draw_drop(at + offset, velocity.angle() + PI * 0.5, 1.4 + drift * 0.24 - u * 0.65, minf(1.0, (1.0 - u) * 3.0))

func _draw_drop(at: Vector2, angle: float, scale_factor: float, alpha: float) -> void:
	draw_set_transform(at, angle, Vector2.ONE * scale_factor)
	draw_colored_polygon(_drop, Color(CYAN, alpha))
	draw_rect(Rect2(-0.9,-2.2,1.8,2.2), Color(SHINE, alpha))
