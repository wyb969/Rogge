extends "res://script/inner_demon_loadout.gd"
## Reuse the temporary equipment split used in the inner demon encounter.
## Exclude only the chosen weapon from the split. Restore the original
## card values when the last boss dies or the run ends.
var _keep := ""

func _draw(ids: Array) -> Array:
	return ids.filter(func(id): return id != _keep)

func fuse(game: Node, id: String, rank: int) -> void:
	if not stolen.is_empty(): return
	_keep = id
	var forge: RefCounted = game.forge
	var original: Dictionary = forge._summary(id, forge.cards)
	# Capture ignition before retiring projectiles. The snapshot must
	# preserve the original combat state across a temporary build.
	var ignition: float = game.variety.wildfire.ignite_left
	_retire_attacks(game)
	split(game)
	_ignition_left = ignition
	var upgraded: Dictionary = forge.cards[0].duplicate()
	upgraded.level = rank
	upgraded.tier = FORGE.STYLE.tier_for(rank)
	forge.cards[0] = upgraded
	forge._apply(id, original)

func restore(game: Node) -> void:
	if stolen.is_empty(): return
	var forge: RefCounted = game.forge
	var previous: Dictionary = forge._summary(_keep, forge.cards)
	_retire_attacks(game)
	super(game)
	forge._apply(_keep, previous)
	_keep = ""

static func _retire_attacks(game: Node) -> void:
	game.variety.clear_combat_effects()
	game._idle_chains.clear()
	game.clear_container(game.effect_container)
