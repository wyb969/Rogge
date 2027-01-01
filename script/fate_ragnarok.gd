extends "res://script/inner_demon_loadout.gd"
## Loan one whole equipment slot at a time. The original forge array and HUD
## nodes stay intact for the same restore path as the inner demon and All In.
const INTERVAL := 3.0
const BONUS_PER_RANK := 0.10

var last_card := ""
var last_rank := 0
var _ranks := 0
var _left := 0.0
var _order: Array[String] = []

static func _attack(card: Dictionary) -> bool:
	return card.id in FORGE.STARTER.WEAPONS or card.id in FORGE.OTHER_ATTACKS

static func eligible(game: Node) -> bool:
	return game.forge.enabled and game.forge.cards.size() >= 2 and game.forge.cards.any(_attack)

func active() -> bool:
	return not _cards.is_empty()

func damage_scale() -> float:
	return 1.0 + _ranks * BONUS_PER_RANK

func seconds_left() -> float:
	return _left

func begin(game: Node) -> void:
	if active() or not eligible(game): return
	_cards = game.forge.cards
	# Roll once for the whole encounter. Reserve an autonomous attack if
	# possible, otherwise preserve a manual attack such as Ghost Dash.
	var weapons := _cards.filter(func(card): return FORGE.STARTER.has_auto_attack(card.id))
	if weapons.is_empty(): weapons = _cards.filter(_attack)
	var keep: String = weapons.pick_random().id
	for card in _cards:
		if card.id != keep: _order.append(card.id)
	_order.shuffle()
	_left = INTERVAL
	_speed = game.player.SPEED
	_pickup = game.player.pickup_range

func tick(game: Node, delta: float) -> void:
	if _order.is_empty() or delta <= 0.0: return
	_left -= delta
	while _left <= 0.000001 and not _order.is_empty():
		_remove_one(game)
		_left = 0.0 if _order.is_empty() else _left + INTERVAL

func _remove_one(game: Node) -> void:
	last_card = _order.pop_back()
	last_rank = game.equipment_panel.get_level(last_card)
	_ranks += last_rank
	_remember_progress(game)
	_last.append(last_card)
	stolen.append({"id": last_card, "level": last_rank})
	game.forge.cards = game.forge.cards.filter(func(card): return card.id != last_card)
	game.equipment_panel.set_borrowed_slots(_last)
	# Only retire this card. A stage-wide reset would also erase unrelated
	# casts, enemy attack warnings and incoming projectiles every three seconds.
	STATS.apply(game, last_card, last_rank, 0, FORGE.power_for(last_rank), 0.0)
	game.arsenal_combo.refresh_equipment()
	game._refresh_growth_combo()

func _remember_progress(game: Node) -> void:
	if game.growth_combo_active: _growth_remainder = game._growth_xp_tenths
	if "critical_glasses" not in _last: _crit_progress = game.player.awakened_crits
	if "echo_ember" not in _last: _ignition_left = game.variety.wildfire.ignite_left

func restore(game: Node) -> void:
	if not active(): return
	if not stolen.is_empty():
		_remember_progress(game)
		super(game)
	_cards = []
	_order.clear()
	_last.clear()
	_growth_remainder = 0
	_left = 0.0
	_ranks = 0
	last_card = ""
	last_rank = 0
