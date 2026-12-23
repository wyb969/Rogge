extends Control

# Keep the horizon and the traveller visible on phones, independent of menu layout.
const COVER := preload("res://rogge_art/environment-ui/summit.png")
var elapsed := 0.0
var _next_draw := 0.0
var home: Control

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	home = get_node("../MenuCenter")
	home.visibility_changed.connect(queue_redraw)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	if not home.visible: return
	elapsed += delta
	if elapsed >= _next_draw:
		_next_draw = elapsed + 1.0 / 30
		queue_redraw()

func _draw() -> void:
	var portrait := size.y > size.x * 1.1
	var sky := Vector2(size.x, size.y * 0.59 if portrait else size.y)
	var extent := COVER.get_size()
	var scale_factor := maxf(sky.x / extent.x, sky.y / extent.y)
	var offset := (sky - extent * scale_factor) * Vector2(0.81 if portrait else 0.48, 0.55)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#051629"))
	draw_texture_rect(COVER, Rect2(offset, extent * scale_factor), false)
	if not home.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#05162bbb"))
		return
	if portrait:
		var shade := Color("#051629")
		var top := size.y * 0.32
		var end := size.y * 0.59
		draw_polygon(PackedVector2Array([Vector2(0, top),Vector2(size.x, top),Vector2(size.x, end),Vector2(0,end)]),
			PackedColorArray([Color(shade,0), Color(shade,0), shade, shade]))
		draw_rect(Rect2(0, end, size.x, size.y-end), shade)
	else:
		var shade := Color("#021329")
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x*0.56,0),Vector2(size.x*0.56,size.y),Vector2(0,size.y)]),
			PackedColorArray([Color(shade,0.55), Color(shade,0), Color(shade,0), Color(shade,0.55)]))
	# Independent, deterministic embers. No gameplay RNG and no particle nodes.
	var pixel := maxf(1, roundf(minf(size.x, size.y)/350))
	for i in 38:
		var phase := i*13.82
		var t := fposmod(phase + elapsed*(0.026+0.009*(i%5)),1.0)
		var x := (fposmod(phase * 0.071,1.0) + 0.02*sin(phase+elapsed*0.72)) * size.x
		var p := Vector2(x,sky.y*(1.0-t)).round()
		var c := Color("#ffdc75") if i%3 else Color("#45fff0")
		c.a = sin(t*PI) * (0.7+0.3*sin(phase+elapsed*2))
		draw_rect(Rect2(p,Vector2.ONE*pixel*1.5),c)
		draw_rect(Rect2(p-Vector2.ONE*pixel,Vector2.ONE*pixel*3.5),Color(c,c.a*0.16))
		if i%5 == 0:
			draw_rect(Rect2(p-Vector2(2,0)*pixel,Vector2(5,1)*pixel),c)
			draw_rect(Rect2(p-Vector2(0,3)*pixel,Vector2(1,7)*pixel),c)
