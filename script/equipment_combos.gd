extends RefCounted

const WILDFIRE_MEMBERS: Array[String] = ["molotov_up", "echo_ember", "banana_fan"]
const WILDFIRE_COLOR := GamePalette.ENEMY_ORANGE
const WILDFIRE_TITLE := "星火燎原"
const WILDFIRE_HINT := "星火燎原 · 汽油瓶、汽油罐、芭蕉扇。灼烧致死时引爆，给周围敌人附加2层灼烧。"
const TANK_MAX_LEVEL := 11
const TANK_FORGE_MAX_LEVEL := 10
const WHIP_MEMBERS: Array[String] = ["light_thorn", "thorn_whip", "lightning_whip"]
const WHIP_COLOR := Color("#65e6ff")
const WHIP_TITLE := "松果弹抖五连鞭"
const WHIP_HINT := "集齐光之荆棘、荆棘鞭和闪电鞭，每8秒召唤一位武师，连挥五次闪电鞭后退场。武师的闪电鞭与你的闪电鞭等级相同。"
const SUMMON_MEMBERS := preload("res://script/summon_stats.gd").IDS
const SUMMON_COLOR := Color("#c5f84d")
const SUMMON_TITLE := "天穹套装"
const SUMMON_BONUS := "驾驶天穹 · 喷射飞跃 · 五连抱摔"
const SUMMON_HINT := "集齐磐石、穿云、萤火后，按 F 或点天穹按钮登机。冲刺变飞跃。天穹自动抓起附近敌人或首领，连摔三次，提起对视片刻，再摔两次。每摔震伤周围敌人。"
const FIST_MEMBERS: Array[String] = ["left_fist", "right_fist"]
const FIST_TITLE := "双拳连打"
const FIST_HINT := "左右拳齐备后，每6秒可向近敌交替打出12拳，最后一拳重击收尾。"
const GROWTH_MEMBERS: Array[String] = ["pickup_up", "speed_up", "regen_up"]
const ARSENAL_MEMBERS: Array[String] = ["gun_up", "drone_up", "bomb"]
const CRIMSON_MEMBERS: Array[String] = ["ice_wave", "draw_slash", "ghost_dash", "blood_vortex"]
const DIMENSION_MEMBERS: Array[String] = ["portal_gun", "errand_box", "micro_cell"]
const DRAGON_MEMBERS: Array[String] = ["solar_flare", "kienzan", "kamehameha"]
const DRAGON_COLOR := Color("#ff7926")
const DRAGON_TITLE := "龟仙流反击"
const DRAGON_BONUS := "太阳拳后冲刺 · 残像合击"
const DRAGON_HINT := "太阳拳命中后，趁橙环仍在时冲刺。残像释放龟派气功，本体甩出气圆斩；两招交叉命中同一敌人时追加爆击。"
const POCKET_MEMBERS: Array[String] = ["small_light", "air_cannon", "big_light"]
const POCKET_COLOR := Color("#009fe3")
const POCKET_TITLE := "口袋保龄球"
const POCKET_BONUS := "缩小敌人 · 空气炮发射 · 五连全中"
const POCKET_HINT := "空气炮优先瞄准缩小的敌人，将它放大成保龄球。撞到五个不同敌人会触发全中爆发，首领也能受到撞击和爆发伤害。"
const DIMENSION_COLOR := Color("#fff36a")
const DIMENSION_TITLE := "跨维度外包"
const DIMENSION_BONUS := "满电派单 · 穿门投送 · 范围电击"
const DIMENSION_HINT := "传送枪、Meeseeks 盒子、微宇宙电池各持有一张。满电时，下一名助手带电池穿门，在目标旁落地放出范围电击。"
const CRIMSON_COLOR := Color("#ff4059")
const CRIMSON_DAMAGE := 1.30
const CRIMSON_SIZE := 1.30
const CRIMSON_CD := 0.70
const CRIMSON_TITLE := "绯刃四式"
const CRIMSON_BONUS := "四技伤害 +30% · 冷却 −30% · 范围 +30%"
const CRIMSON_HINT := "绯刃四式：冰刃波、拔刀斩、鬼影步、嗜魂封魔斩。集齐后四技伤害与范围增加30%，冷却缩短30%。"
const GROWTH_COLOR := GamePalette.PLAYER_CYAN
const ARSENAL_COLOR := Color(1.0, 0.76, 0.22)
const MOVE_MULTIPLIER := 1.2
const HEAL_MULTIPLIER := 1.2
const XP_BONUS_TENTHS := 3
const GROWTH_HINT := "生机组合：拾取 + 移速 + 回复\n集齐：经验+30%，移速与回复效果+20%"
const ARSENAL_HINT := "军械组合：无人机 + 枪支 + 炸弹\n三件均装备后，每3秒获得1秒无敌护盾"

static func owned_count(panel: Node, members: Array[String]) -> int:
	var count := 0
	for id in members:
		if panel.get_level(id) > 0: count += 1
	return count

const SETS := {
	"dragon": DRAGON_MEMBERS, "pocket": POCKET_MEMBERS, "dimension": DIMENSION_MEMBERS,
	"crimson": CRIMSON_MEMBERS, "growth": GROWTH_MEMBERS, "arsenal": ARSENAL_MEMBERS,
	"fists": FIST_MEMBERS, "sky_atlas": SUMMON_MEMBERS, "five_whips": WHIP_MEMBERS,
	"wildfire": WILDFIRE_MEMBERS
}
const PAIRS := {
	"prism": {
		"members": ["rune_bolt", "pulse_aura"], "color": GamePalette.PLAYER_CYAN,
		"title": "折光弦", "hint": "符文飞弹 + 脉冲法阵。飞弹反弹时会牵出光弦，移动瞄准，短暂蓄力后对弦上的敌人造成一次法阵伤害。"
	},
	"storm": {
		"members": ["black_hole", "lightning_ring"], "color": GamePalette.VOID,
		"title": "雷暴之眼", "hint": "黑洞 + 闪电戒指。黑洞收拢时，将敌群引入雷环。黑洞消失时，环内所有敌人受到一次戒指的雷击伤害。"
	},
	"miasma": {
		"members": ["poison_trail", "wind_emblem"], "color": GamePalette.POISON_LIGHT,
		"title": "毒雾逆流", "hint": "剧毒踪迹 + 踏风徽记。冲刺结束时引爆最近六团毒雾，追加两秒毒伤。重叠只命中一次，毒雾继续生效。"
	},
}

static func members_for(group: String) -> Array:
	return PAIRS[group].members if PAIRS.has(group) else SETS.get(group, [])

static func group_for(id: String) -> String:
	for group: String in SETS:
		if id in SETS[group]: return group
	for group: String in PAIRS:
		if id in PAIRS[group].members: return group
	return ""

static func completes_set(panel: Node, added: String) -> String:
	var group := group_for(added)
	if group.is_empty() or panel.get_level(added) > 0: return ""
	for member in members_for(group):
		if member != added and panel.get_level(member) == 0: return ""
	return group

static func color_for(group: String) -> Color:
	if PAIRS.has(group): return PAIRS[group].color
	if group == "wildfire": return WILDFIRE_COLOR
	if group == "five_whips": return WHIP_COLOR
	if group == "sky_atlas": return SUMMON_COLOR
	if group == "fists": return GamePalette.SKILL_THUNDER
	if group == "dragon": return DRAGON_COLOR
	if group == "pocket": return POCKET_COLOR
	if group == "dimension": return DIMENSION_COLOR
	if group == "crimson": return CRIMSON_COLOR
	return GROWTH_COLOR if group == "growth" else ARSENAL_COLOR

static func hint_for(id: String) -> String:
	var group := group_for(id)
	if PAIRS.has(group): return L10n.text(PAIRS[group].hint)
	match group:
		"wildfire": return L10n.text(WILDFIRE_HINT)
		"five_whips": return L10n.text(WHIP_HINT)
		"sky_atlas": return L10n.text(SUMMON_HINT)
		"fists": return L10n.text(FIST_HINT)
		"dragon": return L10n.text(DRAGON_HINT)
		"pocket": return L10n.text(POCKET_HINT)
		"dimension": return L10n.text(DIMENSION_HINT)
		"crimson": return L10n.text(CRIMSON_HINT)
		"growth": return L10n.text(GROWTH_HINT)
		"arsenal": return L10n.text(ARSENAL_HINT)
	return ""

# Apply once, after rank and card quality. The blood vortex interval is its
# damage beat. Its separate recovery is the cooldown between casts.
static func combat_stats(id: String, base: Dictionary, active: bool) -> Dictionary:
	if not active or id not in CRIMSON_MEMBERS: return base
	var stats := base.duplicate()
	stats.damage *= CRIMSON_DAMAGE
	for key in ["range", "radius"]:
		if stats.has(key): stats[key] *= CRIMSON_SIZE
	var cooldown := "recovery" if id == "blood_vortex" else "interval"
	stats[cooldown] *= CRIMSON_CD
	return stats

static func completes_crimson(panel: Control, added: String) -> bool:
	for id in CRIMSON_MEMBERS:
		if id != added and panel.get_level(id) == 0: return false
	return true
