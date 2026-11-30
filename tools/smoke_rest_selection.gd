extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	game.player.set_physics_process(false)
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	game.pause_menu.rerolls = 1
	game.spawner._on_boss_defeated()
	await process_frame
	var hub: Node = game.rest_hub
	var old: Array = hub._offered.duplicate()
	check(paused and hub.visible and old.size() == 3, "boss opens a paused three-card rest")
	hub.next_button.pressed.emit()
	check(game.spawner.stage == 1 and hub.next_button.disabled, "empty confirmation stays in rest")
	var card: Node = hub.h_box_container.get_child(0)
	var before: int = game.equipment_panel.get_level(card.upgrade_id)
	card.selected.emit(card.upgrade_id)
	check(not hub.next_button.disabled and game.equipment_panel.get_level(card.upgrade_id) == before, "preview grants nothing")
	hub.reroll_button.pressed.emit()
	check(game.pause_menu.rerolls == 0 and hub.reroll_button.disabled and hub.next_button.disabled, "reroll consumes last shared charge and clears selection")
	for id in hub._offered: check(not id in old, "rerolled card is fresh")
	var current: Array = hub._offered.duplicate()
	hub.reroll_button.pressed.emit()
	hub.on_card_selected(old[0])
	check(hub._offered == current and hub.next_button.disabled, "zero rerolls and stale selection are guarded")
	card = hub.h_box_container.get_child(2)
	var id: String = card.upgrade_id
	before = game.equipment_panel.get_level(id)
	hub.on_card_selected(current[0])
	card.selected.emit(id)
	for size in [Vector2i(390,844),Vector2i(844,390),Vector2i(1000,700)]:
		root.size = size
		await process_frame
		await process_frame
		var bounds := Rect2(Vector2.ZERO,root.get_visible_rect().size)
		for item in hub.h_box_container.get_children()+[hub.next_button,hub.reroll_button]:
			check(bounds.encloses(item.get_global_rect()), "card and controls fit viewport")
		check(not hub.next_button.get_global_rect().intersects(hub.reroll_button.get_global_rect()), "buttons do not overlap")
		hub.refresh_language()
		check(hub._offered == current and hub._selected_id == id,"rotation and language refresh retain draft")
	hub.next_button.pressed.emit()
	hub.next_button.pressed.emit()
	check(game.equipment_panel.get_level(id) == before+1 and game.spawner.stage == 2 and not paused, "one card, one stage")
	game._open_rest_hub()
	check(hub.next_button.disabled and hub.reroll_button.disabled, "next rest retains shared balance and clears selection")
	await main._on_game_end_ui_main_menu_pressed()
	main.debug_page.get_node("VBoxContainer/DebugRestDraftButton").pressed.emit()
	await process_frame
	await process_frame
	game = main.game
	hub = game.rest_hub
	check(game.forge.training and hub.visible and hub._offered.size() == 3, "Debug opens the actual level-based stage draft")
	card = hub.h_box_container.get_child(0)
	check(card.forge_draft, "playtest shows normal skill rank previews")
	before = game.equipment_panel.get_level(card.upgrade_id)
	card.selected.emit(card.upgrade_id)
	hub.next_button.pressed.emit()
	check(game.spawner.stage == 2 and game.equipment_panel.get_level(card.upgrade_id) == before + 1, "playtest advances into live combat")
	if failures.is_empty(): print("REST SELECTION OK")
	paused = false
	quit(0 if failures.is_empty() else 1)
