extends Node
## All spread/ignition data is unmodified DPS per stack. Only a resolved
## tick (including the equivalent four-stack blast) uses the can multiplier.
const TICK := 0.45
const RADIUS := 78.0
const REHIT := 0.10
const HITS_PER_STEP := 48
const SOUND_GAP := 0.12
const AUTO_RANGE := 310.0
const START_DELAY := 0.32
const IGNITE_INTERVAL := 2.4
const IGNITE_DPS := 3.0
const IGNITE_STACKS := 2
const MAX_BONUS := 2.0
const FX := preload("res://script/wildfire_fx.gd")
const CAN := preload("res://script/gasoline_can.gd")

var multiplier := 1.0
var ignite_left := START_DELAY
var ignitions := 0
var detonations := 0
var hits := 0
var checks := 0
var batches := 0
var _clock := 0.0
var _sound_at := 0.0
var _fx := FX.new()
var _can := CAN.new()
var _aim: Node2D
var _sound := AudioStreamPlayer.new()
# A burst survives its dead source without retaining the actor. The target
# queue has at most one entry per live body, regardless of overlapping blasts.
var _origins := {}
var _cells := {}
var _peaks := {}
var _targets: Array[Node2D] = []
var _order: Array[int] = []
var _pending := {}
var _ready_at := {}
@onready var variety: Node = get_parent()
@onready var game: Node = variety.get_parent()

static func stats(rank: int) -> Dictionary:
	return {"bonus": minf(MAX_BONUS, 0.50 + 0.15 * maxi(0, rank - 1)) if rank > 0 else 0.0,
		"interval": IGNITE_INTERVAL, "dps": IGNITE_DPS, "stacks": IGNITE_STACKS}

func _ready() -> void:
	# After enemy status ticks and natural spread, before the next tick.
	process_physics_priority = 110
	add_child(_fx)
	add_child(_can)
	AudioManager.configure_sfx(_sound)
	_sound.stream = preload("res://assest/sounds/bomb_burst.wav")
	_sound.volume_db = -18.0
	_sound.pitch_scale = 1.35
	_sound.max_polyphony = 1
	add_child(_sound)
	set_physics_process(false)

func equip(bonus: float) -> void:
	multiplier = 1.0 + clampf(bonus, 0.0, MAX_BONUS)
	set_physics_process(bonus > 0.0)
	if bonus <= 0.0: clear_combat_effects()

func clear_combat_effects() -> void:
	_origins.clear()
	_cells.clear()
	_peaks.clear()
	_targets.clear()
	_order.clear()
	_pending.clear()
	_ready_at.clear()
	_clock = 0.0
	_sound_at = 0.0
	ignite_left = START_DELAY
	_aim = null
	_can.reset()
	_fx.reset()
	_sound.stop()

func reset() -> void:
	equip(0.0)
	detonations = 0
	ignitions = 0
	hits = 0
	checks = 0
	batches = 0

func complete() -> bool:
	return multiplier > 1.0 and game.molotov_controller.level > 0 and game.banana_fan.level > 0

# Only called by the periodic burn clock, never by a generic death callback.
func burned_down(at: Vector2, raw_dps: float) -> void:
	if not complete() or not variety._battle_active(): return
	_origins[at] = maxf(raw_dps, _origins.get(at, 0.0))
	detonations += 1

func _throw_can() -> void:
	var origin: Vector2 = game.player.global_position
	_aim = CombatTargets.nearest_hittable(origin, AUTO_RANGE * AUTO_RANGE, game)
	if _aim == null or not _aim.has_method("apply_burn"):
		_aim = null
		ignite_left = 0.2
		return
	_can.launch(origin, _aim.global_position, game.has_meta(&"mirror_target"))
	ignite_left = IGNITE_INTERVAL

func _advance_can(delta: float) -> void:
	# Track the original body, never jump across the map to a new enemy.
	var goal := _can.landing
	if is_instance_valid(_aim) and CombatTargets.accepts(_aim, game):
		goal = _aim.global_position
	if not _can.advance(delta, goal): return
	_aim = null
	# A dead target leaves its last ground point. Resolve just one live
	# occupant of that splash, respecting the mirror target and dodge state.
	var actor := CombatTargets.nearest_hittable(_can.landing, CAN.SPLASH_RADIUS * CAN.SPLASH_RADIUS, game)
	if actor == null or not actor.has_method("apply_burn"): return
	actor.apply_burn({"burn_stacks": IGNITE_STACKS, "burn_dps": IGNITE_DPS})
	_fx.ignite(actor.global_position)
	ignitions += 1

func _physics_process(delta: float) -> void:
	if multiplier <= 1.0 or get_tree().paused: return
	if not variety._battle_active():
		if _can.visible:
			_can.reset()
			_aim = null
		return
	_clock += delta
	if _can.visible: _advance_can(delta)
	ignite_left -= delta
	if ignite_left <= 0.0 and not _can.visible: _throw_can()
	if _origins.is_empty() and _pending.is_empty(): return
	if not complete():
		clear_combat_effects()
		return
	if not _origins.is_empty(): _collect()
	_deliver()

func _collect() -> void:
	batches += 1
	# Prune by simulation time, so the guard survives even if the game pauses.
	for id in _ready_at.keys():
		if _ready_at[id] <= _clock + 0.000001: _ready_at.erase(id)
	var bounds := Rect2(_origins.keys()[0], Vector2.ZERO)
	var strongest := 0.0
	var shown := 0
	for at: Vector2 in _origins:
		bounds = bounds.expand(at)
		strongest = maxf(strongest, _origins[at])
		var cell := Vector2i((at / RADIUS).floor())
		if not _cells.has(cell):
			_cells[cell] = []
			if shown < 8:
				_fx.burst(at)
				shown += 1
		_cells[cell].append(at)
		_peaks[cell] = maxf(_peaks.get(cell, 0.0), _origins[at])
	if _clock >= _sound_at:
		_sound.play()
		_sound_at = _clock + SOUND_GAP
	CombatTargets.fill_in_bounds(bounds.grow(RADIUS + 0.001), game, _targets)
	for actor in _targets:
		var id := actor.get_instance_id()
		if _ready_at.has(id) or (actor.has_method("vulnerable") and not actor.vulnerable()): continue
		var best := _best_overlap(actor.global_position, strongest)
		if best <= 0.0: continue
		if not _pending.has(id): _order.append(id)
		_pending[id] = maxf(best, _pending.get(id, 0.0))
	_targets.clear()
	_cells.clear()
	_peaks.clear()
	_origins.clear()

func _best_overlap(pos: Vector2, strongest: float) -> float:
	var best := 0.0
	var center := Vector2i((pos / RADIUS).floor())
	for y in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var cell := Vector2i(x,y)
			if not _cells.has(cell) or _peaks[cell] <= best: continue
			for at: Vector2 in _cells[cell]:
				var raw: float = _origins[at]
				if raw <= best: continue
				checks += 1
				if pos.distance_squared_to(at) > RADIUS * RADIUS: continue
				best = raw
				if best == strongest: return best
				if best == _peaks[cell]: break
	return best

func _deliver() -> void:
	for i in mini(_order.size(), HITS_PER_STEP):
		var id: int = _order.pop_back()
		var raw: float = _pending[id]
		_pending.erase(id)
		var actor := instance_from_id(id) as Node2D
		if not CombatTargets.accepts(actor, game) or not game.is_ancestor_of(actor): continue
		if actor.has_method("vulnerable") and not actor.vulnerable(): continue
		_ready_at[id] = _clock + REHIT
		hits += 1
		actor.apply_hit({"damage": 4.0 * TICK * raw * multiplier, "effect": "burn",
			"burn_stacks": 2, "burn_dps": raw, "from_status": true, "source": self,
			"quiet_crowd_feedback": i >= 4})
		# A stage change can synchronously clear every pending impact.
		if _order.is_empty() or not variety._battle_active(): return
