extends RefCounted
## One baked texture, no per-unit child nodes, runtime geometry, or frame allocations.
const FRAMES := preload("res://assest/summon/frames.gd")
const STATS := preload("res://script/summon_stats.gd")
const HOSTILE := Color(1.36, 0.43, 0.42, 0.95)
const STANCE := [0, 1, 0, 2]
const SHADOW_SIZE := [Vector2(60, 21), Vector2(40, 14), Vector2(33, 12), Vector2(66, 24)]
const LIFT := 72.0


static func _direction(aim: Vector2, count: int) -> int:
	# The baked forward direction is down-screen, and right is a positive yaw.
	if aim.is_zero_approx():
		return 0
	return posmod(roundi(atan2(aim.x, aim.y) * count / TAU), count)


static func _grip_frame(age: float) -> int:
	if age < STATS.GRAB_WIND:
		var u := clampf(age / STATS.GRAB_WIND, 0.0, 1.0)
		return roundi((1.0 - pow(1.0 - u, 3.0)) * FRAMES.WIND)
	var phase := minf(4.0, (age - STATS.GRAB_WIND) / STATS.GRAB_INTERVAL)
	var hit := floori(phase)
	var angle := pow(minf(1.0, (phase - hit) / 0.89), 1.32)
	var pos := roundi(FRAMES.ARC * angle)
	return FRAMES.WIND + (FRAMES.ARC - pos if hit % 2 else pos)


static func grip_offset(age: float) -> Vector2:
	# Mirror the same arc for the return stroke. Only the arm changes sides.
	return FRAMES.GRIP[_grip_frame(age)]


static func _hover(i: int, time: float) -> float:
	return 2.5 * sin(time * 4.0 + i)


static func lance_muzzle(n: int, aim: Vector2, time: float) -> Vector2:
	var row := clampi(n, 1, STATS.MAX_RANK) - 1
	var idx := row * 16 + _direction(aim, 16)
	var socket: Vector2 = FRAMES.MUZZLE[idx]
	return socket + Vector2(0, _hover(1, time))


static func draw_unit(c: Node2D, i: int, n: int, feet: Vector2, aim: Vector2,
		time: float, walking: bool, flight: float, grip_age: float, hostile: bool) -> void:
	if n <= 0 or i < 0 or i > 3:
		return
	var row := mini(n, STATS.MAX_RANK) - 1
	var dirs: int = FRAMES.DIRS[i]
	var idx: int = FRAMES.START[i] + row * FRAMES.STRIDE[i]
	var pos := feet
	var tint := HOSTILE if hostile else Color.WHITE
	var size: Vector2 = SHADOW_SIZE[i]
	var flying := i == 3 and flight > 0.0 and grip_age < 0.0
	if flying:
		size *= 1.0 - 0.36 * flight
	c.draw_texture_rect_region(FRAMES.TEXTURE, Rect2(feet - size * 0.5, size), FRAMES.SHADOW)
	if i == 3 and grip_age >= 0.0:
		idx += 4 * dirs + _grip_frame(grip_age)
	else:
		var facing := _direction(aim, dirs)
		idx += facing
		if flying:
			idx += 3 * dirs
			pos.y -= LIFT * flight
			var jet := (row * dirs + facing) * 2
			for k in 2:
				var exhaust: Vector2 = FRAMES.JETS[jet + k]
				var length := 14.0 + 19.0 * flight + sin(time * 54.0 + k) * 4.0
				c.draw_texture_rect_region(FRAMES.TEXTURE,
					Rect2(pos + exhaust - Vector2(5, 2), Vector2(10, length)), FRAMES.FLAME, tint)
		elif i == 1 or i == 2:
			pos.y += _hover(i, time)
		elif walking:
			var step: int = STANCE[int(time * (9.0 if i == 0 else 12.0)) % 4]
			idx += step * dirs
	var region: Rect2 = FRAMES.REGION[idx]
	var offset: Vector2 = FRAMES.OFFSET[idx]
	c.draw_texture_rect_region(FRAMES.TEXTURE, Rect2(pos + offset, region.size * FRAMES.SCALE),
			region, tint)
