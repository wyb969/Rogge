extends SceneTree

var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func expect(ok: bool, description: String) -> void:
	checks += 1
	if not ok and failures.size() < 12: failures.append(description)

func _terrain(g: Node) -> void:
	var field: Node = g.weather.minefield
	var spikes: Node = g.weather.spikes
	var grid: Node = g.weather.electric_grid
	expect(field.TILES.SHEET == spikes.TILES.SHEET and field.TILES.SHEET == grid.TILES.SHEET, "shared tiles")
	expect(field.TILES.SHEET.get_size() == Vector2(896, 896), "64 tiles")
	var slot := {"ready": 4.2, "fuse": 1.36, "blast": -1.0}
	for i in 4:
		field._clock = 1.2 + 0.04 * i
		expect(field._tile(slot, 0) == 4 + i, "fuse frame")
	slot.fuse = -1.0
	slot.blast = 1.72
	for i in 9:
		field._clock = 1.36 + 0.04 * i
		expect(field._tile(slot, 0) == 8 + i, "blast frame")
	field._clock = 1.72
	expect(field._tile(slot, 0) == 17, "spent")
	field._clock = 4.19
	expect(field._tile(slot, 0) == 20, "final reform")
	field._clock = 4.2
	expect(field._tile(slot, 0) < 4, "armed")
	spikes._armed_at = 0.8
	for i in 4:
		spikes._clock = 0.2 * i
		expect(spikes._tile(0.0) == 21 + i, "arming spikes")
	spikes._clock = 0.8
	expect(spikes._tile(0.0) == 25, "spikes ready")
	for i in 6:
		spikes._clock = 0.8 + 0.22 * i / 6.0
		expect(spikes._tile(1.02) == 26 + i, "spike flash")
	spikes._clock = 1.02
	expect(spikes._tile(1.02) == 25, "flash ends")
	for circle in [true, false]:
		var dimensions := Vector2(92, 92 if circle else 71)
		for wake in [0.75, 1.19]:
			var zone: Dictionary = grid.make_zone(Rect2(-dimensions / 2, dimensions), circle, wake)
			for ms in range(0, 2250):
				grid._clock = ms * 0.001
				var f: int = grid._tile(zone) - (32 if circle else 48)
				expect(f >= 0 and f < 16 and (f < 4) == (grid._clock < wake), "grid warning")
				expect((f >= 4 and f < 12) == grid.zone_live(zone), "electric edge vs pulse")

func _geometry(fx: Node) -> void:
	expect(fx.EDGE.get_size() == Vector2(2048, 2048), "one shared sword and contact atlas")
	expect(fx.FRAME_ENDS.size() == 14 and fx.FRAME_ENDS[1] == fx.IMPACT_TIME, "draw and release timing")
	var sheet: Image = fx.EDGE.get_image()
	var sweep: Sprite2D = fx._blade
	var count: int = fx.get_child_count()
	for r in [90.0, 117.0, 146.0, 172.28, 189.8, 206.882, 224.84, 292.292]:
		for facing in [-1, 1]:
			fx.play(Vector2(140, 250), r, facing)
			fx._process(0.13)
			expect(fx._frame == 1 and not sweep.visible, "hold glint until damage")
			expect(fx._facing == facing and sweep.flip_h == (facing < 0), "one horizontal mirror")
			fx.release_cut()
			expect(fx._frame == 2 and fx._released and sweep.visible, "immediate release")
			var tip := 103.0 if r < 200 else 220.0
			expect(sweep.scale.is_equal_approx(Vector2.ONE * (r / tip)), "uniform scale follows collision radius")
			expect(sweep.centered and sweep.position == Vector2.ZERO and sweep.offset == Vector2.ZERO, "one center")
			for i in 12:
				var cell: Rect2 = fx._region(i)
				expect(cell.size.x == cell.size.y and Rect2(0,0,2048,2048).encloses(cell), "atlas cell")
				expect(cell.end.y <= 1792 or cell.end.x <= 1024, "no overlap with hand or contacts")
			expect(sweep.region_rect == fx._region(0), "instant draw frame")
			for i in 30: fx.contact(fx.global_position + Vector2.from_angle(i * 0.52) * r)
			expect(fx._contacts.size() == 6, "bounded contact flares")
			# Advance the render clock past the release-frame fence, without waiting on real time.
			fx._impact_frame = -1
			fx._process(0.036)
			expect(sweep.region_rect == fx._region(4), "96 ms peak frame")
			var center := sweep.region_rect.get_center()
			for i in 16:
				var ray := Vector2.from_angle(TAU * i / 16.0)
				var brightest := 0.0
				for d in range(-3, 2):
					var pixel := Vector2i(center + ray * (tip + d))
					brightest = maxf(brightest, sheet.get_pixelv(pixel).a)
				expect(brightest > 0.04, "visible edge at all bearings")
			fx._process(0.19)
			expect(not sweep.visible, "no ring during resheathing")
			fx._process(0.05)
			expect(not fx.visible and fx._contacts.is_empty() and not fx.is_processing(), "cleanup")
			expect(fx._blade == sweep and fx.get_child_count() == count, "reused sweep sprite")
	fx.clear()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5: await process_frame
	if not OS.get_cmdline_user_args().has("--practice-slash-max"): await main._launch_run(&"slash_max")
	var g: Node = main.game
	var blade: Node = g.draw_slash
	g.spawner.stop_run()
	g.weather.stop()
	for skill in [g.draw_slash, g.ice_wave, g.blood_vortex, g.ghost_dash]: skill.set_physics_process(false)
	g.player.set_physics_process(false)
	expect(g.diagnostic_mode == "slash_max" and g.forge.training and g.equipment_panel.crimson_active and blade.level == 18, "live reach preset")
	_terrain(g)
	_geometry(blade._fx)
	for i in 2: await physics_frame
	blade._cooldown = 0.0
	blade._physics_process(0.01)
	expect(blade._windup > 0 and is_equal_approx(blade._shape.radius, 292.292), "real maximum forged radius")
	expect(is_equal_approx(blade._fx._radius, blade._shape.radius), "real radius snapshot")
	blade._physics_process(0.064)
	expect(blade._fx._released and blade._fx._contacts.size() > 0, "release and real contacts")
	var dash: Node = g.ghost_dash._fx
	for i in 70:
		dash.sever(Vector2(i * 24, 20))
		dash.trail_segment(Vector2(i, 1), Vector2(i + 1, 1))
	expect(dash._cuts.size() == 10 and dash._count == 32, "bounded ghost streaks and cuts")
	for i in 5: g.forge.add_card("blood_vortex")
	var v: Node = g.blood_vortex
	expect(v.cast(), "forged vortex cast")
	expect(is_equal_approx(v._fx._radius, 91) and is_equal_approx(v._fx._length, 351) and v._fx.global_position.is_equal_approx(v.global_position), "vortex matches the locked shape, even after forging")
	paused = true
	var age: float = blade._fx._age
	for i in 6: await process_frame
	expect(blade._fx._age == age, "pause freezes cut")
	paused = false
	for i in 22: await process_frame
	dash._process(0.31)
	expect(dash._count == 0 and dash._cuts.is_empty() and not dash.is_processing(), "trail expires")
	g.variety.clear_combat_effects()
	expect(not v._fx.visible and not blade._fx.visible and dash._cuts.is_empty(), "stage clear")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"crimson")
	g = main.game
	expect(g.forge.training and g.equipment_panel.crimson_active and g.draw_slash.level == 5, "full set practice")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"slash")
	g = main.game
	expect(g.draw_slash.level == 1 and is_equal_approx(g.draw_slash._stats.radius, 90.0) and not g.equipment_panel.crimson_active, "single blade")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"")
	g = main.game
	expect(not g.forge.training and g.draw_slash.level == 0 and not g.equipment_panel.crimson_active, "standard run clean")
	for message in failures: push_error(message)
	if failures.is_empty(): print("MECHANICAL CRIMSON OK: ", checks, " checks")
	quit(0 if failures.is_empty() else 1)
