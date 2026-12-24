extends RefCounted
## One snapshot per attempt. No difficulty, temporary shields, active blessings,
## remaining health or timer in this snapshot.
const FORGE := preload("res://script/forge_inventory.gd")
const CRIT := preload("res://script/critical_glasses.gd")
const PASSIVES := ["pickup_up","speed_up","shield_up","lifesteal_up","regen_up","monster_necklace","critical_glasses"]
const BASE_HP := 5800.0
const MEMORY := 1.8
const DECAY := exp(-1.0/(60.0*MEMORY))
var health := BASE_HP
var force := 1.0
var guard := 0.0
var pressure := 0.0
var _opening := 1.0

static func attack_scale(max_hp: float, reduction: float) -> float:
	# Only match part of permanent durability. Every armor pick still helps.
	var vitality := maxf(1.0, max_hp / 1100.0)
	return minf(2.6, pow(vitality,0.74) / pow(1.0-clampf(reduction,0.0,0.6),0.56))

static func strike(raw: int, melee: float, arrow: bool, scale: float) -> int:
	return roundi(raw * (sqrt(scale) if arrow else melee * scale))

func configure(game: Node) -> void:
	var p: Node = game.player
	force = attack_scale(p.max_player_health,p.damage_reduction)
	var power := 0.0
	var gear: Node = game.equipment_panel
	for id in gear.EQUIP_DEFS:
		if id in PASSIVES: continue
		var rank: int = gear.get_level(id)
		if rank<=0: continue
		var strength: float = FORGE.power_for(rank) if game.forge.enabled else float(rank)
		if id=="gun_up": strength /= maxf(0.5,p.cooldown_scale)
		power += strength
	var rank: int = p.critical_glasses_level
	var chance := CRIT.chance_for(rank)
	var crit := CRIT.damage_multiplier_for(rank)
	if p.forged_passives.has("critical_glasses"):
		chance = p.forged_passives.critical_glasses.chance
		crit = p.forged_passives.critical_glasses.crit
	if p.awakened.has("critical_glasses"): crit *= 1.2
	power *= sqrt(1.0 + chance * (crit-1.0))
	var excess := maxf(0.0,power-10.0)
	health = BASE_HP + roundf(82.0*minf(excess,110.0))
	# Scale the guard before the run's difficulty multiplier is applied to HP.
	# A starter loadout keeps the original damage ratios.
	# Give sparse hits some of the added HP back. A room-clearing loadout
	# should not be penalised twice for its weaker single-target damage.
	_opening = minf(1.65,health/BASE_HP)
	guard = 0.0
	if excess>0.0:
		guard = health * MEMORY * 0.0139 / minf(1.0,excess/10.0)
	pressure = 0.0

func tick() -> void:
	pressure *= DECAY

static func _curve(x: float) -> float:
	return log(x + sqrt(1.0+x*x))

func absorb(amount: float, weak: bool) -> float:
	if guard<=0.0 or amount<=0.0: return amount
	# Integrate diminishing returns over the hit, after crits and shatter.
	# Splitting a hit across bullets in one tick gives the same result.
	var span := guard * (1.45 if weak else 1.0)
	var threshold := span / _opening
	var before := pressure
	pressure += amount
	return span * (_curve(pressure/threshold)-_curve(before/threshold))
