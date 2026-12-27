extends Node2D
## Keep the stage, weather, and the player's spring camera for the entire fight.
## Local combat positions are relative to entry, with the same scale on both axes.
const HUD := preload("res://script/boss_hud_layout.gd")
const UNIT := 1.42
const FOOT := Vector2(0,17)
const INK := Color("08111f")
const GOLD := Color("ffcd79")
const BLUE := Color("a2eeff")
const MINT := Color("84ffd5")
const PAPER := Color("fff1d3")
var game: Node
var enemy: Node
var anchor: Vector2
var attached := false
var clock := 0
var overlay := CanvasLayer.new()
var status := Control.new()
var _display_scale := 1.0
var _had_caption := false

func attach(owner_game: Node, target: Node) -> void:
	game = owner_game
	enemy = target
	anchor = game.player.global_position
	# Ground hazards pause during a duel. Their caption shares this HUD row.
	_had_caption = game.weather._caption.visible
	game.weather._caption.hide()
	overlay.layer = 79
	add_child(overlay)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.draw.connect(_draw_status)
	if enemy.fight_stage == 2:
		var bar: ProgressBar = enemy.health_bar
		bar.reparent(status,false)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.demage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("fb6951")
		bar.add_theme_stylebox_override("fill",fill)
		bar.show()
	attached = true
	get_viewport().size_changed.connect(_fit)
	_fit()

func detach(restore_world := true) -> void:
	if not attached: return
	attached = false
	get_viewport().size_changed.disconnect(_fit)
	overlay.hide()
	if restore_world and _had_caption and game.weather.running:
		game.weather._caption.show()

func to_world(logical: Vector2) -> Vector2:
	return anchor + logical * UNIT

func player_on_bridge() -> Vector2:
	return (game.player.global_position - anchor) / UNIT

func _fit() -> void:
	_display_scale = HUD.display_scale(self)
	if enemy.fight_stage == 2:
		var panel := _panel_rect()
		enemy.health_bar.position = panel.position + Vector2.DOWN*20*_display_scale
		enemy.health_bar.size = Vector2(panel.size.x,12*_display_scale)
	status.queue_redraw()

func _panel_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var ui := _display_scale
	var w := minf(vp.x-32*ui,384*ui)
	var y := (62 if vp.x/ui>=600 else 105)*ui
	return Rect2((vp.x-w)*.5,y,w,60*ui)

func advance() -> void:
	clock += 1
	status.queue_redraw()

func impact(strength: float) -> void:
	game.combat_feedback.camera_impulse(strength,Vector2(-enemy.side,0.48).normalized())

# A short chevron points back to Shuo when a long dash takes him off screen.
# Use the real canvas transform, including the current follow lag and zoom.
func _draw_bearing(vp: Vector2,ui: float,tint: Color) -> void:
	var at: Vector2 = enemy.get_global_transform_with_canvas().origin
	if Rect2(Vector2.ZERO,vp).has_point(at) or enemy.is_dying: return
	var center := vp * 0.5
	var dir := (at-center).normalized()
	var extent := center - Vector2.ONE * 18.0 * ui
	var reach := minf(extent.x/maxf(absf(dir.x),0.001),extent.y/maxf(absf(dir.y),0.001))
	var tip := center + dir*reach
	var base := tip-dir*9.0*ui
	var wing := dir.orthogonal()*6.0*ui
	var arrow := PackedVector2Array([base+wing,tip,base-wing])
	status.draw_polyline(arrow,INK,6.0*ui)
	status.draw_polyline(arrow,tint,3.0*ui)

func _caption(x: float,y: float,w: float,copy: String,align: HorizontalAlignment,px: int,tint: Color) -> void:
	var pos := Vector2(roundf(x),roundf(y))
	status.draw_string_outline(UiFonts.ui_bold(),pos,copy,align,w,px,maxi(2,px/7),INK)
	status.draw_string(UiFonts.ui_bold(),pos,copy,align,w,px,tint)

func _draw_status() -> void:
	if not attached: return
	var vp := get_viewport_rect().size
	var ui := _display_scale
	var panel := _panel_rect()
	var w := panel.size.x
	var x := panel.position.x
	var y := panel.position.y
	var boss_color := BLUE if enemy.phase else GOLD
	_draw_bearing(vp,ui,boss_color)
	var n := maxi(12,roundi(15*ui))
	var ink_box := Rect2(x-7*ui,y-3*ui,w+14*ui,63*ui)
	status.draw_rect(ink_box,Color(INK,.81))
	_caption(x,y+14*ui,w*.58,L10n.text("鸣雷将 · 朔")+("  II" if enemy.phase else "  I"),HORIZONTAL_ALIGNMENT_LEFT,n,boss_color)
	_caption(x+w*.53,y+14*ui,w*.47,enemy.action_name(),HORIZONTAL_ALIGNMENT_RIGHT,n,PAPER)
	if enemy.fight_stage != 2:
		var hp: float = clampf(enemy.boss_current_health/enemy.health_max_value,0,1)
		status.draw_rect(Rect2(x,y+20*ui,w,7*ui),Color("502831"))
		status.draw_rect(Rect2(x,y+20*ui,w*hp,7*ui),Color("fb6951"))
		status.draw_rect(Rect2(x+w*.5-ui,y+19*ui,2*ui,9*ui),PAPER)
	var weak: bool = enemy.exposed()
	var t: float = enemy.meter()
	var col := MINT if weak else boss_color
	var bar_color := col.darkened(.35) if weak and not enemy.ranged_bonus_available() else col
	var start := y+39*ui
	var pitch: float = w*.55/enemy.break_hits
	for j in enemy.break_hits:
		var fill := clampf(t*enemy.break_hits-j,0.0,1.0)
		var r := Rect2(x+j*pitch,start,pitch-1,6*ui)
		status.draw_rect(r,Color("364655"))
		r.size.x *= fill
		if fill>0: status.draw_rect(r,bar_color)
	_caption(x+w*.54,start+8*ui,w*.46,enemy.meter_text(),HORIZONTAL_ALIGNMENT_RIGHT,maxi(11,roundi(13*ui)),col)
