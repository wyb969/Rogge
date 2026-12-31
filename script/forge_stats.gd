extends RefCounted
## One skill rank drives both the live controller and its forge preview.
const SUMMONS := preload("res://script/summon_stats.gd")
const AWAKEN := {
	"summon_bastion":"磐石每次出场首次降至30%生命时，免疫伤害2秒。",
	"summon_lance":"激光沿原轨迹追加一次50%伤害的追射。",
	"summon_halo":"治疗时，机器人额外恢复最大生命的8%。",
	"pickup_up":"冲刺吸引附近的经验币。", "speed_up":"冲刺冷却缩短 25%。",
	"regen_up":"生命低于一半时触发双重回复。", "shield_up":"护盾完全挡住攻击时立即刷新冲刺。",
	"lifesteal_up":"生命低于一半时，吸血额外恢复已损生命的 2%。",
	"monster_necklace":"拾取治疗球时立即刷新冲刺。", "critical_glasses":"每第五次直接暴击造成双倍暴击伤害。",
	"left_fist":"左拳伤害提高20%。","right_fist":"右拳伤害提高20%。",
	"freeze_up":"寒冰触发时完全定身。","ice_wave":"末峰击碎冰壳，十二级解锁碎冰溅射。",
	"light_thorn":"鞭梢甩出范围鞭花，十二级解锁回抽二次命中。"
}
const ORANGE_ECHO := "冲刺时释放橙色震波，每项觉醒武器贡献自身等级两倍的伤害。"

static func orange_text(id: String) -> String:
	return AWAKEN.get(id, ORANGE_ECHO)

const PASSIVES := {
	"regen_up": "regen_level", "shield_up": "shield_level", "lifesteal_up": "lifesteal_level",
	"monster_necklace": "monster_necklace_level", "critical_glasses": "critical_glasses_level",
}
const SINGLE_SPELLS := {
	"bomb": "bomb_controller", "banana_fan": "banana_fan", "light_thorn": "light_thorn", "ice_wave": "ice_wave", "ghost_dash": "ghost_dash", "blood_vortex": "blood_vortex", "draw_slash": "draw_slash", "black_hole": "black_hole",
	"poison_trail": "poison_trail", "lightning_ring": "lightning_ring",
}
const FISTS := preload("res://script/equipment_combos.gd").FIST_MEMBERS
const MELEE := preload("res://script/melee_weapons.gd").IDS + FISTS
const AMP_MAX_LEVEL := 7
const AMP_FORGE_TIP := "锻造每升一级，战曲间隔缩短1秒，最短12秒。"
const ARCANE := preload("res://script/arcane_weapons.gd").IDS
const RELICS := preload("res://script/relic_weapons.gd").IDS
const BOOK := preload("res://script/circle_unit.gd")
const CRIT := preload("res://script/critical_glasses.gd")

static func weighted(first: float, increment: float, total: float, strongest: float) -> float:
	return first * strongest + increment * maxf(0.0, total - strongest)

static func _weapon_group(g: Node, id: String) -> Node:
	if id in FISTS or id == "dragon_amp": return g.dragon_fists
	if id in MELEE: return g.melee_weapons
	if id in ARCANE: return g.arcane_weapons
	if id in RELICS: return g.relic_weapons
	return null

static func profile(g: Node, id: String, count: int, power: float, peak: float) -> Dictionary:
	if count <= 0: return {}
	if id in SUMMONS.IDS: return SUMMONS.spec(SUMMONS.IDS.find(id), count)
	if peak < 0.0: peak = power / count
	var p: Node = g.player
	var stats: Dictionary
	var first: Dictionary
	var second: Dictionary
	var school := preload("res://script/theme_skill_school.gd")
	var multi := _weapon_group(g, id)
	if id in school.DRAGON or id in school.POCKET:
		stats = school.stats_for(id,count)
		first = school.stats_for(id,1)
		second = school.stats_for(id,2)
	elif id in preload("res://script/dimension_lab.gd").IDS:
		stats = g.dimension_lab.stats_for(id,count)
		first = g.dimension_lab.stats_for(id,1)
		second = g.dimension_lab.stats_for(id,2)
	elif multi != null:
		stats = multi.stats_for(id, count)
		if id == "dragon_amp": return stats
		first = multi.stats_for(id, 1)
		second = multi.stats_for(id, 2)
		if id in MELEE:
			stats.interval = maxf(multi.MIN_INTERVAL[id], stats.interval)
	elif SINGLE_SPELLS.has(id):
		var controller: Node = g.get(SINGLE_SPELLS[id])
		stats = controller.stats_for(mini(count,12))
		first = controller.stats_for(1)
		second = controller.stats_for(2)
	elif id == "echo_ember":
		stats = g.variety.echo_stats(count)
		# Forge milestones add two power steps. Preserve rank 9 awakening.
		stats.bonus = minf(g.variety.WILDFIRE.MAX_BONUS, weighted(0.50, 0.10, power, peak))
		return stats
	elif id == "wind_emblem":
		stats = g.variety.wind_stats(count)
		first = g.variety.wind_stats(1)
		second = g.variety.wind_stats(2)
	if not stats.is_empty():
		var key := "dps" if stats.has("dps") else "damage"
		stats[key] = weighted(first[key], second[key] - first[key], power, peak)
		if id in FISTS and count >= 9: stats.damage *= 1.20
		var milestone := mini(6, floori(count / 3.0))
		for field in ["range","radius"]:
			if stats.has(field) and id not in ["micro_cell","ice_wave","wind_emblem","echo_ember"]:
				stats[field] *= 1.0 + 0.09 * milestone
		if id == "ice_wave":
			stats.freeze_chance = minf(0.8, float(stats.freeze_chance) + 0.02 * maxi(0,count-5))
			stats.range += mini(4,maxi(0,count-5))*10
			stats.radius += 2.0*milestone
		if id == "lightning_ring": stats.bolts = mini(12, stats.bolts)
		return stats
	match id:
		"axe_up":
			var axe: Node = g.hand_weapon
			var steps := count - 1
			return {"damage": weighted(14.0, 8.0 + 0.6 * clampi(g.current_level,0,30), power, peak),
				"speed": mini(axe.MAX_FLIGHT_SPEED, roundi(axe.BASE_FLIGHT_SPEED * (1.0 + 0.12 * steps + 0.015 * steps * steps)))}
		"circle_up":
			var base := BOOK.damage_for(g.current_level, 1)
			return {"damage": weighted(base, 0.15 * base, power, peak), "count": g.circle_weapon.count_for(count)}
		"gun_up":
			var gun: Node = g.gun_weapon
			var start: int = gun.damage_for_upgrade(1)
			var delta: int = gun.damage_for_upgrade(2) - start
			return {"lo": roundi(weighted(start + 5, delta, power, peak)), "hi": roundi(weighted(start + 15, delta, power, peak))}
		"drone_up":
			var d: Node = g.drone_controller
			return {"damage": weighted(d.get_damage(1),d.get_damage(2)-d.get_damage(1),power,peak), "count": mini(8, d.get_drone_count(count))}
		"molotov_up":
			var fire: Node = g.molotov_controller
			return {"dps": weighted(fire.get_burn_dps(1),fire.get_burn_dps(2)-fire.get_burn_dps(1),power,peak)}
		"freeze_up":
			var ice: Node = g.freeze_controller
			return {"vulnerability": weighted(ice.get_frozen_bonus(1),ice.get_frozen_bonus(2)-ice.get_frozen_bonus(1),power,peak)}
		"speed_up": return {"speed_bonus": p.SPEED_CARD_BONUS * power}
		"pickup_up": return {"range_bonus": (p.PICKUP_CARD_SCALE - 1.0) * power}
		"regen_up": return {"heal": weighted(p.REGEN_BASE_AMOUNT,p.REGEN_AMOUNT_STEP,power,peak)}
		"monster_necklace": return {"heal": p.necklace_base_heal(1) * power}
		"shield_up": return {"shield": weighted(p.SHIELD_GAIN_BASE,p.SHIELD_GAIN_STEP,power,peak)}
		"lifesteal_up":
			return {"percent": weighted(p.lifesteal_percent_for(1),p.LIFESTEAL_PERCENT_STEP,power,peak),
				"cap": weighted(p.lifesteal_cap_for(1),p.LIFESTEAL_CAP_STEP,power,peak), "flat": p.LIFESTEAL_FLAT * peak}
		"critical_glasses":
			return CRIT.forge_profile(count, power)
	return {}

static func set_awakening(p: Node, id: String, rank: int, enabled: bool) -> void:
	if AWAKEN.has(id):
		if enabled: p.awakened[id] = true
		else: p.awakened.erase(id)
		if id == "critical_glasses" and not enabled: p.awakened_crits = 0
	elif id != "dragon_amp":
		if enabled: p.orange_weapons[id] = rank
		else: p.orange_weapons.erase(id)

static func apply(g: Node, id: String, old_count: int, count: int, old_power: float, power: float, peak := -1.0) -> void:
	var p: Node = g.player
	var data := profile(g, id, count, power, peak)
	# Recalculating an unchanged rank for a hero level-up must leave
	# the temporary orange awakening on the axe and books intact.
	if old_count != count or count == 0: set_awakening(p, id, count, count >= 9)
	if id in SUMMONS.IDS:
		g.summons.set_forged_stats(id, mini(count, SUMMONS.MAX_RANK), data)
		return
	if PASSIVES.has(id):
		p.set(PASSIVES[id],count)
		if count > 0: p.forged_passives[id] = data
		else: p.forged_passives.erase(id)
		if id == "shield_up" and count == 0:
			p.clear_jade_shield()
		if id == "regen_up" and count == 0: p._regen_acc = 0.0
		return
	var school := preload("res://script/theme_skill_school.gd")
	var multi := _weapon_group(g, id)
	if id in school.DRAGON or id in school.POCKET:
		var owner: Node = g.turtle_school if id in school.DRAGON else g.pocket_school
		owner.set_forged_stats(id,count,data)
		return
	if id in preload("res://script/dimension_lab.gd").IDS:
		g.dimension_lab.set_forged_stats(id,count,data)
		return
	if multi != null:
		multi.set_forged_stats(id, count, data)
		return
	if SINGLE_SPELLS.has(id):
		var controller: Node = g.get(SINGLE_SPELLS[id])
		if count <= 0:
			controller.reset()
			# This member has a separate controller. A paused sacrifice or
			# equipment loan must retire the summon before the next physics tick.
			if id == "light_thorn": g.arcane_weapons.whips.cancel_skill(id)
		else:
			if count > old_count: controller.upgrade()
			controller.level = count
			if id == "lightning_ring": controller.forged_stats = data
			else: controller._stats = data
		return
	match id:
		"axe_up":
			var axe: Node = g.hand_weapon
			if count == 0:
				axe.start_unequipped()
				axe.flying_out = false
				axe.returning = false
				axe.rotation = 0.0
			else:
				if old_count == 0: axe.handle_level_up(g.current_level)
				axe.level = count
				axe.weapon_demage = data.damage
				axe.max_speed = data.speed
		"circle_up":
			var book: Node = g.circle_weapon
			if count == 0: book.start_unequipped()
			else:
				book.current_level = g.current_level
				book.card_level = count
				book.num_weapons = data.count
				book.rotation_speed = book.rotation_for(count)
				book.set_process(true)
				book.spawn_weapons()
				for unit in book.get_children(): unit.weapon_demage = data.damage
		"gun_up": g.gun_weapon.set_forged_rank(count, data)
		"drone_up": g.drone_controller.set_forged_rank(count, data)
		"molotov_up":
			var fire: Node = g.molotov_controller
			if count > old_count: fire.upgrade()
			fire.level = count
			fire.forged_dps = data.get("dps", -1.0)
		"freeze_up":
			g.freeze_controller.level = count
			g.freeze_controller.forged_bonus = data.get("vulnerability", -1.0)
		"speed_up": p.speed_up(p.SPEED_CARD_BONUS * (power - old_power))
		"pickup_up":
			var base: float = p.PICKUP_CARD_SCALE - 1.0
			p.pick_up_upgrade((1.0 + base * power) / (1.0 + base * old_power))
		"wind_emblem", "echo_ember":
			g.variety.set_forged_stats(id, count, data)

static func describe(g: Node, id: String, count: int, power: float, peak := -1.0, crimson := false, tank_kept := true) -> String:
	if count <= 0: return "—"
	var data := preload("res://script/equipment_combos.gd").combat_stats(id,profile(g,id,count,power,peak),crimson)
	if id == "echo_ember":
		return L10n.text("灼烧 +%s%%") % CardNumbers.number(data.bonus * 100)
	if id == "molotov_up" and tank_kept: data.dps *= g.variety.wildfire.multiplier
	if id == "dragon_amp":
		return L10n.text("近战 +%s%%") % CardNumbers.number(data.bonus * 100) + " · %ss" % CardNumbers.number(data.interval)
	if id == "summon_bastion":
		return L10n.text("生命 %s") % data.hp + (" · " + L10n.text("削防 %s%%") % roundi(data.shred * 100) if count >= 4 else "")
	if id == "summon_lance":
		return L10n.text("激光 %s伤") % data.dmg + (" · " + L10n.text("导弹 ×%s") % data.missiles if data.missiles else "")
	if id == "summon_halo":
		return L10n.text("回复 %s生命") % data.heal + (" · " + L10n.text("增伤 %s%%") % roundi(data.buff * 100) if count >= 4 else "")
	if data.has("lo"): return "%s %d–%d" % [L10n.text("基础伤害"), data.lo, data.hi]
	if data.has("chance"):
		return "%s %s%% · ×%s" % [L10n.text("暴击率"), CardNumbers.number(100.0 * data.chance),CardNumbers.number(data.crit)]
	var attributes := [
		["damage","单次伤害",1.0], ["dps","每秒伤害",1.0], ["speed_bonus","移速",1.0],
		["range_bonus","拾取半径",100.0], ["vulnerability","冻伤增伤",100.0],
		["heal","每次回复",1.0], ["shield","每杀护盾",1.0], ["bonus","基础伤害",100.0],
		["cap","每次回复上限",1.0]]
	for attribute in attributes:
		if data.has(attribute[0]):
			var plus := "+" if attribute[0] in ["speed_bonus","range_bonus","bonus"] else ""
			var suffix := "%" if attribute[2] == 100.0 else ""
			var summary := "%s %s%s%s" % [L10n.text(attribute[1]),plus,CardNumbers.number(data[attribute[0]] * attribute[2]),suffix]
			if data.has("count"): summary += " ×%d" % data.count
			return summary
	return "—"
