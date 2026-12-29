extends RefCounted
## Standalone trial II and live forge share the same milestones. A card's
## quality already rises every three ranks, so don't multiply by power_for again.
const IDS: Array[String] = ["summon_bastion", "summon_lance", "summon_halo"]
const MAX_RANK := 12
const GRAB_WIND := 0.19
const IMPACT_TIMES := [GRAB_WIND, 0.59, 0.95, 1.245, 2.12, 2.56]
const SLAM_COUNT := 5
const LOOK_START := 1.50
const LOOK_END := 1.93
const GRAB_TIME := 2.76

# Called on rank changes and by read-only previews, never per physics tick.
static func spec(i: int, n: int) -> Dictionary:
	var data := {"hp":0, "dmg":0, "range":0, "dr":0.0, "life":0.0, "speed":0,
		"cd":0.0, "rate":0.0, "armor":0.0, "buff":0.0, "extra":0.0, "shred":0.0,
		"heal":0, "missiles":0}
	if n <= 0: return data
	n = mini(n, MAX_RANK)
	var k := n - 1
	var s := floori(n / 3.0)
	var u := k + 2 * s
	var pct := clampi(3 * (n - 3), 0, 100) / 100.0
	match i:
		0:
			data.hp = 960 + k * 150 + s * 100
			data.range = 136 + 10 * k + 6 * s
			data.dr = mini(65, 26 + 3 * k) / 100.0
			data.life = 12.0 + k
			data.shred = pct
			data.speed = 32 + 2 * s
			data.cd = 6.0
		1:
			data.hp = 260 + 25 * u
			data.dmg = 42 + 6 * k + 4 * s
			data.range = 240 + 16 * k + 8 * s
			data.width = 16 + 2 * k
			data.dr = 0.10
			data.life = 12.0 + s
			data.speed = 92
			data.cd = 5.0
			data.rate = maxi(82, 185 - 9 * k) / 100.0
			data.missiles = clampi(n - 3, 0, 4)
			data.rocketCd = 0.0 if n < 4 else maxi(175, 420 - 35 * (n - 4)) / 100.0
			data.rocketRadius = 48 + 2 * k
			data.rocketDmg = 34 + 5 * k
		2:
			data.hp = 300 + 24 * u
			data.range = 130 + 22 * k
			data.heal = 16 + 6 * k
			data.dr = 0.16
			data.life = 14.0 + 0.75 * s
			data.speed = 104
			data.cd = 5.0
			data.buff = pct
			data.armor = (12 + u) / 100.0
			data.extra = (20 + 2 * u) / 10.0
		3:
			data.dmg = 84 + 9 * u
			data.range = 300 + 20 * s
			data.dr = (78 + 2 * s) / 100.0
			data.life = 8.0 + 0.5 * s
			data.speed = 125 + 4 * s
			data.cd = 22.0
			data.rate = (80 - 4 * s) / 100.0
			data.grabCd = maxi(380, 480 - 8 * k) / 100.0
			data.grabRange = 182 + 2 * k
			data.slamRadius = 70 + 2 * k
			data.slamDmg = 45 + 7 * k
	return data
