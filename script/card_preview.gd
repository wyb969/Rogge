extends RefCounted

const SUMMONS := preload("res://script/summon_stats.gd")
const GHOST_DASH := preload("res://script/ghost_dash.gd")
const BLOOD_VORTEX := preload("res://script/blood_vortex.gd")
const DRAW_SLASH := preload("res://script/draw_slash.gd")
const ICE_WAVE := preload("res://script/ice_wave.gd")
const LIGHT_THORN := preload("res://script/light_thorn.gd")
const FAN := preload("res://script/banana_fan.gd")
const HOLE := preload("res://script/black_hole.gd")
const POISON := preload("res://script/poison_trail.gd")
const ARCANE := preload("res://script/arcane_weapons.gd")
const RELICS := preload("res://script/relic_weapons.gd")
const BOMB := preload("res://script/bomb_controller.gd")
const RING := preload("res://script/lightning_ring.gd")
const VARIETY := preload("res://script/run_variety.gd")
const CRIT := preload("res://script/critical_glasses.gd")
const BOOK := preload("res://script/circle_unit.gd")
const COMBOS := preload("res://script/equipment_combos.gd")

static func _row(rows: Array[Dictionary], label: String, before: float, after: float, unit: String = "", relative: bool = true, cost: bool = false) -> void:
	rows.append(CardNumbers.change(label,before,after,unit,relative,cost))

static func rank_for(game: Node, id: String) -> int:
	if id in SUMMONS.IDS: return game.summons.levels.get(id,0)
	match id:
		"axe_up": return game.hand_weapon.level
		"circle_up": return game.circle_weapon.card_level
		"gun_up": return game.gun_weapon.level
		"drone_up": return game.drone_controller.level
		"molotov_up": return game.molotov_controller.level
		"freeze_up": return game.freeze_controller.level
		"regen_up": return game.player.regen_level
		"lifesteal_up": return game.player.lifesteal_level
		"shield_up": return game.player.shield_level
		"monster_necklace": return game.player.monster_necklace_level
		"critical_glasses": return game.player.critical_glasses_level
		"left_fist", "right_fist", "dragon_amp": return game.dragon_fists.levels[id]
		"wind_emblem": return game.variety.wind_level
		"echo_ember": return game.variety.echo_level
		"twin_fangs", "star_maul", "cloud_pike": return game.melee_weapons.levels[id]
		"thorn_whip", "lightning_whip", "rune_bolt", "pulse_aura": return game.arcane_weapons.levels[id]
		"silver_knife", "cross_blade", "holy_water": return game.relic_weapons.levels[id]
		"bomb": return game.bomb_controller.level
		"light_thorn": return game.light_thorn.level
		"ghost_dash": return game.ghost_dash.level
		"blood_vortex": return game.blood_vortex.level
		"draw_slash": return game.draw_slash.level
		"ice_wave": return game.ice_wave.level
		"banana_fan": return game.banana_fan.level
		"black_hole": return game.black_hole.level
		"poison_trail": return game.poison_trail.level
		"lightning_ring": return game.lightning_ring.level
	return game.equipment_panel.get_level(id)

static func build(game: Node, id: String) -> Dictionary:
	var rows: Array[Dictionary] = []
	if game == null: return {"rows":rows,"desc":L10n.text("进入对局后显示当前数值"),"rich_desc":L10n.text("进入对局后显示当前数值")}
	var player: Node = game.player
	var rank: int = rank_for(game,id)
	var next: int = rank + 1
	var hint := ""
	var crimson_after := id in COMBOS.CRIMSON_MEMBERS and COMBOS.completes_crimson(game.equipment_panel,id)
	var growth_after: bool = true
	for member in COMBOS.GROWTH_MEMBERS:
		if game.equipment_panel.get_level(member) + (1 if member == id else 0) <= 0: growth_after = false
	var next_heal_scale: float = player.healing_multiplier * (COMBOS.HEAL_MULTIPLIER if growth_after else 1.0)
	match id:
		"summon_bastion", "summon_lance", "summon_halo":
			var i := SUMMONS.IDS.find(id)
			var before := SUMMONS.spec(i, maxi(1, rank))
			var after := SUMMONS.spec(i, next)
			var fields := [
				[["hp","机体生命"], ["dr","自身减伤","%"], ["life","存活时间","s"], ["range","嘲讽半径"], ["shred","削减护甲","%"]],
				[["dmg","激光伤害"], ["rate","射击间隔","s"], ["range","射程"], ["width","光束宽度"], ["missiles","齐射枚数"], ["rocketCd","导弹间隔","s"], ["rocketDmg","导弹伤害"], ["rocketRadius","爆炸半径"]],
				[["heal","每次回复"], ["range","增幅半径"], ["armor","额外减伤","%"], ["extra","驻场延长","s"], ["buff","机体增伤","%"]]
			]
			for field in fields[i]:
				var key: String = field[0]
				var unit: String = field[2] if field.size() > 2 else ""
				var missile := key.begins_with("rocket") or key == "missiles"
				if missile and next < 4: continue
				var scale := 100.0 if unit == "%" else 1.0
				var base: float = 0.0 if rank == 0 or (missile and rank < 4) else before[key] * scale
				_row(rows, field[1], base, after[key] * scale, unit, unit != "%" and key != "missiles")
			_row(rows, "重召触发间隔", before.cd if rank else 0, after.cd, "s")
		"speed_up":
			var after: float = player.move_speed_for(player.SPEED+player.SPEED_CARD_BONUS,COMBOS.MOVE_MULTIPLIER if growth_after else 1.0)
			_row(rows,"移速",player.effective_move_speed(),after)
		"pickup_up":
			_row(rows,"拾取半径",player.pickup_range,player.pickup_range * player.PICKUP_CARD_SCALE)
		"axe_up":
			var weapon: Node = game.hand_weapon
			var stats: Dictionary = weapon.upgrade_preview(game.current_level)
			_row(rows,"基础伤害",weapon.weapon_demage if rank > 0 else 0,stats.damage)
			_row(rows,"飞行速度",weapon.max_speed if rank > 0 else 0,stats.speed)
			hint = L10n.text("往返各命中一次 · 不附带灼烧")
		"circle_up":
			var weapon: Node = game.circle_weapon
			var old_damage: float = weapon.get_child(0).weapon_demage if rank > 0 else 0
			_row(rows,"每本伤害",old_damage,BOOK.damage_for(maxi(weapon.current_level,game.current_level),next))
			_row(rows,"书本数量",weapon.num_weapons,weapon.count_for(next),"",false)
			_row(rows,"环绕速度",weapon.rotation_speed if rank > 0 else 0,weapon.rotation_for(next))
			hint = L10n.text("最多12本 · 达上限后继续增伤")
		"gun_up":
			var gun: Node = game.gun_weapon
			var damage: float = gun.damage_for_upgrade(next)
			_row(rows,"单弹下限",gun.damage + 5 if rank > 0 else 0,damage + 5)
			_row(rows,"单弹上限",gun.damage + 15 if rank > 0 else 0,damage + 15)
			_row(rows,"射击间隔",gun.interval_for(rank) if rank > 0 else 0,gun.interval_for(next),"s")
			_row(rows,"穿透",gun.pierce if rank > 0 else 0,3 if next == 1 else next + 3,"",false)
		"drone_up":
			var drone: Node = game.drone_controller
			_row(rows,"激光伤害",drone.get_damage(rank) if rank > 0 else 0,drone.get_damage(next))
			_row(rows,"射击间隔",drone.get_fire_cd(rank) if rank > 0 else 0,drone.get_fire_cd(next),"s")
			_row(rows,"无人机数",drone.get_drone_count(rank) if rank > 0 else 0,drone.get_drone_count(next),"",false)
			_row(rows,"存活时间",drone.get_lifetime(rank) if rank > 0 else 0,drone.get_lifetime(next),"s")
		"molotov_up":
			var fire: Node = game.molotov_controller
			var scale: float = game.variety.wildfire.multiplier
			var next_dps: float = fire.get_burn_dps(next)
			if game.forge.enabled:
				next_dps = game.forge.STATS.profile(game,id,next,game.forge.power_for(next),1.0).dps
			_row(rows,"每层秒伤",fire.get_burn_dps() * scale if rank > 0 else 0,next_dps * scale)
			_row(rows,"燃烧层数",fire.get_burn_stacks(rank) if rank > 0 else 0,fire.get_burn_stacks(next),"",false)
			_row(rows,"投掷间隔",fire.get_throw_interval(rank) if rank > 0 else 0,fire.get_throw_interval(next),"s")
			_row(rows,"爆炸半径",fire.get_explode_radius(rank) if rank > 0 else 0,fire.get_explode_radius(next))
			hint = L10n.text("命中附燃几率 ") + CardNumbers.number(fire.get_on_hit_chance(next)*100) + "%"
		"freeze_up":
			var ice: Node = game.freeze_controller
			_row(rows,"冰冻几率",ice.get_on_hit_chance(rank)*100 if rank > 0 else 0,ice.get_on_hit_chance(next)*100,"%",false)
			_row(rows,"持续时间",ice.get_freeze_duration(rank) if rank > 0 else 0,ice.get_freeze_duration(next),"s")
			_row(rows,"减速幅度",(1-ice.get_slow_factor(rank))*100 if rank > 0 else 0,(1-ice.get_slow_factor(next))*100,"%",false)
			_row(rows,"冻伤增伤",ice.get_frozen_bonus(rank)*100 if rank > 0 else 0,ice.get_frozen_bonus(next)*100,"%",false)
		"regen_up":
			_row(rows,"每次回复",player.effective_heal_amount(player.regen_amount_for(rank)),player.regen_amount_for(next)*next_heal_scale,"",false)
			_row(rows,"回复间隔",player.regen_interval_for(rank) if rank > 0 else 0,player.regen_interval_for(next),"s")
		"monster_necklace":
			_row(rows,"每球回复",player.effective_heal_amount(player.monster_necklace_heal_for(rank)),player.monster_necklace_heal_for(next)*next_heal_scale,"",false)
			hint = L10n.text("击杀掉落回血球 · 拾取时生效")
		"lifesteal_up":
			_row(rows,"命中回复比例",player.lifesteal_percent_for(rank)*player.total_healing_multiplier()*100 if rank > 0 else 0,player.lifesteal_percent_for(next)*next_heal_scale*100,"%",false)
			_row(rows,"固定回复",player.LIFESTEAL_FLAT*player.total_healing_multiplier() if rank > 0 else 0,player.LIFESTEAL_FLAT*next_heal_scale,"",false)
			_row(rows,"每次回复上限",player.effective_heal_amount(player.lifesteal_cap_for(rank)) if rank > 0 else 0,player.lifesteal_cap_for(next)*next_heal_scale,"",false)
			hint = L10n.text("直接命中伤害至少8 · 持续伤害不吸血")
		"shield_up":
			_row(rows,"每杀护盾",player.shield_gain_for(rank),player.shield_gain_for(next),"",false)
			_row(rows,"衰减等待",player.shield_idle_for(rank) if rank > 0 else 0,player.shield_idle_for(next),"s")
			_row(rows,"每秒衰减",player.shield_decay_for(rank) if rank > 0 else 0,player.shield_decay_for(next),"",false)
		"critical_glasses":
			_row(rows,"暴击率",CRIT.chance_for(rank)*100,CRIT.chance_for(next)*100,"%",false)
			_row(rows,"暴击伤害",CRIT.damage_multiplier_for(rank)*100,CRIT.damage_multiplier_for(next)*100,"%",false)
			hint = L10n.text("最高5级 · 直接攻击生效\n满级暴击伤害200% · 持续伤害不暴击")
		"dragon_amp":
			var amp: Node = game.dragon_fists
			var before: Dictionary = amp.stats_for(id, rank)
			var after: Dictionary = amp.stats_for(id, next if game.forge.enabled else 1)
			_row(rows, "近战增伤", before.bonus * 100 if rank else 0, after.bonus * 100, "%", false)
			_row(rows, "触发间隔", before.interval if rank else 0, after.interval, "s")
			_row(rows, "持续时间", before.duration if rank else 0, after.duration, "s")
		"twin_fangs", "star_maul", "cloud_pike", "left_fist", "right_fist":
			var melee: Node = game.dragon_fists if id in COMBOS.FIST_MEMBERS else game.melee_weapons
			var before: Dictionary = melee.forged_stats[id] if melee.forged_stats.has(id) else melee.stats_for(id, rank)
			var after: Dictionary = melee.stats_for(id, next)
			if game.forge.enabled:
				after = game.forge.STATS.profile(game, id, next, game.forge.power_for(next), 1.0)
			_row(rows, "单次伤害", before.damage if rank else 0, after.damage)
			if after.has("radius"):
				_row(rows, "作用半径", before.radius if rank else 0, after.radius)
			else:
				_row(rows, "攻击距离", before.range if rank else 0, after.range)
			_row(rows, "触发间隔", before.interval if rank else 0, after.interval, "s")
		"thorn_whip", "lightning_whip":
			var before := ARCANE.stats_for(id, rank)
			var after := ARCANE.stats_for(id, next)
			if game.forge.enabled:
				before = game.arcane_weapons.forged_stats.get(id, before)
				after = game.forge.STATS.profile(game, id, next, game.forge.power_for(next), 1.0)
			_row(rows, "单次伤害", before.damage if rank else 0, after.damage)
			_row(rows, "攻击距离", before.range if rank else 0, after.range)
			if id == "lightning_whip":
				_row(rows, "麻痹目标", before.stun_limit if rank else 0, after.stun_limit, "", false)
				_row(rows, "麻痹时间", before.stun_seconds if rank else 0, after.stun_seconds, "s")
				_row(rows, "传导距离", before.chain_radius if rank else 0, after.chain_radius)
			else:
				_row(rows, "禁锢宽度", before.half_width * 2 if rank else 0, after.half_width * 2)
				_row(rows, "禁锢时间", before.root_seconds if rank else 0, after.root_seconds, "s")
			_row(rows, "触发间隔", before.interval if rank else 0, after.interval, "s")
		"rune_bolt", "pulse_aura":
			var before := ARCANE.stats_for(id,rank)
			var after := ARCANE.stats_for(id,next)
			for key in ["damage","count","range","radius","duration","interval"]:
				if not after.has(key): continue
				var label: String = {"damage":"单次伤害","count":"飞弹数量","range":"攻击距离","radius":"脉冲半径","duration":"持续时间","interval":"触发间隔"}[key]
				_row(rows,label,float(before[key]) if rank>0 else 0,float(after[key]),"s" if key in ["duration","interval"] else "",key!="count")
			hint = {"rune_bolt":L10n.text("固定符文区域边界反弹 · 穿透敌人\n同一飞弹对同一敌人命中间隔0.35秒"),"pulse_aura":L10n.text("围绕玩家周期攻击 · 不暴击或传播异常")}[id]+L10n.text("\n最高5级")
		"silver_knife", "cross_blade", "holy_water":
			var before := RELICS.stats_for(id,rank)
			var after := RELICS.stats_for(id,next)
			for key in ["damage","dps","count","range","radius","duration","interval"]:
				if not after.has(key): continue
				var label: String = {"damage":"单次伤害","dps":"每秒伤害","count":"飞刀数量","range":"飞行距离","radius":"净化半径","duration":"持续时间","interval":"触发间隔"}[key]
				_row(rows,label,float(before[key]) if rank > 0 else 0,float(after[key]),"s" if key in ["duration","interval"] else "",key != "count")
			hint = {"silver_knife":L10n.text("自动瞄准附近敌人穿透 · 每把对同一目标命中一次"),"cross_blade":L10n.text("自动瞄准 · 固定路径往返各命中一次"),"holy_water":L10n.text("敌人脚下净化区域 · 每0.5秒结算\n重叠区域不叠伤，不触发暴击和异常传播")}[id]+L10n.text("\n最高5级")
		"solar_flare", "kienzan", "kamehameha", "small_light", "air_cannon", "big_light":
			var school: Node = game.turtle_school if id in COMBOS.DRAGON_MEMBERS else game.pocket_school
			var before: Dictionary = school.profiles.get(id,{})
			var after: Dictionary = school.stats_for(id,next)
			for key in after:
				_row(rows,school.LABELS[key],before.get(key,0),after[key],"s" if key in ["interval","duration"] else "")
			hint = COMBOS.hint_for(id)
		"portal_gun", "errand_box", "micro_cell":
			var before: Dictionary = game.dimension_lab.profiles.get(id,{})
			var after: Dictionary = game.dimension_lab.stats_for(id,next)
			for key in after:
				var label: String = {"damage":"单次伤害","range":"充电路程","interval":"触发间隔","count":"通行次数" if id == "portal_gun" else "电弧目标"}[key]
				_row(rows,label,before.get(key,0),after[key],"s" if key == "interval" else "")
			hint = L10n.text(COMBOS.DIMENSION_HINT)
		"ghost_dash":
			var before := COMBOS.combat_stats(id,game.ghost_dash._stats,game.equipment_panel.crimson_active)
			var after := COMBOS.combat_stats(id,GHOST_DASH.stats_for(next),crimson_after)
			_row(rows,"基础伤害",before.damage if rank else 0,after.damage)
			_row(rows,"冲刺距离",before.range if rank else game.player.DASH_SPEED * game.player.DASH_DURATION,after.range)
			_row(rows,"冲刺冷却",game.player.dash_base_cooldown() * player.cooldown_scale,after.interval * player.cooldown_scale,"s")
			hint = L10n.text("冲刺穿过敌人，定身一秒后造成伤害。")
		"blood_vortex":
			var before := COMBOS.combat_stats(id,game.blood_vortex._stats,game.equipment_panel.crimson_active)
			var after := COMBOS.combat_stats(id,BLOOD_VORTEX.stats_for(next),crimson_after)
			_row(rows,"单段伤害",before.damage if rank else 0,after.damage)
			_row(rows,"作用距离",before.range if rank else 0,after.range)
			_row(rows,"施放冷却",before.recovery if rank else 0,after.recovery,"s")
			_row(rows,"终斩伤害",before.damage * BLOOD_VORTEX.FINISH_MULTIPLIER if rank else 0,after.damage * BLOOD_VORTEX.FINISH_MULTIPLIER)
			_row(rows,"触发间隔",before.interval if rank else 0,after.interval,"s")
			_row(rows,"持续时间",before.duration if rank else 0,after.duration,"s")
			_row(rows,"攻击段数",before.beats if rank else 0,after.beats,"",false)
			hint = L10n.text("长螺旋沿剑锋吸聚敌人，最后一段重斩击飞。")
		"ice_wave":
			var before := COMBOS.combat_stats(id,game.ice_wave._stats,game.equipment_panel.crimson_active)
			var after := COMBOS.combat_stats(id,ICE_WAVE.stats_for(next),crimson_after)
			_row(rows,"基础伤害",before.damage if rank else 0,after.damage)
			_row(rows,"触发间隔",before.interval if rank else 0,after.interval,"s")
			_row(rows,"冰冻几率",100*before.freeze_chance if rank else 0,100*after.freeze_chance,"%")
			_row(rows,"作用距离",before.range if rank else 0,after.range)
			_row(rows,"作用半径",before.radius if rank else 0,after.radius)
			hint = L10n.text("后续直接攻击碎冰，追加冰刃基础伤害的60%。")
		"echo_ember":
			var after := VARIETY.echo_stats(next)
			if game.forge.enabled:
				after = game.forge.STATS.profile(game,id,next,game.forge.power_for(next),1.0)
			_row(rows,"灼烧增伤",(game.variety.wildfire.multiplier - 1.0) * 100.0,after.bonus * 100.0,"%",false)
			_row(rows,"燃烧层数",after.stacks if rank else 0,after.stacks,"",false)
			_row(rows,"触发间隔",after.interval if rank else 0,after.interval,"s")
		"bomb", "banana_fan", "light_thorn", "draw_slash", "black_hole", "poison_trail", "lightning_ring", "wind_emblem":
			var source: Script = {"bomb":BOMB,"light_thorn":LIGHT_THORN,"draw_slash":DRAW_SLASH,"banana_fan":FAN,"black_hole":HOLE,"poison_trail":POISON,"lightning_ring":RING}.get(id,VARIETY)
			var before: Dictionary = source.wind_stats(maxi(rank,1)) if id == "wind_emblem" else source.stats_for(maxi(rank,1))
			var after: Dictionary = source.wind_stats(next) if id == "wind_emblem" else source.stats_for(next)
			if id in ["light_thorn", "banana_fan"] and game.forge.enabled:
				before = game.light_thorn._stats if id == "light_thorn" else game.banana_fan._stats
				after = game.forge.STATS.profile(game, id, next, game.forge.power_for(next), 1.0)
			if id == "draw_slash":
				before = COMBOS.combat_stats(id,game.draw_slash._stats,game.equipment_panel.crimson_active)
				after = COMBOS.combat_stats(id,after,crimson_after)
			for key in ["damage","dps","radius","range","swing_time","interval","bolts"]:
				if not after.has(key): continue
				var label: String = {"damage":"基础伤害","dps":"每秒伤害","radius":"作用半径","range":"作用距离","swing_time":"挥击用时","interval":"触发间隔","bolts":"闪电目标"}[key]
				_row(rows,label,float(before[key]) if rank > 0 else 0,float(after[key]),"s" if key in ["interval","swing_time"] else "",key != "bolts")
			hint = {"draw_slash":L10n.text("拔剑一闪，斩中周身敌人。"),"light_thorn":L10n.text("鞭身触敌造成伤害，每次挥击对同一敌人生效一次。"),"bomb":L10n.text("爆炸击飞 · 最高5级"),"banana_fan":L10n.text("灼烧和中毒各追加一跳，顺风最多点燃3名敌人。"),"black_hole":L10n.text("牵引聚怪 · 持续3秒 · 最高5级"),"poison_trail":L10n.text("移动留雾 · 持续4 秒\n最高5级减速25% · 重叠不叠伤"),"lightning_ring":L10n.text("同时击中不同目标"),"wind_emblem":L10n.text("冲刺结束释放风压")}[id]
	var combo: String = COMBOS.hint_for(id)
	if not combo.is_empty(): hint += ("\n" if not hint.is_empty() else "") + combo
	var suffix := ("\n" + hint) if not hint.is_empty() else ""
	return {"rows":rows,"desc":CardNumbers.join(rows)+suffix,"rich_desc":CardNumbers.join(rows,true)+suffix}
