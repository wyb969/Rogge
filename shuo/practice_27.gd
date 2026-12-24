extends RefCounted
## One hero perk, four opening cards, 26 picks and five rest choices.
## Practice only. Use a private RNG so the test seed never replaces gameplay RNG.
const START := preload("res://script/starter_lottery.gd")
const COMBOS := preload("res://script/equipment_combos.gd")
const REST := ["max_hp", "defense", "cooldown", "move_speed", "regen_up", "lifesteal_up"]
const SUPPORT := ["speed_up","regen_up","lifesteal_up","shield_up","freeze_up","monster_necklace"]
const OTHER := ["molotov_up","black_hole","poison_trail","banana_fan","wind_emblem","echo_ember",
	"portal_gun","errand_box","micro_cell","solar_flare","kienzan","kamehameha"]

static func roll(key: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var pool := START.WEAPONS.duplicate()
	pool.append_array(OTHER)
	var ids := []
	match rng.randi_range(0,9):
		0: ids.append_array(COMBOS.CRIMSON_MEMBERS)
		1: ids.append_array(COMBOS.ARSENAL_MEMBERS)
		2: ids.append_array(COMBOS.FIST_MEMBERS)
		_: pass
	for id in ids: pool.erase(id)
	if ids.is_empty():
		var first: String = START.WEAPONS[rng.randi_range(0,START.WEAPONS.size()-1)]
		if first == "ghost_dash": first = "draw_slash"
		ids.append(first)
		pool.erase(first)
	var breadth := rng.randi_range(4,7)
	while ids.size()<breadth:
		ids.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	var ranks := {}
	for id in ids: ranks[id] = 1
	var crit := rng.randi_range(0,6)
	if crit>0: ranks["critical_glasses"] = crit
	for i in 30-crit-breadth:
		var id: String
		if rng.randf()<0.2: id = SUPPORT[rng.randi_range(0,SUPPORT.size()-1)]
		else: id = ids[mini(rng.randi_range(0,breadth-1),rng.randi_range(0,breadth-1))]
		ranks[id] = ranks.get(id,0)+1
	var choices := []
	for i in 5:
		var reward: String = REST[rng.randi_range(0,REST.size()-1)]
		choices.append("max_hp" if reward=="defense" and choices.count("defense")>=4 else reward)
	return {"ranks":ranks, "rest":choices}

static func equip(game: Node, key: int) -> void:
	var kit := roll(key)
	for id in kit.ranks:
		for i in int(kit.ranks[id]): game._on_upgrade_selected(id)
	for id in kit.rest: game._on_rest_reward(id)
	for i in 4: game.beast_powers.unlock(i)
