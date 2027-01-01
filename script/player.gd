extends CharacterBody2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var cpu_particles_2d: CPUParticles2D = $CPUParticles2D

@onready var can_dasing_timer: Timer = $Can_Dasing_Timer
@onready var dashing_timer: Timer = $Dashing_Timer
@onready var shadow_timer: Timer = $ShadowTimer
@onready var health_bar: ProgressBar = $HealthBar
@onready var player_ring: Sprite2D = $player_ring
@onready var pick_shape: CollisionShape2D = $PickShape
@onready var hurt_area: Area2D = $Area2D

signal player_died()
var reversal: Node
signal health_damaged(amount: float)
signal dash_started(at: Vector2)
signal dash_completed(at: Vector2)

var ring_tween: Tween

var max_speed: float = 100.0
var acceleration: float = 1000.0
var friction: float = 600.0
var environment: Node
var player_health = 500.0
var max_player_health = 500.0
const HEALTH_PER_LEVEL: = 25.0
const HURT_INVULNERABILITY: = 0.45
var growth_level: = 0
var beast_damage_scale: = 1.0
var healing_multiplier: = 1.0
var growth_move_multiplier := 1.0
var growth_heal_multiplier := 1.0

var SPEED = 100.0
const SPEED_CARD_BONUS := 20.0
const PICKUP_CARD_SCALE := 1.2
const DASH_SPEED = 780.0
const DASH_DURATION: = 0.14
const DASH_GRACE_SECONDS: = 0.5
const DASH_COOLDOWN: = 3.0
const DASH_SHADOW_INTERVAL: = 0.035
var atlas: Node2D
var atlas_air := 0.0
var _atlas_queued := false
const ATLAS_JUMP := 0.72

func _atlas_held() -> bool:
	return is_instance_valid(mirror_status) and is_instance_valid(mirror_status.summon_grabber)

func exit_atlas() -> void:
	atlas = null
	if is_instance_valid(health_bar): health_bar.position = _health_position(terrain_impulse.height())
	_atlas_queued = false
	if atlas_air > 0.0:
		_cancel_dash()
		velocity = Vector2.ZERO

var ghost_dash: Node
var _ghost_dash_left := 0.0
var _ghost_dash_speed := 0.0
var dashing: bool = false
var can_dash: bool = true
var dash_grace_left: = 0.0
var dash_direction: Vector2 = Vector2.RIGHT
var last_move_direction: Vector2 = Vector2.RIGHT
# One neutral pose between the two foot contacts. Distance, not a fixed FPS,
# advances this cycle; high-speed builds cap the cadence rather than flickering.
const WALK_FRAME_COUNT := 4
const WALK_CYCLE_DISTANCE := 50.0
const MAX_WALK_FPS := 18.0
const WALK_STOP_SPEED := 2.0
var locomotion_velocity := Vector2.ZERO
var locomotion_speed := 0.0
var _walk_phase := 0.0
var _walking := false
var _facing_left := false
var _action_left := 0.0
var _action := ""

func set_hero(index: int) -> void:
	animated_sprite_2d.sprite_frames = preload("res://script/hero_roster.gd").FRAMES[index]
	animated_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stop_locomotion()

func _clip(action: String) -> StringName:
	return StringName(action + ("_left" if _facing_left else "_right"))

func _play_action(action: String, duration: float) -> void:
	_action = action
	_action_left = duration
	animated_sprite_2d.play(_clip(action))

func cast_pose() -> void:
	if player_health > 0 and not dashing: _play_action("cast", 0.40)

func draw_slash_pose(windup: float) -> void:
	# Use the hero's existing cast frames. Never replace a dash, hurt pose or stun.
	if player_health <= 0 or _action_left > 0 or dashing or movement_locked: return
	if electric_stun_left > 0 or terrain_impulse.is_active(): return
	_action = "cast"
	_action_left = windup * 4.0
	var clip := _clip(_action)
	var fps := animated_sprite_2d.sprite_frames.get_animation_speed(clip)
	animated_sprite_2d.play(clip, 1.0 / (windup * fps))


var pickup_range: float


var melee_multiplier := 1.0
var mirror_status: Node
var hurt_lock: float = 0.0
var arsenal_shield_active := false
var terrain_impulse := preload("res://script/terrain_impulse.gd").new()
var electric_stun_left := 0.0
var whip_root_left := 0.0
var movement_locked := false
var _movement_lock_position := Vector2.ZERO

var damage_reduction: float = 0.0
var cooldown_scale: float = 1.0

const REGEN_BASE_AMOUNT: = 1.0
const REGEN_AMOUNT_STEP: = 1.0
const REGEN_AMOUNT_CAP: = 4.0
const REGEN_BASE_INTERVAL: = 3.0
const REGEN_INTERVAL_STEP: = 0.35
const REGEN_INTERVAL_MIN: = 1.2
const LIFESTEAL_PERCENT_BASE: = 0.02
const LIFESTEAL_PERCENT_STEP: = 0.01
const LIFESTEAL_FLAT: = 1.0
const LIFESTEAL_CAP_BASE: = 1.0
const LIFESTEAL_CAP_STEP: = 1.0
const LIFESTEAL_CAP_MAX: = 4.0
const LIFESTEAL_MIN_HIT: = 8.0
var forged_passives: Dictionary = {}
var regen_level: int = 0
var lifesteal_level: int = 0
var monster_necklace_level: int = 0
const CRITICAL_GLASSES := preload("res://script/critical_glasses.gd")
var critical_glasses_level := 0
var _critical_rng := RandomNumberGenerator.new()
var _regen_acc: float = 0.0

const SHIELD_GAIN_BASE: = 2.0
const SHIELD_GAIN_STEP: = 1.0
const SHIELD_IDLE_BASE: = 1.25
const SHIELD_IDLE_STEP: = 0.2
const SHIELD_DECAY_BASE: = 4.0
const SHIELD_DECAY_STEP: = 0.6
const SHIELD_DECAY_MIN: = 1.5
const SHIELD_RETENTION_PER_SECOND := 0.95
var orange_weapons := {}
var awakened := {}
var awakened_crits := 0
var shield_level: int = 0
var shield: float = 0.0
var _shield_grace_left := 0.0
var shield_gem: Node2D
const HEAL_TEXT: = preload("res://scenes/damage_text.tscn")
const SHIELD_GEM_SCRIPT: = preload("res://script/shield_gem.gd")
const FEEDBACK_BUDGET: = preload("res://script/feedback_budget.gd")
var _last_heal_spark_msec: = -10000
const JUICE: = preload("res://script/combat_feedback.gd")
const FATE_DAMAGE := preload("res://script/fate_damage.gd")
var _visual_base_scale: = Vector2.ONE
var _visual_base_position := Vector2.ZERO
var _swing_kick := Vector2.ZERO
var _health_base_position := Vector2.ZERO
var _hurt_tween: Tween
var _hurt_punch: = 0.0

func _ready() -> void :
	GamePalette.paint_actor(animated_sprite_2d, &"player")
	# Retain the old emitter node/API for saved scenes, but never emit walking quads.
	cpu_particles_2d.emitting = false
	cpu_particles_2d.hide()
	_stop_locomotion()
	_critical_rng.randomize()
	_visual_base_scale = animated_sprite_2d.scale
	_visual_base_position = animated_sprite_2d.position
	_health_base_position = health_bar.position
	health_bar.mark_player()
	health_bar.init_health(player_health)
	max_player_health = player_health
	play_ring_tween()
	dashing_timer.wait_time = DASH_DURATION
	can_dasing_timer.wait_time = DASH_COOLDOWN
	shadow_timer.wait_time = DASH_SHADOW_INTERVAL
	var circle_shape: = pick_shape.shape as CircleShape2D
	if circle_shape != null:
		# Card upgrades must not mutate the PackedScene's shared pickup shape between runs.
		circle_shape = circle_shape.duplicate() as CircleShape2D
		pick_shape.shape = circle_shape
		pickup_range = circle_shape.radius
	_ensure_shield_gem()

func apply_level_growth(new_level: int) -> float:


	var levels: = maxi(0, new_level - growth_level)
	if levels == 0 or player_health <= 0.0:
		return 0.0
	growth_level = new_level
	var gained: = HEALTH_PER_LEVEL * levels
	max_player_health += gained
	player_health = minf(max_player_health, player_health + gained)
	health_bar.visible = true
	health_bar.set_max_health(max_player_health, player_health)
	_sync_shield_visuals()
	_spawn_heal_popup(gained)
	return gained

func full_heal() -> void :
	hurt_lock = 0.0
	_cancel_dash()
	var missing: float = max_player_health - float(player_health)
	if missing > 0.0:
		heal(missing)
	elif health_bar:
		health_bar.visible = true
		health_bar.set_health(player_health)

func heal(amount: float) -> float:
	if amount <= 0.0 or player_health <= 0.0:
		return 0.0
	var before: float = player_health
	player_health = minf(max_player_health, player_health + effective_heal_amount(amount))
	var gained: float = player_health - before
	if gained <= 0.0:
		return 0.0
	if health_bar:
		health_bar.visible = true
		health_bar.set_health(player_health)
	_spawn_heal_popup(gained)
	_spawn_heal_spark()
	return gained

func effective_heal_amount(base_amount: float) -> float:
	return base_amount * total_healing_multiplier()

func total_healing_multiplier() -> float:
	return healing_multiplier * growth_heal_multiplier

func effective_move_speed() -> float:
	return move_speed_for(float(SPEED),growth_move_multiplier)

static func move_speed_for(base: float, multiplier: float) -> float:
	return base * multiplier

func add_regen_level() -> void :
	regen_level += 1

func add_lifesteal_level() -> void :
	lifesteal_level += 1

func add_monster_necklace_level() -> void :
	monster_necklace_level += 1

func add_critical_glasses_level() -> void:
	critical_glasses_level = mini(critical_glasses_level + 1, CRITICAL_GLASSES.MAX_LEVEL)

func roll_critical_multiplier(hit: Dictionary) -> float:
	var mult: float
	if forged_passives.has("critical_glasses"):
		var stats: Dictionary = forged_passives.critical_glasses
		mult = CRITICAL_GLASSES.roll_chance(stats.chance, stats.crit, hit, _critical_rng)
	else:
		mult = CRITICAL_GLASSES.roll_multiplier(critical_glasses_level, hit, _critical_rng)
	if mult > 1 and awakened.has("critical_glasses"):
		awakened_crits = (awakened_crits + 1) % 5
		if awakened_crits == 0: mult *= 2.0
	return mult

func reset_critical_glasses() -> void:
	critical_glasses_level = 0
	forged_passives.erase("critical_glasses")

func monster_necklace_heal_for(level: int) -> float:
	if level == monster_necklace_level and forged_passives.has("monster_necklace"):
		return forged_passives.monster_necklace.heal
	return necklace_base_heal(level)

func necklace_base_heal(level: int) -> float:
	return 5.0 * float(maxi(level, 0))

func add_shield_level() -> void :
	shield_level += 1

func shield_gain_for(level: int) -> float:
	if level <= 0:
		return 0.0
	return SHIELD_GAIN_BASE + SHIELD_GAIN_STEP * float(level - 1)

func shield_idle_for(level: int) -> float:
	if level <= 0:
		return SHIELD_IDLE_BASE
	return SHIELD_IDLE_BASE + SHIELD_IDLE_STEP * float(level - 1)

func shield_decay_for(level: int) -> float:
	if level <= 0:
		return SHIELD_DECAY_BASE
	return maxf(SHIELD_DECAY_MIN, SHIELD_DECAY_BASE - SHIELD_DECAY_STEP * float(level - 1))

func notify_enemy_killed() -> void :
	var gain := float(forged_passives.shield_up.shield) if forged_passives.has("shield_up") else shield_gain_for(shield_level)
	gain_jade_shield(gain)

func gain_jade_shield(amount: float) -> void:
	if amount <= 0.0 or shield_level <= 0 or player_health <= 0.0:
		return
	# Only an empty shield gets the initial delay. A kill streak cannot freeze decay.
	if shield <= 0.0:
		_shield_grace_left = shield_idle_for(shield_level)
	shield += amount
	_sync_shield_visuals()

func clear_jade_shield() -> void:
	shield = 0.0
	_shield_grace_left = 0.0
	_sync_shield_visuals()

func _tick_shield(delta: float) -> void :
	if shield <= 0.0 or shield_level <= 0 or player_health <= 0.0:
		return
	var protected_time := minf(delta, _shield_grace_left)
	_shield_grace_left -= protected_time
	var decay_dt := delta - protected_time
	if decay_dt <= 0.0:
		return
	# Include overflow in the proportional loss. The rank-based floor drains small remnants.
	var proportional := shield * (1.0 - pow(SHIELD_RETENTION_PER_SECOND, decay_dt))
	var minimum := shield_decay_for(shield_level) * decay_dt
	shield = maxf(0.0, shield - maxf(proportional, minimum))
	_sync_shield_visuals()

func _ensure_shield_gem() -> void :
	if shield_gem != null and is_instance_valid(shield_gem):
		return
	shield_gem = Node2D.new()
	shield_gem.name = "ShieldGem"
	shield_gem.z_index = 3
	shield_gem.visible = false
	shield_gem.set_script(SHIELD_GEM_SCRIPT)
	add_child(shield_gem)

func _sync_shield_visuals() -> void :
	if health_bar and health_bar.has_method("set_shield"):
		health_bar.set_shield(shield, float(max_player_health))
	if shield_gem and is_instance_valid(shield_gem):
		shield_gem.visible = shield > 0.0 and player_health > 0.0

func regen_amount() -> float:
	return float(forged_passives.regen_up.heal) if forged_passives.has("regen_up") else regen_amount_for(regen_level)

func regen_amount_for(level: int) -> float:
	if level <= 0:
		return 0.0
	return minf(REGEN_AMOUNT_CAP, REGEN_BASE_AMOUNT + REGEN_AMOUNT_STEP * float(level - 1))

func regen_interval() -> float:
	return regen_interval_for(regen_level)

func regen_interval_for(level: int) -> float:
	if level <= 0:
		return REGEN_BASE_INTERVAL
	return maxf(REGEN_INTERVAL_MIN, REGEN_BASE_INTERVAL - REGEN_INTERVAL_STEP * float(level - 1))

func lifesteal_percent_for(level: int) -> float:
	return LIFESTEAL_PERCENT_BASE + LIFESTEAL_PERCENT_STEP * float(maxi(level, 1))

func lifesteal_cap_for(level: int) -> float:
	return minf(LIFESTEAL_CAP_MAX, LIFESTEAL_CAP_BASE + LIFESTEAL_CAP_STEP * float(maxi(level, 1)))

func _tick_regen(delta: float) -> void :
	if regen_level <= 0 or player_health <= 0.0 or player_health >= max_player_health:
		return
	_regen_acc += delta
	var interval: = regen_interval()
	var ticks: = 0
	while _regen_acc >= interval and ticks < 3 and player_health < max_player_health:
		_regen_acc -= interval
		heal(regen_amount() * (2 if awakened.has("regen_up") and player_health < max_player_health * 0.5 else 1))
		ticks += 1



func notify_damage_dealt(dealt: float) -> void :
	if lifesteal_level <= 0 or dealt < LIFESTEAL_MIN_HIT or player_health <= 0.0:
		return
	var bonus: float = (max_player_health-player_health)*0.02 if awakened.has("lifesteal_up") and player_health < max_player_health*0.5 else 0.0
	if forged_passives.has("lifesteal_up"):
		var stats: Dictionary = forged_passives.lifesteal_up
		heal(minf(stats.cap, stats.flat + dealt * stats.percent) + bonus)
		return
	var percent: = lifesteal_percent_for(lifesteal_level)
	var cap: = lifesteal_cap_for(lifesteal_level)
	var amount: = minf(cap, floorf(LIFESTEAL_FLAT + dealt * percent))
	if amount + bonus >= 1.0:
		heal(amount + bonus)

func _spawn_heal_popup(gained: float) -> void :
	if gained < 0.1 or not FEEDBACK_BUDGET.allow_popup(get_tree()):
		return
	var shown: = ("%.1f" % gained).trim_suffix(".0")
	var text_node: = HEAL_TEXT.instantiate()
	var container: = get_tree().get_first_node_in_group("effect_container")
	if container == null:
		container = get_tree().current_scene
	if container == null:
		text_node.queue_free()
		return
	text_node.process_mode = Node.PROCESS_MODE_ALWAYS
	container.add_child(text_node)
	text_node.global_position = global_position + Vector2(0, -30)
	if text_node.has_method("show_heal"):
		text_node.show_heal("+" + shown)
	else:
		text_node.show_damage("+" + shown, Vector2.ZERO, 0, 0)

func _spawn_heal_spark() -> void :
	var now: = Time.get_ticks_msec()
	if now - _last_heal_spark_msec < 80:
		return
	_last_heal_spark_msec = now
	var feedback: = JUICE.find(self)
	if feedback != null:
		feedback.spray(global_position + Vector2(0, -8), Vector2.UP, GamePalette.HEAL_GREEN, 6, 46)

func apply_rest_max_hp(bonus: float) -> void :
	max_player_health += bonus
	player_health = max_player_health
	if health_bar:
		health_bar.visible = true
		health_bar.init_health(max_player_health)

func apply_rest_defense(amount: float) -> void :
	damage_reduction = rest_defense_for(amount)

func apply_rest_move_speed(bonus: float) -> void :
	SPEED += bonus


func dash_base_cooldown() -> float:
	var scale_factor := 0.75 if awakened.has("speed_up") else 1.0
	if is_instance_valid(ghost_dash) and ghost_dash.level > 0:
		return scale_factor * ghost_dash._stats.interval * (ghost_dash.COMBOS.CRIMSON_CD if ghost_dash.game.equipment_panel.crimson_active else 1.0)
	return DASH_COOLDOWN * scale_factor

func apply_rest_cooldown(scale: float) -> float:
	cooldown_scale = rest_cooldown_for(scale)
	if can_dasing_timer:
		can_dasing_timer.wait_time = dash_base_cooldown() * cooldown_scale
	return cooldown_scale

# Sample on physical contact, leaving projectiles, status ticks and the
# weapon's stored base damage untouched across song transitions.
func melee_damage(base: float) -> float:
	return base * melee_multiplier

func dash_cooldown_progress() -> float:
	if can_dash: return 1.0
	var duration: = maxf(can_dasing_timer.wait_time, 0.001)
	return clampf(1.0 - can_dasing_timer.time_left / duration, 0, 0.999)

func is_dash_invulnerable() -> bool:
	return dashing or dash_grace_left > 0

func _cancel_dash() -> void :
	atlas_air = 0.0
	_atlas_queued = false
	_ghost_dash_left = 0.0
	dashing = false
	_dash_ghost_distance = 0.0
	dash_grace_left = 0
	dashing_timer.stop()
	shadow_timer.stop()
	_sync_dash_hurt_area()

func cancel_ghost_dash() -> void:
	if _ghost_dash_left <= 0.0: return
	_cancel_dash()
	velocity = Vector2.ZERO

func reset_dash() -> void :
	clear_terrain_impulse()
	electric_stun_left = 0
	whip_root_left = 0.0
	_cancel_dash()
	can_dasing_timer.stop()
	can_dash = true
	velocity = Vector2.ZERO
	_stop_locomotion()

func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	reset_dash()
	MobileInput.clear_move()
	MobileInput.clear_dash()
	if locked:
		_movement_lock_position = global_position
		can_dash = false
		cpu_particles_2d.emitting = false
		animated_sprite_2d.pause()

func _process(delta: float) -> void :
	_tick_visuals(delta)
	_tick_regen(delta)
	_tick_shield(delta)

# Short visual follow-through on contact. No movement, dash or collision changes.
func melee_kick(direction: Vector2, pixels: float) -> void:
	if dashing or _hurt_punch > 0 or terrain_impulse.is_active(): return
	if _swing_kick.length_squared() < pixels*pixels: _swing_kick = direction*pixels

# The pilot shares the same HP and shield. Keep them at the ground shadow
# while the suit flies and swings captives across its head.
func _health_position(lift: float) -> Vector2:
	if is_instance_valid(atlas): return Vector2(_health_base_position.x,10)
	return _health_base_position+Vector2.UP*lift

func _tick_visuals(delta: float) -> void :
	if terrain_impulse.advance_visual(delta):
		var feedback := JUICE.find(self)
		if feedback != null: feedback.terrain_landing()
	var lift := terrain_impulse.height()
	if dashing or terrain_impulse.is_active() or _hurt_punch > 0: _swing_kick = Vector2.ZERO
	animated_sprite_2d.position = _visual_base_position+Vector2.UP*lift + _swing_kick.round()
	_swing_kick = _swing_kick.move_toward(Vector2.ZERO, delta*34.0)
	health_bar.position = _health_position(lift)
	player_ring.queue_redraw()
	_hurt_punch = move_toward(_hurt_punch, 0, delta * 8)
	# Constant scale and axis alignment while walking avoid crawling pixel edges.
	# Deformation is reserved for brief dash/hit feedback, never the collider.
	var stretch: = Vector2(1.10, 0.92) if dashing else Vector2.ONE
	stretch += Vector2(0.1, -0.08) * _hurt_punch
	stretch += Vector2(0.025, -0.024)*_swing_kick.length()
	stretch += Vector2(-0.05,0.08)*terrain_impulse.height_ratio()
	stretch += Vector2(0.18,-0.15)*terrain_impulse.landing_strength()
	if not _atlas_held():
		animated_sprite_2d.scale = animated_sprite_2d.scale.lerp(_visual_base_scale * stretch, 1.0 - exp( - delta * 25))
		animated_sprite_2d.rotation = signf(terrain_impulse.push.x)*0.12*terrain_impulse.height_ratio()

func speed_up(val: float):
	SPEED += val

func pick_up_upgrade(scale: float):
	var circle_shape: = pick_shape.shape as CircleShape2D
	if circle_shape == null:
		return
	pickup_range = pickup_range * scale
	print(" raduis:  ", pickup_range)
	circle_shape.radius = pickup_range

func _physics_process(delta: float) -> void :
	if player_health <= 0: return
	_action_left = maxf(0, _action_left - delta)
	if not dashing and dash_grace_left > 0:
		dash_grace_left = maxf(0, dash_grace_left - delta)
		if dash_grace_left < 1e-06:
			dash_grace_left = 0
			_sync_dash_hurt_area()
	if hurt_lock > 0.0:
		hurt_lock = maxf(0.0, hurt_lock - delta)
	var electrically_stunned := electric_stun_left > 0
	electric_stun_left = maxf(0,electric_stun_left-delta)
	var rooted := whip_root_left > 0.0
	if rooted: whip_root_left = maxf(0.0, whip_root_left - delta)
	if movement_locked:
		global_position = _movement_lock_position
		velocity = Vector2.ZERO
		_stop_locomotion()
		if reversal == null:
			MobileInput.clear_move()
			MobileInput.clear_dash()
		return
	if _atlas_held():
		velocity = Vector2.ZERO
		_stop_locomotion()
		if reversal == null: MobileInput.clear_dash()
		return
	if terrain_impulse.tick(self,delta):
		_stop_locomotion()
		if reversal == null: MobileInput.clear_dash()
		return
	if electrically_stunned or rooted:
		velocity = Vector2.ZERO
		_stop_locomotion()
		if reversal == null: MobileInput.clear_dash()
		return
	var keys: Vector2 = reversal.hero.steer(delta,reversal.pilot) if reversal != null else Input.get_vector("left", "right", "up", "down")
	var input_direction: = keys

	if reversal == null and MobileInput.controls_enabled and MobileInput.has_move_input():
		if not keys.is_zero_approx():
			input_direction = (keys + MobileInput.move_vector).limit_length(1.0)
		else:
			input_direction = MobileInput.move_vector

	if not input_direction.is_zero_approx():
		last_move_direction = input_direction.normalized()

	var dash_input_direction: = input_direction
	var want_dash: bool = reversal.hero.dash if reversal != null else Input.is_action_just_pressed("roll")
	if reversal == null and MobileInput.controls_enabled and MobileInput.consume_dash():
		want_dash = true


		if not MobileInput.dash_move_vector.is_zero_approx():
			dash_input_direction = MobileInput.dash_move_vector
	if (want_dash or _atlas_queued) and can_dash:
		if is_instance_valid(atlas) and atlas.grabbing():
			_atlas_queued = true
		else:
			_atlas_queued = false
			_start_dash(dash_input_direction)
	if atlas_air > 0.0 and is_instance_valid(atlas):
		var step := minf(delta,atlas_air)
		global_position += dash_direction * (170.0 * step / ATLAS_JUMP)
		atlas_air -= step
		if atlas_air <= 0.00001:
			atlas_air = 0
			_on_dashing_timer_timeout()
			dash_grace_left = 0.22
			if is_instance_valid(atlas): atlas.land(global_position)
		return

	if dashing:
		velocity = dash_direction * (_ghost_dash_speed if _ghost_dash_left > 0.0 else DASH_SPEED)
	else:
		max_speed = effective_move_speed()
		if is_instance_valid(atlas):
			max_speed = maxf(max_speed,atlas.pilot_speed()) * (0.35 if atlas.grabbing() else 1.0)
		if is_instance_valid(mirror_status):
			max_speed *= mirror_status.movement_scale
			if max_speed == 0: velocity = Vector2.ZERO
		var ice: float = environment.surface.ice_amount() if is_instance_valid(environment) else 0.0
		var drift: Vector2 = environment.surface.wind_velocity() if is_instance_valid(environment) else Vector2.ZERO
		acceleration = lerpf(900.0,260.0,ice)
		if input_direction != Vector2.ZERO:
			velocity = velocity.move_toward(input_direction.normalized() * max_speed + drift, acceleration * delta)
		else:
			velocity = velocity.move_toward(drift, lerpf(friction,100.0,ice) * delta)

	var before_move := global_position
	if _ghost_dash_left > 0.0:
		var step := minf(delta, _ghost_dash_left)
		var wall := move_and_collide(velocity * step)
		_ghost_dash_left = maxf(0.0, _ghost_dash_left - step)
		ghost_dash.sweep(before_move, global_position)
		_emit_dash_ghosts(before_move, global_position)
		if wall != null or _ghost_dash_left <= 0.000001:
			_on_dashing_timer_timeout()
		_update_locomotion(global_position - before_move, delta)
		return
	move_and_slide()
	_update_locomotion(global_position - before_move, delta)
	if dashing: _emit_dash_ghosts(before_move, global_position)

const DASH_GHOST_SPACING := 18.0
var _dash_ghost_distance := 0.0

func _emit_dash_ghosts(before: Vector2, after: Vector2) -> void:
	var distance := before.distance_to(after)
	if distance <= 0.001: return
	var feedback := JUICE.find(self)
	var sprite_offset := animated_sprite_2d.global_position - global_position
	var along := DASH_GHOST_SPACING - _dash_ghost_distance
	# Bounded even after a teleport/long physics step. Walking never enters here.
	var emitted := 0
	while along <= distance and emitted < 4:
		if feedback != null: feedback.ghost(animated_sprite_2d, before.lerp(after, along / distance) + sprite_offset)
		along += DASH_GHOST_SPACING
		emitted += 1
	_dash_ghost_distance = fposmod(_dash_ghost_distance + distance, DASH_GHOST_SPACING)

func _start_dash(input_direction: Vector2) -> void :
	if whip_root_left > 0.0: return
	if movement_locked or electric_stun_left>0 or terrain_impulse.left>0 or not can_dash or player_health <= 0: return
	can_dash = false
	dashing = true
	dash_grace_left = 0
	_sync_dash_hurt_area()

	if not input_direction.is_zero_approx():
		dash_direction = input_direction.normalized()
		last_move_direction = dash_direction
	elif MobileInput.controls_enabled:

		dash_direction = last_move_direction
	elif velocity.length_squared() > 100.0:
		dash_direction = velocity.normalized()
	else:
		dash_direction = last_move_direction

	if is_instance_valid(atlas):
		atlas_air = ATLAS_JUMP
		velocity = Vector2.ZERO
		can_dasing_timer.start(DASH_COOLDOWN * cooldown_scale)
		shadow_timer.stop()
		_emit_dash_skills()
		return
	if is_instance_valid(ghost_dash) and ghost_dash.level > 0:
		ghost_dash.begin_pass()
		_ghost_dash_left = DASH_DURATION
		_ghost_dash_speed = ghost_dash.pass_distance / DASH_DURATION
		velocity = dash_direction * _ghost_dash_speed
	else:
		velocity = dash_direction * DASH_SPEED
		dashing_timer.start()
	can_dasing_timer.start(dash_base_cooldown() * cooldown_scale)
	shadow_timer.stop() # Compatibility timer remains callable; the trail uses actual distance.
	_dash_ghost_distance = 0.0
	playAnimation(dash_direction)
	animated_sprite_2d.play(_clip("dash"), 4.0 / (14.0 * DASH_DURATION))
	var feedback: = JUICE.find(self)
	if feedback != null:
		feedback.dash(global_position, dash_direction)
		feedback.ghost(animated_sprite_2d)
	if awakened.has("pickup_up"):
		var game := get_parent()
		for coin in game._xp_actors:
			if is_instance_valid(coin) and not coin.start_pick and not coin.is_collecting and global_position.distance_squared_to(coin.global_position) <= 230.0*230.0:
				coin.player_body = self
				coin.start_pickup()
	_emit_dash_skills()

func _emit_dash_skills() -> void:
	dash_started.emit(global_position)
	if not orange_weapons.is_empty():
		var game := get_parent()
		if game.variety._battle_active():
			var pulse_damage := 0
			for rank: int in orange_weapons.values(): pulse_damage += 2 * rank
			game.combat_feedback.orange_shockwave(global_position)
			for actor in CombatTargets.in_radius(global_position, 80.0 * 80.0, game):
				if not game.variety._battle_active(): break
				if actor.has_method("vulnerable") and not actor.vulnerable(): continue
				actor.apply_hit({"damage":pulse_damage,"source":self,"hitstop":false,"budget_impact":true,"from_status":true})

func _sync_dash_hurt_area() -> void :
	if hurt_area:
		hurt_area.set_deferred("monitoring", not is_dash_invulnerable())

func playAnimation(direction: Vector2) -> void:
	# Compatibility entry point: only the horizontal component changes the pose.
	# Vertical travel and idle keep the last horizontal facing; mouse is irrelevant.
	if absf(direction.x) > 0.02: _facing_left = direction.x < 0

func _stop_locomotion() -> void:
	locomotion_velocity = Vector2.ZERO
	locomotion_speed = 0.0
	_walk_phase = 0.0
	_walking = false
	if player_health <= 0: return
	if terrain_impulse.is_active():
		if animated_sprite_2d.animation != _clip("airborne"): animated_sprite_2d.play(_clip("airborne"))
	elif _action_left <= 0:
		animated_sprite_2d.play(_clip("idle"))

func _update_locomotion(displacement: Vector2, delta: float) -> void:
	if delta <= 0 or movement_locked:
		_stop_locomotion()
		return
	locomotion_velocity = displacement / delta
	locomotion_speed = locomotion_velocity.length()
	if dashing:
		playAnimation(dash_direction)
		animated_sprite_2d.play(_clip("dash"), 4.0 / (14.0 * DASH_DURATION))
		_walking = false
		return
	if locomotion_speed <= WALK_STOP_SPEED:
		_stop_locomotion()
		return
	playAnimation(locomotion_velocity.normalized())
	if not _walking: _walk_phase = 0.25 # first foot contact on departure
	_walking = true
	var cycles := minf(displacement.length() / WALK_CYCLE_DISTANCE, MAX_WALK_FPS * delta / WALK_FRAME_COUNT)
	_walk_phase = fposmod(_walk_phase + cycles, 1.0)
	if terrain_impulse.is_active():
		if animated_sprite_2d.animation != _clip("airborne"): animated_sprite_2d.play(_clip("airborne"))
		return
	if _action_left > 0:
		if animated_sprite_2d.animation != _clip(_action): animated_sprite_2d.play(_clip(_action))
		return
	animated_sprite_2d.animation = _clip("walk")
	animated_sprite_2d.pause()
	var pose := _walk_phase * WALK_FRAME_COUNT
	animated_sprite_2d.set_frame_and_progress(int(pose), fposmod(pose, 1))

func _on_shadow_timer_timeout() -> void :
	if not dashing or velocity.length_squared() <= 1e-05:
		shadow_timer.stop()
		return
	var feedback: = JUICE.find(self)
	if feedback != null: feedback.ghost(animated_sprite_2d)

func _on_dashing_timer_timeout() -> void :
	if not dashing: return
	_ghost_dash_left = 0.0
	dashing = false
	dash_grace_left = DASH_GRACE_SECONDS
	_sync_dash_hurt_area()
	shadow_timer.stop()
	velocity = dash_direction * minf(effective_move_speed() * 1.35, DASH_SPEED * 0.35)
	dash_completed.emit(global_position)

func _on_can_dasing_timer_timeout() -> void :
	can_dash = not movement_locked
	var feedback: = JUICE.find(self)
	if feedback != null and feedback.is_processing(): AudioManager.play_juice("ready")

func _on_area_2d_body_entered(body: Node2D) -> void :
	if body != null and body.has_method("deals_own_contact") and body.deals_own_contact():
		return
	var amount: = 60.0
	if body != null and body.has_method("get_touch_damage"):
		amount = float(body.get_touch_damage())
	receive_attack(amount, body)

func receive_attack(amount: float, _source: Node = null) -> void :
	if is_dash_invulnerable() or arsenal_shield_active or amount <= 0.0 or hurt_lock > 0.0 or player_health <= 0.0:
		return
	hurt_lock = HURT_INVULNERABILITY
	play_hit_tween()
	var hp_loss: float = player_health
	if FATE_DAMAGE.mutual(self):
		# Invulnerability prevents the hit above. HP and jade cannot absorb it.
		clear_jade_shield()
	else:
		var reduction := clampf(damage_reduction,0,0.6)
		if is_instance_valid(mirror_status):
			reduction = maxf(0,reduction-mirror_status.summon_shred)
		if is_instance_valid(atlas): amount = atlas.pilot_hit(amount)
		var taken := amount * (1.0-reduction) * beast_damage_scale
		var absorbed := minf(shield, taken)
		shield -= absorbed
		hp_loss = taken - absorbed
		if absorbed > 0 and hp_loss <= 0 and awakened.has("shield_up"): can_dash = true
	AudioManager.play_hit(hp_loss <= 0.0)
	var feedback: = JUICE.find(self)
	if feedback != null:
		var direction: = Vector2.ZERO
		if is_instance_valid(_source) and _source is Node2D:
			direction = (_source.global_position - global_position).normalized()
		if reversal == null:
			feedback.hurt(global_position, direction, hp_loss <= 0)
			if hp_loss > 0: feedback.impact_feedback.pulse(self,animated_sprite_2d,true)
		elif hp_loss > 0:
			# Damage to the AI is local to its sprite, never a player shake.
			feedback.impact_feedback.pulse(self,animated_sprite_2d,false,false)
	player_health = max(0.0, player_health - hp_loss)
	health_bar.set_health(player_health)
	_sync_shield_visuals()
	if hp_loss > 0.0:
		_play_action("hurt", 0.22)
		health_damaged.emit(hp_loss)
	if player_health <= 0.0:
		die()

func get_hit() -> void :
	receive_attack(60.0, null)

func play_hit_tween() -> void :
	_hurt_punch = 1.0
	if _hurt_tween != null and _hurt_tween.is_valid(): _hurt_tween.kill()
	# The shared silhouette overlay supplies pale red without multiplying dark art.
	animated_sprite_2d.modulate = Color.WHITE

func die() -> void :
	electric_stun_left = 0.0
	whip_root_left = 0.0
	_action_left = 0.0
	player_died.emit()
	if player_health <= 0:
		# Four poses over the first 1.14 real seconds, then hold the landing.
		var speed := 0.5 / Engine.time_scale if reversal == null and get_tree().has_meta(&"player_death_slowmo") else 1.0
		animated_sprite_2d.play(_clip("defeat"), speed)

func play_ring_tween() -> void :
	if player_ring == null:
		return

	if ring_tween != null and ring_tween.is_valid():
		ring_tween.kill()
	player_ring.scale = Vector2.ONE
	player_ring.modulate = Color.WHITE
	player_ring.queue_redraw()

func rest_defense_for(amount: float) -> float:
	return clampf(damage_reduction+amount,0.0,0.6)

func rest_cooldown_for(scale: float) -> float:
	return clampf(cooldown_scale*scale,0.45,1.0)

func apply_whip_root(seconds: float) -> bool:
	if player_health <= 0 or movement_locked or seconds <= 0.0: return false
	if is_dash_invulnerable() or arsenal_shield_active: return false
	whip_root_left = maxf(whip_root_left, seconds)
	_atlas_queued = false
	velocity = Vector2.ZERO
	return true

func apply_electric_stun(seconds: float) -> void:
	clear_terrain_impulse()
	if player_health<=0 or movement_locked: return
	_cancel_dash()
	electric_stun_left = maxf(electric_stun_left,clampf(seconds,0,1))
	hurt_lock = maxf(hurt_lock,electric_stun_left+0.25)
	velocity = Vector2.ZERO

func apply_terrain_impulse(push: Vector2) -> void:
	if player_health<=0 or movement_locked or is_dash_invulnerable() or arsenal_shield_active: return
	_cancel_dash()
	terrain_impulse.start(push.limit_length(260),0.28,42)
	var feedback := JUICE.find(self)
	if feedback != null: feedback.terrain_launch(push.normalized())

func clear_terrain_impulse() -> void:
	_swing_kick = Vector2.ZERO
	terrain_impulse.clear()
	if is_instance_valid(animated_sprite_2d):
		animated_sprite_2d.position = _visual_base_position
		animated_sprite_2d.scale = _visual_base_scale
		animated_sprite_2d.rotation = 0
	if is_instance_valid(health_bar): health_bar.position = _health_position(0)
	if is_instance_valid(player_ring): player_ring.queue_redraw()
