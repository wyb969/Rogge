extends SceneTree
const RELIEFS := preload("res://script/ground_reliefs.gd")
var failures: Array[String] = []
var checks := 0
var w: Node
var s: Node
func _init() -> void: call_deferred("run")
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func steps(count: int) -> void:
	for i in count:
		await physics_frame
		w.elapsed += 1.0/Engine.physics_ticks_per_second
		s.sync()
func check_terrain_atlas() -> void:
	var art := RELIEFS.bake_atlas()
	var seen := {}
	for i in RELIEFS.LITTER.size() * RELIEFS.VARIANTS:
		var item := art.get_region(Rect2i(Vector2i(i * RELIEFS.SIZE.x, 0), RELIEFS.SIZE))
		var bounds := item.get_used_rect()
		var fingerprint := hash(item.get_data())
		expect(bounds.has_area() and not seen.has(fingerprint), "terrain variant %d has unique artwork" % i)
		seen[fingerprint] = true
		expect(Rect2i(2, 2, 17, 11).encloses(bounds), "terrain variant %d has transparent margins around the 17x10 drawing and one-pixel shadow" % i)
	for i in RELIEFS.CHIPS:
		var at := Vector2i(0, RELIEFS.SIZE.y + i * RELIEFS.CHIP_SIZE.y)
		var shade := art.get_region(Rect2i(at, RELIEFS.CHIP_SIZE))
		expect(Rect2i(Vector2i.ZERO, shade.get_size()).grow(-1).encloses(shade.get_used_rect()), "pebbles stay within contact patch %d" % i)
		expect(shade.get_pixel(17, 8).a == 0 and shade.get_pixel(17, 10).a > 0, "stepped shadow %d has no square corner" % i)
	var log_base := art.get_region(RELIEFS.TIMBER_PATCH)
	expect(Rect2i(1,1,46,20).encloses(log_base.get_used_rect()), "contact strip does not bleed into adjacent stamps")
	expect(log_base.get_pixel(15,15).a > 0.2 and log_base.get_pixel(34,4).a > 0.2 and log_base.get_pixel(15,4).a == 0, "contact strip follows the diagonal from cut end to tip")

func check_decor_shadows(bg: Node) -> void:
	var stamps: Node = bg._reliefs
	var kinds := {}
	var timber_sides := {}
	for i in stamps._anchors.size():
		var sprite: Sprite2D = bg._decor_sprites[i]
		var variant: int = stamps._variants[i]
		var coverage: Vector4 = stamps._footprints[i]
		kinds[variant] = true
		expect(sprite.texture.region == RELIEFS.REGIONS[variant] and (coverage.x < 0) == sprite.flip_h, "scenery art and cast share crop and facing")
		expect(coverage.z > 0 and coverage.z <= 9, "low scenery cannot cast a person-length silhouette")
		if variant == RELIEFS.TIMBER:
			timber_sides[sprite.flip_h] = true
			var anchor: Vector3 = stamps._anchors[i]
			var origin := Vector2(anchor.x, anchor.y - coverage.w)
			expect(origin == sprite.position and Vector2(absf(coverage.x),coverage.y) == sprite.texture.get_size() * sprite.scale, "lying log shadow translates from the trunk without rotating or stretching")
			expect(is_equal_approx(coverage.z, 4.5), "the cut end of the log stays close to its contact shadow")
	expect(kinds.size() == 6 and timber_sides.size() == 2, "real layout exercises both log orientations and all six scenery crops")
func run() -> void:
	check_terrain_atlas()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await main._launch_run(&"wind_scene")
	var g: Node = main.game
	w = g.weather
	s = w.surface
	g.spawner.timer.stop()
	g.spawner.get_node("Elite").stop()
	g.spawner.set_process(false)
	g.variety.set_process(false)
	g.meteors.set_process(false)
	w.set_process(false)
	# The optical test needs uninterrupted four-direction motion.
	for hazard in [w.electric_grid,w.minefield,w.spikes]:
		hazard.stop()
		hazard.set_physics_process(false)
	g.banana_fan.set_physics_process(false)
	g.black_hole.set_physics_process(false)
	for path in ["HandWeapon","CircleWeapon","Weapon","DroneController","MolotovController","FreezeController"]: g.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	var bg: Node = g.get_node("InfiniteBackground")
	for sprite in bg._decor_sprites: sprite.rotation = PI/2
	bg._update_decorations(Vector2.ZERO,Vector2(800,800))
	var upright := 0
	var reset := 0
	for sprite in bg._decor_sprites:
		if not sprite.visible: continue
		if sprite.texture.region == Rect2(0,64,32,32):
			upright += 1
			expect(is_zero_approx(sprite.rotation),"the complete grass clump stands upright")
		else:
			reset += 1
			expect(is_zero_approx(sprite.rotation),"recycled slots reset rotation for other art")
	expect(upright>0 and reset>0,"fixture covers foliage and other decoration types")
	check_decor_shadows(bg)
	for crop in bg._decor_atlases:
		expect(crop.filter_clip and crop.region != Rect2(0,32,32,32), "clip sampling to each complete silhouette and never use the bisected shrub")
	# Revisit a stage after moving across negative coordinates. Terrain stamps
	# and sprites share anchors without depending on the combat random stream.
	var points: PackedVector3Array = bg._reliefs._anchors.duplicate()
	var atlas_id: int = bg._reliefs._atlas.get_instance_id()
	seed(137)
	var after_decor := randi()
	seed(137)
	for stage in range(1, 7):
		bg.apply_stage(stage)
		bg._update_decorations(Vector2(-420, 380), Vector2(400,300))
		expect(bg._shader_mat.get_shader_parameter("moss_floor") == (stage % 2 == 1), "grass stays upright while stone joints mirror on stage %d" % stage)
		expect(bg._reliefs._stage == stage - 1 and bg._reliefs._atlas.get_instance_id() == atlas_id, "each stage selects a unique motif in the shared stamp texture")
		expect(bg._reliefs._anchors.size() <= bg._decor_sprites.size(), "stamps stay within the scenery pool")
	bg.apply_stage(1)
	bg._update_decorations(Vector2.ZERO,Vector2(800,800))
	expect(bg._reliefs._anchors == points and randi() == after_decor, "same world anchors on return without combat RNG")
	w.set_preview(2,0.5)
	await process_frame
	expect(w._surface_field.visible and w._surface_field.z_index < -10 and w.surface_marks <= w.SURFACE_LIMIT, "rain ripples stay behind hazards and within budget")
	w.set_preview(0,0.5)
	expect(w._surface_field.visible and w._surface_field.global_transform == Transform2D.IDENTITY, "night motes use world coordinates")
	w.set_preview(3,0)
	expect(bg._reliefs.self_modulate.a < 0.3 and not w._surface_field.visible, "snow covers the stamps and clears motes")
	w.set_preview(4,0)
	expect(is_equal_approx(bg._reliefs.self_modulate.a,1.0), "wind uncovers stamps")
	var trails: Node = s.wind_trails
	trails.stop()
	trails._rng.seed = 241
	seed(969)
	var expected := randi()
	seed(969)
	s.sync()
	trails.set_process(false)
	expect(randi()==expected,"visual wind RNG cannot alter combat rolls")
	expect(trails._trails.size()==14 and trails.live,"wind uses fourteen reusable particle histories")
	var before: Vector2 = trails._trails[0].at
	var camera: Camera2D = g.player.get_node("Camera2D")
	camera.global_position += Vector2(8,0)
	camera.force_update_scroll()
	s.sync()
	trails.set_process(false)
	expect(trails._trails[0].at==before,"camera cannot drag existing wind trails")
	var nodes: int = trails.get_child_count()
	var queries: int = root.get_node("CombatTargets").queries
	for i in 200: trails.advance(1.0/60)
	expect(trails.get_child_count()==nodes and root.get_node("CombatTargets").queries==queries,"flow adds neither nodes nor crowd queries")
	var settings: Node = root.get_node("SettingsStore")
	var old: float = settings.weather_intensity
	settings.weather_intensity = 0
	w.set_preview(0,0.5)
	expect(not w._surface_field.visible and w.surface_marks == 0 and bg._snow_material.get_shader_parameter("breeze") == 0, "zero FX stops motes and sway")
	w.set_preview(4,0)
	s.sync()
	expect(not trails.live and s.wind_velocity().length()>0,"zero FX clears histories but preserves wind forces")
	settings.weather_intensity = old
	w.set_preview(5,0)
	root.get_node("MobileInput").controls_enabled = false
	for action in ["right","left","up","down"]:
		Input.action_press(action)
		await steps(65)
		var expected_tilt: Vector2 = {"right":Vector2.RIGHT,"left":Vector2.LEFT,"up":Vector2.UP,"down":Vector2.DOWN}[action]
		expect(s._ice_tilt.dot(expected_tilt)>0.7,"actual %s movement steers the ice viewing angle" % action)
		expect(bg._shader_mat.get_shader_parameter("ice_view_tilt")==s._ice_tilt,"shader receives smoothed actual-motion view")
		Input.action_release(action)
	await steps(125)
	expect(s._ice_tilt.length()<0.03,"idle view settles rather than continuing a wave animation")
	var view: Vector2 = bg._shader_mat.get_shader_parameter("ice_view_position")
	var tilt: Vector2 = bg._shader_mat.get_shader_parameter("ice_view_tilt")
	paused = true
	await create_timer(0.06,true,false,true).timeout
	expect(bg._shader_mat.get_shader_parameter("ice_view_position")==view and bg._shader_mat.get_shader_parameter("ice_view_tilt")==tilt,"pause freezes optical state")
	paused = false
	settings.weather_intensity = 0
	s.sync()
	expect(bg._shader_mat.get_shader_parameter("ice_gloss_strength")==0 and bg._shader_mat.get_shader_parameter("ice_cover")==1,"low FX suppresses gloss while keeping icy ground identifiable")
	settings.weather_intensity = old
	w.stop()
	expect(not trails.live and s._ice_tilt==Vector2.ZERO,"stop resets visual state")
	if failures.is_empty(): print("SURFACE ART OK: %d assertions; stage motifs, weather surface budget, upright/reused decor, pooled particle-history trails, world anchoring/RNG/budget, actual four-direction optical input, idle/pause/FX/reset" % checks)
	else:
		for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
