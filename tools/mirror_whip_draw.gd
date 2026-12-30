extends "res://script/inner_demon_loadout.gd"
## Test fixture. Keep the real slot split and restoration, replacing only the draw.
var partial := true
func _draw(ids: Array) -> Array:
	var wanted := ["lightning_whip","thorn_whip","pickup_up" if partial else "light_thorn"]
	return ids.filter(func(id): return id in wanted)
