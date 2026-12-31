extends SceneTree
# Exercise the practice switcher's actual button signals, pause and Home.
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if not main._effects_trial:
		main._effects_trial = true
		await main._launch_run(&"storm_demo")
	await process_frame
	var first: Node = main.game
	expect(first.black_hole.level == 5 and first.lightning_ring.level == 1,"storm gear")
	paused = true
	first.get_node("EffectsLab/fuel_demo").pressed.emit()
	await process_frame
	expect(main.game == first and not main._starting_run,"paused input")
	paused = false
	for mode in [&"well_demo",&"fuel_demo",&"star_chain",&"rune_demo",&"relic_demo",&"storm_demo",&"storm_demo"]:
		var old: Node = main.game
		var lab: Node = old.get_node("EffectsLab")
		var tab: Button = lab.get_node(NodePath(str(mode)))
		expect(lab.owns_pointer(tab.get_global_rect().get_center()),"touch "+str(mode))
		tab.pressed.emit()
		for frame in 5: await process_frame
		var game: Node = main.game
		expect(not is_instance_valid(old) and game.diagnostic_mode == str(mode),"fresh "+str(mode))
		expect(game.has_node("EffectsLab") and game.get_node("EffectsLab")._buttons.size()==6,"all tabs")
		match mode:
			&"well_demo":
				expect(game.black_hole.level==5 and game.lightning_ring.level==0,"gravity only")
				game.black_hole._physics_process(0.5)
				game.black_hole._physics_process(3.0)
				expect(game.black_hole._echo_left>0.0 and game.skill_pairs._eye_left==0.0,"visual residue without lightning")
				game.black_hole.clear_combat_effects()
				expect(game.black_hole._echo_left==0.0,"cancelled residue")
			&"fuel_demo":
				expect(game.variety.echo_level==3 and game.banana_fan.level==3,"fire trio")
				game.variety.wildfire._physics_process(0.33)
				expect(game.variety.wildfire._can.visible,"thrown")
			&"star_chain":
				var trail: Node = game.star_chain
				expect(trail.route_left>0 and trail.debug_training,"practice route")
				game.player.global_position = trail._points[2]
				trail._physics_process(0.1)
				expect(trail.fever_left == 5 and trail.magnet_started>0,"all stars and loot in one sweep")
			&"rune_demo":
				expect(game.arcane_weapons.levels.rune_bolt==3 and game.poison_trail.level==3 and game.variety.wind_level==1,"both pairs")
			&"relic_demo":
				expect(game.relic_weapons.levels.holy_water==3,"water")
			&"storm_demo":
				expect(game.black_hole.level==5 and game.lightning_ring.level==1,"replay")
				game.black_hole._physics_process(0.5)
				game.black_hole._physics_process(3.0)
				expect(game.skill_pairs._eye_left>0 and game.black_hole._echo_left==0,"storm")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"")
	expect(not main._effects_trial and not main.game.has_node("EffectsLab"),"home clears lab")
	expect(main.game.black_hole.level==0 and main.game.lightning_ring.level==0,"normal gear")
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 10: await process_frame
	if failures.is_empty(): print("EFFECTS LAB OK: ",checks," checks")
	else: push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
