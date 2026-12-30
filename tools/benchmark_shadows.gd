extends SceneTree
# Run this same script with either revision, --fixed-fps 60 --disable-vsync
# and the Compatibility renderer. Wall times include rendering and presentation.
const WARMUP := 60
const SAMPLES := 240
const COUNT := 96

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	seed(969)
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	var w: Node = g.weather
	w._rng.seed = 77
	w._hazard_rng.seed = 301
	# _ready normally randomizes the rain before the stage starts.
	for k in w.MAX_RAIN:
		var drop := Vector4(w._rng.randf(), w._rng.randf(), w._rng.randf(), w._rng.randf())
		w._rain[k] = drop
		w._rain_velocity[k] = Vector2(-55 - drop.z * 35, 460 + drop.z * 300)
		w._rain_tails[k] = Vector2(-2, 9 + drop.w * 9)
		w._rain_alpha[k] = (0.12 + drop.w * 0.08) * 1.4
	w._rain_extent = Vector2.ZERO
	g.start_game()
	w.lighting.use_canvas_lamp()
	root.get_node("SettingsStore").weather_intensity = 1.0
	g.spawner.stop_run()
	g.spawner.set_process(false)
	g.variety.set_process(false)
	g.meteors.set_process(false)
	g.player.set_physics_process(false)
	for hazard in [w.electric_grid, w.minefield, w.spikes]:
		hazard.stop()
		hazard.set_physics_process(false)
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]:
		g.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	var data = load("res://resource/Enemy_1.tres")
	for i in COUNT:
		var actor: Node2D = g.spawner.enemy.instantiate()
		actor.set_player_ref(g.player)
		actor.set_enemy_data(data)
		actor.set_walk_sheet(g.spawner._monster_art.SHEETS[(i / 4) % 8], i % 4, 1, i * 0.6)
		actor.add_to_group("EnemyGroup")
		g.add_child(actor)
		g.spawner.place_mob(actor, Vector2((i % 12 - 5.5) * 31.0, (i / 12 - 3.5) * 32.0))
		actor.set_physics_process(false)
	data = null
	# Move the camera and lamp over precisely the same crowd, with AI frozen.
	for kind in [2, 0]:
		w.set_preview(kind, 0.5 if kind == 2 else 0)
		var times := PackedInt64Array()
		var calls := PackedInt32Array()
		var primitives := PackedInt32Array()
		for i in WARMUP + SAMPLES:
			var t0 := Time.get_ticks_usec()
			var phase := i * TAU / 120.0
			g.player.global_position = Vector2(cos(phase)*48, sin(phase)*32)
			await process_frame
			var us := Time.get_ticks_usec() - t0
			if i < WARMUP: continue
			times.append(us)
			calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		assert(not paused and get_node_count_in_group("EnemyGroup") == COUNT)
		times.sort()
		calls.sort()
		primitives.sort()
		var total := 0
		for us in times: total += us
		print("LIGHT_BENCH ", JSON.stringify({
			"weather": "rain" if kind == 2 else "sun", "samples": SAMPLES,
			"slots": g.combat_lighting._shadow_count, "actors": COUNT,
			"elapsed_us": total, "median_us": times[SAMPLES / 2],
			"p95_us": times[SAMPLES * 95 / 100], "draws": calls[SAMPLES / 2],
			"primitives": primitives[SAMPLES / 2], "viewport": str(root.get_visible_rect().size)
		}))
	# Direct game scene runs bypass main.gd's cursor and run teardown.
	g.prepare_game()
	Input.set_custom_mouse_cursor(null)
	g.queue_free()
	for i in 4: await process_frame
	quit()
