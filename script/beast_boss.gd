extends "res://script/boss.gd"

const NAMES: = ["潮汐巨象 / TIDE", "雷鬃狮王 / THUNDER", "苍穹灵隼 / GALE", "熔岩玄龟 / AEGIS"]
const IDS: = ["tide", "thunder", "gale", "aegis"]
const HP: = [3600.0, 4200.0, 4800.0, 5600.0]
const COLORS: = [GamePalette.SKILL_TIDE, GamePalette.SKILL_THUNDER, GamePalette.SKILL_GALE, GamePalette.SKILL_AEGIS]
const ROAM_SPEEDS: = [65.0, 96.0, 80.0, 43.0]
const STANDOFFS: = [170.0, 145.0, 180.0, 110.0]
const DIVE_SPEEDS: = [565.0, 735.0, 560.0, 580.0]
const CONTROL_SCALE := 0.40
const ROOT_CAP := 0.60
const VORTEX_LIMIT := 0.60
const GRIP_LIMIT := 1.0
const GHOST_LIMIT := 0.40
var _grip_age := 0.0
var _ghost_age := 0.0
var _vortex_age := 0.0
enum State{APPROACH, WARN, ACTIVE, RECOVER, PHASE}
var element: = 0
var phase: = 1
var state: = State.APPROACH
var state_left: = 0.62
var pattern_index: = 1
var shapes: Array[Dictionary] = []
var dive: = false
var _extra_dives: = 0
var dive_start: = Vector2.ZERO
var dive_end: = Vector2.ZERO
var _attack_hit: = false
var _hud: Control
var _title: Label
var _elapsed: = 0.0
const ATTACK_VISUAL: = preload("res://script/elemental_attack_visual.gd")
var attack_visual: Node2D
var _visual_state: = -1
var _move_name: = ""
var _action_label: Label
var _caption_state: = -1
var _caption_move: = ""
var _active_duration: = 0.3
var _sequence := preload("res://script/beast_sequence.gd").new()
var _resolve := preload("res://script/beast_resolve.gd").new()
var _signs: Node2D
const COUNTERS := preload("res://script/guardian_counters.gd")
const GUARDIAN_DAMAGE := preload("res://script/guardian_damage.gd")
var counter_kind := -1
var immune_element := -1
var _encounter := false
var _rally := false
var _committed := false

# The trial enemy also inherits this renderer. Only real stage guardians
# receive the adaptation, retaliation and counterattack rules.
func configure_encounter(game: Node) -> float:
	if not _encounter:
		_encounter = true
		_signs = preload("res://script/beast_signs.gd").new()
		add_child(_signs)
	_resolve.configure(game, fight_stage)
	return _resolve.health_scale

func rejects_element(id: int) -> bool:
	return counter_kind == COUNTERS.ELEMENT and immune_element == id

func apply_burn(data: Dictionary) -> void:
	# Also covers gasoline, propagation and the extra stack from a gust,
	# all of which can bypass apply_hit.
	if not rejects_element(COUNTERS.FIRE): super.apply_burn(data)

func _strike_power(raw: float) -> float:
	if not _encounter: return raw
	# Heavy opener and lighter echo. The wind duo's lead strike is
	# its dive, the fan remains a lower-damage travelling projectile.
	var lead := dive if element == 2 else _sequence.step == 0
	var force := (2.0 if lead else 1.60) if phase == 2 else (1.55 if lead else 1.35)
	return roundf(_resolve.strike_power(raw)*force)

func _guard_damage(raw: float) -> float:
	if not _encounter: return raw
	return _resolve.guard_damage(raw, _counter_open())

func _counter_open() -> bool:
	return _encounter and state == State.RECOVER and not _rally and not is_dying

# Polling immunity never heals. Only a new, nonzero control attempt can
# trigger the counter, even when a protected cast or phase II is active.
const CONTROL_HEAL := 0.05
var _slowed_in_cloud := false
var _resisted_taunter: Node2D

func counters_control() -> bool:
	return _encounter and counter_kind == COUNTERS.CONTROL and not is_dying and boss_current_health > 0.0

func counter_control() -> bool:
	if not counters_control(): return false
	if is_queued_for_deletion() or get_tree().paused: return true
	var gain := minf(health_max_value - boss_current_health, health_max_value * CONTROL_HEAL)
	if gain > 0:
		boss_current_health += gain
		health_bar.set_health(boss_current_health)
	_signs.heal(gain)
	return true

func _counter_frost_proc() -> void:
	if not counters_control(): return
	var run := _burn_owner()
	if run == null: return
	var frost: Node = run.freeze_controller
	if frost.level > 0 and randf() < frost.get_on_hit_chance():
		counter_control()

func counter_taunt(controller: Node2D, entered: bool) -> void:
	# Bastion polls every 160 ms. The next attempt starts when it returns.
	if entered and _resisted_taunter != controller and counters_control():
		_resisted_taunter = controller
		counter_control()
	elif not entered and _resisted_taunter == controller:
		_resisted_taunter = null

# These effects displace or disable ordinary enemies only. A guardian
# always refuses them, but a control counter also rewards each attempt.
func solar_blind(seconds: float) -> bool:
	if seconds > 0: counter_control()
	return false

func pocket_shrink(seconds: float) -> bool:
	if seconds > 0: counter_control()
	return false

func pocket_launch(_big: bool) -> bool:
	counter_control()
	return false

func catch_blood_vortex(source: Node2D) -> bool:
	if is_instance_valid(source) and counter_control(): return false
	return super.catch_blood_vortex(source)

func bind_ghost() -> bool:
	if counter_control(): return false
	return super.bind_ghost()

# Shorten the actual status, not the physics clock. Damage ticks, attack
# warnings, poison damage and the shared three-second immunity keep real time.
func apply_electric_stun(seconds: float) -> void:
	if rejects_element(COUNTERS.ELECTRIC) or (seconds > 0 and counter_control()): return
	super.apply_electric_stun(minf(seconds,1.0)*CONTROL_SCALE if _encounter else seconds)

func apply_whip_root(seconds: float) -> bool:
	if seconds > 0 and counter_control(): return false
	return super.apply_whip_root(minf(ROOT_CAP,seconds*CONTROL_SCALE) if _encounter else seconds)

func encase_in_blade_ice(ice: RefCounted) -> bool:
	if rejects_element(COUNTERS.ICE) or (ice != null and counter_control()): return false
	if not super.encase_in_blade_ice(ice): return false
	if _encounter: ice.left *= CONTROL_SCALE
	return true

func set_poison_exposure(active: bool, slow: float, tint: Color) -> void:
	# Preserve the poison tint and its separate DoT, suppress only the slow.
	var slowing := active and slow < 1.0
	if slowing and not _slowed_in_cloud: counter_control()
	_slowed_in_cloud = slowing
	super.set_poison_exposure(active,lerpf(1.0,slow,CONTROL_SCALE) if _encounter else slow,tint)

func apply_terrain_impulse(push: Vector2) -> void:
	if not _encounter:
		super.apply_terrain_impulse(push)
		return
	if not push.is_zero_approx() and counter_control(): return
	if is_dying or summon_grip != null or is_control_immune(): return
	_cancel_controlled_attack()
	terrain_impulse.start(push*0.28,0.28*CONTROL_SCALE,20)

func _tick_environment_control(delta: float) -> bool:
	if get_tree().paused: return true
	if _encounter:
		_resolve.tick(delta)
		# These holds normally end when the attack owner lets go. Release
		# the body early without cancelling the mark or remaining AoE damage.
		_ghost_age = _ghost_age+delta if ghost_bound else 0.0
		if _ghost_age >= GHOST_LIMIT-0.000001:
			ghost_bound = false
			_ghost_age = 0.0
		_vortex_age = _vortex_age+delta if is_instance_valid(blood_vortex_source) else 0.0
		if _vortex_age >= VORTEX_LIMIT-0.000001:
			blood_vortex_source = null
			_vortex_age = 0.0
		_grip_age = _grip_age+delta if summon_grip != null else 0.0
		if _grip_age >= GRIP_LIMIT-0.000001:
			summon_grip.detach()
			_grip_age = 0.0
	return super._tick_environment_control(delta)

func rejects_taunt() -> bool:
	return counters_control() or (_encounter and phase == 2) or super.rejects_taunt()

func is_control_immune() -> bool:
	if counters_control() or super.is_control_immune(): return true
	if is_dying: return false
	if _encounter and phase == 2: return true
	return _committed and (state == State.WARN or state == State.ACTIVE)

func _reset_control_guard() -> void:
	if not _encounter or is_dying:
		_slowed_in_cloud = false
		_resisted_taunter = null
	_ghost_age = 0.0
	_grip_age = 0.0
	_vortex_age = 0.0
	_committed = false
	_rally = false
	_sequence.clear()
	super._reset_control_guard()

func _death_stain_kind() -> StringName:
	return StringName(IDS[element])

func configure_stage(stage: int) -> void :
	fight_stage = stage
	element = clampi(stage - 3, 0, 3)

var active_pose: StringName = &"idle"

func boss_art_id() -> String:
	return "wind-ranged" if element == 2 else str(IDS[element])

func pose_action() -> StringName:
	if is_dying: return &"defeat"
	if ghost_bound or electric_stun_left > 0 or terrain_impulse.left > 0: return &"stun"
	return [&"approach", &"warn", active_pose, &"recover", &"phase_shift"][state]

func _ready() -> void :
	animation_player.stop()
	animation_player.active = false
	rush_timer.stop()
	health_max_value = HP[element]
	boss_current_health = health_max_value
	_setup_body_art()
	sprite_tint = Color.WHITE
	_setup_health_bar()
	health_bar.init_health(health_max_value)
	_build_hud()
	add_to_group("beast_boss")
	attack_visual = ATTACK_VISUAL.new()
	attack_visual.name = "ElementalAttackVisual"
	add_child(attack_visual)

func _setup_body_art() -> void:
	bind_poses(boss_art_id(), 2.3 if element == 2 else 3.05, 45 if element == 2 else 57)

func deals_own_contact() -> bool:
	return true

func suspend_feedback() -> void :
	_encounter = false
	super.suspend_feedback()
	if _signs != null: _signs.hide()
	if is_instance_valid(_hud): _hud.hide()
	if is_instance_valid(attack_visual): attack_visual.clear()

func warning_seconds() -> float:
	# Shuo's double cut locks 38/32 ticks before its first impact and
	# strikes again 38/30 ticks later. Five active ticks precede the return.
	var lead := _sequence.step == 0
	var ticks := (32 if lead else 25) if phase == 2 else (38 if lead else 33)
	if dive: ticks = maxi(ticks,31)
	if active_pose == &"lava_ring": ticks = 36 if phase == 2 else 40
	if active_pose == &"falling_ember" and not _sequence.moves.is_empty() and _sequence.moves[_sequence.step]=="core":
		ticks = 40 if phase == 2 else 44
	if active_pose in [&"cross_lightning",&"tracking_mark",&"bubble_fall",&"falling_ember"]:
		ticks = maxi(ticks,32)
	return ticks / 60.0

func roaming_seconds() -> float:
	return 0.16 if phase == 2 else 0.29

func dive_speed() -> float:
	if element == 2: return 600.0 if phase == 2 else 450.0
	return DIVE_SPEEDS[element] * (1.18 if phase == 2 else 1.0)

func _reposition(_delta: float, weight: float = 1.0) -> void :
	var offset: = _prey_position() - global_position
	var distance: = offset.length()
	var dir: = offset / distance if distance > 0.001 else Vector2.RIGHT
	var preferred: float = STANDOFFS[element]
	var radial: = clampf((distance - preferred) / 80.0, -1, 1)
	var side: = 1.0 if pattern_index % 2 == 0 else -1.0
	var heading: = dir * radial + dir.orthogonal() * side * (0.9 if absf(radial) < 0.65 else 0.3)
	var speed: float = ROAM_SPEEDS[element] * (1.22 if phase == 2 else 1.0)
	# Match a distant runner without teleporting or altering a locked lane.
	var chase := smoothstep(174.0, 246.0, distance)
	speed = lerpf(speed, maxf(speed, minf(550.0,player.effective_move_speed()*1.72 + 65.0)),chase)
	velocity = heading.normalized() * speed * poison_slow * weight
	if is_instance_valid(player.environment): velocity += player.environment.surface.wind_velocity(0.3)
	move_and_slide()

func _process(delta: float) -> void :
	_elapsed += delta
	if _signs != null and _hud.visible: _signs.refresh(delta)
	_update_attack_visual()
	if _action_label != null and (_caption_state != state or _caption_move != _move_name):
		_caption_state = state
		_caption_move = _move_name
		var caption: String = [L10n.text("走位"), L10n.text("预警 · ") + _move_name, L10n.text("释放 · ") + _move_name, L10n.text("硬直 · 反击"), L10n.text("二阶段")][state]
		_action_label.text = caption
	if not is_dying:
		sprite_2d.position.y = sin(_elapsed * 2.5) * (5.0 if element == 2 else 2.0)
		if dive and state == State.ACTIVE:
			var progress: = clampf(1 - state_left / _active_duration, 0, 1)
			if element == 3: sprite_2d.rotation = progress * TAU * 2
			elif element == 1: sprite_2d.position.y -= sin(progress * PI) * 14
			elif element == 0: sprite_2d.rotation = sin(progress * PI) * signf(dive_end.x - dive_start.x) * 0.14
		elif summon_grip == null: sprite_2d.rotation = lerp_angle(sprite_2d.rotation, 0, minf(1, delta * 14))
		_tick_terrain_visual(delta,sprite_2d.position)
	queue_redraw()

func _physics_process(delta: float) -> void :
	if is_dying or not is_instance_valid(player) or player.player_health <= 0.0 or get_tree().paused:
		return
	if _tick_environment_control(delta): return
	_advance_battle(delta)

func _advance_battle(delta: float) -> void:
	state_left -= delta
	# Stay on the intended contact frame at 60 Hz despite float rounding.
	if state_left < 0.000001: state_left = 0.0
	match state:
		State.APPROACH:
			if reversal != null:
				reversal.command(self)
				return
			_reposition(delta)
			if state_left <= 0 and global_position.distance_squared_to(_prey_position()) <= 236.0*236.0:
				begin_attack()
		State.WARN:
			if state_left > 0:
				attack_visual.set_warning_progress(1.0 - state_left / warning_seconds())
			else:
				state = State.ACTIVE
				AudioManager.attacks.release(element+3)
				state_left = maxf(0.18, dive_start.distance_to(dive_end) / dive_speed() + 0.02) if dive else 5.0/60.0
				_active_duration = state_left
				_attack_hit = false
		State.ACTIVE:
			if dive:
				var before: = global_position
				global_position = global_position.move_toward(dive_end, dive_speed() * delta)
				attack_visual.set_dive_segment(before, global_position)
				if not _attack_hit and Geometry2D.get_closest_point_to_segment(_prey_position(), before, global_position).distance_to(_prey_position()) <= 30.0:
					_hit()
			elif not _attack_hit and attack_contains(_prey_position()):
				_hit()
			if state_left <= 0.0:
				shapes.clear()
				if element != 2 and _sequence.advance():
					_prepare_beat()
				elif dive and _extra_dives > 0:
					_extra_dives -= 1
					_prepare_dive(_prey_position())
					_start_warning()
					state_left = warning_seconds()
				else:
					state = State.RECOVER
					state_left = (0.76 if phase == 2 else 0.89) if _sequence.step > 0 else 0.57
					velocity = Vector2.ZERO
		State.RECOVER:
			if reversal != null: reversal.walk(self,0.55)
			if state_left <= 0:
				state = State.APPROACH
				state_left = 0.06 if _rally else roaming_seconds()
		State.PHASE:
			if state_left <= 0:
				state = State.APPROACH
				state_left = 0.10
	_update_attack_visual()
	queue_redraw()

func begin_attack() -> void:
	# Phase II opens on each guardian's signature. Never advance the
	# pattern when re-targeting a beat inside the same combo.
	_sequence.start(element, phase, pattern_index)
	pattern_index += 1
	_prepare_beat()

func _prepare_beat() -> void:
	shapes.clear()
	dive = false
	_extra_dives = 0
	var target := _prey_position()
	var motion := Vector2.ZERO if _drawn_to_bastion() or player.dashing else player.velocity.limit_length(230.0)
	var move: String = _sequence.moves[_sequence.step]
	var meta: Array = _sequence.MOVES[move]
	active_pose = meta[0]
	_move_name = L10n.text(meta[1])
	var aim := _sequence.build(shapes, global_position, target, motion, phase)
	if shapes.is_empty():
		_prepare_dive(aim)
	else:
		update_facing_direction(aim)
	velocity = Vector2.ZERO
	_start_warning()
	state_left = warning_seconds()
	_update_attack_visual(true)
	queue_redraw()

func _update_attack_visual(force: bool = false) -> void :
	if attack_visual == null: return
	var next_state: int = -1 if is_dying else int(state)
	if not force and _visual_state == next_state: return
	_visual_state = next_state
	if _counter_open():
		var feedback := preload("res://script/combat_feedback.gd").find(self)
		if feedback != null:
			feedback.spray(global_position+Vector2.UP*41, Vector2.UP, GamePalette.PLAYER_CYAN, 6, 82)
			if dive: feedback.camera_impulse(1.35,dive_start.direction_to(dive_end))
	if next_state == State.WARN:
		var mode: = "dive" if dive else ("projectile" if get("role") != null else "area")
		attack_visual.prepare(element, shapes, mode)
		attack_visual.set_dive_segment(global_position, global_position)
	elif next_state == State.ACTIVE:
		attack_visual.activate(state_left)
	else:
		attack_visual.clear()

func _start_warning() -> void:
	# Only a counter to an interrupt, a committed follow-up or the first
	# sequence after the phase change is armoured. Damage still goes through.
	if _encounter:
		_committed = control_immunity_left <= 0 and (_rally or state == State.ACTIVE)
		_rally = false
		if _committed:
			whip_root_left = 0.0
			poison_slow = 1.0
			control_time = 0.0
	state = State.WARN
	AudioManager.attacks.warn(element+3)

func _prepare_dive(target: Vector2) -> void :
	update_facing_direction(target)
	dive = true
	var aim: = (target - global_position).normalized()
	if aim.is_zero_approx():
		aim = Vector2.DOWN
	dive_start = global_position
	dive_end = global_position + aim * clampf(global_position.distance_to(target) + 65.0, 120.0, 575.0 if element == 2 else 480.0)
	shapes.append({"kind": "lane", "a": dive_start, "b": dive_end, "width": 30.0})

func attack_contains(point: Vector2) -> bool:
	for shape in shapes:
		if shape.kind == "lane":
			if Geometry2D.get_closest_point_to_segment(point, shape.a, shape.b).distance_to(point) <= float(shape.width):
				return true
		else:
			var distance: = point.distance_to(shape.center)
			if distance <= float(shape.radius) and (shape.kind != "ring" or distance >= float(shape.inner)):
				return true
	return false

func _hit() -> void :
	_attack_hit = true
	_strike_prey(_strike_power(65.0 + float(element) * 8.0 + (15.0 if phase == 2 else 0.0)))

func apply_hit(data: Dictionary) -> void :
	if is_dying: return
	var factor := GUARDIAN_DAMAGE.multiplier(data, counter_kind, immune_element)
	# Rejected packets must not shatter ice, ignite, leech or press the guard.
	if factor == 0.0: return
	_resolve_hit(data, factor)
	if counter_kind == COUNTERS.CONTROL and not data.get("from_status", false) \
			and not data.get("damage_is_final", false) and float(data.get("damage", 0)) > 0:
		_counter_frost_proc()
	if is_dying:
		if _signs != null: _signs.hide()
		shapes.clear()
		_hud.hide()
	elif phase == 1 and boss_current_health <= health_max_value * 0.5:
		phase = 2
		# Detach the captor and thaw the body before immunity can suspend
		# those timers. This applies to each falcon independently.
		if _encounter: _reset_control_guard()
		else: _sequence.clear()
		_committed = false
		_rally = _encounter
		if element != 2: pattern_index = 2
		shapes.clear()
		dive = false
		_extra_dives = 0
		state = State.PHASE
		state_left = 0.56
		velocity = Vector2.ZERO
		var feedback := preload("res://script/combat_feedback.gd").find(self)
		if feedback != null:
			feedback.spray(global_position, Vector2.UP, COLORS[element], 12, 124)
			feedback.camera_impulse(1.8)
		_title.text = L10n.text(NAMES[element]) + " / II"
		_title.add_theme_color_override("font_color", COLORS[element])
	_update_attack_visual()
	queue_redraw()

func _apply_phase2_outline() -> void :
	pass

func _on_rush_timer_timeout() -> void :
	pass

func _draw() -> void :
	if is_dying:
		return
	if phase == 2:
		# Floating motes show the enraged state. Reserve complete rings for
		# real damage boundaries, so the aura cannot read as a second AOE.
		for i in 8:
			var t := fposmod(_elapsed * 0.93 + i * 0.381966, 1.0)
			var x := (-1 if i % 2 == 0 else 1) * (45.0 + 9.0*sin(i*5.1 + t*PI))
			var point := Vector2(x,35.0-t*98.0).snapped(Vector2.ONE)
			var alpha := smoothstep(0.0,0.19,t) * (1.0-smoothstep(0.67,1.0,t))
			draw_rect(Rect2(point-Vector2(1,4),Vector2(2,8)),Color(COLORS[element],alpha))
			draw_rect(Rect2(point-Vector2(3,1),Vector2(6,2)),Color(COLORS[element],alpha))
			draw_rect(Rect2(point-Vector2(1,1),Vector2(2,2)),Color(GamePalette.WEATHER_SUN,alpha))

func _build_hud() -> void :
	var layer: = CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)
	health_bar.reparent(_hud, false)
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Label.new()
	_title.text = L10n.text(NAMES[element]) + " / I"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply_to_label(_title, 18, true)
	_title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	_title.add_theme_constant_override("outline_size", 5)
	_hud.add_child(_title)
	_action_label = Label.new()
	_action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_label.add_theme_color_override("font_color", Color(0.88, 0.9, 0.84))
	_action_label.add_theme_constant_override("outline_size", 3)
	_action_label.add_theme_color_override("font_outline_color", Color(0.025, 0.035, 0.05))
	UiFonts.apply_to_label(_action_label, 12, true)
	_hud.add_child(_action_label)
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()

func _layout_hud() -> void :
	preload("res://script/boss_hud_layout.gd").fit(_hud,health_bar,_title,_action_label)

func _summon_can_grab() -> bool:
	return state != State.PHASE and super._summon_can_grab()

func _whip_holds_motion() -> bool:
	# Keep stationary spell warnings, strikes and phase changes running.
	if state == State.PHASE or (_rally and state == State.RECOVER): return false
	if state == State.WARN or state == State.ACTIVE:
		if not dive: return false
		_cancel_controlled_attack()
	return true

func _cancel_controlled_attack() -> void:
	super._cancel_controlled_attack()
	_sequence.clear()
	_committed = false
	if _encounter:
		_rally = true
		if state == State.PHASE: return
	state = State.RECOVER
	state_left = 0.07 if _rally else 0.5
	shapes.clear()
	dive = false
	_extra_dives = 0
	_attack_hit = true
	_visual_state = -1
	if attack_visual != null: attack_visual.clear()
	queue_redraw()

func refresh_language() -> void:
	_title.text=L10n.text(NAMES[element])+(" / II" if phase==2 else " / I")
	_move_name=L10n.text(_move_name)
