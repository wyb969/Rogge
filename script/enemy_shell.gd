extends CharacterBody2D
@export var player_reference: CharacterBody2D
@onready var sprite_2d: Sprite2D = $Sprite2D

@onready var damage_text = preload("res://scenes/damage_text.tscn")
@onready var coin = preload("res://scenes/coin.tscn")
const FATE_DAMAGE := preload("res://script/fate_damage.gd")
const WARNINGS := preload("res://script/danger_art.gd")
const CUES := preload("res://script/enemy_cues.gd")
const SHOT_WINDUP := 0.2
const TANK_SLAM_WINDUP := 0.36
const SLAM_CONTACT_RADIUS := 48.0
const DASH_CONTACT_BONUS := 8.0
const PROJECTILE_SCENE: = preload("res://scenes/enemy_projectile.tscn")
const FEEDBACK_BUDGET: = preload("res://script/feedback_budget.gd")
const JUICE: = preload("res://script/combat_feedback.gd")
var _hit_recoil: = Vector2.ZERO

var direction: Vector2
var speed: float = 50
var knockback: Vector2 = Vector2.ZERO
var knockback_decay: float = 10.0
var _airflow_velocity := Vector2.ZERO
var _airflow_left := 0.0
var _gravity_velocity := Vector2.ZERO
var _gravity_left := 0.0
var _blast_velocity := Vector2.ZERO
var _blast_left := 0.0
var _blast_duration := 0.3
var _blast_height := 0.0

const DASHER_MAX_HEALTH: = 20.0
const DASH_AIM_SECONDS: = 0.4
const DASH_LOCK_SECONDS: = 0.2
const DASH_WINDUP_SECONDS: = DASH_AIM_SECONDS + DASH_LOCK_SECONDS
const DASH_SECONDS: = 0.22
const DASH_JUMP_HEIGHT: = 14.0
const DASH_MAX_CONCURRENT: = 3
const DASH_DAMAGE_MULTIPLIER: = 1.25
const DASHER_CONTACT_RECOVERY: = 0.9
var contact_recovery_left: = 0.0

var health: float = 10
var _spawn_health := 10.0
var damage: float = 2
var is_elite: bool = false
var _death_started: bool = false
var summon_taunter: Node2D
var summon_shred := 0.0
var summon_grabber: Node2D
var summon_grip: RefCounted
var _hit_flash_left: = 0.0
var _game_ref: WeakRef
var _motion_surface: Node
const DEATH_STAINS := preload("res://script/death_stains.gd")
const TACTICAL_AI := preload("res://script/tactical_enemy_ai.gd")
var tactical_ai: RefCounted
var death_stain_color: Color = DEATH_STAINS.PALETTE[&"chaser"]
signal death_signal

var archetype: EnemyData.Archetype = EnemyData.Archetype.CHASER
var defense: float = 0.0
var solar_blind_left := 0.0
var solar_heading := Vector2.RIGHT
var pocket_small_left := 0.0
var pocket_rolling := false
var pocket_big := false
var pocket_enemy_mask := false
var pocket_sprite_visible := true
var body_scale: float = 1.0
var contact_damage: float = 46.0
var contact_cooldown: float = 0.8
var contact_radius: float = 26.0
var contact_timer: float = 0.15
var dash_speed: float = 260.0
var _dash_surface_scale := 1.0
var dash_cooldown: float = 2.0
var dash_timer: float = 0.4
var dash_windup: float = 0.0
var dash_time_left: float = 0.0
var is_dashing: bool = false
var dash_dir: Vector2 = Vector2.ZERO
var preferred_range: float = 200.0
var projectile_damage: float = 36.0
var projectile_speed: float = 150.0
var attack_cooldown: float = 1.4
var attack_timer: float = 0.55
var shot_windup: float = 0.0
var shots_fired: int = 0
var slam_windup: float = 0.0
var slam_time_left: float = 0.0
var slam_dir: Vector2 = Vector2.ZERO
var marker_color: Color = Color(0.8, 0.8, 0.85, 1)


var burn_stacks: int = 0
var burn_dps: float = 2.0
var burn_tick: float = 0.0
const MAX_BURN_STACKS: = 10
const FIRE := preload("res://script/wildfire.gd")
const BURN_SPREAD_RADIUS: = 78.0


var terrain_impulse := preload("res://script/terrain_impulse.gd").new()
var electric_stun_left := 0.0
var whip_root_left := 0.0
var blood_vortex_source: Node2D
var ghost_bound := false
var blade_ice: RefCounted
var freeze_time: float = 0.0
var freeze_slow: float = 0.5
var poison_slow: = 1.0
var _poison_tint: = Color.WHITE
var base_modulate: Color = Color.WHITE
var _sprite_base_scale: Vector2 = Vector2.ONE
enum ArtAction { IDLE, MOVE, ATTACK, HURT, DEFEAT }
var _has_action_art := false
var _idle_phase := 0.0
const HURT_FPS := 24.0
var _hurt_pose_left := 0.0
var _strike_left := 0.0
var _strike_direction := Vector2.ZERO
var _source_facing := 1
var _wobble: float = 0.0
var _move_effort: float = 0.0
var _art_deformed := false
var _hit_squash: float = 0.0

func _ready() -> void :
	# The spawner applies threat, elite and difficulty multipliers before add_child.
	_spawn_health = health
	set_process(false)
	queue_redraw()
	_apply_body_scale()
	if sprite_2d:
		_sprite_base_scale = sprite_2d.scale
		sprite_2d.modulate = Color.WHITE

func _draw() -> void:
	# Ground locator belongs to the body, not the bouncing/airborne sprite.
	if is_dashing or _blast_left > 0.0 or terrain_impulse.is_active():
		var lift := maxf(terrain_impulse.height_ratio(), maxf(blast_jump_height(), dash_jump_height()) / DASH_JUMP_HEIGHT)
		var half := Vector2(10.5, 3.5) * lerpf(1.0, 0.72, lift)
		draw_texture_rect(CUES.foot, Rect2(Vector2(0, 10) - half, half * 2.0), false, Color(Color.WHITE, 1.0 - 0.28 * lift))
	else:
		draw_texture(CUES.foot, Vector2(-10.5, 6.5))
	if _death_started: return
	var unit := 1.0 / maxf(absf(scale.x), 0.01)
	if archetype == EnemyData.Archetype.DASHER and contact_recovery_left > 0.0:
		var remaining := contact_recovery_left / DASHER_CONTACT_RECOVERY
		var center := Vector2(0, 11) * unit
		draw_arc(center, 8 * unit, -PI * 0.5, -PI * 0.5 + TAU * remaining, 16, Color(GamePalette.INK, 0.9), 3.0 * unit)
		draw_arc(center, 8 * unit, -PI * 0.5, -PI * 0.5 + TAU * remaining, 16, Color(GamePalette.SNOW_FLAKE, 0.8), 1.2 * unit)
	if dash_windup > 0.0 or shot_windup > 0.0 or slam_windup > 0.0 or slam_time_left > 0.0:
		# Attack distances are in world units, even for elites and shrunk enemies.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
		if dash_windup > 0.0:
			var progress := 1.0 - dash_windup / DASH_WINDUP_SECONDS
			var end := dash_dir * dash_speed * _dash_surface_scale * DASH_SECONDS
			WARNINGS.lane(self, Vector2.ZERO, end, _contact_reach() + DASH_CONTACT_BONUS, progress, dash_warning_locked(), true, status_move_scale())
		elif slam_windup > 0.0 or slam_time_left > 0.0:
			# Facing is chosen at release. Show current contact reach, not a locked path.
			var progress := 1.0 - maxf(0.0, slam_windup) / TANK_SLAM_WINDUP
			WARNINGS.circle(self, Vector2.ZERO, maxf(_contact_reach(), SLAM_CONTACT_RADIUS), progress)
		elif is_instance_valid(player_reference):
			# The ranged shot still tracks. Only show the muzzle charging.
			var aim := global_position.direction_to(player_reference.global_position)
			var t := 1.0 - shot_windup / SHOT_WINDUP
			var muzzle := aim * 16.0
			var size := 7.0 + t * 8.0
			draw_texture_rect(CUES.star, Rect2(muzzle - Vector2.ONE * size * 0.5, Vector2.ONE * size), false)
			for side in [-1.0, 1.0]:
				var ember := muzzle + (aim.orthogonal() * float(side) - aim * 0.5) * (1.0 - t) * 10.0
				draw_rect(Rect2(ember - Vector2.ONE, Vector2(2, 2)), WARNINGS.edge(t))
		draw_set_transform(Vector2.ZERO)

func _contact_reach() -> float:
	return contact_radius * (0.5 if pocket_small_left > 0 else 1.0)

func dash_warning_locked() -> bool:
	return dash_windup > 0.0 and dash_windup <= DASH_LOCK_SECONDS + 1e-05

func dash_jump_height() -> float:
	if not is_dashing:
		return 0.0
	var progress: = clampf(1.0 - dash_time_left / DASH_SECONDS, 0.0, 1.0)
	return sin(progress * PI) * DASH_JUMP_HEIGHT

func deals_own_contact() -> bool:
	return true

func set_enemy_data(data: EnemyData) -> void :
	if data == null:
		return
	var desired_size: = Vector2(20, 20)
	if data.sprite:
		$Sprite2D.texture = data.sprite
		var tex_size = data.sprite.get_size()
		if tex_size.x > 0 and tex_size.y > 0:
			$Sprite2D.scale = desired_size / tex_size
	health = data.health
	damage = data.damage
	archetype = data.archetype
	contact_recovery_left = 0.0
	if archetype == EnemyData.Archetype.DASHER:
		add_to_group("dash_enemies")
	else:
		remove_from_group("dash_enemies")
	speed = data.move_speed
	defense = clampf(data.defense, 0.0, 0.75)
	body_scale = maxf(data.body_scale, 0.4)
	death_stain_color = DEATH_STAINS.color_for(StringName(data.title))
	base_modulate = data.tint
	marker_color = data.marker_color
	GamePalette.paint_actor(sprite_2d, &"enemy")
	if sprite_2d:
		sprite_2d.modulate = Color.WHITE
	contact_damage = data.contact_damage
	contact_cooldown = data.contact_cooldown
	contact_radius = data.contact_radius
	dash_speed = data.dash_speed
	dash_cooldown = data.dash_cooldown
	preferred_range = data.preferred_range
	projectile_damage = data.projectile_damage
	projectile_speed = data.projectile_speed
	attack_cooldown = data.attack_cooldown
	attack_timer = minf(0.55, attack_cooldown)
	tactical_ai = null
	if data.attack_style!=&"":
		tactical_ai = TACTICAL_AI.new()
		tactical_ai.setup(data.attack_style,get_instance_id())

	dash_timer = randf_range(0.6, 1.4) if archetype == EnemyData.Archetype.DASHER else 0.35
	_sprite_base_scale = ($Sprite2D as Sprite2D).scale
	_apply_body_scale()

func set_walk_sheet(sheet: Texture2D, row: int, source_facing: int, phase: float) -> void:
	var sprite: Sprite2D = $Sprite2D
	sprite.texture = sheet
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_has_action_art = true
	sprite.hframes = 20
	sprite.vframes = 4
	if not is_elite: sprite.material = null # Keep the authored palette, including dark eyes.
	sprite.frame_coords = Vector2i(0, row)
	sprite.scale = Vector2.ONE * (24.0 / 32.0)
	_sprite_base_scale = sprite.scale
	_source_facing = source_facing
	sprite.flip_h = false
	_wobble = phase
	_idle_phase = phase / TAU * 4.0

func _sync_elite_frame(sprite: Sprite2D) -> void:
	var cell := Vector2.ONE / Vector2(sprite.hframes, sprite.vframes)
	var origin := Vector2(sprite.frame_coords) * cell
	(sprite.material as ShaderMaterial).set_shader_parameter(
		"frame_uv_rect", Vector4(origin.x, origin.y, cell.x, cell.y))

func set_elite_status() -> void :
	is_elite = true
	var sprite: Sprite2D = $Sprite2D
	var mat: ShaderMaterial = preload("res://shaders/rainbow_outline.tres").duplicate()
	mat.set_shader_parameter("outline_color", preload("res://script/visual_style.gd").ELITE)
	sprite.material = mat
	_sync_elite_frame(sprite)
	body_scale *= 1.28
	_apply_body_scale()
	setHealth(health * 1.75)
	contact_damage *= 1.2
	projectile_damage *= 1.15

func setHealth(hp: float) -> void :
	health = minf(hp, DASHER_MAX_HEALTH) if archetype == EnemyData.Archetype.DASHER else hp
	_spawn_health = health

func setDamage(dg: float) -> void :
	damage = dg

func scale_offense(mult: float) -> void :
	damage *= mult
	contact_damage *= mult
	projectile_damage *= mult

func set_player_ref(player_ref: CharacterBody2D) -> void :
	player_reference = player_ref
	_motion_surface = null
	if player_ref != null and player_ref.get_parent() != null and player_ref.get_parent().has_method("spawn_xp_coin"):
		_game_ref = weakref(player_ref.get_parent())

func _game_owner() -> Node:
	var owner: Node = _game_ref.get_ref() if _game_ref != null else null
	if owner == null:
		owner = get_tree().get_first_node_in_group("game")
		if owner != null: _game_ref = weakref(owner)
	return owner

func _player_owner() -> Node:
	return player_reference if is_instance_valid(player_reference) else get_tree().get_first_node_in_group("player")

func _process(delta: float) -> void :
	_hit_flash_left = maxf(0, _hit_flash_left - delta)
	sprite_2d.self_modulate = _poison_tint * Color.WHITE.lerp(preload("res://script/visual_style.gd").HIT_FLASH, clampf(_hit_flash_left / 0.065, 0, 1))
	if terrain_impulse.is_active(): _tick_airborne_visual(delta)
	if _has_action_art and not is_physics_processing() and _hurt_pose_left > 0:
		_apply_move_juice(delta)
		if _hurt_pose_left > 0: return
	if _hit_flash_left == 0 and not terrain_impulse.is_active(): set_process(false)

func is_frozen() -> bool:
	return freeze_time > 0.0 or blade_ice != null

func status_move_scale() -> float:
	return minf(freeze_slow if is_frozen() else 1.0, poison_slow)

func set_poison_exposure(active: bool, slow: float, tint: Color) -> void :
	poison_slow = slow if active else 1.0
	_poison_tint = tint if active else Color.WHITE
	if sprite_2d:
		sprite_2d.self_modulate = _poison_tint * Color.WHITE.lerp(preload("res://script/visual_style.gd").HIT_FLASH, clampf(_hit_flash_left / 0.065, 0, 1))

func crowd_control_scale() -> float:
	# Larger bodies and elites resist displacement; bosses use a different base.
	return clampf(1.0 / pow(maxf(body_scale, 1.0), 1.5), 0.25, 1.0) * (0.65 if is_elite else 1.0)

func apply_airflow(push_velocity: Vector2, seconds: float) -> void:
	if _death_started: return
	_airflow_velocity = push_velocity.limit_length(500.0) * crowd_control_scale() * (1.0 + 0.3 * _surface_ice())
	_airflow_left = clampf(seconds, 0.0, 0.45)
	if archetype == EnemyData.Archetype.DASHER:
		_finish_dash()
		dash_timer = maxf(dash_timer, 0.75)
	shot_windup = 0.0
	slam_windup = 0.0
	slam_time_left = 0.0
	attack_timer = maxf(attack_timer, _airflow_left)
	queue_redraw()

func clear_airflow() -> void:
	_airflow_velocity = Vector2.ZERO
	_airflow_left = 0.0

func apply_gravity_pull(pull_velocity: Vector2, seconds: float) -> void:
	if _death_started: return
	# Refresh a bounded velocity, never add impulses every scan.
	_gravity_velocity = pull_velocity.limit_length(280.0) * crowd_control_scale() * (1.0 + 0.3 * _surface_ice())
	_gravity_left = clampf(seconds, 0.0, 0.2)

func clear_gravity_pull() -> void:
	_gravity_velocity = Vector2.ZERO
	_gravity_left = 0.0

func apply_blast_impulse(push_velocity: Vector2, seconds: float) -> void:
	if _death_started: return
	var resistance := crowd_control_scale()
	_blast_velocity = push_velocity.limit_length(480.0) * resistance * (1.0 + 0.3 * _surface_ice())
	_blast_duration = clampf(seconds, 0.05, 0.35)
	_blast_left = _blast_duration
	_blast_height = 13.0 * resistance
	if archetype == EnemyData.Archetype.DASHER:
		_finish_dash()
		dash_timer = maxf(dash_timer, 0.75)
	shot_windup = 0.0
	slam_windup = 0.0
	slam_time_left = 0.0
	attack_timer = maxf(attack_timer, _blast_left)
	queue_redraw()

func blast_jump_height() -> float:
	return sin(clampf(1.0 - _blast_left / _blast_duration, 0.0, 1.0) * PI) * _blast_height if _blast_left > 0.0 else 0.0

func clear_blast_impulse() -> void:
	_blast_left = 0.0
	_blast_velocity = Vector2.ZERO
	_blast_height = 0.0
	if sprite_2d != null: _apply_move_juice(0.0)
	queue_redraw()

func _apply_crowd_motion(delta: float) -> void:
	if delta <= 0.0: return
	if _airflow_left > 0.0:
		var step := minf(delta, _airflow_left)
		var decay := exp(-5.0 * step)
		# Integrate the decaying push so displacement is stable across frame rates.
		velocity = velocity * (1.0 - step / delta) + _airflow_velocity * ((1.0 - decay) / (5.0 * delta))
		_airflow_velocity *= decay
		_airflow_left = maxf(0.0, _airflow_left - delta)
	if _gravity_left > 0.0:
		velocity += _gravity_velocity * (minf(delta, _gravity_left) / delta)
		_gravity_left = maxf(0.0, _gravity_left - delta)
	if _blast_left > 0.0:
		var step := minf(delta, _blast_left)
		var decay := exp(-5.0 * step)
		velocity = velocity * (1.0 - step / delta) + _blast_velocity * ((1.0 - decay) / (5.0 * delta))
		_blast_velocity *= decay
		_blast_left = maxf(0.0, _blast_left - delta)
		queue_redraw()

func _summon_pilot() -> CharacterBody2D:
	return player_reference

func _summon_can_grab() -> bool:
	return not _death_started and health > 0 and not pocket_rolling and is_in_group("EnemyGroup")

func _summon_capture() -> Node2D:
	clear_terrain_impulse()
	_cancel_controlled_attack()
	contact_timer = maxf(contact_timer, 0.35)
	return sprite_2d

func _summon_place(pos: Vector2) -> void:
	# Shells collide only with one another. Stacking an airborne captive
	# against the horde would block the arm before it crossed the pilot.
	global_position = pos

func _begin_taunt() -> void:
	# Pull ranged and tactical units into the group too. Disarm any old
	# telegraph once on acquisition, never on the periodic aura refresh.
	if is_dashing or dash_windup > 0 or shot_windup > 0 or slam_windup > 0 or slam_time_left > 0 or (tactical_ai != null and tactical_ai.committed):
		_cancel_controlled_attack()

func _prey_position() -> Vector2:
	return summon_taunter.bastion_position() if is_instance_valid(summon_taunter) else player_reference.global_position

func _physics_process(delta: float) -> void :
	if _death_started or not is_instance_valid(player_reference):
		return

	_update_statuses(delta)
	if _death_started:
		return
	if pocket_small_left>0:
		pocket_small_left-=delta
		if pocket_small_left<=0: pocket_restore()
	if pocket_rolling: return
	var rooted := whip_root_left > 0.0
	if _tick_environment_control(delta):
		if _has_action_art and summon_grip == null:
			_apply_move_juice(delta)
		return
	if solar_blind_left>0:
		solar_blind_left-=delta
		if rooted:
			velocity = Vector2.ZERO
			_apply_move_juice(delta)
			return
		velocity=solar_heading*speed*status_move_scale()
		var before:=global_position
		move_and_collide(velocity*delta)
		var motion := global_position - before
		_face(motion, false)
		_apply_move_juice(delta, motion.length())
		return
	contact_timer = maxf(0.0, contact_timer - delta)
	var recovering: = archetype == EnemyData.Archetype.DASHER and contact_recovery_left > 0.0

	var previous_velocity := velocity
	var was_committed: bool = is_dashing or dash_windup>0 or slam_windup>0 or slam_time_left>0 or shot_windup>0 or contact_recovery_left>0 or is_frozen() or (tactical_ai != null and tactical_ai.committed)
	var drawn := false
	if summon_taunter != null:
		drawn = is_instance_valid(summon_taunter) and summon_taunter.bastion_alive()
		if not drawn:
			summon_taunter = null
			summon_shred = 0.0
	var dest: Vector2 = summon_taunter.bastion_position() if drawn else player_reference.global_position
	var to_player: = dest - global_position
	var dist: = to_player.length()
	var dir: = to_player / dist if dist > 0.001 else Vector2.ZERO
	var move_speed: = speed
	move_speed *= status_move_scale()

	if drawn:
		# Tank contact uses the same speed, surfaces, knockback and cooldowns
		# as an ordinary chase. A ranged monster closes in rather than kiting.
		if recovering:
			contact_recovery_left = maxf(0.0, contact_recovery_left - delta)
			velocity = Vector2.ZERO
		else:
			_steer_chaser(dir, move_speed if dist > _contact_reach() * 0.65 else 0.0)
	elif tactical_ai!=null:
		tactical_ai.steer(self,delta,dir,dist,move_speed)
	elif rooted and not recovering and (archetype == EnemyData.Archetype.DASHER or archetype == EnemyData.Archetype.TANK):
		# A root prevents new lunges, but doesn't silence stationary attacks.
		velocity = Vector2.ZERO
	else:
		match archetype:
			EnemyData.Archetype.DASHER:
				_steer_dasher(delta, dir, dist, move_speed)
			EnemyData.Archetype.TANK:
				_steer_tank(delta, dir, dist, move_speed)
			EnemyData.Archetype.RANGED:
				_steer_ranged(delta, dir, dist, move_speed)
			_:
				_steer_chaser(dir, move_speed)
	if recovering and _airflow_left <= 0.0 and _gravity_left <= 0.0:


		knockback = Vector2.ZERO
		_apply_move_juice(delta)
		return

	# Count ground travel only when the actor is providing its own locomotion.
	var walking := not velocity.is_zero_approx() and not is_dashing and _blast_left <= 0.0 and _airflow_left <= 0.0
	if not was_committed: _apply_environment_motion(delta, previous_velocity)
	if knockback.length() > 0.1:
		velocity += knockback
		knockback = knockback.move_toward(Vector2.ZERO, knockback_decay * delta)
	_apply_crowd_motion(delta)
	if rooted: velocity = Vector2.ZERO
	var start := global_position
	var collision := move_and_collide(velocity * delta) if not rooted else null
	var end := global_position
	var travel := end - start
	if collision:
		var other := collision.get_collider() as CharacterBody2D
		if other != null:
			knockback = (end - other.global_position).normalized() * 10.0

	if is_instance_valid(player_reference):
		_try_contact(end.distance_to(dest))
	if tactical_ai != null and tactical_ai.committed:
		_face(tactical_ai.facing, false)
	elif dash_windup > 0.0 or is_dashing:
		_face(dash_dir, false)
	elif _has_action_art:
		if slam_time_left > 0:
			_face(slam_dir, false)
		elif shot_windup > 0 or slam_windup > 0:
			_face(dir, false)
		elif _strike_left > delta:
			# Match the pose sampled *after* the strike clock advances this tick.
			_face(_strike_direction, false)
		elif walking and travel.length_squared() > 0.000001:
			_face(travel, false)
	else:
		_face(dir)
	_apply_move_juice(delta, travel.length() if walking else 0.0)

func _steer_chaser(dir: Vector2, move_speed: float) -> void :
	velocity = dir * move_speed

func _steer_dasher(delta: float, dir: Vector2, dist: float, move_speed: float) -> void :
	if contact_recovery_left > 0.0 or is_dashing or dash_windup > 0.0: queue_redraw()
	if contact_recovery_left > 0.0:
		contact_recovery_left = maxf(0.0, contact_recovery_left - delta)
		velocity = Vector2.ZERO
		return
	if is_dashing:
		if dash_time_left <= 0.0:
			_show_strike(dash_dir, 2)
			_finish_dash()
			velocity = Vector2.ZERO
			return
		var step_time: = minf(delta, dash_time_left)
		dash_time_left = maxf(0.0, dash_time_left - delta)
		var dash_mul: = status_move_scale()


		velocity = dash_dir * dash_speed * _dash_surface_scale * dash_mul * step_time / maxf(delta, 1e-06)
		if sprite_2d:
			sprite_2d.modulate = Color(1.7, 0.55, 0.35, 1)
		return

	if dash_windup > 0.0:
		if not dash_warning_locked() and not dir.is_zero_approx():
			var aim_step: = minf(delta, dash_windup - DASH_LOCK_SECONDS)
			dash_dir = Vector2.RIGHT.rotated(lerp_angle(dash_dir.angle(), dir.angle(), 1.0 - exp(-16.0 * aim_step)))
		dash_windup = maxf(0.0, dash_windup - delta)
		velocity = Vector2.ZERO
		if sprite_2d:
			sprite_2d.modulate = Color(1.4, 0.85, 0.4, 1)
		if dash_windup <= 1e-06 and not is_frozen():
			dash_windup = 0.0
			is_dashing = true
			dash_time_left = DASH_SECONDS
		elif dash_windup <= 1e-06:
			_finish_dash()
		return

	dash_timer -= delta
	velocity = dir * move_speed
	if dash_timer <= 0.0 and dist < 180.0 and dist > 46.0 and not is_frozen():
		if _dash_slot_available():
			_dash_surface_scale = 1.0 + 0.25 * _surface_ice()
			dash_windup = DASH_WINDUP_SECONDS
			queue_redraw()
			dash_dir = dir
			velocity = Vector2.ZERO
		else:
			dash_timer = randf_range(0.15, 0.35)

func _dash_slot_available() -> bool:
	var committed: = 0
	for enemy in get_tree().get_nodes_in_group("dash_enemies"):
		if enemy == self or enemy._death_started or enemy.is_queued_for_deletion() or enemy.player_reference != player_reference:
			continue
		if enemy.is_dashing or enemy.dash_windup > 0.0:
			committed += 1
			if committed >= DASH_MAX_CONCURRENT:
				return false
	return true

func _finish_dash() -> void :
	is_dashing = false
	dash_windup = 0.0
	dash_time_left = 0.0
	dash_timer = dash_cooldown + randf_range(0.0, 0.4)
	if sprite_2d and freeze_time <= 0.0 and burn_stacks <= 0:
		sprite_2d.modulate = Color.WHITE

func _begin_contact_recovery() -> void :
	if is_dashing:
		_finish_dash()
	else:
		dash_windup = 0.0
		dash_time_left = 0.0
		dash_timer = maxf(dash_timer, dash_cooldown)
	contact_recovery_left = DASHER_CONTACT_RECOVERY
	contact_timer = maxf(contact_timer, DASHER_CONTACT_RECOVERY)
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	_move_effort = 0.0
	queue_redraw()

func _steer_tank(delta: float, dir: Vector2, dist: float, move_speed: float) -> void :
	if slam_time_left > 0.0:
		queue_redraw()
		slam_time_left -= delta
		if slam_time_left <= 0:
			_show_strike(slam_dir, 2)
		velocity = slam_dir * move_speed * 3.4
		if sprite_2d:
			sprite_2d.modulate = Color(0.75, 0.85, 1.5, 1)
		if slam_time_left <= 0.0 and sprite_2d and freeze_time <= 0.0 and burn_stacks <= 0:
			sprite_2d.modulate = Color.WHITE
		return

	if slam_windup > 0.0:
		queue_redraw()
		slam_windup -= delta
		velocity = Vector2.ZERO
		if sprite_2d:
			sprite_2d.modulate = Color(0.45, 0.6, 1.35, 1)
		if slam_windup <= 0.0 and not is_frozen():
			slam_time_left = 0.22
			slam_dir = dir if dir.length_squared() > 0.001 else Vector2.RIGHT
		elif slam_windup <= 0.0 and sprite_2d:
			sprite_2d.modulate = Color.WHITE
		return

	attack_timer -= delta
	velocity = dir * move_speed
	if attack_timer <= 0.0 and dist < 120.0 and not is_frozen():
		slam_windup = TANK_SLAM_WINDUP
		queue_redraw()
		attack_timer = maxf(attack_cooldown, 1.35)

func _steer_ranged(delta: float, dir: Vector2, dist: float, move_speed: float) -> void :
	if shot_windup > 0.0:
		queue_redraw()
		shot_windup -= delta
		velocity = - dir * move_speed * 0.35
		if sprite_2d:
			sprite_2d.modulate = Color(1.45, 1.35, 0.45, 1)
		if shot_windup <= 0.0:
			if not is_frozen():
				_fire_projectile(dir)
			if sprite_2d and freeze_time <= 0.0 and burn_stacks <= 0:
				sprite_2d.modulate = Color.WHITE
		return

	attack_timer -= delta
	var inner: = preferred_range * 0.72
	var outer: = preferred_range * 1.28
	if dist < inner:
		velocity = - dir * move_speed
	elif dist > outer:
		velocity = dir * move_speed * 0.9
	else:
		var strafe: = Vector2( - dir.y, dir.x)
		if int(Time.get_ticks_msec() / 1300) % 2 == 0:
			strafe = - strafe
		var correct: = clampf(preferred_range - dist, -40.0, 40.0) / 40.0
		velocity = strafe * move_speed * 0.85 + dir * correct * move_speed * 0.35

	if attack_timer <= 0.0 and dist < preferred_range + 150.0 and dist > 70.0 and not is_frozen():
		shot_windup = SHOT_WINDUP
		queue_redraw()
		attack_timer = attack_cooldown

func _fire_projectile(dir: Vector2) -> void :
	if dir.length_squared() < 0.001:
		return
	var shot: = PROJECTILE_SCENE.instantiate()
	var aim: = dir.normalized()
	var container: = get_tree().get_first_node_in_group("effect_container")
	if container == null:
		container = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	container.add_child(shot)
	shot.launch(global_position + aim * 16.0, aim, projectile_speed, projectile_damage, marker_color)
	shots_fired += 1
	_show_strike(aim)

func _try_contact(dist: float) -> void :
	if ghost_bound or blood_vortex_source != null or electric_stun_left>0: return
	if tactical_ai!=null and (tactical_ai.committed or tactical_ai.recovery>0) and not is_instance_valid(summon_taunter): return
	if _death_started or _blast_left > 0.0 or is_queued_for_deletion() or (archetype == EnemyData.Archetype.DASHER and (dash_windup > 0.0 or contact_recovery_left > 0.0)):
		return
	if archetype == EnemyData.Archetype.RANGED and not is_instance_valid(summon_taunter):
		return
	if contact_timer > 0.0 or not is_instance_valid(player_reference):
		return
	var radius: = _contact_reach()
	var dmg: = contact_damage * (0.5 if pocket_small_left>0 else 1.0)
	var cd: = contact_cooldown
	if archetype == EnemyData.Archetype.DASHER and is_dashing:
		radius += DASH_CONTACT_BONUS
		dmg *= DASH_DAMAGE_MULTIPLIER
	if archetype == EnemyData.Archetype.TANK and slam_time_left > 0.0:
		radius = maxf(radius, SLAM_CONTACT_RADIUS)
		dmg *= 1.8
		cd = 0.4
	if dist > radius:
		return
	if is_instance_valid(summon_taunter):
		_show_strike(summon_taunter.bastion_position() - global_position)
		summon_taunter.hurt_bastion(dmg)
	elif player_reference.has_method("receive_attack"):
		_show_strike(player_reference.global_position - global_position)
		player_reference.receive_attack(dmg, self)
	else:
		return
	contact_timer = cd
	if archetype == EnemyData.Archetype.DASHER:

		_begin_contact_recovery()

func _show_strike(direction: Vector2, frames_left: int = 3) -> void:
	_strike_left = frames_left / 9.0
	_strike_direction = direction

func _action_column(delta: float, travel: float) -> int:
	_strike_left = maxf(0, _strike_left - delta)
	_hurt_pose_left = maxf(0, _hurt_pose_left - delta)
	# A short blink overrides only the drawing. The warning, aim and attack clock keep running.
	if _hurt_pose_left > 0:
		return ArtAction.HURT * 4 + clampi(4 - ceili(_hurt_pose_left * HURT_FPS), 0, 3)
	if tactical_ai != null and tactical_ai.committed and tactical_ai.slot != null:
		var slot = tactical_ai.slot
		var after: float = slot.age - slot.windup
		return ArtAction.ATTACK * 4 + (0 if after < 0 else mini(3, 1 + floori(after * 9)))
	if dash_windup > 0 or shot_windup > 0 or slam_windup > 0:
		return ArtAction.ATTACK * 4
	if is_dashing or slam_time_left > 0:
		return ArtAction.ATTACK * 4 + 1
	if _strike_left > 0:
		return ArtAction.ATTACK * 4 + clampi(4 - ceili(_strike_left * 9), 1, 3)
	if travel > 0.001:
		return ArtAction.MOVE * 4 + floori(_wobble * 4.0 / TAU)
	_idle_phase = fposmod(_idle_phase + delta * 4, 4)
	return floori(_idle_phase)

func _apply_body_scale() -> void :
	scale = Vector2.ONE * body_scale * (1.8 if pocket_big else (0.5 if pocket_small_left>0 else 1.0))



func move_wobble_hz() -> float:
	var profile: = _juice_profile()
	var quickness: = clampf(speed / 56.0, 0.35, 2.6) / clampf(body_scale, 0.55, 2.2)
	return clampf(2.4 * quickness * profile.x, 1.6, 3.2)

func _juice_profile() -> Vector3:

	match archetype:
		EnemyData.Archetype.DASHER:
			return Vector3(1.12, 0.8, 1.12)
		EnemyData.Archetype.TANK:
			return Vector3(0.7, 0.65, 1.2)
		EnemyData.Archetype.RANGED:
			return Vector3(0.95, 0.85, 0.95)
		_:
			return Vector3(1.0, 1.0, 1.0)

func _apply_move_juice(delta: float, ground_travel: float = 0.0) -> void :
	if summon_grip != null or sprite_2d == null:
		return
	var cruise: = maxf(speed, 8.0)

	var walk_sheet := _has_action_art
	var target := ground_travel / (delta * cruise) if walk_sheet and delta > 0.0 else velocity.length() / cruise
	target = clampf(target, 0.0, 1.0)
	_move_effort = move_toward(_move_effort, target, delta * 6.0)
	_hit_squash = maxf(0.0, _hit_squash - delta * 5.0)
	var effort: = _move_effort
	if walk_sheet:
		if delta > 0.0:
			# World pixels per full left/right cycle. Fast runners have a longer
			# stride. Slows and collisions shorten the measured travel itself.
			var stride := maxf(14.0 * body_scale, speed / 5.5)
			_wobble = fposmod(_wobble + TAU * ground_travel / stride, TAU)
			var pose := _action_column(delta, ground_travel)
			var frame := sprite_2d.frame_coords
			if frame.x != pose:
				sprite_2d.frame_coords = Vector2i(pose, frame.y)
				if is_elite:
					_sync_elite_frame(sprite_2d)
		if _hit_squash == 0 and _hit_recoil.length_squared() < 0.01 and not is_dashing and dash_windup <= 0 and shot_windup <= 0 and slam_windup <= 0 and _blast_left <= 0 and contact_recovery_left <= 0 and not terrain_impulse.is_active():
			if _art_deformed:
				sprite_2d.position = Vector2.ZERO
				sprite_2d.rotation = 0
				sprite_2d.scale = _sprite_base_scale
				_hit_recoil = Vector2.ZERO
				_art_deformed = false
			return
		_art_deformed = true
	else:
		_wobble += delta * TAU * move_wobble_hz() * effort
	var profile: = _juice_profile()
	var size_factor: = clampf(body_scale, 0.55, 2.2)
	var quickness: = clampf(speed / 56.0, 0.35, 2.6) / size_factor

	var lean: = deg_to_rad(clampf(2.0 + 1.0 / size_factor, 1.8, 3.6) * profile.y) * effort
	var stretch: = clampf(0.04 * quickness * profile.z, 0.03, 0.07) * effort
	var step: = sin(_wobble)
	var squash: = sin(_wobble * 2.0)
	var sx: = 1.0 + squash * stretch + _hit_squash * 0.1
	var sy: = 1.0 - squash * stretch * 0.85 - _hit_squash * 0.07
	if dash_windup > 0.0 or slam_windup > 0.0 or shot_windup > 0.0:
		sx *= 1.05
		sy *= 0.96
	if archetype == EnemyData.Archetype.DASHER and dash_windup > 0.0:
		var crouch: = clampf(1.0 - dash_windup / DASH_WINDUP_SECONDS, 0.0, 1.0)
		sx *= 1.0 + crouch * 0.08
		sy *= 1.0 - crouch * 0.14
	sprite_2d.rotation = step * lean
	sprite_2d.scale = Vector2(_sprite_base_scale.x * sx, _sprite_base_scale.y * sy)
	var sway: = (1.2 / size_factor) * effort
	sprite_2d.position = Vector2(step * sway, -abs(squash) * (1.1 + stretch * 8.0))
	if walk_sheet:
		# The pixels in the sheet already show the foot lift and body bob.
		sprite_2d.position *= 0.35
	_hit_recoil = _hit_recoil.lerp(Vector2.ZERO, 1.0 - exp( - delta * 22))
	sprite_2d.position += _hit_recoil
	if archetype == EnemyData.Archetype.DASHER:
		sprite_2d.position.y -= dash_jump_height() / maxf(body_scale, 0.4)
		if contact_recovery_left > 0.0:
			sprite_2d.scale *= Vector2(1.12, 0.85)
			sprite_2d.position.y += 2.0 / maxf(body_scale, 0.4)
			sprite_2d.rotation = 0

	sprite_2d.position.y -= blast_jump_height() / maxf(body_scale, 0.4)
	# Compose in both physics and render poses; physics must not erase airborne Z.
	sprite_2d.position.y -= terrain_impulse.height()/maxf(body_scale,0.4)
	var landing := terrain_impulse.landing_strength()
	sprite_2d.scale *= Vector2(1+0.16*landing,1-0.14*landing)
	sprite_2d.rotation += signf(terrain_impulse.push.x)*0.16*terrain_impulse.height_ratio()

func _face(dir: Vector2, prefer_velocity: bool = true) -> void :
	if sprite_2d == null:
		return
	var face: = velocity if prefer_velocity and absf(velocity.x) > 2.0 else dir
	if _has_action_art:
		if _source_facing != 0 and absf(face.x) > maxf(0.001, absf(face.y) * 0.12):
			sprite_2d.flip_h = signf(face.x) != _source_facing
	elif absf(face.x) > 0.01:
		sprite_2d.flip_h = face.x < 0.0

func _update_statuses(delta: float) -> void :
	if freeze_time > 0.0:
		freeze_time = maxf(0.0, freeze_time - delta)
		if sprite_2d and not is_dashing and slam_windup <= 0.0 and shot_windup <= 0.0:
			sprite_2d.modulate = Color(0.55, 0.85, 1.2, 1.0)
		if freeze_time <= 0.0 and burn_stacks <= 0 and sprite_2d:
			sprite_2d.modulate = Color.WHITE

	if burn_stacks > 0:
		if sprite_2d and freeze_time <= 0.0 and not is_dashing and shot_windup <= 0.0 and slam_windup <= 0.0:
			sprite_2d.modulate = Color(1.25, 0.55, 0.25, 1.0)
		burn_tick += delta
		if burn_tick >= FIRE.TICK:
			burn_tick = 0.0
			_take_status_damage(_burn_damage(), true)
			_try_spread_burn()
			burn_stacks -= 1
			if burn_stacks == 0: burn_dps = 2.0
			if burn_stacks <= 0 and freeze_time <= 0.0 and sprite_2d and not is_dashing:
				sprite_2d.modulate = Color.WHITE

func _mitigate(raw: float) -> float:
	var armor := clampf(defense, 0.0, 0.75)
	if summon_shred > 0 and is_instance_valid(summon_taunter): armor = maxf(0.0, armor - summon_shred)
	var dealt := raw * (1.0 - armor)
	if raw > 0.0:
		dealt = maxf(dealt, 1.0)
	return dealt

func _burn_damage() -> float:
	var run := _game_owner()
	var scale_factor: float = run.variety.wildfire.multiplier if run != null and run.get("variety") != null else 1.0
	return burn_stacks * burn_dps * FIRE.TICK * scale_factor

func get_status_echo_kind(poison_tick: float) -> int:
	return (1 if burn_stacks > 0 else 0) | (2 if poison_tick > 0.0 else 0)

func get_status_echo_damage(poison_tick: float) -> float:
	var total := _mitigate(_burn_damage()) if burn_stacks > 0 else 0.0
	if poison_tick > 0.0:
		var game := _game_owner()
		if is_frozen() and game != null and game.get("freeze_controller") != null and game.freeze_controller.level > 0:
			poison_tick *= 1.0 + game.freeze_controller.get_frozen_bonus()
		total += _mitigate(poison_tick)
	return FATE_DAMAGE.echo(self, total)

func _resolved_damage(raw: float, final_hit := false) -> float:
	var dealt := raw if final_hit else _mitigate(raw)
	return FATE_DAMAGE.resolve(self, dealt, health, _spawn_health, final_hit)

func receive_hit(direction: Vector2, damage_value: float, status_damage: bool = false, critical: bool = false, damage_is_final: bool = false, visual_effect: StringName = &"", impact: bool = true, quiet_feedback: bool = false, hitstop: bool = true, impact_sound: StringName = &"body") -> float:
	if _death_started or damage_value <= 0: return 0.0
	var dealt := _resolved_damage(damage_value, damage_is_final)
	if impact and dealt > 0.0: _blink_on_hit()
	if not quiet_feedback:
		var feedback: = JUICE.find(self)
		if feedback != null: feedback.hit(global_position, direction, is_elite)
		if feedback != null and dealt > 0 and impact: feedback.impact_feedback.pulse(self,sprite_2d,false,hitstop)
		play_hit_tween(direction)
		show_damage_text(dealt, status_damage, critical, visual_effect)
		if impact and dealt > 0: AudioManager.play_enemy_hurt(impact_sound)
	_apply_health_loss(dealt,direction)
	return dealt

func apply_hit(hit_data: Dictionary) -> void :
	if _death_started or is_queued_for_deletion(): return
	var status_damage: = preload("res://script/demage_text.gd").is_status_hit(hit_data)
	var damage_is_final: bool = hit_data.get("damage_is_final", false)
	var damage_value = float(hit_data.get("damage", 0))
	var damage_dir: Vector2 = hit_data.get("direction", Vector2.ZERO)
	var player_node: = _player_owner()
	var game: = _game_owner()
	if not damage_is_final and is_frozen() and game != null and game.get("freeze_controller") != null:
		var fc = game.freeze_controller
		if fc != null and fc.level > 0:
			damage_value *= 1.0 + fc.get_frozen_bonus()
			status_damage = true

	var crit_multiplier := 1.0
	if not damage_is_final and player_node != null and player_node.has_method("roll_critical_multiplier"):
		crit_multiplier = player_node.roll_critical_multiplier(hit_data)
	var impact_damage: float = damage_value * crit_multiplier
	if blade_ice != null: impact_damage += blade_ice.break_damage(self, hit_data)
	var quiet: bool = hit_data.get("quiet_crowd_feedback", false)
	var impact: bool = not hit_data.get("from_status", false)
	var stop: bool = hit_data.get("hitstop", true)
	if impact and _ordinary_theme_target():
		var crowded := get_tree().get_node_count_in_group("EnemyGroup") >= FEEDBACK_BUDGET.CROWD_SIZE
		if crowded: stop = false
		if not quiet and (crowded or hit_data.get("budget_impact", false)):
			quiet = not FEEDBACK_BUDGET.allow_skill_impact()
	elif not impact and not quiet and hit_data.get("terrain_feedback",false) and _ordinary_theme_target():
		quiet = not FEEDBACK_BUDGET.allow_terrain_impact()
	var dealt: float = receive_hit(damage_dir, impact_damage, status_damage, crit_multiplier > 1.0, damage_is_final, StringName(hit_data.get("visual_effect", hit_data.get("effect", ""))), impact, quiet, stop, hit_data.get("impact_sound", &"body"))
	if not hit_data.get("from_status", false) and not damage_is_final:
		_report_lifesteal(dealt)

	var effect_type = hit_data.get("effect", "")
	match effect_type:
		"burn":
			apply_burn(hit_data)
		"freeze":
			apply_freeze(hit_data)
		"shock":
			apply_shock(hit_data)
		"lightning":
			apply_lightning(hit_data)


	if game != null:
		_try_passive_procs(game, hit_data)

func _try_passive_procs(game: Node, hit_data: Dictionary) -> void :

	if hit_data.get("from_status", false) or hit_data.get("damage_is_final", false):
		return
	var mc = game.get("molotov_controller")
	if mc != null and mc.level > 0 and randf() < mc.get_on_hit_chance():
		apply_burn({
			"burn_stacks": mc.get_on_hit_stacks(), 
			"burn_dps": mc.get_burn_dps() * 0.65
		})
	var fc = game.get("freeze_controller")
	if fc != null and fc.level > 0 and randf() < fc.get_on_hit_chance():
		apply_freeze({
			"freeze_duration": fc.get_freeze_duration(), 
			"slow_factor": fc.get_slow_factor()
		})

func _report_lifesteal(dealt: float) -> void :
	if dealt <= 0.0:
		return
	var player_node: = _player_owner()
	if player_node != null and player_node.has_method("notify_damage_dealt"):
		player_node.notify_damage_dealt(dealt)

func apply_lightning(hit_data: Dictionary) -> void :
	var source = hit_data.get("source", null)
	if source == null:
		return
	if not source.has_method("trigger_chain_lightning"):
		return
	source.trigger_chain_lightning(self, hit_data)

func apply_burn(hit_data: Dictionary) -> void :
	var add_stacks: int = int(hit_data.get("burn_stacks", 1))
	burn_stacks = mini(burn_stacks + add_stacks, MAX_BURN_STACKS)
	burn_dps = maxf(burn_dps, float(hit_data.get("burn_dps", burn_dps)))
	if sprite_2d and freeze_time <= 0.0 and not is_dashing:
		sprite_2d.modulate = Color(1.25, 0.55, 0.25, 1.0)

func apply_freeze(hit_data: Dictionary) -> void :
	freeze_time = maxf(freeze_time, float(hit_data.get("freeze_duration", 1.2)))
	freeze_slow = float(hit_data.get("slow_factor", 0.5))
	if sprite_2d and not is_dashing:
		sprite_2d.modulate = Color(0.55, 0.85, 1.2, 1.0)

func apply_shock(_hit_data: Dictionary) -> void :
	pass

func _try_spread_burn() -> void :
	if burn_stacks < 2:
		return
	if randf() > 0.4:
		return
	var game: = _game_owner()
	if game != null and game.get("burn_spread") != null:
		game.burn_spread.request(self, burn_dps * 0.85)
		return

	for entry in CombatTargets._entries:
		if not CombatTargets._live(entry, &"EnemyGroup"): continue
		var enemy: Node2D = entry.actor
		if enemy == self or not is_instance_valid(enemy):
			continue
		if not (enemy is Node2D):
			continue
		if global_position.distance_squared_to(enemy.global_position) > BURN_SPREAD_RADIUS * BURN_SPREAD_RADIUS:
			continue
		if enemy.has_method("apply_burn"):
			enemy.apply_burn({
				"burn_stacks": 1, 
				"burn_dps": burn_dps * 0.85, 
				"from_spread": true
			})

func _take_status_damage(amount: float, periodic_burn := false) -> void :
	if _death_started or amount <= 0.0:
		return
	var dealt := _resolved_damage(amount)
	show_damage_text(dealt, true)
	# Snapshot the source before death signals can clear or replace the stage.
	if periodic_burn and dealt >= health:
		var run := _game_owner()
		if run != null and run.get("variety") != null:
			run.variety.wildfire.burned_down(global_position, burn_dps)
	_apply_health_loss(dealt)

func play_hit_tween(direction: Vector2):
	if not is_inside_tree():
		return
	if sprite_2d == null or not is_instance_valid(sprite_2d):
		return
	_hit_squash = 1.0

	_hit_recoil = direction.normalized() * 3.0 / maxf(body_scale, 0.4)
	# The pooled silhouette now supplies white; keep status tint underneath intact.
	sprite_2d.self_modulate = _poison_tint
	_hit_flash_left = 0.0
	# Hits end the flash, but airborne motion still owns the render clock.
	set_process(terrain_impulse.is_active() or (_hurt_pose_left > 0 and not is_physics_processing()))

func _blink_on_hit() -> void:
	if not _has_action_art: return
	_hurt_pose_left = 4.0 / HURT_FPS
	# Stationary training targets don't tick physics. Display the hit immediately.
	if sprite_2d != null and sprite_2d.frame_coords.x != ArtAction.HURT * 4:
		sprite_2d.frame_coords = Vector2i(ArtAction.HURT * 4, sprite_2d.frame_coords.y)
		if is_elite: _sync_elite_frame(sprite_2d)
	if not is_physics_processing(): set_process(true)

func take_damage(damage_value: float) -> void :
	if damage_value > 0 and not _death_started:
		AudioManager.play_enemy_hurt()
		_blink_on_hit()
	_apply_health_loss(_resolved_damage(damage_value))

func _apply_health_loss(dealt: float, death_direction: Vector2 = Vector2.ZERO) -> void :
	if _death_started:
		return
	health -= dealt
	if health <= 0:
		_death_started = true
		whip_root_left = 0.0
		if summon_grip != null: summon_grip.detach()
		if blade_ice != null: blade_ice.release(self)
		var feedback: = JUICE.find(self)
		if feedback != null:
			var force := death_direction
			if force.is_zero_approx():
				force = _airflow_velocity if _airflow_left>0 else (_blast_velocity if _blast_left>0 else (_gravity_velocity if _gravity_left>0 else Vector2.ZERO))
			feedback.death_stains.splat(global_position,death_stain_color,force,body_scale)
			if _has_action_art:
				feedback.defeats.capture(sprite_2d, ArtAction.DEFEAT * 4)
			feedback.kill(global_position, base_modulate, is_elite)
		spaw_icon()
		remove_from_group("EnemyGroup")
		death_signal.emit()
		queue_free()

func show_damage_text(damage_value: float, status_damage: bool = false, critical: bool = false, visual_effect: StringName = &"") -> void :
	var owner: = _game_owner()
	var container: Node = owner.effect_container if owner != null else get_tree().get_first_node_in_group("effect_container")
	if container == null or not FEEDBACK_BUDGET.allow_popup(get_tree()):
		return
	var d = damage_text.instantiate()
	container.add_child(d)
	d.position = self.position
	d.show_damage(str(int(floor(damage_value))), self.global_position, 0, 0, status_damage, critical, visual_effect)

func spaw_icon() -> void :
	var game: = _game_owner()
	if game == null:
		return
	game.spawn_xp_coin(global_position, 5 if is_elite else 2)

func _surface_ice() -> float:
	var owner := _game_owner()
	return owner.weather.surface.ice_amount() if owner != null and owner.get("weather") != null else 0.0

func _apply_environment_motion(delta: float, previous_velocity: Vector2) -> void:
	# Never drift a committed attack away from its telegraph or break contact recovery.
	if is_dashing or dash_windup>0 or slam_windup>0 or slam_time_left>0 or shot_windup>0 or contact_recovery_left>0 or is_frozen(): return
	if tactical_ai != null and tactical_ai.committed: return
	# Cache the run-owned node, never its forces. Weather can change mid-step.
	if not is_instance_valid(_motion_surface):
		var owner := _game_owner()
		if owner == null or owner.get("weather") == null: return
		_motion_surface = owner.weather.surface
	var ice: float = _motion_surface.ice_amount()
	var desired := velocity
	if _motion_surface.wind != Vector2.ZERO:
		desired += _motion_surface.wind_velocity(0.75 * crowd_control_scale())
	elif ice <= 0:
		return
	if ice > 0 and _airflow_left<=0 and _blast_left<=0 and _gravity_left<=0:
		velocity = previous_velocity.move_toward(desired,lerpf(900.0,180.0,ice)*delta)
	else:
		velocity = desired

func catch_blood_vortex(source: Node2D) -> bool:
	if _death_started: return false
	blood_vortex_source = source
	_cancel_controlled_attack()
	return true

func bind_ghost() -> bool:
	if _death_started: return false
	ghost_bound = true
	clear_terrain_impulse()
	_cancel_controlled_attack()
	return true

func encase_in_blade_ice(ice: RefCounted) -> bool:
	if _death_started or blade_ice != null: return false
	blade_ice = ice
	clear_terrain_impulse()
	_cancel_controlled_attack()
	return true

func _exit_tree() -> void:
	if blade_ice != null: blade_ice.release(self)

func apply_whip_root(seconds: float) -> bool:
	if _death_started or pocket_rolling or seconds <= 0.0: return false
	whip_root_left = maxf(whip_root_left, seconds)
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	if is_dashing or dash_windup > 0.0 or slam_windup > 0.0 or slam_time_left > 0.0:
		_cancel_controlled_attack()
	return true

func apply_electric_stun(seconds: float) -> void:
	if _death_started: return
	electric_stun_left = maxf(electric_stun_left,clampf(seconds,0,1))
	clear_terrain_impulse()
	_cancel_controlled_attack()

func _cancel_controlled_attack() -> void:
	_strike_left = 0.0
	_finish_dash()
	shot_windup = 0
	slam_windup = 0
	slam_time_left = 0
	clear_airflow()
	clear_gravity_pull()
	_blast_left = 0
	knockback = Vector2.ZERO
	velocity = Vector2.ZERO
	attack_timer = maxf(attack_timer,0.5)
	if tactical_ai != null:
		var owner := _game_owner()
		if tactical_ai.slot != null and owner != null: owner.enemy_attacks.cancel(tactical_ai.slot,self)
		tactical_ai.slot = null
		tactical_ai.committed = false
		tactical_ai.recovery = 0.5
	queue_redraw()

func _tick_electric_stun(delta: float) -> bool:
	if electric_stun_left<=0: return false
	electric_stun_left = maxf(0,electric_stun_left-delta)
	velocity = Vector2.ZERO
	return true

func apply_terrain_impulse(push: Vector2) -> void:
	if _death_started or summon_grip != null: return
	_cancel_controlled_attack()
	terrain_impulse.start(push*crowd_control_scale()*(1.0+0.3*_surface_ice()),0.28,lerpf(42,32,clampf(body_scale-1,0,1)))
	set_process(true)

func _tick_environment_control(delta: float) -> bool:
	if whip_root_left > 0.0: whip_root_left = maxf(0.0, whip_root_left - delta)
	var stunned := electric_stun_left > 0 and _tick_electric_stun(delta)
	if blade_ice != null:
		blade_ice.tick(self, delta)
		velocity = Vector2.ZERO
		return true
	if ghost_bound or summon_grip != null:
		velocity = Vector2.ZERO
		return true
	if terrain_impulse.left > 0 and terrain_impulse.tick(self,delta): return true
	if not stunned and is_instance_valid(blood_vortex_source):
		blood_vortex_source.pull_body(self, delta, crowd_control_scale())
		return true
	return stunned

func _tick_airborne_visual(delta: float) -> void:
	if _death_started:
		terrain_impulse.clear()
		set_process(false)
		return
	terrain_impulse.advance_visual(delta)
	_apply_move_juice(0)

	queue_redraw()

func clear_terrain_impulse() -> void:
	terrain_impulse.clear()
	if is_instance_valid(sprite_2d) and not _death_started: _apply_move_juice(0)
	set_process(_hit_flash_left>0)

func travel_through_portal(exit: Vector2, direction: Vector2) -> bool:
	if _death_started or is_elite or has_method("configure_guardian") or has_method("vulnerable"): return false
	if summon_grip != null or blade_ice != null or ghost_bound or blood_vortex_source != null: return false
	var arrival := global_transform
	arrival.origin = exit
	if test_move(arrival,Vector2.ZERO,null,0.08,true): return false
	global_position = exit
	reset_physics_interpolation()
	apply_terrain_impulse(direction*420)
	return true

func _ordinary_theme_target() -> bool:
	return not (_death_started or is_elite or has_method("configure_guardian") or has_method("vulnerable"))

func solar_blind(seconds: float) -> bool:
	if not _ordinary_theme_target(): return false
	if solar_blind_left <= 0:
		solar_heading = velocity.normalized()
		if solar_heading.is_zero_approx(): solar_heading = global_position.direction_to(player_reference.global_position)
	_cancel_controlled_attack()
	solar_blind_left = maxf(solar_blind_left,seconds)
	return true

func pocket_shrink(seconds: float) -> bool:
	if not _ordinary_theme_target() or pocket_rolling: return false
	pocket_small_left = maxf(pocket_small_left,seconds)
	_apply_body_scale()
	return true

func pocket_restore() -> void:
	pocket_small_left = 0
	_apply_body_scale()

func pocket_launch(big: bool) -> bool:
	if whip_root_left > 0.0: return false
	if summon_grip != null or not _ordinary_theme_target() or pocket_rolling or ghost_bound or blade_ice != null or blood_vortex_source != null: return false
	_cancel_controlled_attack()
	clear_terrain_impulse()
	pocket_enemy_mask = get_collision_mask_value(4)
	set_collision_mask_value(4,false)
	pocket_rolling = true
	pocket_big = big
	pocket_sprite_visible = sprite_2d.visible
	sprite_2d.hide()
	_apply_body_scale()
	return true

func pocket_land() -> void:
	if not pocket_rolling: return
	pocket_rolling = false
	set_collision_mask_value(4,pocket_enemy_mask)
	pocket_big = false
	sprite_2d.visible = pocket_sprite_visible
	_apply_body_scale()
