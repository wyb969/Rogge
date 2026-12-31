extends "res://script/beast_boss.gd"

enum Role{RANGED, MELEE}
const WIND_BLADE: = preload("res://scenes/wind_blade.tscn")
const ROLE_HP: = [2200.0, 2600.0]
const ROLE_NAMES: = ["苍风术隼 · 远程", "疾羽猎隼 · 近程"]
const ROLE_COLORS: = [Color(0.38, 0.78, 1.0), Color(0.98, 0.85, 0.38)]
var role: Role = Role.RANGED
var coordinator: Node
var _shots_fired: = 0
var _orbit_sign: = 1.0
var _echo := false
var _fan_axis := Vector2.RIGHT
var _blades: Array[Node2D] = []

func _death_stain_kind() -> StringName:
	return &"gale_ranged" if role == Role.RANGED else &"gale_melee"

func configure_wind_role(value: int, host: Node) -> void :
	role = value as Role
	coordinator = host
	_orbit_sign = 1.0 if role == Role.RANGED else -1.0

func boss_art_id() -> String:
	return "wind-ranged" if role == Role.RANGED else "wind-melee"

func pose_action() -> StringName:
	if is_dying: return &"defeat"
	if ghost_bound or electric_stun_left > 0 or terrain_impulse.left > 0: return &"stun"
	if state == State.WARN: return &"fan_warn" if role == Role.RANGED else &"dive_warn"
	if state == State.ACTIVE:
		if role == Role.RANGED: return &"wind_blades"
		return &"second_dive" if not dive or (phase == 2 and _extra_dives == 0) else &"dive"
	return super.pose_action()

func _ready() -> void :
	super._ready()
	health_max_value = ROLE_HP[role]
	boss_current_health = health_max_value
	health_bar.init_health(health_max_value)
	state_left = 0.36 if role == Role.RANGED else 0.72
	_update_title()
	_layout_hud()

func _update_title() -> void :
	_title.text = L10n.text(ROLE_NAMES[role]) + (" / II" if phase == 2 else " / I")
	_title.add_theme_color_override("font_color", ROLE_COLORS[role])

func _wingmate() -> Node2D:
	# The coordinator owns at most two birds. A defeated one may still
	# be playing its defeat clip for a second before it leaves this list.
	for other in coordinator._active_bosses:
		if is_instance_valid(other) and other != self and not other.is_dying and not other.is_queued_for_deletion():
			return other
	return null

func _physics_process(delta: float) -> void :
	if get_tree().paused or is_dying or not is_instance_valid(coordinator) or coordinator._run_closed or not is_instance_valid(player) or player.player_health <= 0:
		return
	if _tick_environment_control(delta): return
	if state == State.APPROACH:
		state_left -= delta
		if reversal != null:
			reversal.command(self)
			queue_redraw()
			return
		_move_in_role()
		if state_left <= 0 and global_position.distance_to(_prey_position()) <= (252.0 if role == Role.RANGED else 187.0) and coordinator.request_wind_attack(self, role):
			begin_attack()
		queue_redraw()
		return

	# A blade is a travelling projectile. Never evaluate its whole lane as
	# area damage, including when the surviving hunter borrows this move.
	if state == State.ACTIVE and not dive:
		state_left -= delta
		if state_left <= 0:
			shapes.clear()
			_finish_move()
		_update_attack_visual()
		queue_redraw()
		return
	var previous := state
	super._advance_battle(delta)
	if previous == State.WARN and state == State.ACTIVE and not dive:
		# Give the hunter its turn while the blades are still in flight.
		# At the usual 195 px standoff the central blade reaches the player
		# just before the crossing dive. Both retain their full warning.
		_active_duration = 0.10 if phase == 2 else 0.12
		state_left = _active_duration
		attack_visual.duration = state_left
		_fire_wind_blades()
	if previous == State.ACTIVE and state == State.RECOVER and not _rally:
		_finish_move()

# Read only the current running velocity at the start of a warning.
# A dash, a knockback or a summoned tank's taunt never produces a lead.
func _flight() -> Vector2:
	var motion: Vector2 = player.velocity
	if player.dashing or _drawn_to_bastion() or motion.length() < 65.0 or motion.length() > 300.0:
		return Vector2.ZERO
	return motion.limit_length(210.0)

func dive_speed() -> float:
	return 890.0 if phase == 2 else 735.0

func _dive_warning() -> float:
	# Even in phase II the 30 px lane can be exited on foot, allowing
	# 170 ms to react and normal acceleration from a standing start.
	return 0.54 if phase == 2 else 0.64

func _prepare_dive(target: Vector2) -> void:
	# Telegraph a cut across a circling runner's arc, or intercept a fleeing
	# runner ahead. Movement after this snapshot cannot change the lane.
	var motion := _flight()
	var offset := target - global_position
	var radius := offset.length()
	var point := target
	if radius > 72.0 and radius < 210.0 and absf(offset.normalized().dot(motion.normalized())) < 0.55:
		var eta := _dive_warning() + radius / dive_speed()
		point = global_position + offset.rotated(clampf(offset.cross(motion) * eta / radius / radius, -1.65, 1.65))
	else:
		for i in 3:
			var eta := _dive_warning() + global_position.distance_to(point) / dive_speed()
			point = target + motion * minf(eta, 1.90)
	super._prepare_dive(point)

func _finish_move() -> void:
	# A survivor borrows its partner's move once per turn. Death in the
	# middle of a warning never retargets the move already on the ground.
	if not _echo and _wingmate() == null:
		# The base class just ended the dive. Carry the same commitment
		# to this follow-up as the mage's projectile-to-dive handoff.
		_rally = _encounter
		_wind_move(not dive, true)
		return
	state = State.RECOVER
	state_left = (0.52 if phase == 2 else 0.66) + (0.12 if _echo else 0.0)
	coordinator.release_wind_attack(self, role)

func _move_in_role() -> void:
	var target := _prey_position()
	var offset := target - global_position
	var distance := offset.length()
	var dir := offset.normalized() if distance > 0.01 else Vector2.RIGHT
	var orbit := dir.orthogonal() * _orbit_sign
	var peer := _wingmate()
	if distance > (240.0 if role == Role.RANGED else 178.0):
		# Close before committing, so a distant player does not keep both
		# birds wasting their turn in empty space. No snap or forced leash.
		velocity = dir * clampf(player.effective_move_speed() * 1.85, 340.0, 500.0)
	elif role == Role.RANGED:
		if distance > 220.0:
			velocity = dir * 185.0 + orbit * 36.0
		elif distance < 165.0:
			velocity = -dir * 155.0 + orbit * 36.0
		else:
			velocity = orbit * 124.0
	elif peer != null:
		# Cut ACROSS the fan as its blades reach the player. Use its locked
		# axis during the windup, and approach the nearer flank without
		# changing sides each time the player's steering crosses the axis.
		var axis: Vector2 = peer.global_position.direction_to(target)
		if peer.state == State.WARN or peer.state == State.ACTIVE:
			axis = peer._fan_axis
		if axis.is_zero_approx(): axis = Vector2.RIGHT
		var side := axis.orthogonal()
		var lateral := -offset.dot(side)
		if absf(lateral) > 18.0: _orbit_sign = signf(lateral)
		velocity = ((offset + side * _orbit_sign * 134.0) * 7.5).limit_length(260.0 if phase == 1 else 310.0)
	else:
		# Leave space for the inherited fan even when the hunter is alone.
		velocity = (dir * clampf((distance - 130.0) * 4.5, -145.0, 235.0) + orbit * 102.0)
	velocity *= poison_slow
	move_and_slide()

func roaming_seconds() -> float:
	return 0.12 if phase == 2 else 0.20

func begin_attack() -> void :
	if role == Role.RANGED:
		_orbit_sign = 1.0 if pattern_index % 2 == 0 else -1.0
	pattern_index += 1
	_wind_move(role == Role.MELEE, false)

func _wind_move(plunge: bool, echo: bool) -> void:
	var target := _prey_position()
	update_facing_direction(target)
	shapes.clear()
	dive = false
	_echo = echo
	_extra_dives = 0
	if plunge:
		_move_name = L10n.text("余风 · 俯冲") if echo else (L10n.text("侧翼穿袭") if _wingmate() != null else L10n.text("俯冲突袭"))
		_extra_dives = 1 if phase == 2 else 0
		_prepare_dive(target)
	else:
		_move_name = L10n.text("余风 · 风刃") if echo else L10n.text("风刃扇击")
		_fan_axis = global_position.direction_to(target)
		if _fan_axis.is_zero_approx(): _fan_axis = Vector2.DOWN
		var count := 5 if phase == 2 else 3
		# Allow a full walking lane on either side of the central blade:
		# at 165 px even phase II leaves > 27 px between hurt capsules.
		var spacing := 0.40 if phase == 2 else 0.46
		for i in count:
			var dir := _fan_axis.rotated((float(i) - float(count - 1) * 0.5) * spacing)
			shapes.append({"kind": "lane", "a": global_position + dir * 20, "b": global_position + dir * 365, "width": 18.0})
	_attack_hit = false
	_start_warning()
	state_left = warning_seconds()
	velocity = Vector2.ZERO
	_update_attack_visual(true)
	queue_redraw()

func warning_seconds() -> float:
	if dive: return _dive_warning()
	return 0.48 if phase == 2 else 0.60

func _clear_blades() -> void:
	for blade in _blades:
		if is_instance_valid(blade):
			blade.live = false
			blade.queue_free()
	_blades.clear()

func _fire_wind_blades() -> void :
	_clear_blades()
	var container := get_tree().get_first_node_in_group("effect_container")
	if container == null: container = get_parent()
	var power := _strike_power(58.0 if phase == 2 else 48.0)
	for shape in shapes:
		var blade := WIND_BLADE.instantiate() as Node2D
		blade.target = player
		blade.caster = self
		container.add_child(blade)
		_blades.append(blade)
		var dir: Vector2 = shape.a.direction_to(shape.b)
		if _drawn_to_bastion(): blade.bastion = summon_taunter
		blade.launch(shape.a, dir, 290.0 if phase == 2 else 235.0, power, ROLE_COLORS[Role.RANGED])
		blade.life = shape.a.distance_to(shape.b) / blade.velocity.length()
		_shots_fired += 1

func _hit() -> void :
	_attack_hit = true
	_strike_prey(_strike_power(88.0 if phase == 2 else 74.0))

func apply_hit(data: Dictionary) -> void :
	var before: = phase
	super.apply_hit(data)
	if is_dying or before != phase:
		_clear_blades()
		_echo = false
		if is_instance_valid(coordinator): coordinator.release_wind_attack(self, role)
	if not is_dying:
		_update_title()

func _layout_hud() -> void :
	if _hud == null or _title == null:
		return
	preload("res://script/boss_hud_layout.gd").fit(_hud,health_bar,_title,_action_label,role,ROLE_COLORS[role])

func refresh_language() -> void:
	super.refresh_language()
	_update_title()

func _cancel_controlled_attack() -> void:
	super._cancel_controlled_attack()
	_clear_blades()
	_echo = false
	if is_instance_valid(coordinator): coordinator.release_wind_attack(self, role)

func suspend_feedback() -> void:
	super.suspend_feedback()
	_clear_blades()
	if is_instance_valid(coordinator): coordinator.release_wind_attack(self, role)
