extends Node2D

const FX_ATLAS := preload("res://script/combat_fx_atlas.gd")
const GALE := preload("res://rogge_art/combat-fx/gale.png")

const MAX_LEVEL := 5
const GUST_SECONDS := 0.52
const SCAN_STEP := 0.05
const HALF_ANGLE := 0.64
const MAX_WAKES := 24
const MAX_SPARKS := 3
const SPARK_SECONDS := 0.18
const COOLDOWN_SCALE := 0.7
const ICON := preload("res://assest/sprites/banana_fan.svg")
var status_feedback: Node2D
var level := 0
var casts := 0
var hits := 0
var status_echoes := 0
var _cooldown := 0.0
var _wave_left := 0.0
var _scan_left := 0.0
var _redraw_left := 0.0
var _origin := Vector2.ZERO
var _direction := Vector2.RIGHT
var _hit_ids: Dictionary = {}
var _targets: Array[Node2D] = []
var _wakes: Array[Dictionary] = []
var _wake_slot := 0
var _fire_targets: Array[Node2D] = []
var _fire_origin := Vector2.ZERO
var _fire_power := 0.0
var _sparks: Array[Dictionary] = []
var _sparks_sent := 0
var _generation := 0
var _visuals_visible := false
var _stats := stats_for(1)
var _audio: AudioStreamPlayer
@onready var game: Node = get_parent()

static func stats_for(rank: int) -> Dictionary:
	var step := clampi(rank, 1, MAX_LEVEL) - 1
	return {"damage": 12.0 + 4.0 * step, "range": 130.0 + 25.0 * step,
		"interval": 3.0 * pow(COOLDOWN_SCALE, step), "push_speed": 300.0 + 25.0 * step}

func _ready() -> void:
	z_index = 7
	status_feedback = preload("res://script/status_echo_feedback.gd").new()
	status_feedback.name = "StatusEchoFeedback"
	add_child(status_feedback)
	for _i in MAX_WAKES:
		_wakes.append({"actor": null, "left": 0.0, "phase": float(_i) * 2.39996})
	for _i in MAX_SPARKS:
		_sparks.append({"start": Vector2.ZERO, "end": Vector2.ZERO, "left": 0.0})
	_audio = AudioStreamPlayer.new()
	AudioManager.configure_sfx(_audio)
	_audio.stream = preload("res://assest/sounds/banana_fan.wav")
	_audio.volume_db = -18.0
	add_child(_audio)
	reset()

func upgrade() -> void:
	level = mini(level + 1, MAX_LEVEL)
	_stats = stats_for(level)
	_cooldown = minf(_cooldown, float(_stats.interval)) if level > 1 else 0.25
	set_physics_process(true)

func reset() -> void:
	clear_combat_effects()
	level = 0
	casts = 0
	hits = 0
	status_echoes = 0
	_cooldown = 0.0
	set_physics_process(false)

func clear_combat_effects() -> void:
	_generation += 1
	if status_feedback != null: status_feedback.reset()
	for ref in _hit_ids.values():
		var actor: Object = ref.get_ref()
		if is_instance_valid(actor) and actor.has_method("clear_airflow"):
			actor.clear_airflow()
	_hit_ids.clear()
	_targets.clear()
	_reset_sparks()
	_wave_left = 0.0
	_visuals_visible = false
	_scan_left = 0.0
	for wake in _wakes:
		wake.left = 0.0
		wake.actor = null
	if _audio != null: _audio.stop()
	queue_redraw()

func aim_direction() -> Vector2:
	var player: Node = game.player
	var heading: Vector2 = player.dash_direction if player.dashing else player.last_move_direction
	return heading.normalized() if not heading.is_zero_approx() else Vector2.RIGHT

func _contains(at: Vector2, reach: float) -> bool:
	var offset := at - _origin
	var distance_squared := offset.length_squared()
	if distance_squared > reach * reach: return false
	return distance_squared < 0.001 or offset.dot(_direction) >= sqrt(distance_squared) * cos(HALF_ANGLE)

func cast() -> bool:
	if level <= 0 or not game.variety._battle_active() or _wave_left > 0.0: return false
	_direction = aim_direction()
	_origin = game.player.global_position + _direction * 8.0
	_targets.clear()
	CombatTargets.fill_in_radius(_origin, _stats.range * _stats.range, game, _targets)
	var found := false
	for actor in _targets:
		if not actor.has_method("apply_hit"): continue
		if _contains(actor.global_position, _stats.range) and (not actor.has_method("vulnerable") or actor.vulnerable()):
			found = true
			break
	if not found: return false
	_hit_ids.clear()
	_reset_sparks()
	_wave_left = GUST_SECONDS
	_visuals_visible = true
	_cooldown = float(_stats.interval)
	_scan_left = 0.0
	casts += 1
	_audio.play()
	queue_redraw()
	return true

func _physics_process(delta: float) -> void:
	if level <= 0 or get_tree().paused: return
	if not game.variety._battle_active():
		if _wave_left > 0.0 or not _hit_ids.is_empty(): clear_combat_effects()
		return
	_cooldown -= delta
	if _cooldown <= 0.0 and _wave_left <= 0.0:
		_cooldown = float(_stats.interval) if cast() else 0.2
	for i in _sparks_sent:
		var spark := _sparks[i]
		spark.left = maxf(0.0, spark.left - delta)
	if _wave_left > 0.0:
		_wave_left = maxf(0.0, _wave_left - delta)
		_scan_left -= delta
		if _scan_left <= 0.0 or _wave_left <= 0.0:
			_scan_left = SCAN_STEP
			_scan_gust()
	var has_wakes: bool = _sparks_sent > 0 and _sparks[_sparks_sent - 1].left > 0.0
	for wake in _wakes:
		if wake.left > 0.0:
			wake.left = maxf(0.0, wake.left - delta)
			has_wakes = true
	_redraw_left -= delta
	if _redraw_left <= 0.0 and (_wave_left > 0.0 or has_wakes):
		_redraw_left = 1.0 / 30.0
		queue_redraw()
	elif _wave_left <= 0.0 and not has_wakes and _visuals_visible:
		_visuals_visible = false
		queue_redraw()

func accepts_target(actor: Node) -> bool:
	return CombatTargets.accepts(actor, game)

func _scan_gust() -> void:
	var generation := _generation
	var progress := clampf(1.0 - _wave_left / GUST_SECONDS, 0.0, 1.0)
	var reach := lerpf(18.0, float(_stats.range), 1.0 - pow(1.0 - progress, 2.0))
	var mirror := game.has_meta(&"mirror_target")
	_targets.clear()
	CombatTargets.fill_in_radius(_origin, reach * reach, game, _targets)
	for actor in _targets:
		if not actor.has_method("apply_hit"): continue
		var id := actor.get_instance_id()
		if _hit_ids.has(id) or not _contains(actor.global_position, reach): continue
		if actor.has_method("vulnerable") and not actor.vulnerable(): continue
		var ref: WeakRef = weakref(actor)
		_hit_ids[id] = ref
		# The mirror rejects the direct packet during the player's hurt lock.
		# Keep its hit ID so the same wave cannot apply fire after grace ends.
		if mirror and actor.victim.hurt_lock > 0.0: continue
		# Snapshot before the direct hit can add a new on-hit status.
		var extra_damage := 0.0
		var echo_kind := 0
		if actor.has_method("get_status_echo_damage"):
			var poison_tick: float = game.poison_trail.extra_tick_damage_for(actor)
			extra_damage = actor.get_status_echo_damage(poison_tick)
			echo_kind = actor.get_status_echo_kind(poison_tick)
		var burning := (echo_kind & 1) != 0 and actor.has_method("apply_burn")
		if burning and _sparks_sent < MAX_SPARKS:
			# The first burning front carries raw potency downwind. Resolve
			# contacts before sending sparks, independent of registry order.
			var offset := actor.global_position - _fire_origin
			var distance := offset.dot(_direction)
			if _fire_power <= 0.0 or distance < 0.0 or (is_zero_approx(distance) and actor.burn_dps > _fire_power):
				_fire_origin = actor.global_position
				_fire_power = actor.burn_dps
		# The player has hit protection, so the mirror target combines this
		# snapshot with the opening hit. Enemies still receive two separate hits.
		actor.apply_hit({"damage": _stats.damage, "direction": _direction, "effect": "banana_fan",
			"status_echo_damage": extra_damage, "source": self})
		if generation != _generation: return
		hits += 1
		if not accepts_target(actor): continue
		if extra_damage > 0.0:
			# A final status-only hit cannot reapply statuses or reroll modifiers.
			actor.apply_hit({"damage": extra_damage, "direction": _direction, "effect": "fan_status_bonus", "visual_effect": "poison_trail" if (echo_kind & 2) != 0 else "burn",
				"from_status": true, "damage_is_final": true, "ignore_side_bonus": true, "source": self})
			status_echoes += 1
			if generation != _generation: return
			if not accepts_target(actor): continue
			status_feedback.flash(ref, echo_kind)
		if burning:
			actor.apply_burn({"burn_stacks": 1, "burn_dps": actor.burn_dps})
		elif _sparks_sent < MAX_SPARKS and actor.has_method("apply_burn"):
			_fire_targets.append(actor)
		if actor.has_method("counter_control"): actor.counter_control()
		elif actor.has_method("apply_airflow"):
			actor.apply_airflow(_direction * float(_stats.push_speed), 0.36)
			var wake: Dictionary = _wakes[_wake_slot]
			wake.actor = ref
			wake.left = 0.46
			_wake_slot = (_wake_slot + 1) % MAX_WAKES
	if _fire_power > 0.0: _send_sparks()
	_fire_targets.clear()

func _reset_sparks() -> void:
	_fire_targets.clear()
	_fire_power = 0.0
	_sparks_sent = 0
	for spark in _sparks: spark.left = 0.0

func _send_sparks() -> void:
	# At most three passes over *new* contacts for the entire wave budget.
	# Every recipient already has a hit ID, so it cannot relay the same gust.
	while _sparks_sent < MAX_SPARKS and not _fire_targets.is_empty():
		var best := -1
		var score := INF
		for i in _fire_targets.size():
			var actor := _fire_targets[i]
			if not accepts_target(actor): continue
			var offset := actor.global_position - _fire_origin
			var forward := offset.dot(_direction)
			var lateral := absf(offset.cross(_direction))
			if forward <= 0.0 or lateral > 12.0 + forward * tan(HALF_ANGLE): continue
			var cost := forward + 2.0 * lateral
			if cost < score:
				score = cost
				best = i
		if best < 0: break
		var target := _fire_targets[best]
		_fire_targets.remove_at(best)
		target.apply_burn({"burn_stacks": 2, "burn_dps": _fire_power, "from_spread": true})
		var spark := _sparks[_sparks_sent]
		spark.start = _fire_origin
		spark.end = target.global_position
		spark.left = SPARK_SECONDS
		_sparks_sent += 1

func _draw() -> void:
	if level <= 0: return
	if _wave_left > 0.0:
		var progress := 1.0 - _wave_left / GUST_SECONDS
		var reach := lerpf(18.0, float(_stats.range), 1.0 - pow(1.0 - progress, 2.0))
		var fade := minf(1.0, _wave_left / 0.18)
		draw_set_transform(to_local(_origin), _direction.angle())
		var unit := reach / 108.0
		var bounds := Rect2(-unit, -55.0 * unit, 112.0 * unit, 112.0 * unit)
		draw_texture_rect_region(GALE, bounds, FX_ATLAS.frame(GALE, progress), Color(1, 1, 1, fade))
		# Loose leaves tumble in two eddies behind the moving gust.
		for i in 8:
			var spin := i*2.4 + progress*8.0
			var side := -1.0 if i%2 == 0 else 1.0
			var along := 0.44 + 0.066*i + 0.045*cos(spin)
			var leaf := Vector2(along, side*along*(0.30 + 0.14*sin(spin))) * reach
			var tip := Vector2.from_angle(spin*side)*4.5
			var edge := tip.orthogonal()*0.42
			var tint := Color(GamePalette.PLAYER_CYAN if i%3 else GamePalette.WEATHER_SUN, fade*progress)
			draw_colored_polygon(PackedVector2Array([leaf-tip,leaf+edge,leaf+tip,leaf-edge]), tint)
			draw_line(leaf-tip,leaf+tip,Color(GamePalette.HIT_FLASH_WHITE,tint.a),1)
		draw_set_transform(to_local(_origin), _direction.angle() + PI * 0.25 + sin(progress * PI) * 0.3)
		draw_texture_rect(ICON, Rect2(-14.0, -14.0, 28.0, 28.0), false, Color(1, 1, 1, fade))
		draw_set_transform(Vector2.ZERO)
	for i in _sparks_sent:
		var spark := _sparks[i]
		if spark.left <= 0.0: continue
		var age := 1.0 - float(spark.left) / SPARK_SECONDS
		for tail in range(2, -1, -1):
			var t := maxf(0.0, age - tail * 0.12)
			var at: Vector2 = spark.start.lerp(spark.end, t) + Vector2.UP * sin(t * PI) * (6 + i * 2)
			var size := Vector2.ONE * (4 - tail)
			var color := GamePalette.ENEMY_ORANGE.lerp(GamePalette.WEATHER_SUN, 1.0 - tail * 0.5)
			draw_rect(Rect2((to_local(at) - size * 0.5).round(), size), color)
	for wake in _wakes:
		if wake.left <= 0.0 or wake.actor == null: continue
		var actor: Object = wake.actor.get_ref()
		if not is_instance_valid(actor) or actor.is_queued_for_deletion(): continue
		var at := to_local(actor.global_position)
		var alpha: float = wake.left / 0.46 * 0.65
		for i in 2:
			var spin: float = wake.phase + (0.46 - wake.left) * 12.0 + i * PI
			draw_arc(at - _direction * 5.0 + Vector2(0, float(i) * 5.0 - 3.0), 8.0 + i * 3.0, spin, spin + PI * 0.85, 9, Color(GamePalette.PLAYER_CYAN, alpha), 1.1)
