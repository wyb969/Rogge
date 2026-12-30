extends SceneTree
## Exercise the same painting path as the game, even with a dummy display.
const SHOT := preload("res://script/soul_exchange.gd")
const ROSTER := preload("res://script/hero_roster.gd")
var errors: Array[String] = []
var frames := 0

class Probe:
	var transform := Transform2D.IDENTITY
	var bodies: Array[Rect2] = []
	var used: Dictionary = {}
	var invalid := false
	var fade := 0.0
	func draw_set_transform(pos: Vector2, rot := 0.0, scale := Vector2.ONE) -> void:
		transform = Transform2D(rot,scale,0.0,pos)
	func draw_texture_rect(tex: Texture2D, rect: Rect2, _tile := false, _color := Color.WHITE) -> void:
		if tex is AtlasTexture:
			if not used.has(tex): used[tex] = Rect2(tex.get_image().get_used_rect())
			var pixels: Rect2 = used[tex]
			pixels.position += rect.position
			bodies.append(transform * pixels)
	func draw_rect(_rect: Rect2, c: Color, _filled := true, _width := -1.0) -> void:
		if transform == Transform2D.IDENTITY and c.is_equal_approx(SHOT.NIGHT): fade = c.a
	func draw_colored_polygon(points: PackedVector2Array, _color: Color) -> void:
		if points.size()==6 and Geometry2D.triangulate_polygon(points).is_empty(): invalid = true
	func draw_texture_rect_region(_tex, _rect, _src): pass
	func draw_circle(_at, _r, _c, _fill=true, _w=-1.0): pass
	func draw_line(_a, _b, _color, _w): pass
	func draw_polyline(_points, _color, _w): pass

func check(ok: bool, why: String) -> void:
	if not ok and errors.size()<10: errors.append(why)

func _initialize() -> void:
	var shot := SHOT.new()
	var p := Probe.new()
	check(absf(SHOT.AUDIO.get_length()-SHOT.END) < 0.005,"cue duration")
	check(SHOT.AUDIO.stereo,"stereo cue")
	for stage in range(1,7):
		for hero in ROSTER.FRAMES:
			shot.prepare(stage,hero)
			check(shot._cast[0].poses[0] == hero.get_frame_texture("idle_right",0),"selected hero")
			for size in [Vector2(390,844), Vector2(900,600), Vector2(1366,768), Vector2(844,390)]:
				for step in range(256):
					var time := step/60.0
					p.bodies.clear()
					p.fade = 0.0
					shot.paint(p,size,time)
					frames += 1
					if step == 0 or step == 255: check(p.fade == 1.0,"full fade")
					check(p.bodies.size()==(3 if stage==5 else 2),"missing body")
					for body in p.bodies:
						if not Rect2(Vector2.ZERO,size).encloses(body):
							check(false,"stage %d frame %d at %s clips %s" % [stage,step,size,body])
				for side in 2:
					var from := shot._path(side,0)
					var to := shot._path(side,SHOT.ARRIVE[side])
					check(from.is_equal_approx(shot._chest(side)),"start in own body")
					check(to.is_equal_approx(shot._chest(1-side)),"enter opposite body on beat")
				var upper := shot._path(0,SHOT.CROSS)
				var lower := shot._path(1,SHOT.CROSS)
				check(absf(upper.x-lower.x)<0.1 and lower.y-upper.y>92.0,"readable crossing")
	check(not p.invalid,"invalid tether polygon")
	shot.free()
	for e in errors: push_error(e)
	if errors.is_empty(): print("SOUL EXCHANGE OK: ",frames," frames, 4 heroes, 6 stages, 4 layouts")
	quit(0 if errors.is_empty() else 1)
