extends Node2D
## Short-lived reactions. The original skills own casts, ranks and cooldowns.
## A rebound winds up in physics time, tracking the player until the line fires.

const CHARGE := 0.32
const FLASH := 0.24
const HALF_WIDTH := 12.0
const CLOUD_COUNT := 6
const MAX_LINES := 8
const CYAN := GamePalette.PLAYER_CYAN
const LILAC := GamePalette.POISON_LIGHT
const WHITE := GamePalette.HIT_FLASH_WHITE

class PrismLine:
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var age := CHARGE + FLASH
	var damage := 0.0

@onready var game: Node = get_parent()
var _lines: Array[PrismLine] = []
var _targets: Array[Node2D] = []
var _clouds: Array[Vector2] = []
var _burst_radius := 0.0
var _burst_left := 0.0
var _eye := Vector2.ZERO
var _eye_radius := 0.0
var _eye_left := 0.0
var _generation := 0

func _ready() -> void:
	z_index = 12
	for i in MAX_LINES: _lines.append(PrismLine.new())
	game.player.dash_completed.connect(_on_dash_completed)
	clear_combat_effects()

func clear_combat_effects() -> void:
	_generation += 1
	for line in _lines: line.age = CHARGE + FLASH
	_targets.clear()
	_clouds.clear()
	_burst_left = 0.0
	_eye_left = 0.0
	set_physics_process(false)
	queue_redraw()

func _active() -> bool:
	return not game.spawner._run_closed and game.variety._battle_active()

func rune_rebound(at: Vector2, damage: float) -> void:
	if not _active(): return
	for line in _lines:
		if line.age < CHARGE + FLASH: continue
		line.start = at
		line.end = game.player.global_position
		line.age = 0.0
		line.damage = damage
		set_physics_process(true)
		queue_redraw()
		return

func _physics_process(delta: float) -> void:
	if get_tree().paused: return
	if not _active():
		clear_combat_effects()
		return
	var generation := _generation
	_burst_left = maxf(0.0, _burst_left - delta)
	_eye_left = maxf(0.0, _eye_left - delta)
	var visible_effect := _burst_left > 0 or _eye_left > 0
	for line in _lines:
		if line.age >= CHARGE + FLASH: continue
		var winding := line.age < CHARGE
		line.age += delta
		if winding:
			var ranks: Dictionary = game.arcane_weapons.levels
			if ranks.rune_bolt == 0 or ranks.pulse_aura == 0:
				line.age = CHARGE + FLASH
				continue
			line.end = game.player.global_position
			if line.age >= CHARGE:
				_fire(line)
				if generation != _generation: return
		visible_effect = visible_effect or line.age < CHARGE + FLASH
	set_physics_process(visible_effect)
	queue_redraw()

func _fire(line: PrismLine) -> void:
	AudioManager.play_juice("prism")
	var generation := _generation
	_targets.clear()
	var bounds := Rect2(line.start,Vector2.ZERO).expand(line.end).grow(HALF_WIDTH + 0.01)
	CombatTargets.fill_in_bounds(bounds,game,_targets)
	for actor in _targets:
		var point := Geometry2D.get_closest_point_to_segment(actor.global_position,line.start,line.end)
		if point.distance_squared_to(actor.global_position) > HALF_WIDTH * HALF_WIDTH: continue
		_hit(actor, line.start, line.damage, &"pulse_aura")
		if generation != _generation: return

func collapse(at: Vector2, radius: float) -> void:
	if game.lightning_ring.level <= 0 or not _active(): return
	var generation := _generation
	var damage: float = game.lightning_ring._current_stats().damage
	AudioManager.play_juice("storm")
	_eye = at
	_eye_radius = radius
	_eye_left = FLASH * 1.5
	set_physics_process(true)
	queue_redraw()
	_targets.clear()
	CombatTargets.fill_in_radius(at, radius*radius, game, _targets)
	for actor in _targets:
		_hit(actor, at, damage, &"lightning_ring")
		if generation != _generation: return

func _on_dash_completed(_at: Vector2) -> void:
	if game.variety.wind_level <= 0 or game.poison_trail.level <= 0 or not _active(): return
	# Query a single bounding box for the whole chain. One hit per target,
	# independent of overlapping clouds or the player's dash speed.
	_clouds.clear()
	game.poison_trail.newest_clouds(_clouds, CLOUD_COUNT)
	if _clouds.is_empty(): return
	AudioManager.play_juice("miasma")
	var generation := _generation
	var stats: Dictionary = game.poison_trail._stats
	_burst_radius = stats.radius * 1.5
	_burst_left = FLASH * 1.5
	set_physics_process(true)
	queue_redraw()
	var bounds := Rect2(_clouds[0], Vector2.ZERO)
	for center in _clouds: bounds = bounds.expand(center)
	_targets.clear()
	CombatTargets.fill_in_bounds(bounds.grow(_burst_radius + 0.01), game, _targets)
	for actor in _targets:
		for center in _clouds:
			if center.distance_squared_to(actor.global_position) > _burst_radius * _burst_radius: continue
			_hit(actor, center, 2.0 * stats.dps, &"poison_trail")
			if generation != _generation: return
			break

func _hit(actor: Node2D, origin: Vector2, damage: float, effect: StringName) -> void:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.has_method("apply_hit"): return
	if actor.has_method("vulnerable") and not actor.vulnerable(): return
	actor.apply_hit({"damage":damage, "direction":origin.direction_to(actor.global_position),
		"effect":effect, "source":self, "from_status":true})

func _draw() -> void:
	for line in _lines:
		if line.age >= CHARGE + FLASH: continue
		var a := to_local(line.start)
		var b := to_local(line.end)
		if line.age < CHARGE:
			var t := line.age / CHARGE
			draw_dashed_line(a, b, Color(CYAN, 0.7), 1.5, 5)
			draw_line(a, a.lerp(b,t), Color(WHITE, 0.9), 2)
			draw_arc(a, 13 - 6*t, PI/2, PI/2 + TAU, 4, CYAN, 3)
		else:
			var fade := 1.0 - (line.age - CHARGE) / FLASH
			draw_line(a, b, Color(CYAN,0.18*fade), HALF_WIDTH*2)
			draw_line(a, b, Color(CYAN,fade), 7*fade)
			draw_line(a, b, Color(WHITE,fade), 3*fade)
			for i in 4:
				var p := a.lerp(b, (i+0.5)/4.0)
				draw_arc(p, 9*fade, 0, TAU, 4, Color(WHITE,fade), 1.5)
	if _eye_left > 0:
		var fade := _eye_left / (FLASH * 1.5)
		var eye := to_local(_eye)
		draw_circle(eye, _eye_radius, Color(GamePalette.VOID, fade*0.20))
		draw_arc(eye, _eye_radius, 0, TAU, 48, Color(CYAN,fade), 3)
		for i in 7:
			var d := Vector2.from_angle(i*TAU/7.0)
			var arc := PackedVector2Array([eye, eye+d*_eye_radius*0.35, eye+d.rotated(0.38)*_eye_radius*0.4, eye+d*_eye_radius])
			draw_polyline(arc, Color(GamePalette.VOID,fade), 6)
			draw_polyline(arc, Color(WHITE,fade), 2)
	if _burst_left > 0:
		var fade := _burst_left / (FLASH * 1.5)
		for i in _clouds.size():
			var center := to_local(_clouds[i])
			var angle := i*2.4 + fade*PI
			draw_circle(center, _burst_radius, Color(GamePalette.POISON, fade*0.12))
			draw_arc(center, _burst_radius*(1.0 - 0.36*fade), angle, angle+PI, 14, Color(LILAC,fade), 2)
			draw_arc(center, _burst_radius*0.7, angle+PI, angle+1.6*PI, 10, Color(WHITE,fade), 1.5)
