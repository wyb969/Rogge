extends Node2D
## Keep the real ROGGE world for all target queries, project depth only once.
## The bridge and camera are anchored to the entry point, never to the Boss.
const SKY := preload("res://shuo/art/pass.png")
const HUD := preload("res://script/boss_hud_layout.gd")
const UNIT := 1.42
const FOOT := Vector2(0,17)
const ENTRY := Vector2(68,4)
const DEPTH := 1.0/3.0
const INK := Color("08111f")
const GOLD := Color("ffcd79")
const BLUE := Color("a2eeff")
const MINT := Color("84ffd5")
const PAPER := Color("fff1d3")
var game: Node
var enemy: Node
var anchor: Vector2
var camera := Camera2D.new()
var old_camera: Camera2D
var old_position: Vector2
var was_running := false
var had_background := false
var attached := false
var floor_y := 130.0
var clock := 0
var overlay := CanvasLayer.new()
var status := Control.new()
var _storm := 0.0
var _height := 180.0
var _shake := Vector2.ZERO
var _display_scale := 1.0

func attach(owner_game: Node, target: Node) -> void:
	game = owner_game
	enemy = target
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -40
	old_camera = get_viewport().get_camera_2d()
	old_position = game.player.global_position
	anchor = old_position + FOOT - Vector2(ENTRY.x, ENTRY.y*DEPTH)*UNIT
	global_position = anchor
	scale = Vector2.ONE*UNIT
	var background := game.get_node("InfiniteBackground")
	had_background = background.visible
	background.hide()
	was_running = game.weather.running
	if was_running: game.weather.stop()
	game.player.bridge_bounds = Rect2(to_world(Vector2(13,-62)),Vector2(294,124*DEPTH)*UNIT)
	camera.name = "MoonCamera"
	camera.top_level = true
	add_child(camera)
	overlay.layer = 79
	add_child(overlay)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.draw.connect(_draw_status)
	attached = true
	get_viewport().size_changed.connect(_fit)
	_fit()
	camera.make_current()
	camera.force_update_scroll()

func detach(restore_world := true) -> void:
	if not attached: return
	attached = false
	get_viewport().size_changed.disconnect(_fit)
	overlay.hide()
	hide()
	camera.enabled = false
	game.player.bridge_bounds = Rect2()
	game.player.global_position = old_position
	game.player.reset_physics_interpolation()
	if is_instance_valid(old_camera) and old_camera.is_inside_tree():
		old_camera.make_current()
		old_camera.reset_smoothing()
		old_camera.force_update_scroll()
	game.get_node("InfiniteBackground").visible = had_background
	if restore_world and was_running: game.weather.resume_after_duel()

func to_world(logical: Vector2) -> Vector2:
	return anchor + Vector2(logical.x,logical.y*DEPTH)*UNIT - FOOT

func player_on_bridge() -> Vector2:
	var p: Vector2 = (game.player.global_position + FOOT - anchor)/UNIT
	return Vector2(p.x,p.y/DEPTH)

func _fit() -> void:
	_display_scale = HUD.display_scale(self)
	var vp := get_viewport_rect().size
	var portrait := vp.y>vp.x
	floor_y = 174.0 if portrait else 130.0
	_height = 260.0 if portrait else 180.0
	var pixels := minf(vp.x/320.0,vp.y/_height)
	var spare := (vp.y/pixels-_height)*(.15 if portrait else 0.0)
	camera.global_position = anchor + Vector2(160.0,_height*0.5-floor_y+spare)*UNIT
	camera.zoom = Vector2.ONE*pixels/UNIT
	camera.reset_smoothing()
	camera.force_update_scroll()
	queue_redraw()
	status.queue_redraw()

func advance() -> void:
	clock += 1
	_storm = move_toward(_storm,1.0 if enemy.phase else 0.0,1.0/38.0)
	var rig: Node = enemy.rig
	var d: Array = rig.clip.shakes[rig.frame]
	_shake = _shake.move_toward(Vector2.ZERO,0.45)
	camera.offset = (_shake+Vector2(d[0],d[1])*0.45)*UNIT*SettingsStore.camera_shake
	queue_redraw()
	status.queue_redraw()

func impact(strength: float) -> void:
	_shake = Vector2(-enemy.side*strength,strength*0.48)

func _draw() -> void:
	if not attached: return
	draw_rect(Rect2(-4096,-4096,8192,8192),INK)
	# Use the same 320-wide crop as the standalone duel. Extend the scenery off
	# both sides on wide screens, keeping all feet and telegraphs on the deck.
	draw_texture(SKY,Vector2(-95,-198))
	draw_rect(Rect2(-95,-198,510,288),Color(0.05,0.16,0.39,0.20*_storm))
	var rig: Node = enemy.rig
	var d: Array = rig.clip.shakes[rig.frame]
	if d[3]>0: draw_rect(Rect2(-95,-198,510,288),Color(0.02,0.04,0.10,d[3]*.74))
	for j in 18:
		var t := (clock*(.17+.03*(j%4))+61*j)
		var x := fposmod(t+sin(t*.11)*7,456)-68
		var y := fposmod(t*.35+39*j,232)-188
		draw_rect(Rect2(Vector2(x,y).floor(),Vector2(2,1)),Color("e87747b0"))
	if _storm > 0 and SettingsStore.weather_intensity>0.0:
		for j in 44:
			var drop := Vector2(fposmod(j*71+clock*1.2,482)-81,fposmod(clock*(3+j%3)+j*47,280)-198)
			draw_line(drop,drop+Vector2(1,4),Color(0.56,.80,1,.38*_storm*SettingsStore.weather_intensity),.65)
	for j in 24:
		var tint := Color(INK,1.0-j/24.0)
		draw_rect(Rect2(-95,-198+j,510,1),tint)
		draw_rect(Rect2(-95,89-j,510,1),tint)
		draw_rect(Rect2(-95+j,-198,1,288),tint)
		draw_rect(Rect2(414-j,-198,1,288),tint)

func _caption(x: float,y: float,w: float,copy: String,align: HorizontalAlignment,px: int,tint: Color) -> void:
	var pos := Vector2(roundf(x),roundf(y))
	status.draw_string_outline(UiFonts.ui_bold(),pos,copy,align,w,px,maxi(2,px/7),INK)
	status.draw_string(UiFonts.ui_bold(),pos,copy,align,w,px,tint)

func _draw_status() -> void:
	if not attached: return
	var vp := get_viewport_rect().size
	var ui := _display_scale
	var w := minf(vp.x-32*ui,384*ui)
	var x := (vp.x-w)*.5
	var y := (62 if vp.x/ui>=600 else 105)*ui
	if vp.y>vp.x: y = maxf(y,(vp.y-260*vp.x/320)*.35)
	var boss_color := BLUE if enemy.phase else GOLD
	var n := maxi(12,roundi(15*ui))
	var ink_box := Rect2(x-7*ui,y-3*ui,w+14*ui,63*ui)
	status.draw_rect(ink_box,Color(INK,.81))
	_caption(x,y+14*ui,w*.58,L10n.text("鸣雷将 · 朔")+("  II" if enemy.phase else "  I"),HORIZONTAL_ALIGNMENT_LEFT,n,boss_color)
	_caption(x+w*.53,y+14*ui,w*.47,enemy.action_name(),HORIZONTAL_ALIGNMENT_RIGHT,n,PAPER)
	var hp: float = clampf(enemy.boss_current_health/enemy.health_max_value,0,1)
	status.draw_rect(Rect2(x,y+20*ui,w,7*ui),Color("502831"))
	status.draw_rect(Rect2(x,y+20*ui,w*hp,7*ui),Color("fb6951"))
	status.draw_rect(Rect2(x+w*.5-ui,y+19*ui,2*ui,9*ui),PAPER)
	var weak: bool = enemy.exposed()
	var t: float = enemy.meter()
	var col := MINT if weak else boss_color
	var bar_color := col.darkened(.35) if weak and not enemy.ranged_bonus_available() else col
	var start := y+39*ui
	var pitch: float = w*.55/enemy.BREAK_HITS
	for j in enemy.BREAK_HITS:
		var fill := clampf(t*enemy.BREAK_HITS-j,0.0,1.0)
		var r := Rect2(x+j*pitch,start,pitch-1,6*ui)
		status.draw_rect(r,Color("364655"))
		r.size.x *= fill
		if fill>0: status.draw_rect(r,bar_color)
	_caption(x+w*.54,start+8*ui,w*.46,enemy.meter_text(),HORIZONTAL_ALIGNMENT_RIGHT,maxi(11,roundi(13*ui)),col)
