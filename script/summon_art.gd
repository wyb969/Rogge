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


# The contact clock also drives hit resolution. Index 0 is the initial pickup.
const PLANT := 0.12
const CREST := 0.56
const FINAL_CREST := 0.65

static func impact_age(hit: int) -> float:
	return STATS.IMPACT_TIMES[hit]


static func contact(hit: int) -> Vector2:
	var left := hit == 1 or hit == STATS.SLAM_COUNT
	var p: Vector2 = FRAMES.GRIP[FRAMES.WIND + (FRAMES.ARC if left else 0)]
	return Vector2(p.x, 0.0)


static func pull(age: float) -> float:
	return smoothstep(0.0, STATS.GRAB_WIND, age)


static func _turn(u: float, last: bool) -> float:
	if u <= PLANT: return 0.0
	var top := FINAL_CREST if last else CREST
	# Match angular velocity on both sides of the apex, accelerate down.
	var speed := 0.51 if last else 0.80
	if u < top:
		var t := (u - PLANT) / (top - PLANT)
		return t * t * (1.5 - t + (t - 1.0) * speed * (top - PLANT))
	var d := (u - top) / (1.0 - top)
	return 0.5 + d * (speed * (1.0 - top) * (1.0 - d) + 0.5 * d)


static func _hits(age: float) -> int:
	var i := 0
	while i < STATS.SLAM_COUNT and age >= STATS.IMPACT_TIMES[i+1]:
		i += 1
	return i


static func looking(age: float) -> bool:
	return age >= STATS.LOOK_START and age <= STATS.LOOK_END


# The second right impact is a short, high rebound. The next lift stops
# at the visor. The hand stays still there while the captive settles.
static func _lift(age: float, hit: int) -> float:
	if hit == 2:
		var top := impact_age(2) + 0.176
		if age < top: return smoothstep(impact_age(2) + 0.043, top, age)
		var fall := (age - top) / (impact_age(3) - top)
		return 1.0 - fall * fall
	if age <= STATS.LOOK_END:
		return smoothstep(impact_age(3) + 0.049, STATS.LOOK_START, age)
	var drop := (age - STATS.LOOK_END) / (impact_age(4) - STATS.LOOK_END)
	return 1.0 - drop * drop * drop


static func _arc(age: float, hit: int) -> float:
	if hit == STATS.SLAM_COUNT: return 1.0
	var u := (age - impact_age(hit)) / (impact_age(hit + 1) - impact_age(hit))
	var turn := _turn(u, hit == STATS.SLAM_COUNT - 1)
	return 1.0 - turn if hit == 1 else turn


static func _sample(age: float, hit: int) -> float:
	if age < STATS.GRAB_WIND: return pull(age) * FRAMES.WIND
	if hit == 2: return FRAMES.WIND + _lift(age, hit) * 4.5
	# Three poses already exist for the vertical part, followed by the
	# dedicated inspection pose. These are not adjacent in the atlas.
	if hit == 3: return FRAMES.WIND + _lift(age, hit) * 3.0
	return FRAMES.WIND + FRAMES.ARC * _arc(age, hit)


static func _grip_frame(age: float) -> int:
	var hit := _hits(age)
	var frame := roundi(_sample(age, hit))
	return FRAMES.LOOK if hit == 3 and frame == FRAMES.WIND + 3 else frame


static func grip_offset(age: float) -> Vector2:
	var hit := _hits(age)
	var sample := _sample(age, hit)
	var i := floori(sample)
	var a: Vector2 = FRAMES.GRIP[i]
	if hit == 3 and i >= FRAMES.WIND + 2:
		return FRAMES.GRIP[FRAMES.WIND + 2].lerp(FRAMES.GRIP[FRAMES.LOOK], sample - FRAMES.WIND - 2)
	return a.lerp(FRAMES.GRIP[i+1], sample-i)


# Only the three overhead crossings pull a long trail. Keep both short
# right-hand strokes, the stare, the planted poses and the release intact.
static func crossing(age: float) -> int:
	var hit := _hits(age)
	if hit != 0 and hit != 1 and hit != STATS.SLAM_COUNT - 1: return -1
	return hit if age >= impact_age(hit) else -1


# A material point further from the grip follows an older wrist tangent.
# Re-sample the baked path, never the previous display frame. Slow frames,
# pause and a hit crossing two physics steps give the same shape at time t.
static func follow(age: float, hit: int, distance: float) -> Vector2:
	var start := impact_age(hit)
	var elapsed := age - start
	var duration := impact_age(hit + 1) - start
	var u := elapsed / duration
	var side := 1.0 if hit == 1 else -1.0
	var catch_up := smoothstep(0.635, 0.925, u)
	var delay := distance * minf(0.155, duration * 0.42) * (1.0 - 0.93 * catch_up)
	var sample := maxf(start, age - delay)
	var trail := grip_offset(maxf(start, sample - 0.027)) - grip_offset(sample)
	var angle := atan2(maxf(0.0, -side * trail.x), trail.y)
	var pull_in := smoothstep(0.052, 0.122, elapsed - 0.51 * delay)
	angle = lerpf(-1.31, minf(angle, 2.45 + 0.32 * distance), pull_in)
	# Let the stretched body contract on the downswing. The chest turns
	# first, then the legs whip round and spread just before contact.
	var snap := smoothstep(0.77 + 0.095 * distance, 1.0, u)
	angle = lerpf(angle, 1.43, snap)
	var tension := clampf(trail.length() / 26.0, 0.0, 1.0)
	var length := 1.0 + tension * (1.13 if hit == STATS.SLAM_COUNT - 1 else 0.98)
	length = lerpf(length, 0.94, smoothstep(0.65, 0.865, u))
	length = lerpf(length, 1.54, snap * snap)
	return Vector2(side * angle, length)


static func compression(age: float) -> float:
	var hit := _hits(age)
	if hit == 0: return 0.0
	var last := hit == STATS.SLAM_COUNT
	var t := age - impact_age(hit)
	var recovery := smoothstep(0.047 if last else 0.031, 0.115 if last else 0.076, t)
	return (1.0 - recovery) * (1.0 if last else 0.78)


# Tilt, strain and force axis. The captive trails a faster hand and
# swings past the vertical once when the arm stops to inspect it.
static func load_pose(age: float) -> Vector3:
	if age >= STATS.GRAB_TIME: return Vector3.ZERO
	var hit := _hits(age)
	var t := age - impact_age(hit)
	var tilt: float
	if hit == 2 or hit == 3:
		tilt = 1.30 - _lift(age, hit) * (1.64 if hit == 2 else 1.31)
	else:
		var angle := PI * _arc(age, hit)
		tilt = 1.30 * cos(angle) + (-0.54 if hit == 1 else 0.54) * sin(angle)
		if hit == 0: tilt *= pull(age)
		if hit == STATS.SLAM_COUNT: tilt *= 1.0 - smoothstep(0.05, 0.16, t)
	var crush := compression(age)
	if crush > 0.0:
		return Vector3(tilt + signf(tilt) * 0.17 * crush, -0.77 * crush, PI * 0.5)
	if hit == STATS.SLAM_COUNT:
		var rebound := clampf((t - 0.115) / 0.085, 0.0, 1.0)
		return Vector3(tilt, 0.40 * sin(TAU * rebound) * (1.0 - rebound), PI * 0.5)
	if looking(age):
		var pause := age - STATS.LOOK_START
		var settle := exp(-10.5 * pause)
		return Vector3(tilt - 0.41 * sin(23.0 * pause) * settle,
				0.32 * cos(35.0 * pause) * settle, PI * 0.5)
	var travel := grip_offset(age) - grip_offset(age - 0.022)
	var stretch := minf(1.0, travel.length() / 21.0)
	return Vector3(tilt, stretch * (1.13 if hit == STATS.SLAM_COUNT - 1 else 0.98), travel.angle())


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
	var recoil := compression(grip_age) if i == 3 and grip_age >= 0.0 else 0.0
	# Brace through the knees around the feet without moving the ground shadow.
	var dimensions := Vector2(1.0, 1.0 - 0.085 * recoil)
	c.draw_texture_rect_region(FRAMES.TEXTURE, Rect2(pos + offset * dimensions,
			region.size * FRAMES.SCALE * dimensions), region, tint)
