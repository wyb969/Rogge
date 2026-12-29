extends SceneTree
# Source-only check: godot --headless --rendering-method gl_compatibility --script res://tools/summon_bake/smoke.gd
# Measures CPU-side canvas submissions, not GPU frame time or device-level FPS.
const ART := preload("res://script/summon_art.gd")
const F := preload("res://assest/summon/frames.gd")
const S := preload("res://script/summon_stats.gd")


class World extends Node2D:
	func _draw() -> void:
		var calls := 0
		var start := Time.get_ticks_usec()
		for n in range(1, S.MAX_RANK + 1):
			for i in 4:
				var dirs: int = F.DIRS[i]
				for d in dirs:
					var aim := Vector2(sin(TAU * d / dirs), cos(TAU * d / dirs))
					assert(ART._direction(aim, dirs) == d)
					for step in 4:
						var t := step / (9.0 if i == 0 else 12.0)
						if i == 1:
							assert(ART.lance_muzzle(n, aim, t).is_finite())
						for h in 2:
							ART.draw_unit(self, i, n, Vector2.ZERO, aim, t, step > 0, 0.0, -1, h == 1)
							calls += 1
							if i == 3:
								ART.draw_unit(self, i, n, Vector2.ZERO, aim, t, false, 1.0, -1, h == 1)
								calls += 1
			for tick in ceili(S.GRAB_TIME * 60) + 1:
				var age := tick / 60.0
				for h in 2:
					ART.draw_unit(self, 3, n, Vector2.ZERO, Vector2.DOWN, age, false, 0.0, age, h == 1)
					calls += 1
		print("Summon art: ", calls, " draw_unit submissions in ", Time.get_ticks_usec() - start, " us")
		get_tree().quit()


func _initialize() -> void:
	var size := F.TEXTURE.get_size()
	assert(size.x <= 2048 and size.y <= 2048 and size.x * size.y <= 3840000)
	assert(F.REGION.size() == F.OFFSET.size())
	for r in F.REGION:
		assert(Rect2(Vector2.ZERO, size).encloses(r))
	for i in 4:
		var first: int = F.START[i]
		var stride: int = F.STRIDE[i]
		for rank in range(1, S.MAX_RANK):
			var changed := false
			for d in F.DIRS[i]:
				var j: int = first + rank * stride + d
				if F.REGION[j] != F.REGION[j - stride]:
					changed = true
					break
			assert(changed, "Rank transition did not alter any idle view")
	assert(S.IMPACT_TIMES.size() == S.SLAM_COUNT + 1)
	var contacts := [72, -72, 72, 72, 72, -72]
	for hit in contacts.size():
		var t := ART.impact_age(hit)
		var ground := Vector2(contacts[hit], 0)
		assert(ART.contact(hit) == ground)
		assert(ART.grip_offset(t).is_equal_approx(ground + Vector2.UP*10))
		assert(ART.grip_offset(t + 0.033).is_equal_approx(ART.grip_offset(t)))
		if hit > 0:
			assert(ART.load_pose(t).y < -0.59)
			assert(ART.grip_offset(t - 0.016).y < -21, "No premature impact hold")
		if hit in [0, 1, 4]:
			var end := ART.impact_age(hit + 1)
			var apex: float = lerpf(t, end, ART.FINAL_CREST if hit == 4 else ART.CREST)
			assert(ART.grip_offset(apex).is_equal_approx(Vector2(0, -126)))
			var crest_speed := ART.grip_offset(apex).distance_to(ART.grip_offset(apex - 0.016))
			var impact_speed := ART.grip_offset(end).distance_to(ART.grip_offset(end - 0.016))
			assert(impact_speed > 2 * crest_speed)
	var short_arc := ART.grip_offset(ART.impact_age(2) + 0.176)
	assert(short_arc.x > 35 and short_arc.y < -90)
	for i in 31:
		var age := lerpf(S.LOOK_START, S.LOOK_END, i/30.0)
		assert(ART.grip_offset(age).is_equal_approx(F.GRIP[F.LOOK]))
		assert(ART._grip_frame(age) == F.LOOK and ART.looking(age))
	assert(ART.compression(ART.impact_age(5)) > ART.compression(ART.impact_age(1)))
	assert(ART.load_pose(S.GRAB_TIME).is_zero_approx() and S.GRAB_TIME < 3.0)
	for tick in ceili(S.GRAB_TIME * 120):
		var age := tick / 120.0
		var socket: Vector2 = F.GRIP[ART._grip_frame(age)]
		assert(socket.distance_to(ART.grip_offset(age)) < 11.5)
		assert(ART.load_pose(age).is_finite())
	print("Summon art: ", F.REGION.size(), " frames, all upgrade transitions and hand sockets OK")
	root.add_child.call_deferred(World.new())
