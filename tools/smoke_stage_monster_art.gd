extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _run() -> void:
	await _check_travel()
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start_game()
	var spawner: Node = game.spawner
	var previous := {}
	for stage in range(1, spawner.FINAL_STAGE + 1):
		spawner.stage = stage
		var series: Texture2D
		for elite in [false, true]:
			var before := get_nodes_in_group("EnemyGroup")
			var side := -1 if elite else 1
			spawner.spawn(game.player.global_position + Vector2(240 * side, 0), elite)
			var actors := get_nodes_in_group("EnemyGroup")
			if actors.size() != before.size() + 1:
				failures.append("stage %d did not spawn a new actor" % stage)
				continue
			var actor: Node = actors.back()
			var sprite: Sprite2D = actor.get_node("Sprite2D")
			expect(sprite.hframes == 20 and sprite.vframes == 4, "sheet grid")
			expect(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest pixel sampling")
			expect(sprite.flip_h == (side > 0), "spawn faces player before first movement")
			if not elite:
				series = sprite.texture
				expect(not previous.has(series), "series repeated across stages")
				previous[series] = true
			expect(series == sprite.texture, "mixed series in a stage")
			var row := sprite.frame_coords.y
			var frames := {}
			var rest_scale := sprite.scale
			expect(rest_scale.x > 0 and is_equal_approx(rest_scale.x, rest_scale.y), "uniform pixel scale")
			actor.velocity = Vector2.RIGHT * actor.speed
			for tick in 90:
				actor._apply_move_juice(1.0 / 60.0, actor.speed / 60.0)
				frames[sprite.frame_coords.x] = true
				expect(sprite.frame_coords.x in [4,5,6,7], "walk strip")
				expect(sprite.frame_coords.y == row, "gait changed species")
				expect(sprite.scale.is_equal_approx(rest_scale), "gait preserves body size")
				if elite:
					var uv: Vector4 = sprite.material.get_shader_parameter("frame_uv_rect")
					var cell := Vector4(sprite.frame_coords.x / 20.0, row / 4.0, 1.0 / 20.0, 1.0 / 4.0)
					expect(uv.is_equal_approx(cell), "outline tracks current pose and stays inside it")
			expect(frames.size() == 4, "walk uses all four poses")
			actor.velocity = Vector2.ZERO
			for tick in 20:
				actor._apply_move_juice(1.0 / 60.0)
			expect(sprite.frame_coords.y == row and sprite.frame_coords.x < 4, "rest returns to the species contact pose")
			actor.free()
	var art = spawner._monster_art
	expect(art.ROLE_SLOT.size() == 8 and art.SPECIES.size() == art.SHEETS.size(), "eight roles in each family")
	for series in art.SPECIES:
		var ids := {}
		for id in series:
			ids[id] = true
		expect(series.size() == 8 and ids.size() == 4 and series.min() == 1 and series.max() == 4, "all four species mapped")
	expect(art.SHEETS.size() == 8, "eight playable families including vegetables")
	for sheet in art.SHEETS:
		expect(sheet.get_size() == Vector2(640,128), "80 cells per family")
		expect(sheet.resource_path.begins_with("res://rogge_art/pixel-monsters/"), "use finished art")
		var pixels: Image = sheet.get_image()
		# A dummy renderer may not keep CPU data. The PNG is also available in a source checkout.
		if pixels == null and FileAccess.file_exists(sheet.resource_path):
			pixels = Image.new()
			expect(pixels.load_png_from_buffer(FileAccess.get_file_as_bytes(sheet.resource_path)) == OK, "decode source atlas")
		if pixels == null and DisplayServer.get_name() == "headless": continue
		var swatches := {}
		for row in 4:
			for pose in 20:
				var bounds := pixels.get_region(Rect2i(pose*32,row*32,32,32)).get_used_rect()
				var label := "%s row %d pose %d" % [sheet.resource_path, row, pose]
				expect(bounds.has_area(), "empty animation cell " + label)
				expect(Rect2i(1,1,30,30).encloses(bounds), "missing transparent gutter " + label)
				if pose < 8:
					expect(bounds.end.y == 30, "feet must land at pixel 29 " + label)
		for y in pixels.get_height():
			for x in pixels.get_width():
				var value := pixels.get_pixel(x,y)
				if value.a > 0: swatches[value] = true
		expect(swatches.size() <= 24 and swatches.size() > 1, "unintended intermediate colors")
		for color: Color in swatches:
			expect(color.a == 1.0, "softened pixel edge")
	var floor_art := preload("res://script/painted_ui.gd")
	var floor_node: Node = game.get_node("InfiniteBackground")
	for stage in [1,2,3,4,5,6]:
		floor_node.apply_stage(stage)
		expect(floor_node.ground.material.get_shader_parameter("painted_ground") == (floor_art.MOSS_GROUND if stage % 2 == 1 else floor_art.TIDE_GROUND), "world painting by stage")
	spawner.spawn(Vector2(200,100), false)
	var enemy: Node = get_nodes_in_group("EnemyGroup").back()
	enemy.shot_windup = 0.15
	var row: int = enemy.sprite_2d.frame_coords.y
	enemy._apply_move_juice(0.016)
	expect(enemy.sprite_2d.frame_coords == Vector2i(8,row), "windup holds anticipation")
	enemy.shot_windup = 0
	enemy._fire_projectile(Vector2.LEFT)
	enemy._apply_move_juice(0.016)
	expect(enemy.sprite_2d.frame_coords == Vector2i(9,row), "release shows strike")
	enemy._strike_left = 0
	enemy.shot_windup = 0.15
	enemy.receive_hit(Vector2.ZERO, 0.1)
	enemy._apply_move_juice(0.016)
	expect(enemy.sprite_2d.frame_coords == Vector2i(12,row), "direct hit closes eyes even during windup")
	enemy._apply_move_juice(0.35)
	expect(enemy.shot_windup > 0 and enemy.sprite_2d.frame_coords == Vector2i(8,row), "hurt pose does not cancel attack")
	enemy.shot_windup = 0.0
	enemy.apply_hit({"damage":0.1,"from_status":true,"quiet_crowd_feedback":true})
	expect(enemy._hurt_pose_left == 0.0, "damage ticks do not pin eyes shut")
	enemy.apply_hit({"damage":0.1,"quiet_crowd_feedback":true})
	expect(enemy.sprite_2d.frame_coords == Vector2i(12,row), "direct hit still closes eyes in a crowd")
	enemy._face(Vector2.LEFT, false)
	var sheet_before_death: Texture2D = enemy.sprite_2d.texture
	enemy.take_damage(1000000)
	expect(enemy.is_queued_for_deletion() and not enemy.is_in_group("EnemyGroup"), "defeat leaves combat immediately")
	var pool: Node = game.combat_feedback.defeats
	var corpse: Sprite2D = pool.sprites[0]
	expect(corpse.visible and corpse.frame_coords == Vector2i(16,row), "defeat keeps species")
	expect(corpse.flip_h and corpse.texture == sheet_before_death and corpse.vframes == 4 and corpse.hframes == 20, "defeat keeps facing and grid")
	pool._process(0.38)
	expect(corpse.flip_h and corpse.frame_coords == Vector2i(19,row), "defeat reaches last frame without turning")
	pool._process(0.13)
	expect(not corpse.visible, "defeat image returned to pool")
	game.queue_free()
	await process_frame
	Input.set_custom_mouse_cursor(null)
	if failures.is_empty():
		print("PASS stage monster art: 32 species, eight roles, two painted floors, attack/hurt/defeat, six stages, elite UVs, four walk poses, spawn/strike/solar facing, slowed and blocked travel")
	else:
		push_error(str(failures.slice(0, 10)))
	quit(0 if failures.is_empty() else 1)

func _check_travel() -> void:
	var art := preload("res://script/stage_monster_art.gd")
	var target := CharacterBody2D.new()
	root.add_child(target)
	var actor: CharacterBody2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_enemy_data(preload("res://resource/Enemy_1.tres"))
	actor.set_player_ref(target)
	root.add_child(actor)
	actor.set_physics_process(false)
	var sprite: Sprite2D = actor.get_node("Sprite2D")
	const DT := 1.0 / 60.0
	for sheet in art.SHEETS:
		for row in 4:
			actor.set_walk_sheet(sheet, row, 1, 0.0)
			for direction in [Vector2.LEFT, Vector2.RIGHT]:
				target.position = actor.position + direction * 500
				actor._physics_process(DT)
				expect(sprite.flip_h == (direction == Vector2.LEFT), "walk must lead with the head")
				var was_flipped := sprite.flip_h
				target.position = actor.position + Vector2(-direction.x * 5, 500)
				actor._physics_process(DT)
				expect(sprite.flip_h == was_flipped, "near-vertical walk retains facing")

	# A strike faces its locked target until the very first walking frame.
	target.position = actor.position + Vector2.RIGHT * 500
	actor._show_strike(Vector2.LEFT)
	actor._strike_left = 1.5 * DT
	actor._physics_process(DT)
	expect(sprite.flip_h and sprite.frame_coords.x == 11, "locked strike retains aim")
	actor._physics_process(DT)
	expect(not sprite.flip_h and sprite.frame_coords.x in [4,5,6,7], "first walking frame after strike follows travel")
	actor.solar_blind_left = DT * 0.5
	actor.solar_heading = Vector2.LEFT
	var before_blind := actor.position
	actor._physics_process(DT)
	expect(sprite.flip_h and actor.position.x < before_blind.x, "blind flight follows actual travel away from target")

	var distance_per_run := []
	for slow in [1.0, 0.5]:
		actor.position = Vector2.ZERO
		target.position = Vector2(1000, 0)
		actor.set_walk_sheet(art.SHEETS[6], 0, 1, 0.0)
		actor.poison_slow = slow
		var total_phase := 0.0
		for tick in 60:
			var angle: float = actor._wobble
			actor._physics_process(1.0 / 60.0)
			total_phase += fposmod(actor._wobble - angle, TAU)
		distance_per_run.append([actor.position.x, total_phase])
	expect(is_equal_approx(distance_per_run[0][0], distance_per_run[1][0] * 2), "slow halves measured ground distance")
	expect(is_equal_approx(distance_per_run[0][1], distance_per_run[1][1] * 2), "slow halves step count over equal time")
	expect(is_equal_approx(distance_per_run[0][1] / TAU, distance_per_run[0][0] / 14.0), "one complete cycle per stride")

	var wall := StaticBody2D.new()
	wall.collision_layer = 8
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10,100)
	collider.shape = shape
	wall.add_child(collider)
	wall.position = actor.position + Vector2(30,0)
	root.add_child(wall)
	await physics_frame
	for tick in 120:
		actor._physics_process(1.0 / 60.0)
	var blocked := actor.position
	var phase: float = actor._wobble
	for tick in 20:
		actor._physics_process(1.0 / 60.0)
	expect(actor.position.is_equal_approx(blocked) and actor.velocity.x > 0, "wall blocks an actively chasing enemy")
	expect(is_equal_approx(phase, actor._wobble) and sprite.frame_coords.x < 4, "blocked enemy plants its feet")
	actor.free()
	target.free()
	wall.free()
