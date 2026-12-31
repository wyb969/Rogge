class_name CodexData
extends RefCounted

const QUALITY := preload("res://script/card_quality_style.gd")
const AVAILABILITY := preload("res://script/card_availability.gd")
const FORGE := preload("res://script/forge_stats.gd")
const EQUIPMENT = preload("res://script/equipment_panel.gd")
const PREVIEW = preload("res://script/card_preview.gd")
const POWERS = preload("res://script/beast_powers.gd")
const TRIALS = preload("res://script/trials.gd")
const CATEGORIES = ["装备", "怪物", "首领", "试炼", "技能与组合"]
const CARDS = {
	"summon_bastion": {
		"summary": "嘲讽聚怪，4级起削减护甲。",
		"detail": EQUIPMENT.EQUIP_DEFS.summon_bastion.tip
	},
	"summon_lance": {
		"summary": "激光穿透，4级起追加导弹。",
		"detail": EQUIPMENT.EQUIP_DEFS.summon_lance.tip
	},
	"summon_halo": {
		"summary": "治疗友军，4级起为机体增伤。",
		"detail": EQUIPMENT.EQUIP_DEFS.summon_halo.tip
	},
	"axe_up": {
		"summary": "回旋斧穿过敌群，往返各命中一次。",
		"detail": "斧头沿投掷路径往返，同一轮去程和回程分别命中。升级提高基础伤害与飞行速度；不会附带汽油瓶的范围燃烧。"
	},
	"circle_up": {
		"summary": "书本环绕身体，持续保护近身范围。",
		"detail": "书本绕玩家旋转，接触敌人造成伤害。升级增加数量、伤害与环绕速度；最多十二本，达到数量上限后仍可强化伤害。"
	},
	"gun_up": {
		"summary": "自动射击，穿透前方的敌人。",
		"detail": "枪支自动发射子弹。升级影响伤害、射击间隔和穿透；实际冷却还受休整奖励影响。与无人机、炸弹组成军械护盾组合。"
	},
	"pickup_up": {
		"summary": "扩大拾取范围，轻松收集补给。",
		"detail": "增加拾取半径，让附近金币和补给更容易被吸引。金币用于获得经验。集齐拾取、移速、回复后激活生机组合。"
	},
	"speed_up": {
		"summary": "提高移动速度，更轻松走位。",
		"detail": "每次升级增加二十点基础移动速度，并受当前移速倍率影响。它不改变冲刺方向规则。与拾取、回复组成生机组合。"
	},
	"left_fist": {
		"summary": "青拳快打，配右拳打出十二连击。",
		"detail": EQUIPMENT.EQUIP_DEFS.left_fist.tip
	},
	"right_fist": {
		"summary": "橙拳震退，配左拳打出十二连击。",
		"detail": EQUIPMENT.EQUIP_DEFS.right_fist.tip
	},
	"dragon_amp": {
		"summary": "战曲响起，游龙绕身时增伤升至50%。",
		"detail": EQUIPMENT.EQUIP_DEFS.dragon_amp.tip
	},
	"drone_up": {
		"summary": "无人机自动发射激光支援。",
		"detail": "无人机自动攻击附近敌人。升级改善激光伤害、射击间隔、数量与存活时间。与枪支、炸弹组成军械护盾组合。"
	},
	"molotov_up": {
		"summary": "投掷火瓶，在敌群中附加灼烧。",
		"detail": "自动投掷汽油瓶，炸开后点燃周围敌人。其他攻击也有几率点火。灼烧最多叠10层，达到2层后有机会传给附近敌人。升级提高每层伤害、层数和爆炸范围，并缩短投掷间隔。"
	},
	"freeze_up": {
		"summary": "命中有几率冰冻敌人，减缓威胁。",
		"detail": "直接命中有几率触发冰冻。升级影响触发几率、持续时间、减速与冻伤增伤。它是一张命中增益卡，不会单独发射武器。"
	},
	"regen_up": {
		"summary": "定时回血，提高持续作战能力。",
		"detail": "按固定间隔恢复生命，升级提高回复量并缩短间隔。实际治疗受难度和生机组合倍率影响。与拾取、移速组成生机组合。"
	},
	"lifesteal_up": {
		"summary": "直接攻击回复生命，持续伤害不吸血。",
		"detail": "符合条件的直接命中会回复生命，包含比例、固定回复和单次上限。持续伤害不触发吸血，低于门槛的伤害也不触发。"
	},
	"shield_up": {
		"summary": "击杀叠盾，逐渐衰减，换关清零。",
		"detail": "击杀叠加护盾，受伤时先扣盾。护盾从零开始时有短暂保护，连杀不会延长。之后每秒损失当前护盾的 5%，最低衰减量随等级降低。黄条从右向左填满。满条时发光，超出的护盾仍能抵挡伤害。换关或重试时清空护盾，保留玉佩。"
	},
	"monster_necklace": {
		"summary": "击杀掉落回血球，拾取后治疗。",
		"detail": "击杀敌人后掉落绿色回血球，拾取时才恢复生命。一级每球回复五点，升级提高回复量；实际治疗受治疗倍率影响。满血时仍可留意地上补给。"
	},
	"lightning_ring": {
		"summary": "闪电自动跳向附近多个敌人。",
		"detail": "周期性选择附近不同目标并落雷。升级提高伤害、目标数量和范围。同次攻击选择不同敌人，适合清理分散目标。"
	},
	"critical_glasses": {
		"summary": "直接攻击可暴击，升级提高暴击收益。",
		"detail": "每级增加百分之二十暴击率，最高五级。一级至四级暴击为百分之一百五十伤害，五级为百分之二百。持续伤害不暴击，暴击使用更大的伤害数字。"
	},
	"banana_fan": {
		"summary": "吹退敌人，顺风传火。",
		"detail": "沿移动方向吹退敌人，灼烧和中毒各追加一跳。燃烧中的目标再加1层灼烧。每道风最多点燃后方3名敌人，各加2层。同一阵风不会让新点燃的敌人继续传火。"
	},
	"black_hole": {
		"summary": "周期生成黑洞，把敌人聚拢并持续伤害。",
		"detail": "自动生成持续三秒的小黑洞，牵引范围内敌人并按时间造成伤害。升级提高范围和伤害并缩短冷却，最高五级；适合配合范围攻击。"
	},
	"poison_trail": {
		"summary": "移动留下紫色毒雾，满级附加减速。",
		"detail": "移动留下持续四秒的毒雾，敌人在里面持续受毒伤。升级提高每秒伤害，五级增加百分之二十五减速。重叠毒雾不叠加伤害，中毒不会触发直接命中暴击。"
	},
	"bomb": {
		"summary": "自动抛出炸弹，范围爆炸并击飞。",
		"detail": "周期性向敌人投掷炸弹，落点爆炸造成范围伤害并击飞。升级提高伤害、爆炸范围并缩短冷却，最高五级。与无人机、枪支组成军械护盾组合。"
	},
	"wind_emblem": {
		"summary": "冲刺结束释放风压，推开附近敌人。",
		"detail": "冲刺结束时向周围释放风压并造成伤害。升级强化风压表现对应的实际伤害和作用范围。适合用冲刺主动切入或脱离敌群。"
	},
	"echo_ember": {
		"summary": "自动点火，强化灼烧。",
		"detail": "每2.4秒向最近的敌人投出汽油罐，落地附加2层灼烧。所有灼烧伤害提高50%，升级后最多提高200%。传火时只计算一次增伤。"
	},
	"silver_knife": {
		"summary": "自动瞄准附近敌人，飞刀穿透目标。",
		"detail": "飞刀自动瞄准附近敌人，不要求玩家朝向敌人。每把飞刀对同一目标命中一次。升级提高伤害、数量、飞行距离并改善攻击间隔，最高五级。"
	},
	"cross_blade": {
		"summary": "十字刃往返飞行，两程都能命中。",
		"detail": "十字刃自动瞄准后沿固定路径飞出并返回，去程和回程分别命中。升级强化伤害、距离与攻击节奏，最高五级。"
	},
	"holy_water": {
		"summary": "在敌人脚下留下持续伤害的净化区。",
		"detail": "在敌人脚下制造净化区域，每半秒结算一次伤害。重叠区域不会叠加伤害，也不触发暴击或异常传播。每个区域持续三秒；升级提高每秒伤害、范围和出现频率，最高五级。"
	},
	"ghost_dash": {
		"summary": "冲刺穿过敌人，定身一秒后造成伤害。",
		"detail": "使用原来的冲刺按键穿过敌群。沿途的敌人被定身一秒，头顶骷髅淡入淡出，随后受到一次伤害。升级缩短冲刺冷却，增加距离和伤害。首领遵守现有控制抗性。"
	},
	"solar_flare": {"summary":"近身金光使普通怪沿原方向盲走。", "detail":"敌人靠近时释放金光并造成伤害。普通怪暂时失去追踪，沿原方向移动；首领仍受伤害。升级增加伤害、范围和致盲时间。"},
	"kienzan": {"summary":"金色薄盘沿直线穿透敌群。", "detail":"金色气盘直线飞行，每次投掷对同一目标命中一次。升级增加伤害、盘宽和穿透数。"},
	"kamehameha": {"summary":"蓄力后向密集敌群打出贯穿光束。", "detail":"蓄力时可以继续移动。蓝白光束向敌人密集的方向连续造成伤害，升级增加伤害、宽度与持续时间。"},
	"small_light": {"summary":"扫出黄光，缩小普通敌人并减轻接触伤害。", "detail":"黄色灯光缩小一条路径上的普通怪，缩小期间接触伤害减半，更容易被空气炮打远。升级拓宽照射路径、延长缩小时间。"},
	"air_cannon": {"summary":"将近处的怪打飞，撞伤沿途同伴。", "detail":"空气炮朝近处的敌人发射，普通怪沿玩家与它的连线飞出，每个被撞的敌人只受一次撞击。升级增加伤害、射程和可撞目标数量。"},
	"big_light": {"summary":"让经验金币或石子化为滚动弹珠。", "detail":"附近闲置的经验金币会变成滚动弹珠，沿途造成伤害，落地后仍可拾取。没有金币时使用石子。升级提高直径与伤害。"},
	"portal_gun": {
		"summary": "把靠近入口的怪从另一扇门弹出去。",
		"detail": "普通怪穿过绿门后会被横向弹出，撞到同伴可追加伤害。首领和精英受到门的伤害并留在原地。升级提高伤害、开门频率和通行次数。"
	},
	"errand_box": {
		"summary": "派出一名蓝色助手，追击标记的目标。",
		"detail": "助手认领一个目标，追上后挥拳并举起完工单。目标提前消失时可以改派。升级提高交单伤害并缩短派工间隔。"
	},
	"micro_cell": {
		"summary": "移动积攒电量，满电后向附近敌人放电。",
		"detail": "按实际移动距离充电。单卡满电后自动释放电弧。升级缩短充电路程，提高电击伤害与跳数。"
	},
	"blood_vortex": {
		"summary": "长螺旋沿剑锋吸聚敌人，最后一段重斩击飞。",
		"detail": "从剑端到涡口，整条螺旋都能吸附和命中敌人。一级每0.5秒一击，共6段，第6段为三倍伤害的击飞重斩。每次升级增加2段，提高伤害并缩短段间隔。首领遵守既有控制抗性。"
	},
	"draw_slash": {
		"summary": "拔剑一闪，斩中周身敌人。",
		"detail": "敌人贴近时自动拔刀，瞬间斩中玩家周围一整圈。每个目标每刀只受一次伤害。升级缩短冷却，提高伤害并扩大斩击半径。"
	},
	"ice_wave": {
		"summary": "冰刃沿地面依次破出，有几率将敌人封入冰块。",
		"detail": "每道冰刃波只命中同一目标一次。冰封期间，下一次直接攻击打碎冰块并追加冰刃基础伤害的60%。持续伤害不会碎冰。升级提高伤害、冰冻几率和冰刃覆盖的长宽。"
	},
	"light_thorn": {
		"summary": "甩出红色光鞭，鞭身扫到敌人时造成伤害。",
		"detail": "光鞭朝附近敌人挥动。鞭梢滞后于握柄，每次出手的弧度和节奏都会变化。一次挥击可击中多个敌人，同一敌人只受一次伤害。升级增加伤害和鞭长，挥鞭更快，两鞭之间的间隔也更短。"
	},
	"twin_fangs": {
		"summary": "贴身连中两刀，第三刀旋斩四周。",
		"detail": EQUIPMENT.EQUIP_DEFS.twin_fangs.tip
	},
	"star_maul": {
		"summary": "蓄力砸向固定落点，震退敌群。",
		"detail": EQUIPMENT.EQUIP_DEFS.star_maul.tip
	},
	"cloud_pike": {
		"summary": "直线贯穿，枪尖伤害翻倍。",
		"detail": EQUIPMENT.EQUIP_DEFS.cloud_pike.tip
	},
	"thorn_whip": {
		"summary": "荆棘向前翻滚，禁锢沿途敌人。",
		"detail": EQUIPMENT.EQUIP_DEFS.thorn_whip.tip
	},
	"lightning_whip": {
		"summary": "电弧连锁麻痹，靠近电网充能。",
		"detail": EQUIPMENT.EQUIP_DEFS.lightning_whip.tip
	},
	"rune_bolt": {
		"summary": "符文飞弹反弹并穿透区域内敌人。",
		"detail": "飞弹在固定符文区域边界内反弹并穿透敌人。同一飞弹对同一敌人的再次命中至少间隔零点三五秒。升级提高数量、伤害、范围并缩短攻击间隔，最高五级。"
	},
	"pulse_aura": {
		"summary": "玩家周围周期释放伤害脉冲。",
		"detail": "以玩家为中心周期性伤害附近敌人。升级提高伤害、半径并缩短间隔，最高五级。脉冲不暴击，也不传播异常伤害。"
	}
}
const EXTRA = [
	{
		"id": "chaser",
		"category": 1,
		"title": "追击怪",
		"icon": "resource:Enemy_1",
		"detail": "持续靠近玩家，以接触攻击造成伤害。保持移动，避免被多只包围。",
		"frames": 1
	},
	{
		"id": "brute",
		"category": 1,
		"title": "重装追击怪",
		"icon": "resource:Enemy2",
		"detail": "比普通追击怪更耐打，移动稍慢。可用击退和范围武器控制它与其他怪物的距离。",
		"frames": 1
	},
	{
		"id": "tank",
		"category": 1,
		"title": "重甲箱怪",
		"icon": "resource:Enemy_3",
		"detail": "体型大、生命与减伤较高，移动缓慢。不要长时间贴身，让它追着你进入范围攻击区域。",
		"frames": 1
	},
	{
		"id": "ranged",
		"category": 1,
		"title": "远程眼怪",
		"icon": "resource:Enemy_4",
		"detail": "保持一定距离发射红色子弹。移动走位躲弹，别把敌弹误当成金币。",
		"frames": 1
	},
	{
		"id": "dasher",
		"category": 1,
		"title": "敏捷突击怪",
		"icon": "resource:Enemy_5",
		"detail": "移动快但生命低。红色方向提示锁定后发起突击，命中玩家后会短暂停顿；利用攻击间隙脱离。",
		"frames": 1
	},
	{
		"id": "mantis",
		"category": 1,
		"title": "刃螳",
		"icon": "resource:BladeMantis",
		"detail": "靠近后蓄力进行扇形斩击。红色范围锁定后移出，冰冻、击退等控制可以打断它的攻击。",
		"frames": 1
	},
	{
		"id": "imp",
		"category": 1,
		"title": "回旋镖妖",
		"icon": "resource:BoomerangImp",
		"detail": "远程投出回旋攻击，去程和回程都需要注意。不要只躲开第一段就立刻回到原位。",
		"frames": 1
	},
	{
		"id": "spore",
		"category": 1,
		"title": "孢子炮手",
		"icon": "resource:SporeBomber",
		"detail": "向玩家附近抛出孢子炸弹。留意地面红色落点提示，提前离开爆炸区域。",
		"frames": 1
	},
	{
		"id": "courier",
		"category": 1,
		"title": "宝囊精",
		"icon": "resource:LootCourier",
		"detail": "限时逃跑的奖励怪物，不主动造成接触伤害。击败它可获得经验并补充重抽；重抽已满时转为额外经验。",
		"frames": 1
	},
	{
		"id": "dino",
		"category": 2,
		"title": "狂奔巨蜥",
		"icon": "res://rogge_art/pixel-bosses/lizard/poses.png",
		"detail": "第一关首领以追踪蓄力和冲锋压迫玩家。预警锁定后横向闪避，在冲锋后的硬直反击；二阶段要注意连续冲锋。",
		"frames": 4
	},
	{
		"id": "knight",
		"category": 2,
		"title": "钢铁骑士",
		"icon": "res://rogge_art/pixel-bosses/knight/poses.png",
		"detail": "钢铁骑士会冲刺接二连斩，半血后追加第三刀。每刀都会重新锁定方向，等红区定住再闪避。金光亮起时进入霸体，仍会受伤，但无法被打断或击退。趁起手蓄力或收招时控制他。",
		"frames": 4
	},
	{
		"id": "tide",
		"category": 2,
		"title": "潮汐巨象",
		"icon": "res://rogge_art/pixel-bosses/tide/poses.png",
		"detail": "一阶段受控时间缩短60%，二阶段全程免控。巨象冲锋后会放出三道浪。回潮会封住上一轮的空隙，趁预警回到第一波的水道里。半血后还有横浪。蓝盾破碎时增伤25%。击败后获得潮汐复苏。",
		"frames": 4
	},
	{
		"id": "thunder",
		"category": 2,
		"title": "雷鬃狮王",
		"icon": "res://rogge_art/pixel-bosses/thunder/poses.png",
		"detail": "一阶段受控时间缩短60%，二阶段全程免控。狮王会提前瞄准你的移动方向。红线出现后再变向，躲开雷跃。半血后当心雷印在原地再次炸开。击败后获得雷霆裁决，进入力量试炼。",
		"frames": 4
	},
	{
		"id": "gale",
		"category": 2,
		"title": "苍风双隼",
		"icon": "res://rogge_art/pixel-bosses/wind-ranged/poses.png",
		"detail": "一阶段受控时间缩短60%，二阶段全程免控。术隼扇形放风刃，猎隼从侧面俯冲突袭。等红线出现再变向，从风刃间隙穿过。落单的隼会接出同伴的招式。击败双隼获得苍风牵引。",
		"frames": 4
	},
	{
		"id": "aegis",
		"category": 2,
		"title": "熔岩玄龟",
		"icon": "res://rogge_art/pixel-bosses/aegis/poses.png",
		"detail": "一阶段受控时间缩短60%，二阶段全程免控。熔岩环亮起时可贴近玄龟。随后龟壳下方喷火，退到两圈之间。半血后外环还会烧回来。等蓝盾破碎再反击。击败后获得玄岩壁垒。",
		"frames": 4
	},
	{
		"id": "treasure",
		"category": 2,
		"title": "宝藏守卫",
		"icon": "res://rogge_art/pixel-bosses/guardian/poses.png",
		"detail": "守卫会预警后重击周围。击败它可开宝箱，三个槽位各出一张卡或留空。全空、1 张、2 张、3 张的概率分别为 1%、13%、71%、15%。每张升 1 级，可重复，不超过等级上限。",
		"frames": 4
	},
	{
		"id": "trial_power",
		"category": 3,
		"title": "力量试炼",
		"icon": "res://rogge_art/pixel-bosses/trials/clockwork_octopus.png",
		"trial": "power"
	},
	{
		"id": "trial_speed",
		"category": 3,
		"title": "速度试炼",
		"icon": "res://rogge_art/pixel-bosses/trials/blink_wizard.png",
		"trial": "speed"
	},
	{
		"id": "trial_wooden",
		"category": 3,
		"title": "木头人挑战",
		"icon": "res://rogge_art/icons/skills-equipment/A057.png",
		"trial": "wooden"
	},
	{
		"id": "trial_shuo",
		"category": 3,
		"title": "月桥决斗",
		"icon": "res://shuo/art/crest.png",
		"trial": "shuo"
	},
	{
		"id": "trial_demon",
		"category": 3,
		"title": "心魔",
		"icon": "res://rogge_art/players/A/animations.tres",
		"trial": "demon"
	},
	{
		"id": "power_tide",
		"category": 4,
		"power": 0
	},
	{
		"id": "power_thunder",
		"category": 4,
		"power": 1
	},
	{
		"id": "power_gale",
		"category": 4,
		"power": 2
	},
	{
		"id": "power_aegis",
		"category": 4,
		"power": 3
	},
	{
		"id": "combo_wildfire",
		"category": 4,
		"title": EQUIPMENT.COMBOS.WILDFIRE_TITLE,
		"icon": "equipment:echo_ember",
		"detail": "集齐汽油瓶、汽油罐和芭蕉扇。只有灼烧的周期伤害击杀敌人才会引爆，爆炸相当于4层灼烧的一跳伤害，并给半径78内的敌人附加2层灼烧。每个目标每0.1秒最多承受一次爆炸伤害。直接炸死的敌人不会再爆，幸存者随后烧死则会引爆。",
		"frames": 1
	},
	{
		"id": "combo_five_whips",
		"category": 4,
		"title": EQUIPMENT.COMBOS.WHIP_TITLE,
		"icon": "equipment:lightning_whip",
		"detail": EQUIPMENT.COMBOS.WHIP_HINT,
		"frames": 1
	},
	{
		"id": "combo_sky_atlas",
		"category": 4,
		"title": EQUIPMENT.COMBOS.SUMMON_TITLE,
		"icon": "res://assest/summon/atlas.png",
		"detail": "集齐磐石、穿云、萤火，天穹取三卡最低等级。按 F 或点天穹登机，高额减伤并自动开炮。冲刺改为飞跃，落地震伤周围敌人。天穹自动抓起敌人或首领，向左摔一次，向右连摔两次。提起对视片刻后，再向右摔一次，最后向左重摔。每摔造成范围伤害，前四摔各为基础伤害的75%，最后一摔为150%。回收后冷却22秒。9级飞跃落地范围扩大，伤害翻倍。",
		"frames": 1
	},
	{
		"id": "combo_growth",
		"category": 4,
		"title": "生机组合",
		"icon": "equipment:pickup_up",
		"detail": "同时装备拾取、移速和回复：经验获取增加百分之三十，移动速度与治疗效果增加百分之二十。同组装备边缘同步发光。",
		"frames": 1
	},
	{
		"id": "combo_dragon",
		"category": 4,
		"title": "龟仙流反击",
		"icon": "equipment:kienzan",
		"detail": "太阳拳命中后，趁橙环仍在时冲刺。残像释放龟派气功，本体甩出气圆斩；两招交叉命中同一敌人时追加爆击。",
		"frames": 1
	},
	{
		"id": "combo_pocket",
		"category": 4,
		"title": "口袋保龄球",
		"icon": "equipment:air_cannon",
		"detail": "空气炮优先瞄准缩小的敌人，将它放大成保龄球。撞到五个不同敌人会触发全中爆发，首领也能受到撞击和爆发伤害。",
		"frames": 1
	},
	{
		"id": "combo_dimension",
		"category": 4,
		"title": "跨维度外包",
		"icon": "equipment:errand_box",
		"detail": "传送枪、Meeseeks 盒子、微宇宙电池各持有一张。满电时，下一名助手带电池穿门，在目标旁落地放出范围电击。",
		"frames": 1
	},
	{
		"id": "combo_crimson",
		"category": 4,
		"title": "绯刃四式",
		"icon": "equipment:blood_vortex",
		"detail": "绯刃四式：冰刃波、拔刀斩、鬼影步、嗜魂封魔斩。集齐后四技伤害与范围增加30%，冷却缩短30%。",
		"frames": 1
	},
	{
		"id": "combo_arsenal",
		"category": 4,
		"title": "军械组合",
		"icon": "equipment:bomb",
		"detail": "同时装备无人机、枪支和炸弹：每三秒获得一秒无敌护盾。装备边缘以同频金色流光表示组合已生效。",
		"frames": 1
	}
]

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in EQUIPMENT.EQUIP_DEFS:
		if not AVAILABILITY.is_active(id): continue
		var def: Dictionary = EQUIPMENT.EQUIP_DEFS[id]
		result.append({"id":id,"category":0,"title":def.title,"icon":def.icon,"detail":CARDS[id].detail})
	for group: String in EQUIPMENT.COMBOS.PAIRS:
		var pair: Dictionary = EQUIPMENT.COMBOS.PAIRS[group]
		if not pair.members.all(AVAILABILITY.is_active): continue
		result.append({"id":"combo_"+group,"category":4,"title":pair.title,"icon":"equipment:"+pair.members[0],"detail":pair.hint})
	for source in EXTRA:
		if source.id.begins_with("combo_"):
			var members := EQUIPMENT.COMBOS.members_for(source.id.trim_prefix("combo_"))
			if not members.all(AVAILABILITY.is_active): continue
		var entry: Dictionary = source.duplicate()
		if entry.has("power"):
			entry.title = POWERS.TITLES[entry.power]
			entry.icon = POWERS.SIGILS[entry.power].resource_path
		result.append(entry)
	return result

static func texture_for(entry: Dictionary) -> Texture2D:
	if entry.has("power"): return POWERS.SIGILS[entry.power]
	var path: String = entry.icon
	if entry.id == "trial_demon": return load(path).get_frame_texture(&"cast_left",1)
	if path.begins_with("resource:"): return load("res://resource/"+path.trim_prefix("resource:")+".tres").sprite
	if path.begins_with("equipment:"): path = EQUIPMENT.EQUIP_DEFS[path.trim_prefix("equipment:")].icon
	var texture: Texture2D = load(path)
	if entry.get("frames",1)>1:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(0,0,texture.get_width()/float(entry.frames),texture.get_height()/float(entry.frames))
		return atlas
	return texture

static func description(entry: Dictionary, game: Node = null) -> String:
	if entry.has("trial"): return L10n.text(TRIALS.RULES[entry.trial])
	if entry.has("power"):
		return game.beast_powers.description_for(entry.power) if is_instance_valid(game) else L10n.text(POWERS.DESCRIPTIONS[entry.power])
	var body := L10n.text(entry.get("detail",""))
	if entry.category == 0:
		var cap: int = EQUIPMENT.EQUIP_DEFS[entry.id].get("max_level",0)
		var inventory: Variant = game.get("forge") if is_instance_valid(game) else null
		if not is_instance_valid(game) or (inventory != null and inventory.enabled):
			body = quality_summary(entry.id)
			if not is_instance_valid(game):
				var combo := EQUIPMENT.COMBOS.hint_for(entry.id)
				return body + ("\n\n" + combo if not combo.is_empty() else "")
			if entry.id == "dragon_amp" and PREVIEW.rank_for(game,entry.id) >= FORGE.AMP_MAX_LEVEL:
				return body + "\n" + L10n.text("战曲间隔已缩至12秒。")
			var forge_cap: int = inventory.rank_cap(entry.id)
			if forge_cap > 0 and PREVIEW.rank_for(game,entry.id) >= forge_cap:
				return body + "\n" + L10n.text("已达到最高等级") + "\n" + EQUIPMENT.COMBOS.hint_for(entry.id)
			if entry.id in FORGE.MELEE or entry.id == "dragon_amp" or entry.id in FORGE.SUMMONS.IDS or entry.id in EQUIPMENT.COMBOS.WHIP_MEMBERS or entry.id in EQUIPMENT.COMBOS.WILDFIRE_MEMBERS:
				body += "\n\n" + L10n.text("当前构筑 · 下一次升级") + "\n" + str(PREVIEW.build(game,entry.id).desc)
			else:
				var combo := EQUIPMENT.COMBOS.hint_for(entry.id)
				if not combo.is_empty(): body += "\n\n" + combo
				body += "\n\n" + inventory.card_preview(entry.id)
			return body
		body += "\n\n" + (L10n.text("最高等级：%d") % cap if cap>0 else L10n.text("可继续升级，具体数值随当前构筑变化。"))
		if cap>0 and PREVIEW.rank_for(game,entry.id)>=cap:
			body += "\n"+L10n.text("已达到最高等级")
			if entry.id in FORGE.FISTS or entry.id in FORGE.SUMMONS.IDS or entry.id in EQUIPMENT.COMBOS.WHIP_MEMBERS or entry.id in EQUIPMENT.COMBOS.WILDFIRE_MEMBERS: body += "\n" + EQUIPMENT.COMBOS.hint_for(entry.id)
		else: body += "\n\n"+L10n.text("当前构筑 · 下一次升级")+"\n"+str(PREVIEW.build(game,entry.id).desc)
	return body

static func quality_summary(id: String) -> String:
	var info := L10n.text(CARDS[id].detail) if EQUIPMENT.EQUIP_DEFS[id].has("tip") or id in EQUIPMENT.COMBOS.WILDFIRE_MEMBERS else summary(id)
	if id == "critical_glasses": info = L10n.text("3级直接攻击必暴，之后提高暴击伤害。9级后增幅逐渐降低。持续伤害不暴击。")
	if id == "drone_up": info += "\n" + L10n.text("4级两架，6级三架。每束激光命中朔只加1点破防值。")
	if id == "ghost_dash": info += "\n" + L10n.text("穿过朔时留下的鬼印按近战结算，伤害翻倍。")
	if id == "draw_slash": info += "\n" + L10n.text("每次命中朔增加3点破防值。")
	if id == "dragon_amp": return info + "\n" + L10n.text(FORGE.AMP_FORGE_TIP)
	return info + "\nLv.9 · " + L10n.text(FORGE.orange_text(id))

static func summary(id: String) -> String:
	var line := L10n.text(CARDS.get(id,{}).get("summary",""))
	# Keep the setup and payoff on separate lines in the short Chinese melee descriptions.
	return line.replace("，", "，\n") if id in FORGE.MELEE else line

static func compact_stats(rows: Array) -> String:
	var lines := PackedStringArray()
	# Draft cards show the primary damage/utility stat; full comparisons remain in the Codex.
	var selected: Array = rows.slice(0,mini(1,rows.size()))
	for row in selected:
		lines.append(L10n.text(row.label)+"\n[b]"+CardNumbers.value_pair(row.before,row.after,row.unit)+"[/b]")
	return "\n".join(lines)

const DRAFT_LINES = {
	"lightning_whip":"雷击 %s伤",
	"summon_bastion":"生命 %s", "summon_lance":"激光 %s伤", "summon_halo":"回复 %s生命",
	"left_fist":"快拳 %s伤", "right_fist":"重拳 %s伤", "dragon_amp":"近战 +%s%%",
	"twin_fangs":"挥斩 %s伤",
	"star_maul":"重砸 %s伤",
	"cloud_pike":"突刺 %s伤",
	"big_light":"弹珠 %s伤","air_cannon":"气炮 %s伤","small_light":"缩光 %s伤","kamehameha":"气功 %s伤","kienzan":"气盘 %s伤","solar_flare":"闪光 %s伤","portal_gun":"传送 %s伤", "errand_box":"助手 %s伤", "micro_cell":"电弧 %s伤", "axe_up": "穿透 %s伤", "circle_up": "环绕 %s伤", "gun_up": "射击≥%s伤", "pickup_up": "拾取 %s", "speed_up": "移速 %s", "drone_up": "激光 %s伤", "molotov_up": "灼烧 %s/秒", "freeze_up": "冰冻 %s%%", "regen_up": "回复 %s生命", "lifesteal_up": "吸血 %s%%", "shield_up": "击杀+%s盾", "monster_necklace": "拾取回%s血", "lightning_ring": "雷击 %s伤", "critical_glasses": "暴击 %s%%", "banana_fan": "击退 %s伤", "black_hole": "聚怪 %s/秒", "poison_trail": "中毒 %s/秒", "bomb": "爆炸 %s伤", "wind_emblem": "风压 %s伤", "echo_ember": "灼烧 +%s%%", "silver_knife": "飞刀 %s伤", "cross_blade": "回旋 %s伤", "holy_water": "净化 %s/秒", "thorn_whip": "禁锢 %s伤", "ice_wave": "冰刃 %s伤", "draw_slash": "拔刀 %s伤", "blood_vortex": "血涡 %s伤", "ghost_dash": "鬼印 %s伤", "light_thorn": "鞭击 %s伤", "rune_bolt": "反弹 %s伤", "pulse_aura": "脉冲 %s伤"}

static func draft_line(id: String, rows: Array) -> String:
	if rows.is_empty(): return ""
	var row: Dictionary=rows[0]
	return L10n.text(DRAFT_LINES[id]) % CardNumbers.number(row.after)
