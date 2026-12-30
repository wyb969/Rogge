extends RefCounted
## Driving the equipped hero only supplies normal movement and roll requests.
## It never moves the body, starts a cooldown or changes damage directly.
const CLOSE_CARDS := ["left_fist", "right_fist", "twin_fangs", "circle_up", "star_maul", "draw_slash", "pulse_aura"]
const THINK_INTERVAL := 0.10
const EVADE_INTERVAL := 5.25

var dash := false
var _hero: CharacterBody2D
var _reach := 96.0
var _time := 0.0
var _think := 0.0
var _roll_in := 1.0
var _target_id := 0
var _heading := Vector2.ZERO

func setup(game: Node) -> void:
	_hero = game.player
	_reach = 96.0
	for id in CLOSE_CARDS:
		if game.equipment_panel.get_level(id) > 0:
			_reach = 48.0
			break
	_target_id = 0
	_heading = Vector2.ZERO
	_time = 0.0
	_think = 0.0
	_roll_in = 1.0
	dash = false

func steer(delta: float, pilot: Node2D) -> Vector2:
	dash = false
	if not is_instance_valid(pilot) or pilot.is_dying or pilot.is_queued_for_deletion() or not is_instance_valid(_hero):
		return Vector2.ZERO
	_time += delta
	_roll_in = maxf(0.0, _roll_in - delta)
	_think -= delta
	# A handoff between falcons must redirect the chase immediately.
	if _target_id != pilot.get_instance_id():
		_target_id = pilot.get_instance_id()
		_think = 0.0
	if _think > 0.0: return _heading
	_think = THINK_INTERVAL
	var offset := pilot.global_position - _hero.global_position
	var gap := offset.length()
	var inward := offset.normalized() if gap > 0.1 else Vector2.RIGHT
	var beat := fmod(_time, 4.8)
	var tangent := inward.orthogonal() * (1.0 if beat < 2.4 else -1.0)
	# Short, committed strafes alternate with an exposed firing stance.
	# Break pursuit only at weapon range. Strong melee kits step inside.
	var strafe := (beat > 0.85 and beat < 1.90) or (beat > 2.85 and beat < 4.25)
	var distance := _reach + (21.0 if beat > 1.9 and beat < 2.85 else 0.0)
	if gap > distance + 27.0:
		_heading = inward
	elif strafe:
		var lean := clampf((gap - distance + 7.0) / 22.0, -1.0, 1.0)
		_heading = (tangent + inward * lean).normalized()
	elif absf(gap - distance) < 13.0:
		_heading = Vector2.ZERO
	else:
		_heading = inward if gap > distance else -inward
	if _roll_in > 0.0 or not _hero.can_dash or _hero.is_dash_invulnerable() or _hero.hurt_lock > 0.0:
		return _heading
	if _threatened(pilot):
		# Roll across a telegraphed attack, keeping the fight close.
		dash = true
		_roll_in = EVADE_INTERVAL
		_heading = (inward + tangent * 0.82).normalized()
		if is_instance_valid(_hero.ghost_dash) and _hero.ghost_dash.level > 0:
			_heading = inward
	return _heading

func _threatened(pilot: Node2D) -> bool:
	# Read only the current warning. Later combo beats remain a surprise.
	var at := _hero.global_position
	match pilot.fight_stage:
		1:
			if pilot.charge_state != pilot.ChargeState.WARN or not pilot.warning_locked or pilot._state_left > 0.22:
				return false
			return pilot.rush_feedback.sweep_hits(pilot.global_position, pilot.target_position, at)
		2:
			if pilot.state_left > 0.22: return false
			if pilot.attack_state == pilot.AttackState.SLASH_WINDUP: return pilot.slash_contains(at)
			if pilot.attack_state == pilot.AttackState.DASH_WINDUP:
				var end := pilot.global_position + Vector2.from_angle(pilot.attack_angle) * float(pilot.dash_distance)
				var closest := Geometry2D.get_closest_point_to_segment(at, pilot.global_position, end)
				return at.distance_to(closest) <= pilot.DASH_HALF_WIDTH + pilot.PLAYER_RADIUS
			return false
		_:
			return pilot.state == pilot.State.WARN and pilot.state_left <= 0.22 and pilot.attack_contains(at)
