extends Node2D
## The layout stays in local coordinates as the whole card spins out of a pocket.
const ART := preload("res://script/fate_table.gd")
const MARK := preload("res://script/fate_symbols.gd")
const COUNTER := preload("res://script/guardian_counter_ui.gd")
const GOLD := ART.BRASS
const PAPER := Color("fff5d9")
const NAVY := Color("101527")
const WINE := Color("652132")
const JADE := Color("073530")
var stage := 1
var rule := 0
var element := 0
var icon: Texture2D
var pressed := false:
	set(value):
		if pressed == value: return
		pressed = value
		queue_redraw()

func _lines() -> Array:
	if rule in MARK.REWARDS:
		var keys: Array = MARK.REWARD_LINES[rule]
		return [L10n.text(keys[0]), L10n.text(keys[1]), L10n.text(keys[2])]
	match rule:
		MARK.RAGNAROK:
			return [L10n.text("每 3 秒随机收起一张装备"), L10n.text("每级累加 10% 伤害"), L10n.text("留一张攻击卡，战后归还")]
		MARK.MUTUAL:
			return [L10n.text("一击击杀所有命中的敌人"), L10n.text("你被击中也会立刻倒下"), L10n.text("护盾无效，冲刺可躲避")]
		MARK.TIME:
			return [L10n.text("每过 10 秒"), L10n.text("首领伤害翻倍"), "×1  →  ×2  →  ×4  →  ×8"]
		MARK.ALL_IN:
			return [L10n.text("选一张攻击卡"), L10n.text("其余卡的等级全部锻入主卡"), L10n.text("战后归还原卡")]
		MARK.SWAP:
			return [L10n.text("你操控首领，对手操控你的角色"), L10n.text("击败对手"), L10n.text("任选一张卡升一级")]
	var pair := COUNTER.rule(rule, element)
	if rule == MARK.CONTROL:
		return [L10n.text("首领免疫控制"), L10n.text("每次控制或摔击"), L10n.text("首领恢复 5% 生命")]
	return [L10n.text("本场伤害变化"), pair[0], pair[1]]

func _bevel(box: Rect2, d: float, tint: Color) -> void:
	var a := box.position
	var b := box.end
	draw_rect(Rect2(a.x + d, a.y, box.size.x - 2 * d, box.size.y), tint)
	draw_rect(Rect2(a.x, a.y + d, box.size.x, box.size.y - 2 * d), tint)
	for s in [a.y + d / 2, b.y - d]:
		draw_rect(Rect2(a.x + d / 2, s, box.size.x - d, d / 2), tint)

func _laurels(seal: Vector2) -> void:
	# A gold wreath and mint enamel mark rewards even during the reveal.
	for sign_x in [-1.0, 1.0]:
		var stem := seal + Vector2(16 * sign_x, 28)
		for i in 9:
			var angle := 1.2 - i * 0.205
			var axis := Vector2(cos(angle) * sign_x, sin(angle))
			var leaf := seal + axis * 41
			var tip := Vector2(axis.y * sign_x, -axis.x * sign_x) * 9 + axis * 6
			draw_line(stem, leaf, GOLD, 1.6)
			draw_colored_polygon(PackedVector2Array([leaf, leaf + tip * 0.56 + axis * 2.7,
				leaf + tip, leaf + tip * 0.46 - axis * 1.8]), ART.HIGH if i % 2 else GOLD)
			stem = leaf
		ART.spark(self, seal + Vector2(66 * sign_x, -11), 6.4, ART.HIGH)
		ART.spark(self, seal + Vector2(78 * sign_x, -4), 2.6, GOLD)
		ART.diamond(self, seal + Vector2(67 * sign_x, 9), 2.5, GOLD)

func _draw() -> void:
	if icon == null: return
	var hue: Color = MARK.HUES[rule]
	var bonus := rule in MARK.REWARDS
	var body := Rect2(-119, -150, 238, 300)
	_bevel(Rect2(-119, -144, 238, 300).grow(3), 12, Color("03070d"))
	_bevel(body.grow(2), 12, Color("8b441c"))
	_bevel(body, 12, ART.HIGH)
	_bevel(body.grow(-3), 10, Color("ab6826") if bonus else WINE)
	_bevel(body.grow(-6), 9, GOLD)
	_bevel(body.grow(-7), 9, JADE if bonus else NAVY)
	if bonus: _bevel(body.grow(-10), 8, Color("092127"))
	var seal := Vector2(0, -74)
	for i in 24:
		var v := Vector2.from_angle(TAU * i / 24)
		var r := 65 if i % 2 else 80
		draw_colored_polygon(PackedVector2Array([seal, seal + (v * Vector2(1, 0.57)) * r, seal + (v.rotated(0.12) * Vector2(1, 0.57)) * r]), Color(hue, 0.12))
	for side in [-1, 1]:
		var x := float(side)
		for y in [-1, 1]:
			var corner := Vector2(101 * x, 132 * y)
			ART.diamond(self, corner, 5, GOLD)
			ART.diamond(self, corner, 2.8, hue)
			draw_line(corner - Vector2(7 * x, 0), corner - Vector2(22 * x, 0), GOLD, 1)
			draw_line(corner - Vector2(0, 8 * y), corner - Vector2(0, 23 * y), GOLD, 1)
		if not bonus:
			ART.spark(self, Vector2(55 * x, -77), 4.5, PAPER)
			ART.spark(self, Vector2(74 * x, -58), 2.6, hue)
		draw_line(Vector2(x * 85, 7), Vector2(x * 9, 7), GOLD, 1)
		ART.diamond(self, Vector2(x * 88, 7), 2.5, GOLD)
	ART.diamond(self, Vector2(0, 7), 4, hue)
	if bonus: _laurels(seal)
	var heading := L10n.text("第 %d 关 · 命运奖励") if bonus else L10n.text("第 %d 关 · 命运转盘")
	ART.label(self, heading % stage, Vector2(0, -126), 168, 12, ART.HIGH)
	draw_circle(seal, 36, ART.BLACK)
	draw_circle(seal, 34, GOLD, false, 2)
	draw_circle(seal, 30, NAVY.lerp(hue, 0.21))
	draw_texture_rect(icon, Rect2(seal - Vector2(24, 21), Vector2(48, 48)), false, ART.BLACK)
	draw_texture_rect(icon, Rect2(seal - Vector2(24, 24), Vector2(48, 48)), false)
	ART.label(self, L10n.text(MARK.NAMES[rule]), Vector2(0, -18), 201, 23, hue.lightened(0.15) if bonus else hue)
	var lines := _lines()
	for i in 3:
		var color := PAPER if i == 0 else (Color("ffbbaa") if i == 1 and rule <= MARK.DISTANCE else ART.HIGH)
		if i == 2 and rule <= MARK.DISTANCE: color = COUNTER.effect_color(rule)
		if bonus and i == 2 and rule != MARK.LUCK: color = Color("acf5d7")
		ART.label(self, lines[i], Vector2(0, 28 + 21 * i), 206, 14 if not i else 16, color, 1)
	var dy := 3 if pressed else 0
	var button := Rect2(-91, 87 + dy, 182, 42)
	_bevel(Rect2(-91, 92, 182, 42), 5, Color("8a3c22"))
	_bevel(button, 5, ART.HIGH)
	_bevel(button.grow(-2), 4, Color("ffbb53") if pressed else Color("ffda7b"))
	var call := L10n.text("点击开战")
	if rule == MARK.ALL_IN: call = L10n.text("点击选卡")
	elif rule == MARK.SWAP: call = L10n.text("点击互换")
	elif rule == MARK.LUCK: call = L10n.text("点击通关")
	ART.label(self, call, Vector2(0, 108 + dy), 136, 17, NAVY, 0)
	for side in [-1, 1]:
		ART.diamond(self, Vector2(75 * side, 108 + dy), 3, WINE)
