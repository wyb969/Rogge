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
	for hit in 5:
		var t: float = S.GRAB_WIND + S.GRAB_INTERVAL * hit
		assert(ART.grip_offset(t) == Vector2(44 if hit % 2 == 0 else -44, -10))
		if hit < 4:
			var apex: float = t + S.GRAB_INTERVAL * 0.89 * pow(0.5, 1.0 / 1.32)
			assert(ART.grip_offset(apex) == Vector2(0, -87))
	print("Summon art: ", F.REGION.size(), " frames, all upgrade transitions and hand sockets OK")
	root.add_child.call_deferred(World.new())
