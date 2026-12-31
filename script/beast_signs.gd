extends Node2D
## Small world markers for a protected cast and a punishable recovery.
## Keep these off the ground so neither can resemble a damage zone.
const GOLD := GamePalette.MARKER_GOLD
const ICE := GamePalette.PLAYER_CYAN
const WHITE := GamePalette.HIT_FLASH_WHITE
const INK := Color("#101626")
const SHIELD := [Vector2(-10,-6),Vector2(0,-9),Vector2(10,-6),Vector2(8,4),Vector2(0,11),Vector2(-8,4),Vector2(-10,-6)]
const CRACK := [Vector2(-2,-9),Vector2(2,-3),Vector2(-3,1),Vector2(2,8)]
var _shield := PackedVector2Array(SHIELD)
var _fracture := PackedVector2Array(CRACK)
var _owner: Node2D
var _state := -1
var _age := 0.0
const HEAL_TIME := 0.34
var _heal_left := 0.0

func heal(gain: float) -> void:
	# These crosses reuse the existing marker even if the popup budget is
	# exhausted. Overlapping impacts restart a single short pulse per body.
	_heal_left = HEAL_TIME
	show()
	queue_redraw()
	if gain < 0.1 or not preload("res://script/feedback_budget.gd").allow_popup(get_tree()): return
	var feedback := preload("res://script/combat_feedback.gd").find(_owner)
	var host: Node = feedback.get_parent().effect_container if feedback != null else _owner.get_parent()
	var popup := preload("res://scenes/damage_text.tscn").instantiate()
	host.add_child(popup)
	popup.global_position = global_position + Vector2(22,6)
	popup.show_heal("+" + ("%.1f" % gain).trim_suffix(".0"))

func _ready() -> void:
	_owner = get_parent()
	z_index = 7
	position = Vector2(0,-57 if _owner.element == 2 else -72)
	hide()

func refresh(delta: float) -> void:
	_heal_left = maxf(0.0,_heal_left-delta)
	var mode := 0
	if not _owner.is_dying:
		if _owner.state == _owner.State.PHASE: mode = 3
		elif _owner._counter_open(): mode = 2
		elif _owner.is_control_immune(): mode = 1
	if mode != _state:
		_age = 0
		_state = mode
		visible = mode > 0
	elif mode == 0: return
	_age += delta
	queue_redraw()

func _glint(at: Vector2, size: float, tint: Color) -> void:
	draw_rect(Rect2(at-Vector2(1,size),Vector2(2,2*size)),tint)
	draw_rect(Rect2(at-Vector2(size,1),Vector2(size*2,2)),tint)

func _draw() -> void:
	if _heal_left > 0:
		var remaining := _heal_left / HEAL_TIME
		var alpha := minf(1.0,remaining*3)
		for side in [-1,1]:
			var cross := Vector2(side*26,roundf(8 + 30*remaining + side*4))
			var ink := Color(INK,alpha)
			var mint := Color(GamePalette.HEAL_GREEN,alpha)
			draw_rect(Rect2(cross-Vector2(4,9),Vector2(8,18)),ink)
			draw_rect(Rect2(cross-Vector2(9,4),Vector2(18,8)),ink)
			draw_rect(Rect2(cross-Vector2(2,7),Vector2(4,14)),mint)
			draw_rect(Rect2(cross-Vector2(7,2),Vector2(14,4)),mint)
			draw_rect(Rect2(cross-Vector2(2,2),Vector2(4,4)),Color(WHITE,alpha))
	if _state <= 0: return
	var bloom := 1.0 - smoothstep(0.0,0.23,_age)
	var at := Vector2(0,-roundf(sin(_age*5)*2))
	var zoom := 1.0+0.24*bloom
	draw_set_transform(at,0,Vector2.ONE*zoom)
	if _state == 1:
		draw_colored_polygon(_shield,INK)
		draw_polyline(_shield,INK,5)
		draw_polyline(_shield,GOLD,2.4)
		draw_rect(Rect2(-4,-4,8,5),GOLD)
		draw_rect(Rect2(-2,-4,4,9),WHITE)
	elif _state == 2:
		# Separated halves, a broken center and sparks mark the damage bonus.
		for side: float in [-1.0,1.0]:
			var split := side*(4.0+3.0*bloom)
			var line := PackedVector2Array([Vector2(split,-7),Vector2(split+side*8,-5),Vector2(split+side*6,3),Vector2(split,8)])
			draw_polyline(line,INK,5)
			draw_polyline(line,ICE,2.5)
			_glint(Vector2(split+side*12,-6-bloom*7),3.0,WHITE)
		draw_polyline(_fracture,INK,5)
		draw_polyline(_fracture,WHITE,2)
		# The blue opening never removes phase II control resistance.
		if _owner.phase == 2:
			for side: float in [-1.0,1.0]:
				var p := Vector2(side*3,-16)
				draw_rect(Rect2(p-Vector2(2,4),Vector2(5,9)),INK)
				draw_rect(Rect2(p-Vector2(1,3),Vector2(3,7)),GOLD)
	else:
		# Two bright prongs rise and snap apart on the half-health transition.
		var color: Color = _owner.COLORS[_owner.element]
		var lift := sin(clampf(_age/0.84,0,1)*PI)
		for side: float in [-1.0,1.0]:
			var x := side*(4+lift*2)
			draw_rect(Rect2(x-3,-10,6,21),INK)
			draw_rect(Rect2(x-1.5,-8,3,17),WHITE)
			for n in 3:
				var base := Vector2(side*(13+n*6+lift*5),7-4*n)
				draw_line(base,base+Vector2(side*5,-10-lift*8),INK,6)
				draw_line(base,base+Vector2(side*5,-10-lift*8),color,3)
		_glint(Vector2(0,-11-lift*6),5,WHITE)
