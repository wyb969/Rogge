extends CharacterBody2D
const FATE_DAMAGE := preload("res://script/fate_damage.gd")
const DANGER_ART := preload("res://script/danger_art.gd")
@export var player: CharacterBody2D
@onready var rush_timer: Timer = $RushTimer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var base_sprite_position: Vector2 = $Sprite2D.position
@onready var health_bar: ProgressBar = $HealthBar
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

signal boss_defeated

# A live reversal only replaces approach decisions. The original AI's attack
# states, telegraphs, hit tests, armor and damage APIs keep running.
var reversal: Node
var overdrive_multiplier := 1.0

var charge_speed: float = 600.0
var is_charging: bool = false
var charge_direction: Vector2 = Vector2.ZERO
var target_position: Vector2 = Vector2.ZERO

var health_max_value: float = 2000.0
var boss_current_health: float = 2000.0
var line: Line2D
var rush_ready_time: float = 0.6

var is_dying: bool = false
var summon_taunter: Node2D
var summon_shred := 0.0
var summon_grabber: Node2D
var summon_grip: RefCounted
var base_sprite_scale: Vector2 = Vector2(8, 8)
var sprite_tint: Color = Color.WHITE
var fight_stage: int = 1
var hurt_tween: Tween
var hitstop_token: int = 0
var last_hitstop_msec: int = 0
const HITSTOP_COOLDOWN_MSEC: = 180
var _difficulty_applied: = false
var _last_particle_msec: = -10000
var poison_slow: = 1.0
const FIRE := preload("res://script/wildfire.gd")
var burn_stacks := 0
var burn_dps := 2.0
var burn_tick := 0.0
enum ChargeState{WAIT, WARN, CHARGE, RECOVER}
const MAX_CHARGE_SECONDS: = 1.6
const MIN_CHARGE_DISTANCE: = 80.0
const CONTACT_INTERVAL: = 0.8
var charge_state: = ChargeState.WAIT
var _state_left: = 0.0
var _distance_left: = 0.0
var _contact_left: = 0.0
var _last_charge_direction: = Vector2.RIGHT
var charges_started: = 0
var _hurt_area: Area2D
var rush_feedback: Node2D
@onready var _terrain_base_position: Vector2 = $Sprite2D.position
var terrain_impulse := preload("res://script/terrain_impulse.gd").new()
var electric_stun_left := 0.0
var whip_root_left := 0.0
const CONTROL_LIMIT := 3.0
const CONTROL_IMMUNITY := 3.0
var blood_vortex_source: Node2D
var ghost_bound := false
var blade_ice: RefCounted
var control_time := 0.0
var control_immunity_left := 0.0
var warning_locked: = false
var _combo_left: = 0
var _attack_round: = 0
var _chain_warning: = false
const LOCK_SECONDS: = 0.34
var _charge_windup := 0.0

func charge_progress() -> float:
	# Damage can cross the enrage threshold mid-windup. Only the next rush
	# has a shorter fuse, so keep this cast's original duration.
	return clampf(1.0 - _state_left / maxf(0.001, _charge_windup), 0.0, 1.0)

func set_poison_exposure(active: bool, slow: float, tint: Color) -> void :
	poison_slow = slow if active and not is_control_immune() else 1.0
	if sprite_2d: sprite_2d.self_modulate = tint if active else Color.WHITE

func apply_difficulty_health(multiplier: float) -> void :

	if _difficulty_applied:
		return
	_difficulty_applied = true
	health_max_value *= multiplier
	boss_current_health = health_max_value
	health_bar.init_health(health_max_value)

func configure_stage(stage: int) -> void :
	fight_stage = maxi(stage, 1)

func get_touch_damage() -> float:
	return _raw_touch_damage() * overdrive_multiplier

func _raw_touch_damage() -> float:
	if reversal != null and fight_stage == 1: return 100.0
	return 95.0 if fight_stage >= 2 else 60.0

const BossPose := preload("res://script/boss_pose.gd")
var poses: BossPose
# Local ground registration, independent of bobbing, impact stretch and lift.
# Custom duels with their own ground marks leave this unset.
var shadow_foot_y := 0.0

func bind_poses(art: String, zoom: float, foot_y: float) -> void:
	shadow_foot_y = base_sprite_position.y + foot_y
	poses = BossPose.new()
	poses.setup(self, sprite_2d, art, zoom, foot_y)
	base_sprite_scale = sprite_2d.scale

func pose_action() -> StringName:
	if is_dying: return &"defeat"
	if summon_grip != null or ghost_bound or electric_stun_left > 0 or terrain_impulse.left > 0: return &"stun"
	return [&"approach", &"charge_warn", &"charge", &"recover"][charge_state]

func _ready() -> void :
	bind_poses("lizard", 3.55, 65)
	if fight_stage >= 2:
		health_max_value = 3600.0
		charge_speed = 760.0
		rush_ready_time = 0.42
		if rush_timer:
			rush_timer.wait_time = 0.7
		sprite_2d.scale *= 1.06
	base_sprite_scale = sprite_2d.scale
	sprite_tint = sprite_2d.modulate
	_setup_health_bar()
	health_bar.init_health(health_max_value)
	boss_current_health = health_max_value

	line = Line2D.new()
	line.width = 1.2
	line.default_color = Color(1.0, 0.28, 0.24, 0.7)
	line.top_level = true
	line.z_index = 3
	add_child(line)
	line.global_transform = Transform2D.IDENTITY
	line.add_point(Vector2.ZERO)
	line.add_point(Vector2.ZERO)
	line.hide()
	rush_feedback = preload("res://script/boss_rush_feedback.gd").new()
	rush_feedback.boss = self
	add_child(rush_feedback)
	rush_timer.wait_time = 1.4

func enraged() -> bool:
	return boss_current_health <= health_max_value * 0.72

func warning_duration() -> float:
	if reversal != null: return 0.44 if _chain_warning else 0.34
	if _chain_warning: return 1.3
	return 0.72 if enraged() else 0.86

func lock_seconds() -> float:

	return 1.1 if _chain_warning else LOCK_SECONDS

func _summon_pilot() -> CharacterBody2D:
	return player

func _summon_can_grab() -> bool:
	return not is_dying and boss_current_health > 0 and not is_control_immune() and is_in_group("EnemyGroup")

func _summon_capture() -> Node2D:
	# End a pending hit deformation before the claw records the rest pose.
	if hurt_tween != null and hurt_tween.is_valid():
		hurt_tween.kill()
		sprite_2d.scale = base_sprite_scale
		sprite_2d.modulate = sprite_tint
	clear_terrain_impulse()
	_cancel_controlled_attack()
	return sprite_2d

func _summon_place(pos: Vector2) -> void:
	# Stage bosses have a terrain mask. Preserve solid boundaries, but no
	# collider scale, layer, warning, or damage redirection belongs to the arm.
	if collision_mask == 0:
		global_position = pos
	else:
		move_and_collide(pos - global_position)

func _drawn_to_bastion() -> bool:
	return is_instance_valid(summon_taunter) and summon_taunter.bastion_alive()

func _prey_position() -> Vector2:
	return summon_taunter.bastion_position() if _drawn_to_bastion() else player.global_position

func _strike_prey(amount: float) -> void:
	amount *= overdrive_multiplier
	if _drawn_to_bastion():
		summon_taunter.hurt_bastion(amount)
	else:
		player.receive_attack(amount, self)

func _aim_charge() -> void :
	var direction: Vector2 = _prey_position() - global_position
	charge_direction = direction.normalized() if direction.length_squared() > 0.001 else _last_charge_direction
	_last_charge_direction = charge_direction
	_distance_left = clampf(direction.length() + 60, MIN_CHARGE_DISTANCE, 420)
	target_position = global_position + charge_direction * _distance_left
	update_facing_direction(target_position)
	_position_warning_line(target_position)
	if rush_feedback != null: rush_feedback.path_changed()

func _position_warning_line(target: Vector2) -> void:
	var offset: Vector2 = rush_feedback.center_offset if rush_feedback != null else Vector2.ZERO
	line.set_point_position(0, global_position + offset)
	line.set_point_position(1, target + offset)

func _death_stain_kind() -> StringName:
	return &"charger_boss"

func _setup_health_bar() -> void :
	health_bar.z_index = 20
	health_bar.visible = true
	health_bar.show_percentage = false

	var bar_size: = Vector2(140.0, 12.0)
	health_bar.position = Vector2( - bar_size.x * 0.5, -110.0)
	health_bar.size = bar_size
	health_bar.scale = Vector2.ONE
	health_bar.modulate = Color.WHITE

func _process(delta: float) -> void :
	if is_dying:
		return
	_sync_outline_frame_uv()
	_tick_terrain_visual(delta,_terrain_base_position)

func deals_own_contact() -> bool:
	return true

func suspend_feedback() -> void :
	burn_stacks = 0
	burn_dps = 2.0
	burn_tick = 0.0
	_reset_control_guard()
	if is_instance_valid(line): line.hide()
	if is_instance_valid(rush_feedback): rush_feedback.reset()

func _physics_process(delta: float) -> void :
	if is_dying or not is_instance_valid(player) or player.player_health <= 0 or get_tree().paused: return
	if _tick_environment_control(delta): return
	_contact_left = maxf(0, _contact_left - delta)
	match charge_state:
		ChargeState.WAIT:
			if reversal != null:
				reversal.command(self)
				if charge_state == ChargeState.WAIT:
					animation_player.play("walk" if velocity.length_squared()>1 else "idle")
				return
			update_facing_direction(_prey_position())
			velocity = Vector2.ZERO
			if not rush_timer.is_stopped():
				var offset: = _prey_position() - global_position
				velocity = offset.normalized() * (72 if enraged() else 58) * poison_slow if offset.length() > 135 else offset.normalized().orthogonal() * 22 * poison_slow
				if is_instance_valid(player.environment): velocity += player.environment.surface.wind_velocity(0.3)
				move_and_collide(velocity * delta)
			var animation: StringName = &"walk" if velocity.length_squared() > 1.0 else &"idle"
			if animation_player.current_animation != animation or not animation_player.is_playing():
				animation_player.play(animation)
		ChargeState.WARN:
			_state_left = maxf(0, _state_left - delta)
			if not warning_locked:
				_aim_charge()
				if _state_left <= lock_seconds():
					warning_locked = true
					AudioManager.attacks.warn(1)
			if _state_left <= 0: start_moving_charge()
		ChargeState.CHARGE:
			var step: = minf(maxf(delta, 0), _state_left)
			_state_left = maxf(0, _state_left - delta)
			var speed: = charge_speed * (1.12 if enraged() else 1.0)
			velocity = charge_direction * speed
			var distance: = minf(_distance_left, speed * step)
			var before: = global_position
			var collision: = move_and_collide(charge_direction * distance)
			_try_charge_sweep(before, global_position)
			_distance_left = maxf(0, _distance_left - distance)
			if collision != null or _distance_left <= 0.001 or _state_left <= 0:
				stop_charge()
		ChargeState.RECOVER:
			if reversal != null: reversal.walk(self,0.55)
			else: update_facing_direction(_prey_position())
			_state_left = maxf(0, _state_left - delta)
			if _state_left <= 0:
				charge_state = ChargeState.WAIT
				if _combo_left > 0:
					_combo_left -= 1
					start_charge_attack(true)
				elif reversal == null:
					rush_timer.wait_time = 1.4
					rush_timer.start()
	_try_contact_damage()

func _try_contact_damage() -> void :
	if charge_state != ChargeState.CHARGE or _drawn_to_bastion(): return
	if _contact_left > 0 or player.is_dash_invulnerable() or player.hurt_lock > 0: return
	if not is_instance_valid(_hurt_area): _hurt_area = player.get_node_or_null("Area2D")
	if _hurt_area != null and _hurt_area.overlaps_body(self):
		player.receive_attack(get_touch_damage(), self)
		_contact_left = CONTACT_INTERVAL

func _try_charge_sweep(before: Vector2, after: Vector2) -> void :
	if _contact_left > 0 or (not _drawn_to_bastion() and (player.is_dash_invulnerable() or player.hurt_lock > 0)): return
	if rush_feedback != null and rush_feedback.sweep_hits(before, after, _prey_position()):
		_strike_prey(_raw_touch_damage())
		_contact_left = CONTACT_INTERVAL

func start_charge_attack(chained: bool = false) -> void :
	if summon_grip != null or ghost_bound or blood_vortex_source != null or electric_stun_left > 0 or whip_root_left > 0: return
	if is_dying or not is_instance_valid(player) or player.player_health <= 0 or charge_state != ChargeState.WAIT:
		return
	rush_timer.stop()
	_chain_warning = chained
	if not chained:
		_attack_round += 1
		_combo_left = 1 if enraged() and _attack_round % 2 == 0 else 0
	warning_locked = false
	animation_player.play("idle")
	_aim_charge()
	show_warning_line_and_then_charge(target_position)

func update_facing_direction(target_pos: Vector2) -> void :
	var offset_x := target_pos.x - global_position.x
	if absf(offset_x) > 1.0:
		sprite_2d.flip_h = offset_x < 0.0

func show_warning_line_and_then_charge(target_pos: Vector2) -> void :
	if is_dying:
		return
	_position_warning_line(target_pos)
	# Retain the two aim points for diagnostics. Only the cue painter is visible.
	line.hide()
	charge_state = ChargeState.WARN
	_state_left = warning_duration()
	_charge_windup = _state_left

func start_moving_charge() -> void :
	if is_dying or charge_state != ChargeState.WARN:
		return
	line.hide()
	if rush_feedback != null: rush_feedback.clear_warning()
	charge_state = ChargeState.CHARGE
	_state_left = MAX_CHARGE_SECONDS
	is_charging = true
	charges_started += 1
	update_facing_direction(global_position + charge_direction * MIN_CHARGE_DISTANCE)
	AudioManager.attacks.release(1)
	animation_player.play("chase")

func stop_charge() -> void :
	if is_dying or charge_state != ChargeState.CHARGE:
		return
	is_charging = false
	animation_player.play("idle")
	velocity = Vector2.ZERO
	if reversal == null and is_instance_valid(player): update_facing_direction(_prey_position())
	charge_state = ChargeState.RECOVER
	_state_left = 0.34 if _combo_left > 0 else (0.8 if enraged() else 0.64)

func set_player(player_var: Node2D) -> void :
	player = player_var
	_hurt_area = player.get_node_or_null("Area2D")

func _on_rush_timer_timeout() -> void :
	if reversal != null: return
	if is_dying or not player:
		return
	start_charge_attack()

func _burn_owner() -> Node:
	var run := player.get_parent() if is_instance_valid(player) else null
	return run if run != null and run.get("variety") != null else null

func apply_burn(data: Dictionary) -> void:
	if is_dying or (has_method("vulnerable") and not call("vulnerable")): return
	burn_stacks = mini(10, burn_stacks + int(data.get("burn_stacks", 1)))
	burn_dps = maxf(burn_dps, data.get("burn_dps", burn_dps))

func _tick_burn(delta: float) -> bool:
	if burn_stacks <= 0 or is_dying: return false
	burn_tick += delta
	if burn_tick < FIRE.TICK: return false
	burn_tick = 0.0
	var run := _burn_owner()
	var raw := burn_dps
	var amount := _burn_damage()
	burn_stacks -= 1
	if burn_stacks == 0: burn_dps = 2.0
	# Dispatch through the actual encounter so guards and vulnerability still apply.
	apply_hit({"damage": amount, "effect": "burn_tick", "visual_effect": "burn", "from_status": true})
	if is_dying and run != null: run.variety.wildfire.burned_down(global_position, raw)
	return is_dying

func get_status_echo_kind(poison_tick: float) -> int:
	return (1 if burn_stacks > 0 else 0) | (2 if poison_tick > 0.0 else 0)

func get_status_echo_damage(poison_tick: float) -> float:
	var amount := poison_tick + _burn_damage()
	return FATE_DAMAGE.echo(self, amount) if reversal == null else amount

func _burn_damage() -> float:
	var run := _burn_owner()
	var amp: float = run.variety.wildfire.multiplier if run != null else 1.0
	return burn_stacks * burn_dps * FIRE.TICK * amp

func _guard_damage(amount: float) -> float:
	return amount

func apply_hit(hit_data: Dictionary) -> void :
	_resolve_hit(hit_data, 1.0)

func _resolve_hit(hit_data: Dictionary, counter_factor: float) -> void:
	if is_dying:
		return

	var damage_is_final: bool = hit_data.get("damage_is_final", false)
	var damage_value: float = float(hit_data.get("damage", 0))
	var damage_dir: Vector2 = hit_data.get("direction", Vector2.ZERO)
	if damage_dir.length_squared() < 0.001:
		damage_dir = Vector2.RIGHT

	var critical_player: Node = player if is_instance_valid(player) else get_tree().get_first_node_in_group("player")
	var crit_multiplier := 1.0
	if not damage_is_final and critical_player != null and critical_player.has_method("roll_critical_multiplier"):
		crit_multiplier = critical_player.roll_critical_multiplier(hit_data)
	damage_value *= crit_multiplier
	var shatter := 0.0
	if blade_ice != null: shatter = blade_ice.break_damage(self, hit_data)
	var factor := counter_factor
	if shatter > 0.0:
		factor = (damage_value * counter_factor + shatter) / (damage_value + shatter)
		damage_value += shatter
	if not damage_is_final:
		# Bosses have burst guards, not enemy_shell's flat defense field.
		# Apply vulnerability before the encounter guard, never to final hits.
		if summon_shred > 0 and _drawn_to_bastion(): damage_value *= 1.0 + summon_shred
		# Feed the same raw burst into the adaptive guard regardless of the
		# counter. Apply the exact matchup bonus only to the triggering attack,
		# leaving the ice break as its own elemental component.
		damage_value = _guard_damage(damage_value) * factor
		if reversal != null and reversal.braced(self): damage_value *= 0.5
	# Keep guard pressure tied to raw damage. A piloted boss is on the
	# human side and must never receive the player's execution or bonus.
	if reversal == null:
		damage_value = FATE_DAMAGE.resolve(self, damage_value, boss_current_health, health_max_value, damage_is_final)
	var critical := crit_multiplier > 1.0
	var status_damage := preload("res://script/demage_text.gd").is_status_hit(hit_data)
	if damage_value > 0 and not hit_data.get("from_status", false):
		AudioManager.play_enemy_hurt(hit_data.get("impact_sound", &"body"))
	boss_current_health = max(0.0, boss_current_health - damage_value)
	if boss_current_health > 0.0:
		if hit_data.get("effect", "") == "burn": apply_burn(hit_data)
		if not damage_is_final and not hit_data.get("from_status", false):
			var run := _burn_owner()
			if run != null:
				var bottle: Node = run.molotov_controller
				if bottle.level > 0 and randf() < bottle.get_on_hit_chance():
					apply_burn({"burn_stacks": bottle.get_on_hit_stacks(), "burn_dps": bottle.get_burn_dps() * 0.65})
	if reversal != null and damage_value > 0: reversal.body_hurt(self,damage_value)
	if damage_value > 0 and (status_damage or critical):
		_show_damage_number(damage_value, status_damage, critical, StringName(hit_data.get("visual_effect", hit_data.get("effect", ""))))
	if health_bar:
		health_bar.visible = true
		health_bar.set_health(boss_current_health)
	if not hit_data.get("from_status", false) and not damage_is_final and damage_value > 0.0:
		var steal_target: Node = player if is_instance_valid(player) else get_tree().get_first_node_in_group("player")
		if steal_target != null and steal_target.has_method("notify_damage_dealt"):
			steal_target.notify_damage_dealt(damage_value)

	play_hit_feedback(damage_dir.normalized(),damage_value > 0 and not hit_data.get("from_status",false),hit_data.get("hitstop",true))

	if boss_current_health <= health_max_value * 0.72:
		rush_ready_time = 0.25
		_apply_phase2_outline()

	if boss_current_health <= 0.0:
		var feedback := preload("res://script/combat_feedback.gd").find(self)
		if feedback != null:
			var pigment: Color = preload("res://script/death_stains.gd").color_for(_death_stain_kind())
			feedback.death_stains.splat(global_position,pigment,hit_data.get("direction",Vector2.ZERO),1.8)
		await start_defeat_sequence()

func _show_damage_number(amount: float, status_damage: bool, critical: bool, visual_effect: StringName = &"") -> void :
	if not preload("res://script/feedback_budget.gd").allow_popup(get_tree()): return
	var feedback: = preload("res://script/combat_feedback.gd").find(self)
	var container: Node = feedback.get_parent().effect_container if feedback != null else get_parent()
	var popup: Node = preload("res://scenes/damage_text.tscn").instantiate()
	container.add_child(popup)
	popup.global_position = global_position
	popup.show_damage(str(int(floor(amount))), global_position, 0, 0, status_damage, critical, visual_effect)

func _apply_phase2_outline() -> void :

	if sprite_2d == null:
		return
	if not (sprite_2d.material is ShaderMaterial):
		sprite_2d.material = preload("res://shaders/rainbow_outline.tres").duplicate()
	_sync_outline_frame_uv()

func _sync_outline_frame_uv() -> void :
	if sprite_2d == null or not (sprite_2d.material is ShaderMaterial):
		return
	var mat: ShaderMaterial = sprite_2d.material
	var hf: = maxi(1, sprite_2d.hframes)
	var vf: = maxi(1, sprite_2d.vframes)
	var frame: = sprite_2d.frame
	var col: = frame % hf
	var row: = int(frame / hf) % vf
	var fw: = 1.0 / float(hf)
	var fh: = 1.0 / float(vf)
	mat.set_shader_parameter("frame_uv_rect", Vector4(float(col) * fw, float(row) * fh, fw, fh))

func play_hit_feedback(hit_dir: Vector2, impact: bool = true, hitstop: bool = true) -> void :
	# Status ticks and absorbed hits already own their damage numbers. Avoid
	# rebuilding the squash tween and two bursts for every laser/poison tick.
	if not impact: return
	if poses: poses.hurt_left = 0.18
	var feedback := preload("res://script/combat_feedback.gd").find(self)
	var now := Time.get_ticks_msec()
	if now - _last_particle_msec >= 80:
		_last_particle_msec = now
		if feedback != null:
			feedback.hit(global_position,hit_dir,true)
			feedback.spray(global_position,-hit_dir,Color(1,0.95,0.75),14,220)
		_play_hit_deform(hit_dir)
	if feedback != null:
		feedback.impact_feedback.pulse(self,sprite_2d,false,false)
		if hitstop: _request_hitstop(0.42,0.022)

func _play_hit_deform(hit_dir: Vector2) -> void :
	if summon_grip != null: return
	if hurt_tween != null and hurt_tween.is_valid():
		hurt_tween.kill()

	sprite_2d.modulate = Color(1.45, 1.45, 1.35)
	var squash: = Vector2(
		base_sprite_scale.x * (1.0 + absf(hit_dir.x) * 0.18), 
		base_sprite_scale.y * (1.0 - absf(hit_dir.x) * 0.1 + absf(hit_dir.y) * 0.14)
	)
	if absf(hit_dir.y) > absf(hit_dir.x):
		squash = Vector2(
			base_sprite_scale.x * (1.0 - 0.1), 
			base_sprite_scale.y * (1.0 + 0.22)
		)

	var knock_offset: = hit_dir * 6.0


	var origin: = base_sprite_position

	hurt_tween = create_tween()
	hurt_tween.set_parallel(true)
	hurt_tween.tween_property(sprite_2d, "scale", squash, 0.02).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hurt_tween.tween_property(sprite_2d, "position", origin + knock_offset, 0.02)
	hurt_tween.set_parallel(false)
	hurt_tween.tween_property(sprite_2d, "modulate", sprite_tint, 0.04)
	hurt_tween.set_parallel(true)
	hurt_tween.tween_property(sprite_2d, "scale", base_sprite_scale, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hurt_tween.tween_property(sprite_2d, "position", origin, 0.06)

func _request_hitstop(_scale: float, _duration_real: float) -> void :
	var now: = Time.get_ticks_msec()
	if now - last_hitstop_msec < HITSTOP_COOLDOWN_MSEC:
		return
	last_hitstop_msec = now

	var feedback := preload("res://script/combat_feedback.gd").find(self)
	if feedback != null: feedback.impact_feedback.request_stop()

func start_defeat_sequence() -> void :
	if is_dying:
		return
	is_dying = true
	if reversal != null:
		# The pilot owns the outcome. Emitting boss_defeated here would pay
		# the run for losing and could start an ordinary forge settlement.
		suspend_feedback()
		reversal.boss_down(self)
		return
	_reset_control_guard()
	if rush_feedback != null: rush_feedback.reset()
	var feedback: = preload("res://script/combat_feedback.gd").find(self)
	if feedback != null: feedback.reward(global_position, true)
	is_charging = false
	velocity = Vector2.ZERO
	rush_timer.stop()
	collision_shape_2d.set_deferred("disabled", true)
	animation_player.pause()

	if is_instance_valid(line):
		line.queue_free()
		line = null


	hitstop_token += 1


	if not get_tree().has_meta(&"player_death_slowmo"): Engine.time_scale = 0.06
	sprite_2d.modulate = Color(3.0, 3.0, 3.0, 1.0)
	_spawn_death_burst(28, Color(1.0, 1.0, 1.0, 1.0))
	await get_tree().create_timer(0.21, true, false, true).timeout


	if not get_tree().has_meta(&"player_death_slowmo"): Engine.time_scale = 0.2
	_play_defeat_deform()
	_spawn_death_burst(40, Color(1.0, 0.55, 0.2, 1.0))
	await get_tree().create_timer(0.77, true, false, true).timeout


	# A simultaneous player loss owns the clock and must not pay out a stage.
	if not get_tree().has_meta(&"player_death_slowmo"):
		Engine.time_scale = 1.0
		boss_defeated.emit()
	queue_free()

func _play_defeat_deform() -> void :
	if hurt_tween != null and hurt_tween.is_valid():
		hurt_tween.kill()

	hurt_tween = create_tween()
	hurt_tween.set_parallel(true)
	hurt_tween.tween_property(sprite_2d, "scale", base_sprite_scale * Vector2(1.35, 0.55), 0.17)\
	.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hurt_tween.tween_property(sprite_2d, "modulate", Color(1.0, 0.35, 0.2, 1.0), 0.13)
	hurt_tween.set_parallel(false)
	hurt_tween.tween_property(sprite_2d, "scale", base_sprite_scale * Vector2(0.35, 1.45), 0.23)\
	.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	hurt_tween.set_parallel(true)
	hurt_tween.tween_property(sprite_2d, "modulate:a", 0.0, 0.3)
	hurt_tween.tween_property(sprite_2d, "scale", base_sprite_scale * 0.15, 0.3)

func _spawn_death_burst(amount: int, color: Color) -> void :
	var feedback := preload("res://script/combat_feedback.gd").find(self)
	if feedback != null: feedback.defeat_burst(global_position,amount,color)

func catch_blood_vortex(source: Node2D) -> bool:
	if is_dying or is_control_immune() or is_in_group("trial_enemy"): return false
	blood_vortex_source = source
	_cancel_controlled_attack()
	return true

func bind_ghost() -> bool:
	if is_dying or is_control_immune(): return false
	ghost_bound = true
	clear_terrain_impulse()
	_cancel_controlled_attack()
	return true

func encase_in_blade_ice(ice: RefCounted) -> bool:
	if is_dying or is_control_immune() or is_in_group("trial_enemy") or blade_ice != null: return false
	blade_ice = ice
	clear_terrain_impulse()
	_cancel_controlled_attack()
	return true

func _exit_tree() -> void:
	if blade_ice != null: blade_ice.release(self)

func apply_whip_root(seconds: float) -> bool:
	if is_dying or seconds <= 0.0 or is_control_immune(): return false
	whip_root_left = maxf(whip_root_left, seconds)
	velocity = Vector2.ZERO
	return true

func _whip_holds_motion() -> bool:
	# The lizard only attacks by charging. Discard the locked lane rather
	# than resuming a stale sweep when the vines expire.
	if charge_state != ChargeState.RECOVER: _cancel_controlled_attack()
	return true

func apply_electric_stun(seconds: float) -> void:
	if is_dying or is_control_immune() or seconds<=0: return
	electric_stun_left = maxf(electric_stun_left,clampf(seconds,0,1))
	clear_terrain_impulse()
	_cancel_controlled_attack()

func _cancel_controlled_attack() -> void:
	velocity = Vector2.ZERO
	is_charging = false
	_combo_left = 0
	charge_state = ChargeState.RECOVER
	_state_left = 0.35
	rush_timer.stop()
	if line != null: line.hide()
	if rush_feedback != null: rush_feedback.clear_warning()
	if animation_player.active: animation_player.play("idle")

func _tick_electric_stun(delta: float) -> bool:
	if electric_stun_left<=0: return false
	electric_stun_left = maxf(0,electric_stun_left-delta)
	velocity = Vector2.ZERO
	return true

func apply_terrain_impulse(push: Vector2) -> void:
	if is_dying or summon_grip != null or is_control_immune(): return
	_cancel_controlled_attack()
	terrain_impulse.start(push*0.28,0.28,34)

func rejects_taunt() -> bool:
	return reversal != null and reversal.braced(self)

func is_control_immune() -> bool:
	return control_immunity_left > 0 or (reversal != null and reversal.braced(self))

func _reset_control_guard() -> void:
	if summon_grip != null: summon_grip.detach()
	summon_taunter = null
	summon_shred = 0.0
	blood_vortex_source = null
	ghost_bound = false
	if blade_ice != null: blade_ice.release(self)
	control_time=0
	control_immunity_left=0
	electric_stun_left=0
	whip_root_left=0
	poison_slow=1
	clear_terrain_impulse()

func _tick_environment_control(delta: float) -> bool:
	if get_tree().paused or _tick_burn(delta): return true
	var step := maxf(0,delta)
	if is_control_immune():
		control_immunity_left=maxf(0,control_immunity_left-step)
		return false
	var rooted := whip_root_left > 0.0
	var duration := maxf(whip_root_left,maxf(electric_stun_left,terrain_impulse.left))
	if rooted: whip_root_left = maxf(0.0, whip_root_left - step)
	if summon_grip != null or ghost_bound or blood_vortex_source != null: duration = maxf(duration,step)
	if blade_ice != null: duration = maxf(duration, blade_ice.left)
	if duration>0 or poison_slow<1:
		control_time+=step if poison_slow<1 else minf(step,duration)
		if control_time>=CONTROL_LIMIT-0.000001:
			control_time=0
			control_immunity_left=CONTROL_IMMUNITY
			if summon_grip != null: summon_grip.detach()
			blood_vortex_source = null
			ghost_bound = false
			if blade_ice != null: blade_ice.release(self)
			electric_stun_left=0
			whip_root_left=0
			poison_slow=1
			clear_terrain_impulse()
			return false
	else:
		control_time=0
	var stunned := _tick_electric_stun(delta)
	if blade_ice != null:
		blade_ice.tick(self, delta)
		velocity = Vector2.ZERO
		return true
	if summon_grip != null or ghost_bound:
		velocity = Vector2.ZERO
		return true
	if terrain_impulse.tick(self,delta): return true
	if not stunned and is_instance_valid(blood_vortex_source):
		blood_vortex_source.pull_body(self, delta, 0.32)
		return true
	if rooted and not stunned:
		velocity = Vector2.ZERO
		return _whip_holds_motion()
	return stunned

func _tick_terrain_visual(delta: float, base: Vector2) -> void:
	terrain_impulse.advance_visual(delta)
	sprite_2d.position = base+Vector2.UP*terrain_impulse.height()
	_sync_airborne_attachments(terrain_impulse.height())

func _sync_airborne_attachments(_height: float) -> void: pass

func clear_terrain_impulse() -> void:
	terrain_impulse.clear()
	if is_instance_valid(sprite_2d): sprite_2d.position = _terrain_base_position
	_sync_airborne_attachments(0)
