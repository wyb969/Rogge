extends "res://script/beast_boss.gd"

enum TrialState{ROAM, TRACK, LOCK, ACTIVE, RECOVER, VANISH}
var kind: = "power"
var director: Node
var trial_state: = TrialState.ROAM
var left: = 1.0
var aim_angle: = 0.0
var _beam_origin: = Vector2.ZERO
var _hit_landed: = false
var _dashed: = false
var _exposed: = false
var _beep_left: = 0.0
var lock_beep_count: = 0
var attacks: = 0
var _lock_audio: AudioStreamPlayer
var _attack_audio: AudioStreamPlayer
const TRACK_SECONDS := 1.25
const LASER_LOCK_SECONDS := 0.3
const SLASH_LOCK_SECONDS := 0.5
const LASER_LENGTH: = 680.0
const LASER_HALF_WIDTH: = 14.0
const SLASH_RADIUS: = 112.0
const SLASH_HALF_ANGLE: = 1.08

func _death_stain_kind() -> StringName:
	return &"power_trial" if kind == "power" else &"speed_trial"

func configure_trial(value: String, host: Node) -> void :
	kind = value
	director = host
	configure_stage(4 if kind == "power" else 6)

func _setup_body_art() -> void:
	sprite_2d.material = null
	sprite_2d.modulate = Color.WHITE
	sprite_2d.hframes = 1
	sprite_2d.vframes = 1
	sprite_2d.frame = 0
	sprite_2d.offset = Vector2.ZERO
	sprite_2d.texture = preload("res://rogge_art/pixel-bosses/trials/clockwork_octopus.png") if kind == "power" else preload("res://rogge_art/pixel-bosses/trials/blink_wizard.png")
	sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Keep the original 128-unit artwork footprint and centred beam origin.
	sprite_2d.scale = Vector2.ONE * (0.86 if kind == "power" else 0.7) * 128.0 / sprite_2d.texture.get_width()
	base_sprite_scale = sprite_2d.scale
	# The standalone octopus (66 px) and wizard (54 px) have one and two
	# transparent rows below their feet. Keep the ground still while hovering.
	var padding := 1.0 if kind == "power" else 2.0
	shadow_foot_y = (sprite_2d.texture.get_height() * 0.5 - padding) * base_sprite_scale.y

func _ready() -> void :
	super._ready()
	health_max_value = 5000.0 if kind == "power" else 2600.0
	boss_current_health = health_max_value
	health_bar.init_health(health_max_value)
	_lock_audio = AudioStreamPlayer.new()
	_lock_audio.stream = preload("res://assest/sounds/trial_lock.wav")
	_lock_audio.volume_db = -8
	AudioManager.configure_sfx(_lock_audio)
	add_child(_lock_audio)
	_attack_audio = AudioStreamPlayer.new()
	_attack_audio.stream = preload("res://assest/sounds/trial_laser.wav")
	_attack_audio.volume_db = -7
	AudioManager.configure_sfx(_attack_audio)
	add_child(_attack_audio)
	trial_state = TrialState.ROAM if kind == "power" else TrialState.VANISH
	left = 0.9 if kind == "power" else 1.4
	add_to_group("trial_enemy")
	_update_title()

func _process(delta: float) -> void :
	_elapsed += delta
	if not is_dying:
		sprite_2d.position.y = sin(_elapsed * 3.0) * (2.0 if kind == "power" else 5.0)
	queue_redraw()

func _physics_process(delta: float) -> void :
	if is_dying or not is_instance_valid(director) or not director.active_fight() or not is_instance_valid(player) or player.player_health <= 0:
		return
	if summon_grip != null or ghost_bound or is_control_immune():
		if _tick_environment_control(delta): return
	else:
		if _tick_burn(delta): return
		control_time = 0.0
	left -= delta
	if kind == "power":
		_step_power(delta)
	else:
		_step_speed()
	_update_title()
	queue_redraw()

func _summon_can_grab() -> bool:
	return vulnerable() and director.active_fight() and super._summon_can_grab()

func apply_whip_root(_seconds: float) -> bool:
	# Power and speed trial clocks must run through their dodge windows.
	return false

func apply_electric_stun(_seconds: float) -> void:
	# These duels have their own clock. They never tick a normal stun.
	pass

func _summon_capture() -> Node2D:
	var visual := super._summon_capture()
	trial_state = TrialState.RECOVER
	left = maxf(left, 0.35)
	_lock_audio.stop()
	_attack_audio.stop()
	queue_redraw()
	return visual

func _drawn_to_bastion() -> bool:
	# The speed duel's only opening requires dodging the slash in person.
	return kind != "speed" and super._drawn_to_bastion()

func bind_ghost() -> bool:
	if not vulnerable() or not super.bind_ghost(): return false
	# Discard the attack warning before holding the trial in recovery.
	trial_state = TrialState.RECOVER
	left = maxf(left, 0.35)
	queue_redraw()
	return true

func _step_power(delta: float) -> void :
	match trial_state:
		TrialState.ROAM:
			var offset: = _prey_position() - global_position
			velocity = offset.normalized() * 28 * poison_slow if offset.length() > 155 else Vector2.ZERO
			move_and_slide()
			if left <= 0:
				trial_state = TrialState.TRACK
				left = TRACK_SECONDS
				_beep_left = 0
		TrialState.TRACK:
			aim_angle = (_prey_position() - global_position).angle()
			_beam_origin = global_position
			_beep_left -= delta
			if _beep_left <= 0:
				_lock_audio.pitch_scale = 1.0 + (TRACK_SECONDS - left) * 0.45
				_lock_audio.play()
				lock_beep_count += 1
				_beep_left = 0.16 if left < 0.45 else 0.24
			if left <= 0:
				trial_state = TrialState.LOCK
				left = LASER_LOCK_SECONDS
				_lock_audio.pitch_scale = 1.75
				_lock_audio.play()
		TrialState.LOCK:
			if left <= 0:
				trial_state = TrialState.ACTIVE
				left = 0.18
				_hit_landed = false
				attacks += 1
				_attack_audio.play()
				_try_attack()
		TrialState.ACTIVE:
			_try_attack()
			if left <= 0:
				trial_state = TrialState.RECOVER
				left = 1.4
		TrialState.RECOVER:
			if left <= 0:
				trial_state = TrialState.ROAM
				left = 0.6

func _step_speed() -> void :
	match trial_state:
		TrialState.VANISH:
			sprite_2d.modulate.a = 0.22
			if left <= 0:
				teleport_near_player()
		TrialState.LOCK:
			_dashed = _dashed or player.is_dash_invulnerable()
			if left <= 0:
				trial_state = TrialState.ACTIVE
				left = 0.16
				_hit_landed = false
				attacks += 1
				_attack_audio.pitch_scale = 0.7
				_attack_audio.play()
				_try_attack()
		TrialState.ACTIVE:
			_dashed = _dashed or player.is_dash_invulnerable()
			_try_attack()
			if left <= 0:
				_exposed = _dashed and not _hit_landed
				trial_state = TrialState.RECOVER
				left = 1.5
		TrialState.RECOVER:
			sprite_2d.modulate = Color(1.2, 0.9, 1.35) if _exposed else Color.WHITE
			if left <= 0:
				_exposed = false
				trial_state = TrialState.VANISH
				left = 1.4

func teleport_near_player() -> void :
	var angle: = float(randi() % 8) * PI / 4.0
	global_position = _prey_position() + Vector2.from_angle(angle) * 90.0
	reset_physics_interpolation()
	aim_angle = (_prey_position() - global_position).angle()
	_dashed = player.is_dash_invulnerable()
	_exposed = false
	_hit_landed = false
	trial_state = TrialState.LOCK
	left = SLASH_LOCK_SECONDS
	sprite_2d.modulate = Color.WHITE

func attack_contains(point: Vector2) -> bool:
	if kind == "power":
		var end: = _beam_origin + Vector2.from_angle(aim_angle) * LASER_LENGTH
		return Geometry2D.get_closest_point_to_segment(point, _beam_origin, end).distance_to(point) <= LASER_HALF_WIDTH
	var offset: = point - global_position
	return offset.length() <= SLASH_RADIUS and absf(wrapf(offset.angle() - aim_angle, - PI, PI)) <= SLASH_HALF_ANGLE

func _try_attack() -> void :
	if _hit_landed or not attack_contains(_prey_position()) or (not _drawn_to_bastion() and player.is_dash_invulnerable()):
		return
	_hit_landed = true
	_strike_prey(100.0 if kind == "power" else 95.0)

func vulnerable() -> bool:
	return kind == "power" or (trial_state == TrialState.RECOVER and _exposed)

func apply_hit(data: Dictionary) -> void :
	if not is_instance_valid(director) or not director.active_fight() or not vulnerable():
		return
	super.apply_hit(data)
	if not is_dying:
		_update_title()

func start_defeat_sequence() -> void :
	if is_dying:
		return
	is_dying = true
	_reset_control_guard()
	_lock_audio.stop()
	_attack_audio.stop()
	_hud.hide()
	remove_from_group("EnemyGroup")
	remove_from_group("trial_enemy")
	_spawn_death_burst(28, Color(0.8, 0.9, 1.0))

	boss_defeated.emit()
	queue_free()

var _title_state := -1
var _title_exposed := false
var _title_locale := ""

func _update_title() -> void :
	var locale := TranslationServer.get_locale()
	if _title_state == trial_state and _title_exposed == _exposed and _title_locale == locale:
		return
	_title_state = trial_state
	_title_exposed = _exposed
	_title_locale = locale
	if kind == "power":
		var status: = L10n.text("缓慢接近") if trial_state == TrialState.ROAM else (L10n.text("锁定中 · 准备横移") if trial_state == TrialState.TRACK else (L10n.text("瞄准已固定！") if trial_state == TrialState.LOCK else (L10n.text("激光发射") if trial_state == TrialState.ACTIVE else L10n.text("冷却 · 趁机输出"))))
		_title.text = L10n.text("机械章鱼 / ") + status
	else:
		_title.text = L10n.text("巫刃术士 / ") + (L10n.text("闪避成功 · 反击！") if vulnerable() else (L10n.text("0.5 秒后挥刀 · DASH！") if trial_state == TrialState.LOCK else L10n.text("屏障关闭 · 等待冲刺时机")))
	_title.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0) if kind == "power" else Color(0.87, 0.65, 1.0))

func _draw() -> void :
	if is_dying:
		return
	if kind == "power":
		if trial_state == TrialState.TRACK:
			var target: Vector2 = _prey_position() - global_position
			var t := clampf(1.0 - left / TRACK_SECONDS, 0, 1)
			var aim := target.normalized() if not target.is_zero_approx() else Vector2.RIGHT
			DANGER_ART.lane(self, Vector2.ZERO, aim * LASER_LENGTH, LASER_HALF_WIDTH, t, false, true)
			_draw_sight(target, t)
		elif trial_state == TrialState.LOCK or trial_state == TrialState.ACTIVE:
			var origin := _beam_origin - global_position
			var end := origin + Vector2.from_angle(aim_angle) * LASER_LENGTH
			if trial_state == TrialState.LOCK:
				DANGER_ART.lane(self, origin, end, LASER_HALF_WIDTH, 1.0 - left / LASER_LOCK_SECONDS)
			else:
				draw_line(origin, end, Color(1, 0.1, 0.1, 0.32), LASER_HALF_WIDTH * 2.0, true)
				draw_line(origin, end, Color(1, 0.25, 0.12, 0.78), LASER_HALF_WIDTH * 1.25, true)
				draw_line(origin, end, Color(0.85, 1.0, 1.0), 8, true)
	else:
		if not vulnerable():
			draw_arc(Vector2.ZERO, 42, 0, TAU, 32, Color(0.66, 0.4, 0.95, 0.65), 2, true)
		if trial_state == TrialState.LOCK:
			DANGER_ART.sector(self, Vector2.ZERO, SLASH_RADIUS, aim_angle, SLASH_HALF_ANGLE, 1.0 - left / SLASH_LOCK_SECONDS)
		elif trial_state == TrialState.ACTIVE:
			DANGER_ART.slash(self, SLASH_RADIUS, aim_angle, SLASH_HALF_ANGLE)
			var angle := aim_angle - SLASH_HALF_ANGLE + 2 * SLASH_HALF_ANGLE * clampf(1 - left / 0.16, 0, 1)
			draw_line(Vector2.from_angle(angle) * 15, Vector2.from_angle(angle) * SLASH_RADIUS, Color(1.0, 0.94, 0.76), 5, true)

# The four jaws follow the target only while tracking. Their disappearance
# and the red corridor mark the first moment the player can sidestep.
func _draw_sight(target: Vector2, t: float) -> void:
	var radius := lerpf(37, 19, t)
	var edge := DANGER_ART.edge(t, false)
	for i in 4:
		var axis := Vector2.from_angle(i * PI * 0.5 + (1.0 - t) * 0.75)
		var center := target + axis * radius
		var corner := axis.orthogonal() * 6
		var jaws := PackedVector2Array([center - corner + axis * 4, center, center + corner + axis * 4])
		draw_polyline(jaws, DANGER_ART.INK, 5)
		draw_polyline(jaws, edge, 2.5)
		draw_line(center + axis * 4, center + axis * 8, DANGER_ART.LIGHT, 2)

func _request_hitstop(_scale: float, _duration_real: float) -> void :
	pass
