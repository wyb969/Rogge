extends CharacterBody2D
## A separate hitbox lets the mirror's weapons hit the real player without
## exposing them to their own attacks or adding them to the enemy population.

const BURN_INTERVAL := 0.45

# Crowd motion is applied to the player's collider, never to the hitbox.
# A fresh scan replaces the previous force instead of stacking velocities.
class Push:
	var speed := Vector2.ZERO
	var left := 0.0

	func start(push: Vector2, seconds: float) -> void:
		speed = push
		left = seconds

	func step(delta: float, decay := true) -> Vector2:
		if left <= 0.0: return Vector2.ZERO
		var elapsed := minf(delta, left)
		left -= elapsed
		if not decay: return speed * elapsed
		var falloff := exp(-5.0 * elapsed)
		var distance := speed * ((1.0 - falloff) / 5.0)
		speed *= falloff
		return distance

var host: Node
var victim: CharacterBody2D
var summon_taunter: Node2D
var summon_shred := 0.0
var summon_grabber: Node2D
var summon_grip: RefCounted
var sprite_2d: AnimatedSprite2D
var health: float:
	get: return victim.player_health if is_instance_valid(victim) else 0.0
var whip_root_left: float:
	get: return victim.whip_root_left if not _closed and is_instance_valid(victim) else 0.0
	set(seconds):
		if not _closed and is_instance_valid(victim) and victim.mirror_status == self:
			victim.whip_root_left = seconds
var electric_stun_left: float:
	get: return victim.electric_stun_left if not _closed and is_instance_valid(victim) else 0.0
var _accepted_hit_frame := -1
var movement_scale: float:
	get:
		if whip_root_left > 0.0 or electric_stun_left > 0.0: return 0.0
		if summon_grip != null or blade_ice != null or ghost_bound or is_instance_valid(blood_vortex_source): return 0.0
		if pocket_rolling or solar_blind_left > 0.0: return 0.0
		if _blast.left > 0.0 or _airflow.left > 0.0: return 0.0
		return status_move_scale()
var solar_blind_left := 0.0
var solar_heading := Vector2.ZERO
var pocket_small_left := 0.0
var pocket_rolling := false
var pocket_big := false
var _sprite_was_visible := true
var _unshrunk_scale := Vector2.ONE
var ghost_bound := false
var blade_ice: RefCounted
var blood_vortex_source: Node2D
var freeze_time := 0.0
var freeze_slow := 0.5
var poison_slow := 1.0
var burn_stacks := 0
var burn_dps := 2.0
var burn_tick := 0.0
var _poison_tint := Color.WHITE
var _base_tint := Color.WHITE
var _airflow := Push.new()
var _gravity := Push.new()
var _blast := Push.new()
var _launched := false
var _closed := false
var _shape := CollisionShape2D.new()

func configure(owner_host: Node, player: CharacterBody2D) -> void:
	host = owner_host
	victim = player
	sprite_2d = victim.animated_sprite_2d
	_base_tint = sprite_2d.self_modulate
	collision_layer = CombatTargets.MIRROR_LAYER
	collision_mask = 0
	top_level = true
	global_position = victim.global_position
	var circle := CircleShape2D.new()
	circle.radius = 13.0
	_shape.shape = circle
	add_child(_shape)
	add_to_group(&"mirror_target")

func vulnerable() -> bool:
	return not _closed and is_instance_valid(host) and is_instance_valid(host.boss) \
		and host.boss.vulnerable() and health > 0.0 \
		and not victim.is_dash_invulnerable() and not victim.arsenal_shield_active

func _summon_pilot() -> CharacterBody2D:
	return null

func _summon_can_grab() -> bool:
	return vulnerable() and not victim.movement_locked and not pocket_rolling

func _summon_capture() -> Node2D:
	# The grab needs the real sprite for deformation even during paralysis.
	host.arcane_weapons.whips.release_zap_art(self)
	_cancel_push()
	victim.clear_terrain_impulse()
	solar_blind_left = 0.0
	return sprite_2d

func _summon_place(pos: Vector2) -> void:
	if not vulnerable() or victim.movement_locked:
		summon_grip.detach()
		return
	victim.move_and_collide(pos - victim.global_position)
	global_position = victim.global_position

func _physics_process(delta: float) -> void:
	if not is_instance_valid(victim):
		close()
		return
	global_position = victim.global_position
	if summon_grip != null and (not vulnerable() or victim.movement_locked): summon_grip.detach()
	if summon_taunter != null and (not is_instance_valid(summon_taunter) or not summon_taunter.bastion_alive()):
		summon_taunter = null
		summon_shred = 0.0
	if pocket_small_left > 0.0:
		if pocket_small_left <= delta: pocket_restore()
		else: pocket_small_left -= delta
	if victim.is_dash_invulnerable() or victim.arsenal_shield_active:
		solar_blind_left = 0.0
		pocket_land()
	if freeze_time > 0.0:
		freeze_time = maxf(0.0, freeze_time - delta)
		if freeze_time <= 0.0: _update_tint()
	if burn_stacks > 0:
		burn_tick += delta
		if burn_tick >= BURN_INTERVAL:
			# Start each interval from the actual impact, just as enemy_shell
			# does. Carrying the remainder can land inside the last hurt lock.
			burn_tick = 0.0
			if vulnerable(): victim.receive_attack(burn_stacks * burn_dps * BURN_INTERVAL * host.variety.wildfire.multiplier, host.boss)
			if _closed: return # A lethal tick ends the trial synchronously.
			burn_stacks -= 1
			if burn_stacks == 0:
				burn_dps = 2.0
				_update_tint()
	if blade_ice != null:
		blade_ice.tick(self, delta)
		return
	if summon_grip != null or ghost_bound or pocket_rolling or whip_root_left > 0.0 or electric_stun_left > 0.0: return
	var motion := _airflow.step(delta) + _gravity.step(delta, false)
	if _blast.left > 0.0: motion = _blast.step(delta)
	if not vulnerable() or victim.movement_locked or victim.terrain_impulse.left > 0.0: return
	if is_instance_valid(blood_vortex_source):
		blood_vortex_source.pull_body(victim, delta, 1.0)
	elif not motion.is_zero_approx():
		victim.move_and_collide(motion)
	elif solar_blind_left > 0.0:
		var elapsed := minf(delta, solar_blind_left)
		solar_blind_left -= elapsed
		victim.move_and_collide(solar_heading * victim.effective_move_speed() * status_move_scale() * elapsed)
	elif is_instance_valid(summon_taunter):
		# A human retains directional control and dash immunity. Even a
		# starting hero can run against the tow without buying speed.
		var offset: Vector2 = summon_taunter.bastion_position() - victim.global_position
		if offset.length_squared() > 24.0 * 24.0:
			victim.move_and_collide(offset.limit_length(minf(42.0, victim.effective_move_speed() * 0.32) * delta))
	global_position = victim.global_position

func status_move_scale() -> float:
	return minf(freeze_slow if is_frozen() else 1.0, poison_slow)

func solar_blind(seconds: float) -> bool:
	if not vulnerable() or victim.movement_locked: return false
	if solar_blind_left <= 0.0:
		solar_heading = victim.velocity.normalized()
		if solar_heading.is_zero_approx(): solar_heading = global_position.direction_to(host.player.global_position)
	solar_blind_left = maxf(solar_blind_left, seconds)
	_cancel_push()
	return true

func _cancel_push() -> void:
	clear_airflow()
	clear_blast_impulse()
	clear_gravity_pull()
	victim.velocity = Vector2.ZERO

func pocket_shrink(seconds: float) -> bool:
	if not vulnerable() or pocket_rolling or seconds <= 0.0: return false
	if pocket_small_left <= 0.0:
		# Scale the rendered hero and this local hitbox, never the player's
		# pickup collider, health bar or the shared hero animation resources.
		_unshrunk_scale = victim._visual_base_scale
		victim._visual_base_scale = _unshrunk_scale * 0.5
		if summon_grip != null: summon_grip.resize(0.5)
		else: sprite_2d.scale = victim._visual_base_scale
		_shape.scale = Vector2.ONE * 0.5
	pocket_small_left = maxf(pocket_small_left, seconds)
	return true

func pocket_restore() -> void:
	if pocket_small_left <= 0.0: return
	pocket_small_left = 0.0
	if not pocket_big: _shape.scale = Vector2.ONE
	if is_instance_valid(victim) and is_instance_valid(sprite_2d):
		victim._visual_base_scale = _unshrunk_scale
		if summon_grip != null: summon_grip.resize(2.0)
		else: sprite_2d.scale = _unshrunk_scale

func pocket_launch(big: bool) -> bool:
	if summon_grip != null or not vulnerable() or victim.movement_locked or pocket_rolling: return false
	if ghost_bound or blade_ice != null or is_instance_valid(blood_vortex_source): return false
	_cancel_push()
	victim.clear_terrain_impulse()
	pocket_rolling = true
	pocket_big = big
	if big: _shape.scale = Vector2.ONE * 1.8
	# Never memorize a temporary hidden state as the post-landing pose.
	host.arcane_weapons.whips.release_zap_art(self)
	_sprite_was_visible = sprite_2d.visible
	sprite_2d.hide()
	return true

func pocket_roll(motion: Vector2) -> bool:
	# The real body owns map collisions. Stop the roller immediately on a
	# wall, a dash or a competing control effect.
	if not pocket_rolling or not vulnerable() or victim.movement_locked: return true
	if ghost_bound or blade_ice != null or is_instance_valid(blood_vortex_source): return true
	var obstacle := victim.move_and_collide(motion)
	global_position = victim.global_position
	return obstacle != null

func pocket_land() -> void:
	if not pocket_rolling: return
	pocket_rolling = false
	pocket_big = false
	_shape.scale = Vector2.ONE * (0.5 if pocket_small_left > 0.0 else 1.0)
	if is_instance_valid(sprite_2d): sprite_2d.visible = _sprite_was_visible

func travel_through_portal(exit: Vector2, direction: Vector2) -> bool:
	if summon_grip != null or not vulnerable() or victim.movement_locked or pocket_rolling: return false
	if ghost_bound or blade_ice != null or is_instance_valid(blood_vortex_source): return false
	# Test the whole path with the player's collision mask, including thin walls.
	if victim.test_move(victim.global_transform, exit - victim.global_position): return false
	victim.global_position = exit
	global_position = exit
	victim.reset_physics_interpolation()
	reset_physics_interpolation()
	apply_terrain_impulse(direction * 420.0)
	return true

func apply_hit(hit: Dictionary) -> void:
	_accepted_hit_frame = -1
	if not vulnerable() or victim.hurt_lock > 0.0: return
	# The fan's second, status-only packet would be swallowed by the player's
	# hurt lock. Its pre-hit snapshot is included once in the direct impact.
	if hit.get("effect") == "fan_status_bonus": return
	var amount := float(hit.get("damage", 0.0))
	var final_damage: bool = hit.get("damage_is_final", false)
	if not final_damage:
		amount *= _frozen_multiplier() * host.player.roll_critical_multiplier(hit)
	if blade_ice != null:
		amount += blade_ice.break_damage(self, hit)
	amount += float(hit.get("status_echo_damage", 0.0))
	var before := health
	victim.receive_attack(amount, host.boss)
	if _closed or health <= 0.0: return
	if amount > 0.0 and hit.get("source") == host.arcane_weapons:
		_accepted_hit_frame = Engine.get_physics_frames()
	var direct: bool = not final_damage and not hit.get("from_status", false)
	if direct and health < before:
		host.player.notify_damage_dealt(before - health)
	match hit.get("effect", ""):
		"burn": apply_burn(hit)
		"freeze": apply_freeze(hit)
	if not direct: return
	var fire = host.get("molotov_controller")
	if fire != null and fire.level > 0 and randf() < fire.get_on_hit_chance():
		apply_burn({"burn_stacks": fire.get_on_hit_stacks(), "burn_dps": fire.get_burn_dps() * 0.65})
	var frost = host.freeze_controller
	if frost != null and frost.level > 0 and randf() < frost.get_on_hit_chance():
		apply_freeze({"freeze_duration": frost.get_freeze_duration(), "slow_factor": frost.get_slow_factor()})

# Whips apply damage first. The successful hit's own hurt lock permits its
# follow-up control. Strikes rejected during grace cannot refresh it.
func _accept_whip_control() -> bool:
	if not vulnerable() or victim.movement_locked or summon_grip != null or pocket_rolling: return false
	if victim.hurt_lock > 0.0 and _accepted_hit_frame != Engine.get_physics_frames(): return false
	_accepted_hit_frame = -1
	_cancel_push()
	return true

func apply_whip_root(seconds: float) -> bool:
	return seconds > 0.0 and _accept_whip_control() and victim.apply_whip_root(seconds)

func apply_electric_stun(seconds: float) -> void:
	if seconds > 0.0 and _accept_whip_control(): victim.apply_electric_stun(seconds)

func is_frozen() -> bool:
	return freeze_time > 0.0 or blade_ice != null

func _frozen_multiplier() -> float:
	if not is_frozen(): return 1.0
	var frost = host.freeze_controller
	return 1.0 + frost.get_frozen_bonus() if frost != null and frost.level > 0 else 1.0

func apply_burn(hit: Dictionary) -> void:
	if not vulnerable(): return
	burn_stacks = mini(burn_stacks + int(hit.get("burn_stacks", 1)), 10)
	burn_dps = maxf(burn_dps, float(hit.get("burn_dps", burn_dps)))
	_update_tint()

func apply_freeze(hit: Dictionary) -> void:
	if not vulnerable(): return
	freeze_time = maxf(freeze_time, float(hit.get("freeze_duration", 1.2)))
	freeze_slow = float(hit.get("slow_factor", 0.5))
	_update_tint()

func set_poison_exposure(enabled: bool, slow: float, tint: Color) -> void:
	if _closed or (enabled and not vulnerable()): return
	poison_slow = slow if enabled else 1.0
	_poison_tint = tint if enabled else Color.WHITE
	_update_tint()

func _update_tint() -> void:
	if not is_instance_valid(sprite_2d): return
	var tint := _base_tint * _poison_tint
	if freeze_time > 0.0: tint *= Color(0.55, 0.85, 1.2)
	elif burn_stacks > 0: tint *= Color(1.25, 0.55, 0.25)
	sprite_2d.self_modulate = tint

func get_status_echo_kind(poison_tick: float) -> int:
	return (1 if burn_stacks > 0 else 0) | (2 if poison_tick > 0.0 else 0)

func get_status_echo_damage(poison_tick: float) -> float:
	# Player.receive_attack applies defense and shield to the combined hit.
	return burn_stacks * burn_dps * BURN_INTERVAL * host.variety.wildfire.multiplier + poison_tick * _frozen_multiplier()

func apply_airflow(push: Vector2, seconds: float) -> void:
	if vulnerable(): _airflow.start(push.limit_length(500.0), clampf(seconds, 0.0, 0.45))

func clear_airflow() -> void:
	_airflow.left = 0.0

func apply_gravity_pull(pull: Vector2, seconds: float) -> void:
	if vulnerable(): _gravity.start(pull.limit_length(280.0), clampf(seconds, 0.0, 0.2))

func clear_gravity_pull() -> void:
	_gravity.left = 0.0

func apply_blast_impulse(push: Vector2, seconds: float) -> void:
	if vulnerable(): _blast.start(push.limit_length(480.0), clampf(seconds, 0.05, 0.35))

func clear_blast_impulse() -> void:
	_blast.left = 0.0

func bind_ghost() -> bool:
	if not vulnerable(): return false
	ghost_bound = true
	victim.clear_terrain_impulse()
	return true

func catch_blood_vortex(source: Node2D) -> bool:
	if not vulnerable(): return false
	blood_vortex_source = source
	return true

func encase_in_blade_ice(ice: RefCounted) -> bool:
	if not vulnerable() or blade_ice != null: return false
	blade_ice = ice
	victim.clear_terrain_impulse()
	return true

func apply_terrain_impulse(push: Vector2) -> void:
	if summon_grip != null or not vulnerable(): return
	victim.apply_terrain_impulse(push)
	_launched = true

func close() -> void:
	if _closed: return
	_closed = true
	if summon_grip != null: summon_grip.detach()
	summon_taunter = null
	summon_shred = 0.0
	set_physics_process(false)
	remove_from_group(&"mirror_target")
	_shape.set_deferred("disabled", true)
	collision_layer = 0
	if blade_ice != null: blade_ice.release(self)
	solar_blind_left = 0.0
	pocket_land()
	pocket_restore()
	ghost_bound = false
	blood_vortex_source = null
	# Electricity can also belong to terrain. Only release the mirror's roots.
	if is_instance_valid(victim) and (victim.mirror_status == self or victim.mirror_status == null):
		victim.whip_root_left = 0.0
	clear_airflow()
	clear_blast_impulse()
	clear_gravity_pull()
	if _launched and is_instance_valid(victim): victim.clear_terrain_impulse()
	freeze_time = 0.0
	burn_stacks = 0
	burn_tick = 0.0
	poison_slow = 1.0
	_poison_tint = Color.WHITE
	_update_tint()

func _exit_tree() -> void:
	close()
