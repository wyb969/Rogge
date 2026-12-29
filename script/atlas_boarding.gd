extends RefCounted
## Visual only. The squad owns the clock and the live hero's visibility layer.
## Rebuild with node tools/overdrive_bake/board.cjs.
const SHEET := preload("res://assest/overdrive/board.png")
const FRAMES := preload("res://assest/summon/frames.gd")
const ZAP := preload("res://script/electric_zap_visual.gd")
const CELL := Vector2(160,128)
const ANCHOR := Vector2(80,96)
const SEAT := Vector2(-7.5,-43.2)
const PULSE := Color("8bfcff")
const GOLD := Color("ffda67")

static func _cel(c: Node2D, at: Vector2, index: int) -> void:
	@warning_ignore("integer_division")
	var source := Rect2(Vector2(index % 12, index / 12) * CELL, CELL)
	c.draw_texture_rect_region(SHEET, Rect2(at - ANCHOR * FRAMES.SCALE, CELL * FRAMES.SCALE), source)


static func _pose(frames: SpriteFrames, t: float) -> Texture2D:
	# The original four heroes have separate sheets but share animation names.
	if t < 0.43: return frames.get_frame_texture(&"idle_right",0)
	if t < 0.54: return frames.get_frame_texture(&"dash_right",0)
	if t < 0.86: return frames.get_frame_texture(&"hurt_right",0)
	if t < 0.95: return frames.get_frame_texture(&"defeat_right",1)
	if t < 1.07: return frames.get_frame_texture(&"idle_right",0)
	if t < 1.31: return frames.get_frame_texture(&"dash_right",0)
	if t < 1.58: return frames.get_frame_texture(&"dash_right",1)
	if t < 1.86: return frames.get_frame_texture(&"idle_right",0)
	if t < 2.02: return frames.get_frame_texture(&"dash_right",0)
	if t < 2.12: return frames.get_frame_texture(&"dash_right",3)
	if t < 2.30: return frames.get_frame_texture(&"hurt_right",0)
	if t < 2.40: return frames.get_frame_texture(&"hurt_right",1)
	return frames.get_frame_texture(&"defeat_right",1)


static func _jump(from: Vector2, to: Vector2, u: float) -> Vector2:
	return from.lerp(to, u) - Vector2(0, 144.0 * u * (1.0 - u))


static func _pilot(c: Node2D, at: Vector2, pilot: AnimatedSprite2D, t: float) -> void:
	if t >= 2.57 or not is_instance_valid(pilot): return
	# During admission the grid hides the base sprite. The layer mask
	# suppresses its normal overlay, so attach the shock to the moving pilot.
	var shocked: bool = c.game.player.electric_stun_left > 0.0
	if not pilot.visible and not shocked: return
	var frames := pilot.sprite_frames
	if frames == null or not frames.has_animation(&"idle_right"): return
	var retreat := clampf((t - 0.52) / 0.36, 0.0, 1.0)
	var jump := clampf((t - 2.02) / 0.47, 0.0, 1.0)
	var x := -61.0 * (1.0 - pow(1.0 - retreat,1.5))
	x += 7.0 * smoothstep(1.78,2.02,t) - 3.0 * smoothstep(1.1,1.33,t)
	var ground := at + Vector2(x, 8.0 + 8.0 * (1.0 - retreat))
	var shoe := ground - Vector2(0, 15.5 * sin(PI * retreat))
	var seat := at + SEAT
	if jump < 1.0:
		var shadow := Vector2(23,7) * (1.0 - jump)
		var foot := ground.lerp(at,jump)
		c.draw_texture_rect_region(FRAMES.TEXTURE, Rect2(foot - shadow * 0.5, shadow), FRAMES.SHADOW)
	var start := shoe - Vector2(0,13)
	var center := _jump(start,seat,jump)
	if jump > 0.0 and jump < 1.0:
		# Fixed wake segments on the actual arc, independent of display rate.
		for k in 3:
			var p := center + Vector2((k-1)*2,3)
			for i in 4:
				var u := maxf(0,jump - 0.057 * (i + 1))
				var q := _jump(start,seat,u) + Vector2((k-1)*(i+3),4)
				var tint: Color = PULSE if k == 1 else GOLD
				tint.a = (1.0 - jump*jump) * (0.78 - 0.15*i)
				c.draw_line(p,q,tint,1.4)
				p = q
	var brace := maxf(1.0 - smoothstep(0.0,0.10,absf(t-1.18)), 1.0 - smoothstep(0.0,0.08,absf(t-1.98)))
	var scale := 1.667 * (1.0 - 0.55 * smoothstep(0.64,0.98,jump))
	var tilt := 0.23 * sin(PI*retreat) + 0.3 * sin(PI*1.65*jump) - 0.15 * brace
	var squeeze := 0.12 * brace - 0.13 * sin(PI * minf(1.0,jump*4.0))
	if shocked:
		var index := ZAP.HEROES.find(frames)
		var row := 10 + index if index > 0 else 0
		var tick := floori(t * ZAP.FRAMES) % ZAP.FRAMES
		var span := 34.0 * scale
		var source := Rect2(Vector2(tick,row)*ZAP.CELL,Vector2.ONE*ZAP.CELL)
		c.draw_texture_rect_region(ZAP.SHEET,Rect2(center-Vector2(0.5,0.5)*span,Vector2.ONE*span),source,Color(1,1,1,1.0-smoothstep(2.49,2.57,t)))
		return
	var tex := _pose(frames,t)
	var size := tex.get_size() * scale * Vector2(1.0+squeeze,1.0-squeeze)
	c.draw_set_transform(center,tilt)
	c.draw_texture_rect(tex,Rect2(-size * Vector2(0.5,0.58),size),false,Color(1,1,1,1.0-smoothstep(2.49,2.57,t)))
	c.draw_set_transform(Vector2.ZERO)


func draw(c: Node2D, at: Vector2, pilot: AnimatedSprite2D, t: float, rank: int) -> void:
	# The launch circle initially surrounds the hero's feet. Move its centre
	# to the machine's origin as the hero leaps clear of the landing pad.
	var pad := at + Vector2(0,11.0 * (1.0 - smoothstep(0.52,0.94,t)))
	_cel(c,pad,clampi(floori(t*30.0),0,99))
	if t >= 0.58 and t < 1.10:
		var u := (t-0.58)/0.52
		var screen := c.get_global_transform_with_canvas()
		var altitude := maxf(145.0,((screen * at).y + 48.0) / maxf(0.01,screen.y.length()))
		var feet := at + Vector2(7.5*(1.0-u),-altitude*(1.0-u*(0.42+0.58*u)))
		_cel(c,feet,100+clampi(floori(t*30.0)-18,0,14))
	_pilot(c,at,pilot,t)
	# Blend into the real rank's front-facing plating when power comes on.
	if t > 3.2 and rank > 0:
		var i: int = FRAMES.START[3] + (clampi(rank,1,12)-1)*FRAMES.STRIDE[3]
		var src: Rect2 = FRAMES.REGION[i]
		var dest := Rect2(at + FRAMES.OFFSET[i],src.size * FRAMES.SCALE)
		c.draw_texture_rect_region(FRAMES.TEXTURE,dest,src,Color(1,1,1,smoothstep(3.2,3.3,t)))
