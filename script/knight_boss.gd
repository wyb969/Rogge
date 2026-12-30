extends "res://script/boss.gd"

enum AttackState{APPROACH, DASH_WINDUP, DASH, SLASH_WINDUP, SLASH, RECOVER, PHASE_SHIFT}
const MAX_HEALTH: = 3200.0
const PHASE_TWO_HEALTH: = 0.5
const SLASH_RADIUS: = 112.0
const SLASH_HALF_ANGLE: = PI * 0.36
const FINISH_RADIUS := 150.0
const FINISH_HALF_ANGLE := PI * 0.45
const FINISH_DAMAGE := [95.0, 115.0]
const DASH_HALF_WIDTH: = 34.0
const DASH_MAX_DISTANCE: = 380.0
const PLAYER_RADIUS: = 14.0

var phase: int = 1
var attack_state: AttackState = AttackState.APPROACH
var state_left: float = 1.1
var state_duration: float = 1.1
var attack_angle: float = 0.0
var dash_distance_left: float = 0.0
var dash_distance: float = 0.0
var attack_hit: bool = false
var slash_count: int = 0
var dash_count: int = 0
var swing := 1
var _used_dash := false
var _armored := false
var _armor_outline: ShaderMaterial
var _base_material: Material

func pose_action() -> StringName:
	if is_dying: return &"defeat"
	if ghost_bound or electric_stun_left > 0 or terrain_impulse.left > 0: return &"stun"
	return [&"approach", &"dash_warn", &"dash", &"slash_warn", &"slash", &"recover", &"phase_shift"][attack_state]

var _title: Label
var _health_panel: Control

func _death_stain_kind() -> StringName:
	return &"knight"

func configure_stage(_stage: int) -> void :
	fight_stage = 2

func _ready() -> void :
	bind_poses("knight", 3.05, 62)
	_armor_outline = preload("res://shaders/rainbow_outline.tres").duplicate()
	_armor_outline.set_shader_parameter("outline_color", GamePalette.MARKER_GOLD)
	_armor_outline.set_shader_parameter("line_thickness", 2.0)
	fight_stage = 2
	health_max_value = MAX_HEALTH
	boss_current_health = health_max_value
	base_sprite_scale = sprite_2d.scale
	sprite_tint = Color.WHITE
	animation_player.stop()
	animation_player.active = false
	rush_timer.stop()
	_setup_health_bar()
	health_bar.size = Vector2(180, 26)
	health_bar.init_health(health_max_value)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.z_index = 21
	UiFonts.apply_to_label(_title, 17, true)
	_title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	_title.add_theme_constant_override("outline_size", 4)
	_title.text = L10n.text("IRON KNIGHT  /  I")
	_build_boss_hud()


func deals_own_contact() -> bool:

	return true

func suspend_feedback() -> void :
	_cancel_controlled_attack()
	super.suspend_feedback()
	if is_instance_valid(_health_panel): _health_panel.hide()

func is_control_immune() -> bool:
	return _armored or super.is_control_immune()

func _set_armor(enabled: bool) -> void:
	if _armored == enabled: return
	_armored = enabled
	if enabled:
		# The first warning can be interrupted. The committed sequence ignores
		# control only. Never refresh the shared three-second immunity timer.
		control_time = 0.0
		whip_root_left = 0.0
		poison_slow = 1.0
		_base_material = sprite_2d.material
		sprite_2d.material = _armor_outline
	else:
		sprite_2d.material = _base_material
		_base_material = null
	_sync_outline_frame_uv()

func dash_windup_seconds() -> float:
	if reversal != null: return 0.32 if phase == 2 else 0.4
	return 0.62 if phase == 2 else 0.76

func slash_windup_seconds() -> float:
	if reversal != null: return 0.42 if _finishing() else 0.33
	if _finishing(): return 0.58 if phase == 2 else 0.66
	if _armored: return 0.45 if phase == 2 else 0.52
	return 0.48 if phase == 2 else 0.72

func recovery_seconds() -> float:
	return 0.62 if phase == 2 else 0.9

func _finishing() -> bool:
	return swing == phase + 1

func slash_radius() -> float:
	return FINISH_RADIUS if _finishing() else SLASH_RADIUS

func slash_half_angle() -> float:
	return FINISH_HALF_ANGLE if _finishing() else SLASH_HALF_ANGLE

func _process(delta: float) -> void :
	if is_dying:
		return
	_tick_terrain_visual(delta,_terrain_base_position)
	_sync_outline_frame_uv()
	queue_redraw()

func _physics_process(delta: float) -> void :
	if is_dying or not is_instance_valid(player) or player.player_health <= 0:
		return
	if _tick_environment_control(delta): return
	state_left -= delta
	match attack_state:
		AttackState.APPROACH:
			if reversal != null:
				reversal.command(self)
				return
			var offset: = _prey_position() - global_position
			attack_angle = offset.angle()
			update_facing_direction(_prey_position())
			var reach := offset.length()
			if reach > 90.0:
				var speed := 122.0 if phase == 2 else 96.0
				if reach > DASH_MAX_DISTANCE:
					speed = maxf(speed, player.effective_move_speed() + 60.0)
				velocity = offset.normalized() * speed * poison_slow
				move_and_slide()
			else:
				velocity = Vector2.ZERO
			if state_left <= 0.0 and reach <= DASH_MAX_DISTANCE:
				_attack_round += 1
				if reach > SLASH_RADIUS or _attack_round % 2 == 0:
					_begin_dash()
				else:
					_begin_slash()
		AttackState.DASH_WINDUP:
			if state_left <= 0.0:
				attack_hit = false
				dash_count += 1
				_set_state(AttackState.DASH, 1.0)
		AttackState.DASH:
			var dir: = Vector2.RIGHT.rotated(attack_angle)
			var step: = minf((780.0 if phase == 2 else 640.0) * delta, dash_distance_left)
			var before: = global_position
			var collision: = move_and_collide(dir * step)
			dash_distance_left -= before.distance_to(global_position)
			if not attack_hit and Geometry2D.get_closest_point_to_segment(_prey_position(), before, global_position).distance_to(_prey_position()) <= DASH_HALF_WIDTH + PLAYER_RADIUS:
				_hit_player(95.0 if phase == 2 else 80.0)
			if dash_distance_left <= 0.5 or collision != null or state_left <= 0.0:
				velocity = Vector2.ZERO
				_begin_slash(swing)
		AttackState.SLASH_WINDUP:
			if state_left <= 0.0:
				attack_hit = false
				slash_count += 1
				_set_state(AttackState.SLASH, 0.28 if _finishing() else 0.20)
		AttackState.SLASH:
			if not attack_hit and slash_contains(_prey_position()):
				_hit_player(FINISH_DAMAGE[phase - 1] if _finishing() else (90.0 if phase == 2 else 75.0))
			if state_left <= 0.0:
				_next_strike()
		AttackState.RECOVER:
			if reversal != null: reversal.walk(self,0.55)
			if state_left <= 0.0:
				_set_state(AttackState.APPROACH, 0.25 if phase == 2 else 0.45)
		AttackState.PHASE_SHIFT:
			if state_left <= 0.0:
				_title.text = L10n.text("IRON KNIGHT  /  II")
				_set_state(AttackState.APPROACH, 0.3)

func _set_state(next: AttackState, duration: float) -> void :
	if next in [AttackState.DASH_WINDUP,AttackState.SLASH_WINDUP]:
		AudioManager.attacks.warn(2)
	elif next in [AttackState.DASH,AttackState.SLASH]:
		_set_armor(true)
		AudioManager.attacks.release(2)
	else:
		_set_armor(false)
	attack_state = next
	state_duration = duration
	state_left = duration
	velocity = Vector2.ZERO
	queue_redraw()

func _next_strike() -> void:
	if _finishing():
		_set_state(AttackState.RECOVER, recovery_seconds())
		return
	# At most one rush per sequence. A player who gets clear after the rush
	# earns a punish window, even if the knight still has swings available.
	var gap := global_position.distance_to(_prey_position())
	if gap > FINISH_RADIUS and not _used_dash:
		_begin_dash(swing + 1)
	elif gap > FINISH_RADIUS + 32.0:
		_set_state(AttackState.RECOVER, recovery_seconds())
	else:
		_begin_slash(swing + 1)

func _begin_dash(next_swing := 1) -> void :
	if next_swing == 1: _set_armor(false)
	swing = next_swing
	_used_dash = true
	var offset: = _prey_position() - global_position
	if not _drawn_to_bastion() and not player.dashing: offset += (player.velocity * 0.24).limit_length(38.0)
	attack_angle = offset.angle()
	dash_distance = clampf(offset.length() + 44.0, 130.0, DASH_MAX_DISTANCE)
	dash_distance_left = dash_distance
	update_facing_direction(global_position + offset)
	_set_state(AttackState.DASH_WINDUP, dash_windup_seconds())

func _begin_slash(next_swing := 0) -> void :
	if next_swing == 0:
		_used_dash = false
		_set_armor(false)
	swing = maxi(1, next_swing)
	attack_angle = (_prey_position() - global_position).angle()
	update_facing_direction(_prey_position())
	_set_state(AttackState.SLASH_WINDUP, slash_windup_seconds())

func slash_contains(world_point: Vector2) -> bool:
	var offset: = world_point - global_position
	return offset.is_zero_approx() or (offset.length() <= slash_radius() and absf(wrapf(offset.angle() - attack_angle, - PI, PI)) <= slash_half_angle())

func _hit_player(amount: float) -> void :
	attack_hit = true
	_strike_prey(roundf(amount * 1.45) if reversal != null else amount)

func apply_hit(hit_data: Dictionary) -> void :
	super.apply_hit(hit_data)
	if is_dying:
		_set_armor(false)
		_title.visible = false
		queue_redraw()
	if not is_dying and phase == 1 and boss_current_health <= health_max_value * PHASE_TWO_HEALTH:
		phase = 2
		_set_state(AttackState.PHASE_SHIFT, 1.1)
		_title.text = L10n.text("PHASE II  /  ENRAGED")
		_title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.25))
		_apply_phase2_outline()

func _apply_phase2_outline() -> void :

	if phase == 2:
		super._apply_phase2_outline()

func _on_rush_timer_timeout() -> void :
	pass

func _draw() -> void :
	if is_dying:
		return
	draw_ellipse_shadow()
	var progress := clampf(1.0 - state_left / maxf(state_duration, 0.001), 0, 1)
	if _armored: _draw_guard()
	if attack_state == AttackState.DASH_WINDUP:
		var end := Vector2.from_angle(attack_angle) * dash_distance
		DANGER_ART.lane(self, Vector2.ZERO, end, DASH_HALF_WIDTH + PLAYER_RADIUS, progress)
	elif attack_state == AttackState.DASH:
		var direction := Vector2.from_angle(attack_angle)
		var trail := minf(100.0,dash_distance - dash_distance_left)
		for i in [-1, 1]:
			var side: Vector2 = direction.orthogonal() * 24.0 * i
			draw_line(side - direction * trail,side,DANGER_ART.GOLD,4.0)
			draw_line(side - direction * trail * 0.65,side,DANGER_ART.LIGHT,2.0)
	elif attack_state == AttackState.SLASH_WINDUP:
		DANGER_ART.sector(self, Vector2.ZERO, slash_radius(), attack_angle, slash_half_angle(), progress)
	elif attack_state == AttackState.SLASH:
		DANGER_ART.slash(self, slash_radius(), attack_angle, slash_half_angle())
		var side := slash_half_angle() * (1.0 if swing % 2 == 0 else -1.0)
		var tip := attack_angle + lerpf(side,-side,progress)
		draw_arc(Vector2.ZERO,slash_radius()-9,tip-0.17,tip+0.17,10,DANGER_ART.LIGHT,4.0)

func _draw_guard() -> void:
	# The shield and edge disappear together on recovery. Also readable
	# against a bright floor or with the phase-two outline already present.
	var guard := PackedVector2Array([Vector2(-9,-75),Vector2(0,-78),Vector2(9,-75),Vector2(9,-66),Vector2(0,-58),Vector2(-9,-66)])
	draw_colored_polygon(guard,DANGER_ART.INK)
	guard.append(guard[0])
	draw_polyline(guard,DANGER_ART.INK,6.0)
	draw_polyline(guard,GamePalette.MARKER_GOLD,3.0)
	draw_line(Vector2(0,-73),Vector2(0,-64),DANGER_ART.LIGHT,3.0)

func draw_ellipse_shadow() -> void :
	draw_set_transform(Vector2(0, 44), 0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, lerpf(42,30,terrain_impulse.height_ratio()), GamePalette.shadow(lerpf(0.82,0.5,terrain_impulse.height_ratio())))
	draw_set_transform(Vector2.ZERO)

func _build_boss_hud() -> void :

	var canvas: = CanvasLayer.new()
	canvas.layer = 90
	add_child(canvas)
	_health_panel = Control.new()
	_health_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_health_panel)
	health_bar.reparent(_health_panel, false)
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_panel.add_child(_title)
	get_viewport().size_changed.connect(_layout_boss_hud)
	_layout_boss_hud()

func _layout_boss_hud() -> void :
	preload("res://script/boss_hud_layout.gd").fit(_health_panel,health_bar,_title)

func _summon_can_grab() -> bool:
	return attack_state != AttackState.PHASE_SHIFT and super._summon_can_grab()

func _whip_holds_motion() -> bool:
	if attack_state == AttackState.DASH_WINDUP or attack_state == AttackState.DASH:
		_cancel_controlled_attack()
	return attack_state == AttackState.APPROACH or attack_state == AttackState.RECOVER

func _cancel_controlled_attack() -> void:
	super._cancel_controlled_attack()
	_set_state(AttackState.RECOVER, 0.4)
	dash_distance_left = 0
	attack_hit = true
	queue_redraw()
