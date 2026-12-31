extends RefCounted
## Six-column pixel sheets. All motion follows the owning skill's physics clock.

const DISK := preload("res://rogge_art/combat-fx/horizon.png")
const STORM := preload("res://rogge_art/combat-fx/storm.png")
const PULSE := preload("res://rogge_art/combat-fx/pulse.png")
const MIASMA := preload("res://rogge_art/combat-fx/miasma.png")
const REMNANT := preload("res://rogge_art/combat-fx/remnant.png")
const SKY := preload("res://assest/effect/sky_bolts.png")
const CYAN := GamePalette.PLAYER_CYAN
const WHITE := GamePalette.HIT_FLASH_WHITE
const GOLD := GamePalette.COIN_GOLD

static func blit(canvas: Node2D, sheet: Texture2D, frame: int, center: Vector2, radius: float, alpha: float = 1.0) -> void:
	var side := sheet.get_width() / 6.0
	var uv := Vector2(frame % 6, floorf(frame / 6.0)) * side
	canvas.draw_texture_rect_region(sheet, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2),
		Rect2(uv, Vector2.ONE * side), Color(Color.WHITE, alpha))

static func glint(canvas: Node2D, at: Vector2, size: float, color: Color) -> void:
	if size < 0.7: return
	canvas.draw_rect(Rect2(at - Vector2(size,1), Vector2(size * 2,2)), color)
	canvas.draw_rect(Rect2(at - Vector2(1,size), Vector2(2,size * 2)), color)

static func gravity(canvas: Node2D, at: Vector2, radius: float, age: float, left: float, paired: bool) -> void:
	var open := smoothstep(0.0, 0.28, age)
	var collapse := 1.0 - smoothstep(0.0, 0.37, left)
	var charge := 1.0 - smoothstep(0.0, 0.88, left)
	var scale := (0.18 + 0.82 * open) * (1.0 + 0.11 * charge - 1.04 * collapse)
	var spin := age + 0.10 * charge + 0.38 * collapse
	blit(canvas, DISK, int(spin * 30.0) % 42, at, radius * scale, open)
	# Outer motes spiral in faster during the final contraction. At most one
	# texture and 22 motes, independent of the number of pulled enemies.
	for i in 22:
		var f := fposmod(age * (0.64 + 0.08 * (i % 4)) + i * 0.618, 1.0)
		var angle := i * 2.4 + f * 1.5 + f * f + collapse * 1.62
		var r := (1.02 - 0.7 * f) * radius * scale
		var p := at + Vector2.from_angle(angle) * r
		var alpha := open * sin(f * PI) * (1.0 - collapse)
		var tint := Color(GOLD if i % 3 == 0 else CYAN, alpha)
		if i % 4 == 0:
			glint(canvas, p, (3.5 + charge * 2) * alpha, Color(WHITE, alpha))
		else:
			canvas.draw_rect(Rect2(p - Vector2.ONE, Vector2.ONE * (2 + i % 2)), tint)
		if paired and charge > 0 and i % 2 == 0:
			canvas.draw_arc(at, r, angle - 0.46 * charge, angle, 7, Color(CYAN, alpha * charge), 2)
	if left < 0.14:
		remnant(canvas, at, radius, -left/0.14)

static func remnant(canvas: Node2D, at: Vector2, radius: float, t: float) -> void:
	var f := maxf(0, t)*0.72 + 0.28 + minf(t, 0)*0.28
	blit(canvas, REMNANT, clampi(int(f*18),0,17), at, radius * 0.55, smoothstep(0.0,0.22,f))

static func storm(canvas: Node2D, center: Vector2, radius: float, t: float) -> void:
	blit(canvas, STORM, mini(23, int(t * 24)), center, radius * 1.19)
	if t < 0.43:
		var beat := int(t * 16.0)
		var scale := 0.9 + radius / 320.0
		var bounds := Rect2(center - Vector2(64.5,208.5) * scale, Vector2(128,240) * scale)
		canvas.draw_texture_rect_region(SKY, bounds, Rect2(128 * (beat % 4),720 + 240 * (beat / 4),128,240),
			Color(Color.WHITE, 1.0 - smoothstep(0.2,0.43,t)))
	for i in 20:
		var dir := Vector2.from_angle(i * 2.4 + 0.35 * t)
		var r := (1.0 - pow(1.0 - t, 3)) * (0.53 + (i % 7) * 0.091)
		var p := center + radius * (dir * r + Vector2.DOWN * (t*t - t) * 0.65)
		var fade := (1.0 - t) * (0.78 + 0.22 * sin(i + 18*t))
		glint(canvas, p, (4 + i % 6) * fade, Color(GOLD if i % 3 == 0 else WHITE, fade))
