extends RefCounted
## Draw the static table and brass raceway only when the viewport changes.
## The rotor, ball and card can then animate independently.
const BLACK := Color("#090e17")
const BRASS := Color("#ebad51")
const HIGH := Color("#fff1ab")
const RED := Color("#b92f3e")

static func diamond(c: CanvasItem, p: Vector2, r: float, ink: Color) -> void:
	# The reward burst shrinks to zero. Skip subpixel tips before the
	# vertices become indistinguishable to the canvas triangulator.
	if r <= 0.2: return
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.28), p + Vector2(r, 0),
		p + Vector2(0, r * 1.28), p - Vector2(r, 0)]), ink)

static func spark(c: CanvasItem, p: Vector2, r: float, ink: Color) -> void:
	if r <= 0.2: return
	var w := Vector2(r, r * 0.16)
	c.draw_rect(Rect2(p - w, w * 2), ink)
	w = Vector2(w.y, w.x * 1.24)
	c.draw_rect(Rect2(p - w, w * 2), ink)
	diamond(c, p, r * 0.45, ink)

static func label(c: CanvasItem, title: String, p: Vector2, width: float, size: int, tint: Color, outline := 2) -> void:
	var face := UiFonts.ui_bold()
	var px := size
	while px > 5 and face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width: px -= 1
	var base := (p + Vector2(-width / 2, (face.get_ascent(px) - face.get_descent(px)) * 0.5)).round()
	# Portrait mode shrinks the root canvas and enlarges these local nodes.
	# Keep the glyph atlas sharp during the flight and on the final card.
	const FLAGS := TextServer.JUSTIFICATION_WORD_BOUND | TextServer.JUSTIFICATION_KASHIDA
	if outline > 0:
		c.draw_string_outline(face, base, title, HORIZONTAL_ALIGNMENT_CENTER, width, px, outline, BLACK,
			FLAGS, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, 2.0)
	c.draw_string(face, base, title, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint,
		FLAGS, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, 2.0)

static func _chip(c: CanvasItem, p: Vector2, hue: Color, count: int, angle: float) -> void:
	c.draw_circle(p + Vector2(2, 5), 19, Color(BLACK, 0.48))
	for layer in count:
		c.draw_circle(p + Vector2(0, 2), 17, BLACK)
		c.draw_circle(p, 16, hue.darkened(0.3))
		p.y -= 3
	c.draw_circle(p, 17, BLACK)
	c.draw_circle(p, 16, hue)
	for i in 8:
		var a := PI * i / 4 + angle
		c.draw_arc(p, 13.5, a - 0.15, a + 0.15, 5, Color("fff3c0"), 4.0)
	c.draw_circle(p, 10.5, HIGH, false, 1.0)
	diamond(c, p, 5, HIGH)

static func felt(c: Control, center: Vector2, scale: float) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("031a20"))
	c.draw_set_transform(center, 0.0, Vector2.ONE * scale)
	var span := c.size / scale
	for i in 12:
		c.draw_circle(Vector2.ZERO, 380 - i * 19, Color(0.05, 0.43, 0.32, 0.067))
	var cols := mini(30, ceili(span.x / 52))
	var rows := mini(42, ceili(span.y / 44) + 2)
	for y in range(-rows, rows + 1):
		for x in range(-cols, cols + 1):
			var p := Vector2(x * 26 + (y % 2) * 13, y * 22)
			if p.length_squared() < 150 * 150: continue
			diamond(c, p, 2.3, Color("7fc69a18") if (x + y) % 2 else Color("7fc69a0e"))
	for side in [-1, 1]:
		var sx := float(side)
		for r in [175, 181, 197]:
			var ink := Color("e9bd6c55") if r == 181 else Color("9fcbab26")
			c.draw_arc(Vector2.ZERO, r, 0.0 if side > 0 else PI, (0.0 if side > 0 else PI) + 1.11, 44, ink, 1.0)
			c.draw_arc(Vector2.ZERO, r, 0.0 if side > 0 else PI, (0.0 if side > 0 else PI) - 1.11, 44, ink, 1.0)
		for i in 5:
			var h := Vector2(sx * 188, 0).rotated(i * 0.43)
			diamond(c, h, 3.5, Color("e6bc6b68"))
			diamond(c, h * Vector2(1, -1), 3.5, Color("e6bc6b68"))
		var space := minf(294, span.x * 0.4)
		if span.x > 485:
			var at := Vector2(space * sx, 87 * sx)
			_chip(c, at, RED, 5, 0.17)
			_chip(c, at + Vector2(-23, 19) * sx, Color("21384d"), 2, 0.35)
			_chip(c, at + Vector2(10, 27) * sx, Color("bd7837"), 1, -0.2)
			_chip(c, Vector2(-at.x * 1.1, at.y * 1.45), Color("1b8280"), 2, 0.46)
		elif span.y > 490:
			var at := Vector2(70, minf(300, span.y * 0.38)) * sx
			_chip(c, at, RED, 4, 0.17)
			_chip(c, at + Vector2(-23, 19) * sx, Color("21384d"), 1, 0.35)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func rail(c: CanvasItem) -> void:
	var zero := Vector2.ZERO
	for i in 5:
		c.draw_circle(Vector2(0, 9), 164 + i * 3, Color(BLACK, 0.17))
	c.draw_circle(Vector2(0, 5), 161, Color("140e16"))
	c.draw_circle(Vector2(0, 3), 160, Color("7d361f"))
	c.draw_circle(zero, 161, BLACK)
	c.draw_circle(zero, 158, Color("89451c"))
	c.draw_circle(zero, 155, Color("501f21"))
	c.draw_circle(zero, 151, Color("9e4723"))
	c.draw_circle(zero, 148, Color("57211b"))
	c.draw_circle(zero, 144, Color("281520"))
	c.draw_circle(zero, 141, Color("985126"))
	c.draw_circle(zero, 136, Color("201821"))
	c.draw_circle(zero, 133, Color("462629"))
	c.draw_circle(zero, 127, Color("291927"))
	c.draw_circle(zero, 122, BLACK)
	for r in [157, 144, 140, 122]:
		c.draw_arc(zero, r, 0, TAU, 144, BRASS, 1.8)
		for a in [-2.65, 0.54]:
			c.draw_arc(zero, r, a - 0.48, a + 0.41, 32, HIGH, 2.4)
	for i in 60:
		var v := Vector2.from_angle(TAU * i / 60)
		c.draw_line(v * 145, v * 155, Color("32141eb0"), 1)
		if i % 5 == 0:
			c.draw_colored_polygon(PackedVector2Array([v * 136, v * 126 + v.orthogonal() * 3.4, v * 123, v * 126 - v.orthogonal() * 3.4]), BRASS)
		c.draw_circle(v.rotated(PI / 60) * 150, 3.8, BLACK)
		c.draw_circle(v.rotated(PI / 60) * 150, 2.6, Color("b46c35"))

static func hub(c: CanvasItem, rotation: float) -> void:
	var p := Vector2.ZERO
	c.draw_circle(p, 44, BLACK)
	c.draw_circle(p, 42, BRASS)
	c.draw_circle(p, 39, Color("4c1d1a"))
	c.draw_arc(p, 35, 0, TAU, 72, Color("ae5028"), 4.0)
	c.draw_arc(p, 31, 0, TAU, 72, BRASS, 1.2)
	for i in 4:
		var v := Vector2.from_angle(rotation + TAU * i / 4)
		c.draw_line(p, v * 30, BLACK, 10)
		c.draw_line(p, v * 30, BRASS, 6)
		c.draw_line(p - Vector2.ONE, v * 29 - Vector2.ONE, HIGH, 1.5)
		c.draw_circle(v * 31, 6.6, BLACK)
		c.draw_circle(v * 31, 5.2, BRASS)
		c.draw_circle(v * 31 - Vector2.ONE, 2.6, HIGH)
	c.draw_circle(p, 21, BLACK)
	c.draw_circle(p, 19, BRASS)
	c.draw_circle(p, 16, Color("85341b"))
	c.draw_circle(p, 13, Color("ee8d31"))
	c.draw_circle(p - Vector2(2, 3), 10, HIGH)
	c.draw_circle(p - Vector2(5, 6), 4, Color.WHITE)
