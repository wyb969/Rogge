extends SceneTree

# Force the Web lamp path in the native packed-resource runner, even though
# the runner has no WebGL context. Check logic and buffers, not GPU timing.
const WARM := preload("res://script/combat_prewarm.gd")
const ART := preload("res://script/dragon_fist_art.gd")
const BUDGET := preload("res://script/feedback_budget.gd")
var checks := 0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok and failures.size()<10: failures.append(message)

func _compare_sweep(field: Node, a: Vector2, b: Vector2) -> void:
	for m in field.mines:
		m.ready = 0.0
		m.fuse = -1.0
	field._sweep(a,b)
	for m in field.mines:
		expect((m.fuse>=0)==field._touch(a,b,m.at),"grid sweep mismatch %s %s %s" % [a,b,m.at])

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	var label: Label = main.build_version_label
	expect(label.is_visible_in_tree() and label.text=="v"+ProjectSettings.get_setting("application/config/version"),"visible build ID")
	expect(label.has_theme_stylebox_override("normal") and label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"readable tag passes input through")
	var warm := WARM.new()
	warm.prepare(main.game)
	main.main_ui.add_child(warm)
	expect(warm.texture==ART.BODY and warm.z_index<0,"warm-up is under the menu")
	var textures := {}
	var stain_frames := 0
	for i in 16:
		if is_instance_valid(warm) and not warm.is_queued_for_deletion():
			if warm._gun.texture: textures[warm._gun.texture] = true
			if warm._ink.visible:
				stain_frames += 1
				var ink: MultiMeshInstance2D = main.game.combat_feedback.death_stains
				expect(warm._ink.material == ink.material and warm._ink.texture == ink.texture,"warm real ink shader and atlas")
				expect(warm._ink.multimesh != ink.multimesh and ink.emitted == 0,"isolated instance, no combat stain")
		await process_frame
	expect(stain_frames == 1 and WARM.GUN_SAMPLES.size() == 5,"stagger ink, gun and summon warm-up")
	expect(textures.size() == 10 and WARM.FIELD_SAMPLES.size() == 5,"five additional sheets without extending menu warm-up")
	for frame in WARM.GUN_SAMPLES:
		expect(textures.has(WARM.GUN_SAMPLES[frame]),"gun and summon samples still drawn")
	for frame in WARM.FIELD_SAMPLES:
		expect(not WARM.GUN_SAMPLES.has(frame) and textures.has(WARM.FIELD_SAMPLES[frame]),"gravity and rune samples on free frames")
	expect(textures.has(WARM.GUN_SAMPLES[3]) and textures.has(WARM.GUN_SAMPLES[11]),"warm both summon textures")
	expect(WARM.GUN_SAMPLES[3] == preload("res://assest/summon/frames.gd").TEXTURE and WARM.GUN_SAMPLES[11] == preload("res://script/summon_fx.gd").SHEET,"warm the actual robot and impact sheets")
	expect(WARM.GUN_SAMPLES[6].get_width() <= 256,"bounded flash texture")
	expect(not is_instance_valid(warm),"menu warm-up retires")
	expect(ART.BODY.get_width()==int(ART.CELL.x)*ART.COLS and ART.BODY.get_height()>=2*int(ART.CELL.y)*ceili(6.0*ART.RATE/ART.COLS),"all coil frames packed")
	await main._launch_run(&"minefield")
	var game: Node = main.game
	await _check_sparks(game.combat_feedback)
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.spawner.set_process(false)
	var w: Node = game.weather
	var light: Node = w.lighting
	var field: Node = w.minefield
	root.get_node("SettingsStore").weather_intensity = 1.0
	light.use_canvas_lamp()
	var glow: Sprite2D = light._glow
	var diag := root.get_node("RunDiagnostics")
	w.set_preview(2,0.5)
	var event: Dictionary = diag.report.events.back()
	field._physics_process(0.01)
	field._layout()
	var layout_event: Dictionary = diag.report.events.back()
	game.dragon_fists.upgrade("dragon_amp")
	game.dragon_fists._tick_song(1.0)
	var song_event: Dictionary = diag.report.events.back()
	for i in 6: await process_frame
	expect(event.kind=="weather" and layout_event.kind=="mine_layout" and song_event.kind=="dragon_song","same-frame event labels")
	for note in [event,layout_event,song_event]:
		expect(note.details.get("display_frame_ms",[]).size()==4,"overlapping timing windows survive")
	expect(w.rain_count==96 and w._drops.size()==192 and w._drop_colors.size()==96,"rain batch bounds")
	expect(not light.lamp.enabled and glow.is_visible_in_tree() and glow.texture==light.lamp.texture,"no Web lit material variants")
	expect(glow.global_position.is_equal_approx(game.player.global_position+Vector2(0,4)),"Web lamp follows player")
	expect(label.is_visible_in_tree()==false and game.dragon_fists.song_left>0,"HUD stays clear during song")
	var original := glow.get_instance_id()
	for i in 12:
		w.set_preview(i%6,0.25)
		expect(glow.visible==(i%6==2) and not light.lamp.enabled and glow.get_instance_id()==original,"lighting mode reuse")
	field._clock = 12.0
	var center: Vector2 = field.mines[4].at
	var rng := RandomNumberGenerator.new()
	rng.seed = 22122026
	for m in field.mines:
		var at: Vector2 = m.at
		for radius: float in [15.999,16.0,16.001]:
			_compare_sweep(field,at+Vector2(-110,radius),at+Vector2(110,radius))
			_compare_sweep(field,at+Vector2(radius,0),at+Vector2(radius,0))
	for i in 2000:
		var a := center+Vector2(rng.randf_range(-195,195),rng.randf_range(-195,195))
		var length := rng.randf_range(0,31.99) if i%2 else rng.randf_range(32,380)
		_compare_sweep(field,a,a+Vector2.from_angle(rng.randf_range(0,TAU))*length)
	var slot: Dictionary = field.mines[0]
	field._layout()
	expect(is_same(slot,field.mines[0]) and field.mines.size()==9,"relocation reuses mine slots")
	expect(field._indices.size()==field.MAX_ACTORS and field._directions.size()==field.MAX_ACTORS,"blast work bounded")
	for i in 10:
		expect(BUDGET.allow_terrain_impact()==(i<4),"four ordinary terrain reactions per display frame")
	expect(BUDGET.allow_skill_impact(),"weapon feedback retains its own budget")
	w.stop()
	expect(not glow.visible and not light.lamp.enabled and not field._running,"weather and grid clean up")
	main.game.end_game()
	root.get_node("AudioManager").stop_bgm()
	main.queue_free()
	await create_timer(0.25,true,false,true).timeout
	if failures.is_empty(): print("WEB HITCHES OK ",checks," checks")
	for item in failures: push_error(item)
	quit(0 if failures.is_empty() else 1)

func _check_sparks(fx: Node) -> void:
	var children := fx.get_child_count()
	fx.start()
	fx.defeat_burst(Vector2.ZERO,28,Color.RED)
	fx._burst(Vector2.ZERO,Vector2.RIGHT,Color.GOLD,96,182.0,true)
	fx._burst(Vector2.ZERO,Vector2.UP,Color.GRAY,16,100.0)
	expect(fx.shards.size()==128 and fx._free_shards.is_empty(),"mixed sparks capped at 128")
	# Freeze the clock so build-server load cannot age the sparks mid-test.
	fx.set_process(false)
	fx.queue_redraw()
	for i in 2: await process_frame
	expect(fx._lines.size()==4 and fx._tips.used==96 and fx._chunks.used==28,"four batches including white tips and defeat pieces")
	expect(fx._thin.used+fx._thick.used==100,"all streaks accounted for")
	for batch in fx._lines:
		expect(batch.count==batch.used and batch.colors.size()==batch.count and batch.points.size()==2*batch.count,"no spare lines submitted")
	for i in 15:
		fx._stamp = Time.get_ticks_msec()-50
		fx._process(0.05)
	expect(fx.shards.is_empty() and fx._free_shards.size()==128,"sparks and chunks return to pool")
	fx.start()
	fx.hit(Vector2.ZERO,Vector2.UP)
	expect(fx._chunks.count==0 and fx._tips.count==3 and fx.get_child_count()==children,"reset keeps slots reusable without stale particles")
	fx.start()
