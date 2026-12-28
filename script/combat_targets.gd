extends Node


class Entry:
	extends RefCounted
	var actor: Node2D
	var health_field: StringName
	var death_field: StringName

# Keep actor references in the same order as _entries. Spatial rejects cost a
# single position read, with no per-target RefCounted metadata access. The
# synchronous node_removed handler unlinks an actor before it can be freed.
var _actors: Array[Node2D] = []
var _entries: Array[Entry] = []
var _slots: = {}
var queries: = 0
var candidates_examined: = 0

func _ready() -> void :
	get_tree().node_added.connect(_added)
	get_tree().node_removed.connect(_removed)

func _added(node: Node) -> void :
	if not node is Node2D or not (node.has_method("apply_hit") or node.has_method("get_hit")): return
	var entry: = Entry.new()
	entry.actor = node
	entry.health_field = &"boss_current_health" if "boss_current_health" in node else (&"health" if "health" in node else &"")
	for flag in [&"_death_started", &"is_dying", &"is_dead", &"is_death"]:
		if flag in node:
			entry.death_field = flag
			break
	_slots[node.get_instance_id()] = _entries.size()
	_entries.append(entry)
	_actors.append(node)

func _removed(node: Node) -> void :
	var id: = node.get_instance_id()
	if not _slots.has(id): return
	var index: int = _slots[id]
	var last: Entry = _entries.back()
	_entries[index] = last
	_slots[last.actor.get_instance_id()] = index
	_actors[index] = last.actor
	_actors.pop_back()
	_entries.pop_back()
	_slots.erase(id)

func _live(entry: Entry, group: StringName) -> bool:
	var actor: = entry.actor
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_in_group(group): return false
	if entry.death_field != &"" and actor.get(entry.death_field): return false
	return entry.health_field == &"" or float(actor.get(entry.health_field)) > 0

func nearest(origin: Vector2, distance_squared: float = INF, excluded: Dictionary = {}, group: StringName = &"EnemyGroup") -> Node2D:
	queries += 1
	candidates_examined += _entries.size()
	var best: Node2D
	for i in _actors.size():
		var actor := _actors[i]
		var distance := origin.distance_squared_to(actor.global_position)
		if distance >= distance_squared: continue
		if not _live(_entries[i], group) or excluded.has(actor): continue
		distance_squared = distance
		best = actor
	return best

# A stolen weapon has one opposing body. Never add the player's proxy to
# EnemyGroup, even temporarily: both sets of weapons run in the same frame.
const MIRROR_LAYER := 1 << 20

func _group_for(owner: Node) -> StringName:
	return &"mirror_target" if owner != null and owner.has_meta(&"mirror_target") else &"EnemyGroup"

func target_mask(owner: Node, normal: int) -> int:
	return MIRROR_LAYER if _group_for(owner) == &"mirror_target" else normal

func accepts(actor: Node, owner: Node) -> bool:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion(): return false
	var group := _group_for(owner)
	return actor.is_in_group(group) and (group == &"EnemyGroup" or actor == owner.get_meta(group))

func nearest_for(owner: Node, origin: Vector2, distance_squared: float = INF, excluded: Dictionary = {}) -> Node2D:
	if _group_for(owner) == &"EnemyGroup": return nearest(origin, distance_squared, excluded)
	var actor: Node2D = owner.get_meta(&"mirror_target")
	if not accepts(actor, owner) or excluded.has(actor) or actor.health <= 0: return null
	return actor if origin.distance_squared_to(actor.global_position) < distance_squared else null

# Casting needs an in-range target in this run, including the exact radius.
func nearest_hittable(origin: Vector2, radius_squared: float, owner: Node, excluded: Dictionary = {}) -> Node2D:
	var group := _group_for(owner)
	queries += 1
	candidates_examined += _entries.size()
	var best: Node2D
	for i in _actors.size():
		var actor := _actors[i]
		var distance := origin.distance_squared_to(actor.global_position)
		if distance > radius_squared or (best != null and distance == radius_squared): continue
		if not _live(_entries[i], group) or excluded.has(actor) or not owner.is_ancestor_of(actor): continue
		if not actor.has_method("apply_hit") or (actor.has_method("vulnerable") and not actor.vulnerable()): continue
		best = actor
		radius_squared = distance
	return best

func nearest_visible(origin: Vector2, radius_squared: float, limit: int, owner: Node, rect: Rect2, canvas: Transform2D) -> Array[Node2D]:
	var group := _group_for(owner)
	queries += 1
	candidates_examined += _entries.size()
	var result: Array[Node2D] = []
	var distances := PackedFloat64Array()
	var cutoff := INF
	if limit <= 0: return result
	for i in _actors.size():
		var actor := _actors[i]
		var position := actor.global_position
		var distance := origin.distance_squared_to(position)
		if distance > radius_squared or distance >= cutoff or not rect.has_point(canvas * position): continue
		if not _live(_entries[i], group) or not owner.is_ancestor_of(actor) or not actor.has_method("apply_hit"): continue

		# Only live, visible targets can tighten the cutoff. Keep earlier
		# entries on equal distance, including the exact outer radius.
		if result.size() == limit:
			result.pop_back()
			distances.resize(limit - 1)
		var at := distances.bsearch(distance, false)
		result.insert(at, actor)
		distances.insert(at, distance)
		if result.size() == limit:
			cutoff = distances[limit - 1]
	return result

func tracked_count() -> int:
	return _entries.size()

func in_radius(origin: Vector2, radius_squared: float, owner: Node) -> Array[Node2D]:
	var group := _group_for(owner)
	queries += 1
	candidates_examined += _entries.size()
	var result: Array[Node2D] = []
	for i in _actors.size():
		var actor := _actors[i]
		if origin.distance_squared_to(actor.global_position) > radius_squared: continue
		if _live(_entries[i], group) and owner.is_ancestor_of(actor) and actor.has_method("apply_hit"):
			result.append(actor)
	return result

func fill_in_bounds(bounds: Rect2, owner: Node, result: Array[Node2D]) -> void :
	var group := _group_for(owner)
	queries += 1
	candidates_examined += _entries.size()
	for i in _actors.size():
		var actor := _actors[i]
		if not bounds.has_point(actor.global_position): continue
		if _live(_entries[i], group) and owner.is_ancestor_of(actor) and actor.has_method("apply_hit"):
			result.append(actor)

func fill_in_radius(origin: Vector2, radius_squared: float, owner: Node, result: Array[Node2D]) -> void :
	var group := _group_for(owner)
	queries += 1
	candidates_examined += _entries.size()
	for i in _actors.size():
		var actor := _actors[i]
		if origin.distance_squared_to(actor.global_position) > radius_squared: continue
		if _live(_entries[i], group) and (owner == null or owner.is_ancestor_of(actor)):
			result.append(actor)
