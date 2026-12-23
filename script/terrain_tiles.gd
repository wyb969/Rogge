extends RefCounted


const SHEET := preload("res://rogge_art/environment-ui/mechanical.png")
const CELL := 112
const GRID_SPAN := 88.0

static func stamp(canvas: CanvasItem, frame: int, at: Vector2, scale_by := Vector2.ONE) -> void:
	var half := 56
	if frame < 4 or (frame >= 17 and frame < 26): half = 28
	elif frame < 17: half = 50
	elif frame < 32: half = 34
	var size := Vector2.ONE * (2 * half)
	var origin := Vector2((frame & 7) * CELL, (frame >> 3) * CELL) + Vector2.ONE * (56 - half)
	var extent := size * scale_by
	canvas.draw_texture_rect_region(SHEET, Rect2(at - extent * 0.5, extent), Rect2(origin, size))

static func step(left: float, period: float, frames: int) -> int:
	return clampi(floori((1.0 - left / period) * frames + 1e-06), 0, frames - 1)
