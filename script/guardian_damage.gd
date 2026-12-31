extends RefCounted
## One packet per impact. Delivery (melee/projectile) is independent of the
## equipped weapon, owner and element. A returning axe is a thrown weapon,
## and a fighter's lash is both a summon hit and an electric one.
const RULE := preload("res://script/guardian_counters.gd")
const FIRE := 1 << RULE.FIRE
const ICE := 1 << RULE.ICE
const ELECTRIC := 1 << RULE.ELECTRIC
const POISON := 1 << 3
const ELEMENTS := FIRE | ICE | ELECTRIC | POISON
const SUMMON := 1 << 4
const WEAPON := 1 << 5
const RANGED := 1 << 6
const MELEE := 1 << 7

# Prefer the specific attack ID when a single effect/controller is reused.
# Never infer delivery from boss distance, source node name or impact sound.
const ATTACKS := {
	&"bot_laser": SUMMON | RANGED, &"bot_rocket": SUMMON | RANGED,
	&"atlas_cannon": SUMMON | RANGED, &"atlas_slam": SUMMON | MELEE,
	&"drone": SUMMON | RANGED, &"drone_laser": SUMMON | RANGED,
	&"errand_box": SUMMON | MELEE, &"worker_zap": SUMMON | ELECTRIC,
	&"fighter_whip": SUMMON | MELEE | ELECTRIC,
	&"lightning_whip": WEAPON | MELEE | ELECTRIC,
	&"thorn_whip": WEAPON | MELEE, &"light_thorn": WEAPON | MELEE,
	&"left_fist": WEAPON | MELEE, &"right_fist": WEAPON | MELEE,
	&"twin_fangs": WEAPON | MELEE, &"star_maul": WEAPON | MELEE,
	&"cloud_pike": WEAPON | MELEE, &"draw_slash": WEAPON | MELEE,
	&"ghost_dash": WEAPON | MELEE, &"blood_vortex": WEAPON | MELEE,
	&"circle_up": MELEE,
	&"axe_up": WEAPON | RANGED, &"silver_knife": WEAPON | RANGED,
	&"cross_blade": WEAPON | RANGED,
	&"aws": RANGED, &"gun": RANGED, &"projectile": RANGED,
	&"rune_bolt": RANGED, &"portal_gun": RANGED, &"bomb": RANGED,
	&"banana_fan": RANGED, &"pulse_aura": RANGED, # prism beam, not the aura's visual_effect
	&"molotov": RANGED | FIRE, &"burn": FIRE, &"burn_tick": FIRE,
	&"ice_wave": RANGED | ICE, &"ice_spikes": ICE,
	&"lightning": RANGED | ELECTRIC, &"micro_cell": ELECTRIC,
	&"lightning_ring": ELECTRIC, &"thunder_blessing": ELECTRIC,
	&"electric_grid": ELECTRIC, &"poison_trail": POISON,
}

static func _traits(hit: Dictionary) -> int:
	return ATTACKS.get(hit.get("attack", hit.get("effect", &"")), 0)

static func multiplier(hit: Dictionary, kind: int, immunity: int) -> float:
	if kind < 0 or kind == RULE.CONTROL: return 1.0
	var traits := _traits(hit)
	# Final terrain damage still respects immunity. Its raw value and status
	# echoes are already computed, so never roll a second damage modifier.
	if kind == RULE.ELEMENT and immunity >= RULE.FIRE and immunity <= RULE.ELECTRIC and traits & (1 << immunity):
		return 0.0
	if hit.get("damage_is_final", false): return 1.0
	match kind:
		RULE.SUMMON:
			if traits & SUMMON: return 0.7
			if traits & WEAPON: return 1.3
		RULE.ELEMENT:
			if (traits & ELEMENTS) == 0: return 2.0
		RULE.DISTANCE:
			if traits & RANGED: return 0.7
			if traits & MELEE: return 1.3
	return 1.0
