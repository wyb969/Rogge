extends Node2D
## Short-lived reactions. The original skills own casts, ranks and cooldowns.
## A rebound winds up in physics time, tracking the player until the line fires.

const FX := preload("res://script/horizon_fx.gd")
const STORM_TIME := 0.52
const MIASMA_TIME := 0.44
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
	_eye_left = STORM_TIME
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
	_burst_left = MIASMA_TIME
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
		var side := a.direction_to(b).orthogonal()
		if line.age < CHARGE:
			var t := line.age / CHARGE
			draw_dashed_line(a, b, Color(CYAN, 0.65), 1.5, 5)
			var head := a.lerp(b,t*t)
			draw_line(a, head, Color(WHITE,0.9), 2)
			FX.glint(self, head, 5 + 3*t, WHITE)
			for i in 2:
				var angle := t * PI + i * PI
				draw_arc(a, 17 - 10*t, angle, angle + 2.3, 8, LILAC if i else CYAN, 3)
			continue
		var progress := (line.age - CHARGE) / FLASH
		var fade := 1.0 - progress
		draw_line(a, b, Color(CYAN,0.16*fade), HALF_WIDTH*2)
		for sign_dir in [-1, 1]:
			var offset: Vector2 = side * sign_dir * HALF_WIDTH * sin(progress * PI)
			var peak: Vector2 = a.lerp(b, 0.24 + progress*0.52) + offset
			var color := Color(LILAC if sign_dir < 0 else CYAN,fade)
			if offset.length_squared() > 0.01 and a.distance_squared_to(b) > 1:
				draw_colored_polygon(PackedVector2Array([a,peak,b,peak-offset*0.6]), color)
			FX.glint(self, peak, 7*fade, Color(WHITE,fade))
		draw_line(a, b, Color(WHITE,fade), 4*fade)
	if _eye_left > 0.0:
		FX.storm(self, to_local(_eye), _eye_radius, 1.0 - _eye_left/STORM_TIME)
	if _burst_left > 0.0:
		var t := 1.0 - _burst_left/MIASMA_TIME
		for i in _clouds.size():
			var center := to_local(_clouds[i])
			var f := maxf(0, t - 0.018*i)
			draw_set_transform(center, (i % 3 - 1) * 0.38)
			FX.blit(self, FX.MIASMA, mini(17, int(f*18)), Vector2.ZERO, _burst_radius * 1.22, 0.85)
			draw_set_transform(Vector2.ZERO)
			var mote := center + Vector2.from_angle(i*2.4 + f*2) * _burst_radius * f
			FX.glint(self, mote - Vector2.DOWN*f*18, 5*(1-f), Color(LILAC,1-f))
