extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://scenes/enemy_shell.tscn")
	var first: CharacterBody2D = scene.instantiate()
	var second: CharacterBody2D = scene.instantiate()
	root.add_child(first)
	root.add_child(second)
	first.set_physics_process(false)
	second.set_physics_process(false)
	second.position.x = 40
	await physics_frame
	await physics_frame
	var contact := second.move_and_collide(Vector2(-60,0))
	var gap := second.position.distance_to(first.position)
	var query := PhysicsPointQueryParameters2D.new()
	query.collision_mask = 8
	query.position = first.position - Vector2(9,0)
	var hits := first.get_world_2d().direct_space_state.intersect_point(query)
	var good: bool = contact != null and gap >= 9.9 and gap < 11.0 and hits.size() == 1 and hits[0].collider == first
	var line: Array[CharacterBody2D] = [first, second]
	for i in range(2, 12):
		var follower: CharacterBody2D = scene.instantiate()
		follower.position.x = i * 32
		root.add_child(follower)
		follower.set_physics_process(false)
		line.append(follower)
		await physics_frame
		follower.move_and_collide(Vector2(-i * 32, 0))
		var spacing := follower.position.x - line[i - 1].position.x
		good = good and spacing >= 9.9 and spacing < 11.0
	if good: print("CROWD SPACING OK: center distance %.2f, 12 mobs, full 20-unit hittable body" % gap)
	else: push_error("Crowd collision or weapon hitbox mismatch, gap %.2f, hits %d" % [gap,hits.size()])
	for body in line: body.free()
	quit(0 if good else 1)
