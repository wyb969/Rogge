extends SceneTree
## godot --headless --script res://tools/smoke_whip_rules.gd

const Rules := preload("res://script/whip_rules.gd")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	var light := Rules.stats("light", 5)
	check(light.damage == 82 and light.reach == 230, "Original red whip")
	var bolt := Rules.stats("bolt", 5)
	check(bolt.damage == 88 and bolt.reach == 230 and bolt.stun_limit == 6, "Uncharged Lv5 whip")
	var power := Rules.stats("bolt", 5, true)
	check(power.damage == 132 and power.reach == 334, "Charged rounding")
	check(power.stun_seconds == 1.0 and power.chain_radius == 108, "Charged arc")
	check(Rules.stats("bolt", 0) == Rules.stats("bolt", 1), "Lower bound")
	check(Rules.stats("bolt", 8) == bolt, "Upper bound")
	var thorn := Rules.stats("thorn", 5)
	check(thorn.damage == 80 and thorn.reach == 282, "Thorn damage and length")
	check(thorn.half_width == 66 and is_equal_approx(thorn.root_seconds, 2.1), "Root")

	var grid := Rect2(-50, -50, 100, 100)
	check(Rules.near_grid(Vector2(112, 0), grid, true), "Circle inclusive edge")
	check(not Rules.near_grid(Vector2(113, 0), grid, true), "Beyond circle")
	check(Rules.near_grid(Vector2(112, 40), grid, false), "Rectangle side")
	check(not Rules.near_grid(Vector2(100, 100), grid, false), "Rounded corner")
	check(Rules.near_grid(Vector2.ZERO, grid, false), "Inside grid")

	# First frame of the bolt preview. Expected indices come from JS impact().
	var origin := Vector2(166, 208)
	var mobs := PackedVector2Array([
		Vector2(272, 207), Vector2(322, 152), Vector2(325, 254),
		Vector2(377, 201), Vector2(394, 272), Vector2(429, 223),
		Vector2(471, 156), Vector2(514, 274), Vector2(516, 207),
	])
	var normal := [[0, 2], [0, 2, 3], [0, 2, 3, 1], [0, 2, 4, 3, 1], [3, 5, 4, 2, 0, 1]]
	var charged := [[4, 2], [5, 3, 4], [6, 5, 3, 4], [6, 5, 3, 4, 2], [7, 8, 6, 5, 3, 4]]
	for i in 5:
		var hits := Rules.lightning_targets(origin, Vector2.RIGHT, mobs, i + 1)
		check(hits == PackedInt32Array(normal[i]), "Normal chain Lv.%d" % (i + 1))
		hits = Rules.lightning_targets(origin, Vector2.RIGHT, mobs, i + 1, true)
		check(hits == PackedInt32Array(charged[i]), "Charged chain Lv.%d" % (i + 1))
	check(Rules.lightning_targets(origin, Vector2.LEFT, mobs, 5).is_empty(), "No seed")
	check(Rules.lightning_targets(origin, Vector2.ZERO, mobs, 5).is_empty(), "No aim")
	var sweep := PackedVector2Array([Vector2(32, 52), Vector2(-33, 88),
		Vector2(0, 51), Vector2(0, 106), Vector2(0, 107), Vector2(0, 289)])
	var wave := Rules.thorn_targets(Vector2.ZERO, Vector2(0, 4), sweep, 1, 70, 100)
	check(wave == PackedInt32Array([0, 3]), "Sweep thickness and front padding")
	wave = Rules.thorn_targets(Vector2.ZERO, Vector2.DOWN, sweep, 5, 0, 400)
	check(wave == PackedInt32Array([0, 1, 2, 3, 4]), "Low frame rate and reach cap")
	print("Whip rules %s: %d checks, %d failures" % ["FAILED" if failures else "OK", checks, failures])
	quit(1 if failures else 0)
