extends RefCounted
## One instance per run. The original inventory stays intact while a fight
## uses the remaining cards. No drafting, upgrade rewards or forge purchases.
const FORGE := preload("res://script/forge_inventory.gd")
const STATS := FORGE.STATS
const SCHOOL := preload("res://script/theme_skill_school.gd")
const DIMENSION := preload("res://script/dimension_lab.gd")

var stolen: Array[Dictionary] = []
var _last: Array = []
var _cards: Array[Dictionary] = []
var _speed := 0.0
var _pickup := 0.0
var _growth_remainder := 0
var _crit_progress := 0
var _ignition_left := 0.0

func _draw(ids: Array) -> Array:
	# Dash counters work without weapons, so even the only gun is eligible.
	var count := ceili(ids.size() / 2.0)
	if count == ids.size(): return ids
	var taken: Array
	for attempt in 8:
		ids.shuffle()
		taken = ids.slice(0,count)
		if taken.size() != _last.size() or not taken.all(_last.has): return taken
	# Bounded fallback even if the random rolls repeatedly give the same set.
	taken[0] = ids[count]
	return taken

func split(game: Node) -> void:
	restore(game)
	var gear: Node = game.equipment_panel
	var ids: Array = gear.EQUIP_DEFS.keys().filter(func(id): return gear.get_level(id)>0)
	if ids.is_empty(): return
	_last = _draw(ids)
	_speed = game.player.SPEED
	_pickup = game.player.pickup_range
	_growth_remainder = game._growth_xp_tenths
	_crit_progress = game.player.awakened_crits
	_ignition_left = game.variety.wildfire.ignite_left
	for id in _last:
		stolen.append({"id":id,"level":gear.get_level(id)})
	if game.forge.enabled:
		_cards = game.forge.cards
		game.forge.cards = _cards.filter(func(card): return card.id not in _last)
	gear.set_borrowed_slots(_last)
	for item in stolen:
		var rank: int = item.level
		if item.id == "pickup_up" and not game.forge.enabled:
			# Classic picks compound, whereas the forge adds rank increments.
			game.player.pick_up_upgrade(1.0 / pow(game.player.PICKUP_CARD_SCALE,rank))
		else:
			var power := FORGE.power_for(rank) if game.forge.enabled else float(rank)
			STATS.apply(game,item.id,rank,0,power,0.0)
	_refresh(game)

func restore(game: Node) -> void:
	if stolen.is_empty(): return
	if game.forge.enabled:
		game.forge.cards = _cards
		_cards = []
	game.equipment_panel.set_borrowed_slots([])
	for item in stolen:
		var id: String = item.id
		var rank: int = item.level
		if game.forge.enabled:
			STATS.apply(game,id,0,rank,0.0,FORGE.power_for(rank),1.0)
		else:
			_restore_classic(game,id,rank)
	# Do not accumulate rounding error or lose permanent rest bonuses on retry.
	game.player.SPEED = _speed
	game.player.pickup_range = _pickup
	game.player.pick_shape.shape.radius = _pickup
	game.player.awakened_crits = _crit_progress
	game.variety.wildfire.ignite_left = _ignition_left
	_refresh(game)
	game._growth_xp_tenths = _growth_remainder
	stolen = []

static func _refresh(game: Node) -> void:
	game.arsenal_combo.refresh_equipment()
	game._refresh_growth_combo()
	# The trial has just cleared the effect container. A retained drone
	# must return on the first live tick, without waiting a full respawn.
	var drones: Node = game.drone_controller
	if drones.level > 0 and drones.active_drones.all(func(d): return not is_instance_valid(d) or d.is_queued_for_deletion()):
		drones.active_drones.clear()
		drones.summon_timer = 0.0

static func _restore_classic(game: Node, id: String, rank: int) -> void:
	# Practice runs use the original controller formulas. Replaying the game's
	# upgrade handler would issue rewards and increase the next wave's threat.
	if id in preload("res://script/summon_stats.gd").IDS:
		game.summons.set_forged_stats(id,rank,game.summons.stats_for(id,rank))
		return
	if STATS.PASSIVES.has(id):
		game.player.set(STATS.PASSIVES[id],rank)
	elif STATS.SINGLE_SPELLS.has(id):
		var spell: Node = game.get(STATS.SINGLE_SPELLS[id])
		for i in rank: spell.upgrade()
	elif id in SCHOOL.DRAGON or id in SCHOOL.POCKET or id in DIMENSION.IDS:
		var owner: Node = game.turtle_school if id in SCHOOL.DRAGON else game.pocket_school
		if id in DIMENSION.IDS: owner = game.dimension_lab
		owner.set_forged_stats(id,rank,owner.stats_for(id,rank))
	else:
		var group := STATS._weapon_group(game,id)
		if group != null:
			for i in rank: group.upgrade(id)
			return
		match id:
			"axe_up":
				# Unequipping kept the attack value earned at each past level.
				game.hand_weapon.handle_level_up(game.current_level)
				game.hand_weapon.level = rank
			"circle_up":
				var book: Node = game.circle_weapon
				book.card_level = rank - 1
				book.handle_level_up(book.current_level)
			"gun_up":
				for i in rank: game.gun_weapon.upgrade()
			"drone_up":
				game.drone_controller.level = rank - 1
				game.drone_controller.upgrade()
			"freeze_up": game.freeze_controller.level = rank
			"molotov_up": game.molotov_controller.level = rank
			"wind_emblem","echo_ember":
				for i in rank: game.variety.upgrade(id)
