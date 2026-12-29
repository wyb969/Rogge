extends RefCounted
## Shared pixel details. Draw into an existing CanvasItem, never spawn UI per target.
const INK := GamePalette.INK
const LIGHT := GamePalette.HIT_FLASH_WHITE
const GOLD := GamePalette.MARKER_GOLD
const TRACK := Color("303344")
static var _diamond := PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])

# World bars include their ink border in the supplied rectangle. The optional pip
# sits outside it, leaving even very low HP readable on a tiny track.
static func draw_compact(c: CanvasItem, rect: Rect2, ratio: float, tint: Color, segments: int = 1, badge: Color = Color.TRANSPARENT) -> void:
	var inner := rect.grow(-1)
	if not inner.has_area(): return
	c.draw_rect(rect, INK)
	c.draw_rect(inner, TRACK)
	var w := _width(inner.size.x, ratio)
	if w > 0:
		c.draw_rect(Rect2(inner.position, Vector2(w,inner.size.y)), tint)
		_bevel(c, inner, w, 1.0, tint.a)
	for i in range(1,segments):
		var x := inner.position.x + roundf(inner.size.x*i/segments)
		c.draw_rect(Rect2(x,inner.position.y,1,inner.size.y), Color(INK,0.72))
	if badge.a > 0:
		var p := Vector2(rect.position.x-3, floorf(rect.get_center().y))
		c.draw_rect(Rect2(p-Vector2(2,1),Vector2(5,3)),INK)
		c.draw_rect(Rect2(p-Vector2(1,2),Vector2(3,5)),INK)
		c.draw_rect(Rect2(p-Vector2.RIGHT,Vector2(3,1)),badge)
		c.draw_rect(Rect2(p-Vector2.DOWN,Vector2(1,3)),badge)

static func _width(width: float, ratio: float) -> float:
	return clampf(roundf(width*ratio),1,width) if ratio > 0 and width >= 1 else 0.0

static func _bevel(c: CanvasItem, r: Rect2, w: float, px: float, opacity: float = 1.0) -> void:
	if w <= 0 or r.size.y < 2*px: return
	c.draw_rect(Rect2(r.position, Vector2(w,px)), Color(LIGHT,0.36*opacity))
	if r.size.y >= 3*px:
		c.draw_rect(Rect2(r.position.x,r.end.y-px,w,px),Color(INK,0.36*opacity))

# HealthBar owns the delayed-damage layer underneath this fill.
static func draw_health(c: CanvasItem, size: Vector2, ratio: float, player: bool) -> void:
	var box := Rect2(Vector2.ZERO,size)
	var w := _width(size.x,ratio)
	c.draw_rect(box.grow(0.5),INK,false,1.0)
	if w > 0:
		c.draw_rect(Rect2(0,0,w,size.y),GamePalette.PLAYER_CYAN if player else GamePalette.ENEMY_RED)
		_bevel(c,box,w,1)
	if not player: return
	# A white cross remains visible even when a full shield covers the HP fill.
	var p := Vector2(-7, floorf((size.y-7)*0.5))
	c.draw_rect(Rect2(p,Vector2(7,7)),INK)
	var mark := GamePalette.HURT_FLASH_RED if ratio <= 0.25 else LIGHT
	c.draw_rect(Rect2(p+Vector2(1,3),Vector2(5,1)),mark)
	c.draw_rect(Rect2(p+Vector2(3,1),Vector2(1,5)),mark)
	if ratio <= 0.25:
		c.draw_rect(Rect2(p+Vector2(1,6),Vector2(5,1)),GamePalette.ENEMY_RED)

static func draw_shield(fill: ColorRect) -> void:
	var r := Rect2(Vector2.ZERO,fill.size)
	_bevel(fill,r,r.size.x,1)
	if r.size.x >= 2:
		fill.draw_rect(Rect2(0,0,1,r.size.y),Color(INK,0.53))

# Both the native boss HUD and Shuo's canvas use this red rail. Role/phase
# colors live in the gems, so a ranged boss never looks like an ally.
static func draw_boss(c: CanvasItem, r: Rect2, ratio: float, accent: Color, px: float) -> void:
	if not r.has_area() or px <= 0: return
	var w := _width(r.size.x,ratio)
	c.draw_rect(r.grow(px),INK,false,2*px)
	_boss_gems(c,r,accent,px)
	if w > 0:
		c.draw_rect(Rect2(r.position,Vector2(w,r.size.y)),GamePalette.ENEMY_RED)
		_bevel(c,r,w,px)
		c.draw_rect(Rect2(r.position.x,r.end.y-3*px,w,2*px),Color(INK,0.18))
		if w >= 2*px and w < r.size.x:
			c.draw_rect(Rect2(r.position.x+w-2*px,r.position.y,2*px,r.size.y),Color(LIGHT,0.68))
	for i in range(1,4):
		var x := r.position.x+roundf(r.size.x*i/4.0)
		var h := 3.0 if i==2 else 2.0
		c.draw_rect(Rect2(x-px,r.position.y,2*px,r.size.y),Color(INK,0.48))
		c.draw_rect(Rect2(x-px,r.position.y-px,2*px,h*px),GOLD)
		c.draw_rect(Rect2(x-px,r.end.y-(h-1)*px,2*px,h*px),GOLD)

static func _boss_gems(c: CanvasItem, r: Rect2, accent: Color, px: float) -> void:
	var radius := r.size.y*0.5+2*px
	# Sit at the ends of the frame, outside the fill, so the final sliver
	# of boss HP is still visible. Narrow screens leave 16px per side.
	for side in 2:
		var x := r.position.x+side*r.size.x+(2*side-1)*(radius-2*px)
		var tip := Vector2(x,r.get_center().y)
		c.draw_set_transform(tip,0,Vector2.ONE*radius)
		c.draw_colored_polygon(_diamond,INK)
		c.draw_set_transform(tip,0,Vector2.ONE*(radius-2*px))
		c.draw_colored_polygon(_diamond,GOLD)
		c.draw_set_transform(tip,0,Vector2.ONE*(radius-3*px))
		c.draw_colored_polygon(_diamond,INK)
		c.draw_set_transform(tip,0,Vector2.ONE*(radius-4*px))
		c.draw_colored_polygon(_diamond,accent)
	c.draw_set_transform(Vector2.ZERO)

# Leave the native percentage clear. Only the edges carry the ten divisions.
static func draw_xp(bar: ProgressBar) -> void:
	var px := bar.size.y/30.0
	if px <= 0 or bar.size.x <= 4*px: return
	var box := Rect2(Vector2.ZERO,bar.size)
	var inner := box.grow(-2*px)
	var w := clampf(bar.size.x*bar.ratio-2*px,0,inner.size.x)
	_bevel(bar,inner,w,2*px)
	bar.draw_rect(box.grow(-px), INK, false, 2*px)
	bar.draw_rect(Rect2(inner.position,Vector2(inner.size.x,px)),Color(GamePalette.ICE,0.33))
	for i in range(1,10):
		var x := roundf(bar.size.x*i/10.0)
		var h := (5 if i==5 else 3)*px
		bar.draw_rect(Rect2(x-px,inner.position.y,2*px,h),Color(INK,0.78))
		bar.draw_rect(Rect2(x-px,inner.end.y-h,2*px,h),Color(INK,0.78))
	if w > 2*px and w < inner.size.x:
		var x := inner.position.x+w-2*px
		bar.draw_rect(Rect2(x,inner.position.y,2*px,5*px),GamePalette.ICE)
		bar.draw_rect(Rect2(x,inner.end.y-5*px,2*px,5*px),GamePalette.ICE)
