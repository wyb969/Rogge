extends SceneTree
# Real draft, ranks, forged stats and physics triggers, with deterministic targets.

class Target:
	extends Node2D
	var open := true
	var damage := 0.0
	var last: Dictionary
	var hits := 0
	func vulnerable() -> bool: return open
	func apply_hit(hit: Dictionary) -> void:
		last = hit
		damage += hit.damage
		hits += 1

var checks := 0
var failures := 0
var g: Node
var pairs: Node
var origin: Vector2

func _init() -> void: call_deferred("run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func target(offset: Vector2, open := true) -> Target:
	var actor := Target.new()
	actor.open = open
	actor.add_to_group("EnemyGroup")
	g.add_child(actor)
	actor.global_position = origin + offset
	return actor

func uid(id: String) -> int:
	for card in g.forge.cards:
		if card.id == id: return card.uid
	return -1

func run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await main._launch_run(&"", {"cards":["rune_bolt","black_hole","poison_trail"]})
	g = main.game
	g.spawner.timer.stop()
	g.spawner.get_node("Elite").stop()
	pairs = g.skill_pairs
	origin = g.player.global_position
	var menu: Node = g.pause_menu
	var combo: Script = g.EQUIPMENT_COMBOS
	var panel: Node = g.equipment_panel
	var pool: Array = []
	for data in menu.upgrade_pool:
		if data.id in ["pulse_aura","lightning_ring","wind_emblem"]: pool.append(data)
	menu.upgrade_pool = pool
	menu.show_upgrade_options()
	for card in menu.h_box_container.get_children():
		var group: String = combo.group_for(card.upgrade_id)
		check(card.combo_label.visible and card.combo_label.text.contains(L10n.text(combo.PAIRS[group].title)), "next card advertises "+group)
		check(not panel._slots[combo.members_for(group)[0]].combo_border.visible, "no premature border")
	menu.hide()
	paused = false
	for key in ["pulse_aura","lightning_ring","wind_emblem"]:
		g._on_upgrade_selected(key)
		check(combo.completes_set(panel, key).is_empty(), "duplicate cannot activate a second set")
	check(panel._active_combo_borders.size()==6,"all six ranks highlighted")

	var arcane: Node = g.arcane_weapons
	var source := target(Vector2(70,0))
	var shifted := target(Vector2(90,40))
	var closed := target(Vector2(90,40),false)
	check(arcane.cast("rune_bolt"),"real cast")
	arcane.runes[0].direction = Vector2.RIGHT
	for id in arcane.IDS: arcane.cooldowns[id] = 99
	arcane._physics_process(0.7)
	check(pairs._lines[0].age == 0 and shifted.hits==0,"reflection starts charge only")
	g.player.global_position = origin + Vector2(0,80)
	paused = true
	pairs._physics_process(1)
	check(pairs._lines[0].age == 0 and shifted.hits==0,"pause holds the charge")
	paused = false
	pairs._physics_process(0.33)
	pairs._physics_process(0.08)
	check(shifted.damage==8 and shifted.hits==1 and shifted.last.from_status,"steered pulse fires once")
	check(source.damage==18 and closed.hits==0,"old aim and invulnerable target stay clear")
	g.player.global_position = origin
	g.variety.clear_combat_effects()
	check(not pairs.is_physics_processing(),"effects stop at transition")
	for actor in [source,shifted,closed]: actor.free()

	var center := target(Vector2(120,0))
	var edge := target(Vector2(190,0))
	var outside := target(Vector2(191,0))
	var protected := target(Vector2(121,0),false)
	var hole: Node = g.black_hole
	check(hole.cast(),"vortex opens")
	hole._physics_process(2.9)
	check(center.damage==12 and edge.damage==12 and pairs._eye_left==0,"no early strike")
	hole._physics_process(0.11)
	check(center.damage==48 and edge.damage==48 and edge.last.from_status,"normal black hole plus one ring hit through exact radius")
	check(outside.hits==0 and protected.hits==0 and pairs._eye_left>0,"burst respects range and immunity")
	for actor in [center,edge,outside,protected]: actor.free()

	var first := target(Vector2(7,0))
	var recent := target(Vector2(108,0))
	g.poison_trail._emit_movement(origin+Vector2(144,0))
	g.player.dash_completed.emit(origin+Vector2(280,0))
	check(g.poison_trail.active_clouds()==8 and pairs._clouds.size()==6,"clouds persist and burst samples only the newest six")
	check(first.hits==0 and recent.hits==1 and recent.damage==10 and recent.last.from_status,"overlap damages once without direct proc")
	g._on_upgrade_selected("poison_trail")
	g.player.dash_completed.emit(origin+Vector2(280,0))
	check(recent.damage==30,"burst scales with live forge rank")

	g.forge.earn(9999)
	g.forge.seal_stage()
	for group: String in combo.PAIRS:
		var pair: Dictionary = combo.PAIRS[group]
		var plan: Dictionary = g.forge.preview(uid(pair.members[0]),[uid(pair.members[1])])
		check(plan.valid and plan.changes.contains(L10n.text(pair.title)), "forge warns before losing "+group)
	pairs.rune_rebound(origin+Vector2(200,0), 99)
	g.forge.attempt(uid("rune_bolt"),[uid("pulse_aura")])
	pairs._physics_process(0.5)
	check(recent.damage==30 and panel._active_combo_borders.size()==4, "sacrifice removes border and cancels pending shot")
	g.variety.clear_combat_effects()
	check(pairs._clouds.is_empty() and pairs._eye_left==0 and not pairs.is_physics_processing(), "rest clears all residual effects")
	g.end_game()
	await main._launch_run(&"pairs")
	check(main.game.equipment_panel._active_combo_borders.size()==6 and not main.game.forge.enabled, "practice equips three pairs without touching the forge profile")
	var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
	actor.set_player_ref(main.game.player)
	actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
	actor.health = 1000
	actor.defense = 0
	actor.add_to_group("EnemyGroup")
	main.game.add_child(actor)
	actor.global_position = main.game.player.global_position + Vector2(90,0)
	main.game.skill_pairs.collapse(actor.global_position,70)
	check(actor.health==970, "area hit follows the regular horde damage API")
	await main._launch_run(&"")
	check(not main.game.skill_pairs.is_physics_processing() and main.game.equipment_panel._active_combo_borders.is_empty(), "fresh run has no inherited synergies")
	if not failures: print("SKILL PAIRS OK: %d checks, draft, effects, damage, cancellation and forge" % checks)
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
