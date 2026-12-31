extends RefCounted
## A boss-only quality loan. Keep real ranks and UID/order intact so a level-up
## can still scale the axe and books, and no cast, timer or summon is restarted.
var _promoted: Array[String] = []

func active() -> bool:
	return not _promoted.is_empty()

func eligible(game: Node) -> bool:
	var gear: Node = game.equipment_panel
	for id in gear.EQUIP_DEFS:
		var rank: int = gear.get_level(id)
		if id != "dragon_amp" and rank > 0 and (not game.forge.enabled or rank < 9): return true
	return false

func begin(game: Node) -> void:
	if active() or not eligible(game): return
	var gear: Node = game.equipment_panel
	for id in gear.EQUIP_DEFS:
		var rank: int = gear.get_level(id)
		if rank <= 0 or (game.forge.enabled and rank >= 9): continue
		_promoted.append(id)
		game.forge.STATS.set_awakening(game.player, id, rank, true)
	for card in game.forge.cards:
		card.tier = 3
	gear.set_orange_loan(true)

func restore(game: Node) -> void:
	if not active(): return
	var gear: Node = game.equipment_panel
	for id in _promoted:
		var rank: int = gear.get_level(id)
		game.forge.STATS.set_awakening(game.player, id, rank, game.forge.enabled and rank >= 9)
	for card in game.forge.cards:
		card.tier = game.forge.STYLE.tier_for(card.level)
	gear.set_orange_loan(false)
	_promoted.clear()
