extends Node2D
## One blessing or high-risk rule per encounter. Only the level reward persists.
const RULE := preload("res://script/fate_symbols.gd")
const RAGNAROK := preload("res://script/fate_ragnarok.gd")
const ART := preload("res://script/fate_table.gd")
const HUD := preload("res://script/boss_hud_layout.gd")
const EXECUTE_TIME := 0.46
const LUCK_LEVELS := 6
const LUCK_TIME := 0.95
const MAX_MARKS := 8
var rule := -1
var orange := preload("res://script/fate_orange.gd").new()
var ragnarok := RAGNAROK.new()
var _tenth := 0
var _lost_left := 0.0
var _hud := CanvasLayer.new()
var _badge := Node2D.new()
var _icon: Texture2D
var _amount := -1
var _compact := false
var _flash := 0.0
var _marks: Array[Vector2] = []
var _left: Array[float] = []
var _cursor := 0
@onready var game: Node = get_parent().get_parent()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 24
	_hud.layer = 91
	add_child(_hud)
	_hud.add_child(_badge)
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_badge.draw.connect(_draw_badge)
	get_viewport().size_changed.connect(_fit)
	get_node("/root/SettingsStore").language_changed.connect(_badge.queue_redraw.unbind(1))
	_hud.hide()
	set_process(false)
	set_physics_process(false)

func locks_loadout() -> bool:
	return orange.active() or ragnarok.active()

func speed_steps() -> int:
	# Temporary haste, dash and movement multipliers are not upgrades.
	return game.equipment_panel.get_level("speed_up") + game.rest_speed_steps

func damage_scale() -> float:
	match rule:
		RULE.LAST_STAND:
			var p: Node = game.player
			return 2.0 - clampf(p.player_health / maxf(1.0, p.max_player_health), 0.0, 1.0)
		RULE.SPEED:
			return 1.0 + speed_steps() * 0.30
		RULE.RAGNAROK:
			return ragnarok.damage_scale()
	return 1.0

func begin(kind: int) -> void:
	finish()
	if kind not in RULE.REWARDS and kind not in RULE.RISKS: return
	if kind == RULE.RAGNAROK:
		ragnarok.begin(game)
		if not ragnarok.active(): return
		_tenth = ceili(ragnarok.seconds_left() * 10)
		set_physics_process(true)
	rule = kind
	if rule == RULE.ORANGE: orange.begin(game)
	_icon = RULE.stamp(kind)
	_hud.show()
	_amount = roundi(100 * (damage_scale() - 1.0))
	_flash = 0.0
	_fit()
	if rule in RULE.RISKS:
		get_node("/root/AudioManager").play_juice("storm")
	elif rule != RULE.LUCK:
		game.combat_feedback.reward(game.player.global_position, true)
		get_node("/root/AudioManager").play_juice("ready")
		set_process(rule in [RULE.SPEED, RULE.LAST_STAND])

func finish() -> void:
	if rule < 0 and not locks_loadout(): return
	rule = -1
	set_physics_process(false)
	_tenth = 0
	_lost_left = 0.0
	ragnarok.restore(game)
	orange.restore(game)
	set_process(false)
	_hud.hide()
	_icon = null
	_marks.clear()
	_left.clear()
	_cursor = 0
	queue_redraw()

func _physics_process(delta: float) -> void:
	if rule != RULE.RAGNAROK or get_tree().paused: return
	if game._death_presented or game.spawner._run_closed or not game.spawner._boss_fight_active:
		finish()
		return
	# One clock for the entire fight, including both falcons. Like Overdrive,
	# short impact freezes don't extend the period between two sacrifices.
	var dt := delta / maxf(Engine.time_scale, 0.001)
	var was_showing := _lost_left > 0
	_lost_left = maxf(0, _lost_left - dt)
	ragnarok.tick(game, dt)
	var tenth := ceili(ragnarok.seconds_left() * 10 - 0.000001)
	var value := roundi(100 * (damage_scale() - 1.0))
	if value != _amount:
		_lost_left = 1.2
		get_node("/root/AudioManager").play_juice("ready")
	if tenth != _tenth or value != _amount or (was_showing and _lost_left <= 0):
		_tenth = tenth
		_amount = value
		_badge.queue_redraw()
	if _tenth == 0 and _lost_left <= 0: set_physics_process(false)

func _fit() -> void:
	if rule < 0: return
	var ui := HUD.display_scale(self)
	var vp := get_viewport().get_visible_rect().size / ui
	_compact = vp.x < 600.0
	var pos := Vector2(vp.x - 194, 55)
	if _compact: pos = Vector2(vp.x - minf(150, vp.x*0.5 - 76) - 8, 8)
	if rule == RULE.LUCK: pos = vp * 0.5
	_badge.position = (pos * ui).round()
	_badge.scale = Vector2.ONE * ui
	_badge.queue_redraw()

# Advanced by the wheel while the world stays paused, including on fast devices.
func show_luck(t: float) -> void:
	_flash = t
	_badge.queue_redraw()

func _draw_badge() -> void:
	if rule < 0 or _icon == null: return
	if rule == RULE.LUCK:
		_draw_luck()
		return
	var hue: Color = RULE.HUES[rule]
	var title := L10n.text(RULE.NAMES[rule])
	var extra := "+%d%%" % _amount
	if rule == RULE.ORANGE: extra = L10n.text("全橙")
	if rule == RULE.DRAGON: extra = "< 8%"
	if rule == RULE.MUTUAL: extra = L10n.text("一击必杀")
	if rule == RULE.RAGNAROK and _lost_left > 0:
		var item: Dictionary = game.equipment_panel.EQUIP_DEFS[ragnarok.last_card]
		title = "− %s Lv.%d" % [L10n.text(item.title), ragnarok.last_rank]
	var width := 182.0
	var height := 30.0
	if _compact:
		width = minf(150.0, get_viewport().get_visible_rect().size.x/_badge.scale.x*0.5 - 76)
		height = 40.0
	var box := Rect2(0,0,width,height)
	_badge.draw_rect(box,Color("082328ed"))
	_badge.draw_rect(box,hue.darkened(0.25),false,1)
	_badge.draw_rect(Rect2(0,0,3,height),hue)
	if rule == RULE.RAGNAROK and _tenth > 0:
		extra = "%.1fs  %s" % [_tenth * 0.1, extra]
	if _compact:
		ART.label(_badge,title,Vector2(width*0.5,11),width-5,13,ART.HIGH,1)
		ART.label(_badge,extra,Vector2(width*0.5,29),width-5,14,hue,1)
	else:
		_badge.draw_texture_rect(_icon,Rect2(6,3,24,24),false)
		var split := 104.0 if rule in RULE.RISKS else 124.0
		ART.label(_badge,title,Vector2((split+30)/2,15),split-33,14,ART.HIGH,1)
		ART.label(_badge,extra,Vector2((split+width)/2,15),width-split-4,14,hue,1)

func _draw_luck() -> void:
	var k := smoothstep(0,0.17,_flash) * (1.0-smoothstep(0.82,1.0,_flash))
	_badge.draw_set_transform(Vector2.ZERO,0,Vector2.ONE * (0.85 + 0.15*k))
	_badge.draw_rect(Rect2(-138,-45,276,90),Color("09272c"))
	_badge.draw_rect(Rect2(-138,-45,276,90),ART.BRASS,false,2)
	_badge.draw_texture_rect(_icon,Rect2(-120,-32,64,64),false)
	ART.label(_badge,L10n.text("直接通过本关"),Vector2(36,-19),172,17,ART.HIGH)
	ART.label(_badge,L10n.text("等级 +6"),Vector2(36,13),170,29,Color("89ffc0"))
	for i in 18:
		var p := Vector2.from_angle(i*2.4 + 0.48*_flash) * Vector2(172,84)
		ART.spark(_badge,p*(0.70 + 0.48*_flash), (3+i%5)*sin(PI*_flash),ART.HIGH if i%2 else Color("92f6b5"))
	_badge.draw_set_transform(Vector2.ZERO)

func execution(at: Vector2) -> void:
	if rule != RULE.DRAGON: return
	if _marks.size() < MAX_MARKS:
		_marks.append(at)
		_left.append(EXECUTE_TIME)
	else:
		_marks[_cursor] = at
		_left[_cursor] = EXECUTE_TIME
		_cursor = (_cursor + 1) % MAX_MARKS
	get_node("/root/AudioManager").play_juice("elite")
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	if rule != RULE.DRAGON:
		var value := roundi(100 * (damage_scale() - 1.0))
		if value != _amount:
			_amount = value
			_badge.queue_redraw()
		return
	var live := false
	for i in _left.size():
		_left[i] = maxf(0,_left[i] - delta)
		if _left[i] > 0: live = true
	set_process(live)
	queue_redraw()

func _draw() -> void:
	if rule != RULE.DRAGON: return
	for i in _left.size():
		if _left[i] <= 0: continue
		var t := 1.0 - _left[i] / EXECUTE_TIME
		var at := to_local(_marks[i])
		var alpha := 1.0 - smoothstep(0.54,1,t)
		var angle := -PI*0.38 + t*1.2
		for side in 2:
			var a := angle + side*PI
			draw_arc(at,10 + 24*sqrt(t),a,a+2.6,14,Color(RULE.HUES[rule],alpha),3)
			ART.spark(self,at + Vector2.from_angle(a)*(10+24*sqrt(t)),6*alpha,ART.HIGH)
		ART.label(self,L10n.text("处决"),at - Vector2(0,26 + t*36),78,16,Color(ART.HIGH,alpha))
