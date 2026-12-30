extends "res://script/weapon_rig.gd"
## An independent, world-space equipment tree. No second run, inventory saves,
## spawning, rewards, input, or HUD. Deletion also retires live projectiles.
const LOADOUT := preload("res://script/inner_demon_loadout.gd")
const TARGET := preload("res://inner_demon/target.gd")

class Gear extends Node:
	var ranks := {}
	var crimson_active := false
	var five_whips_active := false
	var dragon_active := false
	var pocket_active := false
	var dimension_active := false

	func get_level(id: String) -> int:
		return ranks.get(id, 0)

	func set_arsenal_status(_owned: int, _active: bool, _seconds: float) -> void:
		pass # The combo shield draws on the combatant, outside the player's HUD.

	func complete(ids: Array[String]) -> bool:
		return EQUIPMENT_COMBOS.owned_count(self, ids) == ids.size()

var equipment_panel := Gear.new()
var boss: CharacterBody2D
var target := TARGET.new()
var spawner: Node2D
var weather: Node
var diagnostic_mode := "mirror"
var _xp_actors: Array[Node2D] = []
var _closed := false

func configure(actor: CharacterBody2D) -> void:
	boss = actor
	var run: Node = boss.game
	top_level = true
	position = Vector2.ZERO
	modulate = Color(1.0,0.59,0.65)
	current_level = run.current_level
	spawner = run.spawner
	weather = run.weather
	trials = run.trials
	combat_feedback = run.combat_feedback
	combat_lighting = run.combat_lighting
	set_meta(&"mirror_target", target)
	$Player.boss = boss
	$Player.position = boss.global_position
	add_child(equipment_panel)
	for card in boss.director.demon_loadout.stolen:
		equipment_panel.ranks[card.id] = card.level
	equipment_panel.crimson_active = equipment_panel.complete(EQUIPMENT_COMBOS.CRIMSON_MEMBERS)
	equipment_panel.five_whips_active = equipment_panel.complete(EQUIPMENT_COMBOS.WHIP_MEMBERS)
	equipment_panel.dragon_active = equipment_panel.complete(EQUIPMENT_COMBOS.DRAGON_MEMBERS)
	equipment_panel.pocket_active = equipment_panel.complete(EQUIPMENT_COMBOS.POCKET_MEMBERS)
	equipment_panel.dimension_active = equipment_panel.complete(EQUIPMENT_COMBOS.DIMENSION_MEMBERS)

func _ready() -> void:
	target.configure(self, boss.player)
	add_child(target)
	boss.player.mirror_status = target
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	_create_weapon_support()
	_create_weapon_controllers()
	variety.begin_run()
	variety._hud.hide()
	for id in equipment_panel.ranks:
		var rank := equipment_panel.get_level(id)
		if boss.game.forge.enabled:
			LOADOUT.STATS.apply(self,id,0,rank,0.0,LOADOUT.FORGE.power_for(rank),1.0)
		else:
			_equip_classic(id,rank)
	arsenal_combo.refresh_equipment()
	if equipment_panel.complete(EQUIPMENT_COMBOS.GROWTH_MEMBERS):
		player.growth_move_multiplier = EQUIPMENT_COMBOS.MOVE_MULTIPLIER
		player.growth_heal_multiplier = EQUIPMENT_COMBOS.HEAL_MULTIPLIER

func _equip_classic(id: String, rank: int) -> void:
	match id:
		"speed_up": player.speed_up(player.SPEED_CARD_BONUS * rank)
		"pickup_up": player.pick_up_upgrade(pow(player.PICKUP_CARD_SCALE,rank))
		"axe_up":
			LOADOUT._restore_classic(self,id,rank)
			# The original axe grows by the hero level at each acquisition.
			hand_weapon.weapon_demage = boss.game.hand_weapon.weapon_demage
			hand_weapon.max_speed = boss.game.hand_weapon.max_speed
		"circle_up":
			circle_weapon.current_level = boss.game.circle_weapon.current_level
			LOADOUT._restore_classic(self,id,rank)
		_: LOADOUT._restore_classic(self,id,rank)

func _physics_process(delta: float) -> void:
	if _closed or not boss.vulnerable(): return
	player.sync()
	player._tick_regen(delta)

func close() -> void:
	if _closed: return
	_closed = true
	if is_instance_valid(summons): summons.clear_combat_effects()
	if is_instance_valid(arcane_weapons): arcane_weapons.clear_combat_effects()
	variety._running = false
	if is_instance_valid(boss.player) and boss.player.mirror_status == target:
		boss.player.mirror_status = null
	target.close()
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	queue_free()
