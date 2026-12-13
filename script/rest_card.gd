extends Button

# All artwork is drawn inside the button. Moving focus, selecting and dealing
# cards do not change the size of the hit area.
const GOLD := Color("ffdb78")
const INK := Color("07121f")
var accent := Color.WHITE
var art: Texture2D
var slot := 0
var title := Label.new()
var amount := Label.new()
var detail := Label.new()
var number := Label.new()
var _deal: Tween
var display_unit := 1.0

func _ready() -> void:
	toggle_mode = true
	keep_pressed_outside = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for label in [title,amount,detail,number]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	title.modulate = Color("fff7e2")
	detail.modulate = Color("bfd6e6")
	number.text = str(slot + 1)
	resized.connect(_layout)
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		event.connect(queue_redraw)

func present(texture: Texture2D, color: Color, heading: String, row: Dictionary, hint: String) -> void:
	art = texture
	accent = color
	number.modulate = color
	title.text = heading
	amount.text = CardNumbers.value_pair(row.before,row.after,row.unit)
	amount.modulate = color
	detail.text = hint
	var summary := "%s\n%s\n%s" % [heading,row.text,hint]
	set_meta("reward_label",summary)
	accessibility_name = summary
	_layout()
	queue_redraw()

func reveal() -> void:
	if _deal: _deal.kill()
	modulate.a = 0
	_deal = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_deal.tween_property(self,"modulate:a",1.0,0.16).set_delay(slot*0.045)

func _line(label: Label, bounds: Rect2, target: int, bold: bool) -> void:
	var font := UiFonts.ui_bold() if bold else UiFonts.ui()
	var px := target
	while px > 10 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > bounds.size.x:
		px -= 1
	UiFonts.apply_to_label(label,px,bold)
	label.size = bounds.size.round()
	label.position = bounds.position.round()

func _layout() -> void:
	if size.x < 1 or size.y < 1: return
	var u := minf(size.x/200.0,size.y/278.0)
	var w := size.x - roundf(16*u)
	_line(number,Rect2(9*u,8*u,24*u,24*u),roundi(maxf(16*u,10*display_unit)),true)
	_line(title,Rect2((size.x-w)*0.5,size.y*0.47,w,size.y*0.14),roundi(maxf(24*u,16*display_unit)),true)
	_line(amount,Rect2((size.x-w)*0.5,size.y*0.64,w,size.y*0.16),roundi(maxf(21*u,14*display_unit)),true)
	_line(detail,Rect2((size.x-w)*0.5,size.y*0.81,w,size.y*0.12),roundi(maxf(16*u,12*display_unit)),false)

func _pixel_rect(rect: Rect2, color: Color, cut: int) -> void:
	var r := Rect2(rect.position.round(),rect.size.round())
	draw_rect(Rect2(r.position+Vector2(cut,0),r.size-Vector2(cut*2,0)),color)
	draw_rect(Rect2(r.position+Vector2(0,cut),Vector2(cut,r.size.y-cut*2)),color)
	draw_rect(Rect2(r.position+Vector2(r.size.x-cut,cut),Vector2(cut,r.size.y-cut*2)),color)

func _spark(point: Vector2, p: float, color: Color) -> void:
	draw_rect(Rect2(point-Vector2(p*2,0),Vector2(p*5,p)),color)
	draw_rect(Rect2(point-Vector2(0,p*2),Vector2(p,p*5)),color)

func _draw() -> void:
	if art == null: return
	var unit := minf(size.x/200.0,size.y/278.0)
	var px := maxi(2,roundi(unit*3))
	var hot := is_hovered() or has_focus()
	var chosen := button_pressed
	var border := GOLD if chosen else (accent if hot else accent.darkened(0.36))
	var face := Rect2(Vector2.ZERO,size)
	var shadow := face
	shadow.position.y += px*2
	_pixel_rect(shadow,Color("030914cc"),px*3)
	_pixel_rect(face.grow(px),INK,px*3)
	_pixel_rect(face,border,px*2)
	_pixel_rect(face.grow(-px),Color("112339").lightened(0.035 if hot else 0.0),px)
	_pixel_rect(face.grow(-px*2),Color("0c192d").lerp(accent,0.085 if hot or chosen else 0.025),px)
	var center := (size*Vector2(0.5,0.273)).round()
	# Stepped halo and sparkles, with a dark silhouette behind the pixel art.
	for i in 5:
		var extent := roundf(unit*(64-i*8))
		_pixel_rect(Rect2(center-Vector2.ONE*extent,Vector2.ONE*extent*2),Color(accent,0.052),roundi(extent*0.36))
	for dot in [Vector2(-60,14),Vector2(55,-26),Vector2(-39,-44),Vector2(47,36)]:
		_spark(center+(dot*unit).round(),px if dot.y in [14.0,-26.0] else maxi(1,px-1),Color(accent,0.8))
	var side := roundf(96*unit)
	var sprite := Rect2((center-Vector2.ONE*side/2).round(),Vector2.ONE*side)
	var drop := sprite
	drop.position.y += px*2
	draw_texture_rect(art,drop,false,Color("020817ac"))
	draw_texture_rect(art,sprite,false)
	var y := roundf(size.y*0.625)
	var x := roundf(size.x*0.5)
	for sign_x in [-1,1]:
		var length := roundf(size.x*0.31)
		var start := x+px*3 if sign_x>0 else x-px*3-length
		draw_rect(Rect2(start,y,length,maxi(1,px/2)),Color(accent,0.54))
	_pixel_rect(Rect2(x-px*1.5,y-px,px*3,px*3),accent,px)
	if chosen:
		_pixel_rect(Rect2(size.x-13*px,3*px,10*px,10*px),GOLD,px)
		for pixel in [Vector2(0,2),Vector2(1,3),Vector2(2,4),Vector2(3,3),Vector2(4,2),Vector2(5,1),Vector2(6,0)]:
			draw_rect(Rect2(Vector2(size.x-12*px,5*px)+pixel*px,Vector2(2,2)*px),INK)
	for point in [Vector2(0,0),Vector2(size.x,0),Vector2(0,size.y),size]:
		var corner: Vector2 = point + (size*0.5-point).sign()*px*1.5
		draw_rect(Rect2((corner-Vector2.ONE*px).round(),Vector2.ONE*px*2),Color.WHITE if has_focus() else border)
