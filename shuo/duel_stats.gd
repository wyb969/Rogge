extends RefCounted
## One snapshot per attempt. No difficulty, temporary shields, active blessings,
## remaining health or timer in this snapshot.
const FORGE := preload("res://script/forge_inventory.gd")
const CRIT := preload("res://script/critical_glasses.gd")
const PASSIVES := ["pickup_up","speed_up","shield_up","lifesteal_up","regen_up","monster_necklace","critical_glasses"]
const BASE_HP := 5800.0
const DEMON_BASE_CAP := 2400.0
const SONG_WEAPONS := FORGE.STATS.MELEE + ["axe_up","circle_up","thorn_whip","lightning_whip","light_thorn","draw_slash"]
const MEMORY := 1.8
const DECAY := exp(-1.0/(60.0*MEMORY))
var health := BASE_HP
var force := 1.0
var guard := 0.0
var pressure := 0.0
var _opening := 1.0
var _unguarded_share := 0.0

static func attack_scale(max_hp: float, reduction: float) -> float:
	# Only match part of permanent durability. Every armor pick still helps.
	var vitality := maxf(1.0, max_hp / 1100.0)
	return minf(2.6, pow(vitality,0.74) / pow(1.0-clampf(reduction,0.0,0.6),0.56))

static func strike(raw: int, melee: float, arrow: bool, scale: float) -> int:
	return roundi(raw * (sqrt(scale) if arrow else melee * scale))

static func inner_demon_attack_scale(max_hp: float, reduction: float) -> float:
	# The mirror uses the player's effective durability after the draw.
	# Match only its square root so each defensive pick pays off.
	var durability := max_hp / (1.0 - clampf(reduction,0.0,0.6))
	return clampf(0.13 * sqrt(maxf(0.0,durability)/700.0),0.10,0.32)

static func _crit_factor(p: Node) -> float:
	var rank: int = p.critical_glasses_level
	var chance := CRIT.chance_for(rank)
	var crit := CRIT.damage_multiplier_for(rank)
	if p.forged_passives.has("critical_glasses"):
		chance = p.forged_passives.critical_glasses.chance
		crit = p.forged_passives.critical_glasses.crit
	if p.awakened.has("critical_glasses"): crit *= 1.2
	return sqrt(1.0 + chance * (crit-1.0))

func configure_inner_demon(game: Node) -> void:
	var p: Node = game.player
	force = inner_demon_attack_scale(p.max_player_health,p.damage_reduction)
	var gear: Node = game.equipment_panel
	var direct := 0.0
	var periodic := 0.0
	var song_rank: int = gear.get_level("dragon_amp")
	var melee := 1.0
	if song_rank > 0:
		melee += game.dragon_fists.stats_for("dragon_amp",song_rank).bonus
	# Estimate single-target output from the same profiles as the forge.
	# Never count enemies pierced or killed, or temporary song/guardian buffs.
	for id in gear.EQUIP_DEFS:
		if id in PASSIVES or id in ["echo_ember","freeze_up","dragon_amp"]: continue
		var rank: int = gear.get_level(id)
		if rank <= 0: continue
		var power := FORGE.power_for(rank) if game.forge.enabled else float(rank)
		var profile := FORGE.STATS.profile(game,id,rank,power,1.0)
		var stats := FORGE.COMBOS.combat_stats(id,profile,gear.crimson_active)
		if stats.has("dps"):
			# Partial ground coverage. Status damage cannot crit or build stagger.
			periodic += 0.5 * stats.dps
		elif id=="gun_up":
			# Ranged contacts deal roughly half as much as melee.
			var average_shot: float = (stats.lo+stats.hi) * 0.5
			direct += 0.5 * average_shot / game.gun_weapon.fire_interval
		elif id=="drone_up":
			# Count the laser ticks, discounted for range and respawn downtime.
			direct += 1.5 * stats.damage * stats.count / game.drone_controller.get_fire_cd()
		elif id=="circle_up":
			direct += stats.damage * stats.count * melee
		elif id=="wind_emblem":
			# A dash must also end close enough to land the pulse.
			direct += 0.5 * stats.damage / (p.dash_base_cooldown()*p.cooldown_scale)
		elif id=="ghost_dash":
			periodic += stats.damage / (stats.interval * p.cooldown_scale)
		else:
			var hit := float(stats.get("damage",0.0)) * (melee if id in SONG_WEAPONS else 1.0)
			direct += hit / maxf(0.1,stats.get("interval",1.0))
	var output := direct * _crit_factor(p) + periodic
	health = minf(DEMON_BASE_CAP,80.0 + roundf(5.0 * output))
	_opening = 1.0
	# Keep ordinary hits effective even after losing all but one weapon. Under sustained
	# pressure at least an eighth of the post-crit damage always gets through.
	guard = maxf(24.0,health * MEMORY * 0.028)
	_unguarded_share = 0.125
	pressure = 0.0

func configure(game: Node) -> void:
	var p: Node = game.player
	force = attack_scale(p.max_player_health,p.damage_reduction)
	_unguarded_share = 0.0
	var power := 0.0
	var gear: Node = game.equipment_panel
	for id in gear.EQUIP_DEFS:
		if id in PASSIVES: continue
		var rank: int = gear.get_level(id)
		if rank<=0: continue
		var strength: float = FORGE.power_for(rank) if game.forge.enabled else float(rank)
		if id=="gun_up": strength /= maxf(0.5,p.cooldown_scale)
		power += strength
	power *= _crit_factor(p)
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
	var guarded := span * (_curve(pressure/threshold)-_curve(before/threshold))
	return lerpf(guarded,amount,_unguarded_share)
