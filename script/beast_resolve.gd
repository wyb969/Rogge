extends RefCounted
## Snapshot permanent equipment and durability once, before difficulty is applied.
## Each falcon remembers only its own incoming hits.
const DUEL := preload("res://shuo/duel_stats.gd")
const MAX_REDUCTION := 0.80
const COUNTER_SCALE := 1.25
const MEMORY := 1.45
# Raw damage to halve the guarded portion of a single burst, per body.
const BURST := [460.0, 540.0, 300.0, 700.0]

var health_scale := 1.0
var pressure := 0.0
var _span := 0.0
var _force := 1.0

func configure(game: Node, stage: int) -> void:
	# Share Shuo's equipment valuation (forging, critical hits and gun speed).
	# The starter allowance leaves sparse, low-rank kits untouched.
	var profile := DUEL.new()
	profile.configure(game)
	var excess := maxf(0.0, profile.health / DUEL.BASE_HP - 1.0)
	health_scale = 1.0 + minf(1.4, 2.40 * excess)
	var factor := minf(1.0, excess * 7.0)
	_span = BURST[clampi(stage - 3, 0, 3)] * health_scale / factor if factor > 0.0 else 0.0
	pressure = 0.0
	var hero: Node = game.player
	var vitality := maxf(500.0, hero.max_player_health) / 750.0
	var taken := 1.0 - clampf(hero.damage_reduction, 0.0, 0.6)
	# Only partly match permanent durability. Armor still reduces the final hit.
	_force = 1.75 * minf(2.5, pow(vitality, 0.62) / pow(taken, 0.4))

func tick(delta: float) -> void:
	if pressure > 0.0:
		pressure *= exp(-delta / MEMORY)
		if pressure < 0.001: pressure = 0.0

func guard_damage(raw: float, exposed: bool) -> float:
	if raw <= 0.0: return 0.0
	if exposed: return raw * COUNTER_SCALE
	if _span <= 0.0: return raw
	# Integrate 1/(1+x/span)^2 over the hit. Splitting a burst into multiple
	# packets on the same tick preserves damage, even when their sizes differ.
	var start := _span / (_span + pressure)
	pressure += raw
	var finish := _span / (_span + pressure)
	return raw * (1.0 - MAX_REDUCTION * (1.0 - start * finish))

func reduction() -> float:
	if _span <= 0.0: return 0.0
	var remaining := _span / (_span + pressure)
	return MAX_REDUCTION * (1.0 - remaining * remaining)

func strike_power(raw: float) -> float:
	return raw * _force
