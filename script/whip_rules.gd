extends RefCounted
## Stateless rules for the three whips. Positions are a snapshot of live targets.
## The caller owns damage, immunity, timers and hit deduplication between frames.

const CHARGE_DISTANCE := 62.0
const GRIP_OFFSET := 17.0
const CHARGE_DAMAGE := 1.50
const CHARGE_REACH := 1.45
const STUN_SECONDS := 1.0
const SHOCK_GRACE := 0.5
const CHAIN_RADIUS := 78
const CHARGED_RADIUS := 108
const SUMMON_PERIOD := 8.0
const SUMMON_HITS := [0.66, 1.14, 1.62, 2.46, 3.54]


static func stats(kind: String, level: int, charged: bool = false) -> Dictionary:
	var step := clampi(level, 1, 5) - 1
	var result := {
		"damage": 0, "reach": 0, "stun_limit": 0, "stun_seconds": 0.0,
		"root_seconds": 0.0, "half_width": 0, "chain_radius": 0,
	}
	match kind:
		"light":
			result.damage = 38 + 11 * step
			result.reach = 154 + 19 * step
		"bolt":
			result.damage = roundi((40 + 12 * step) * (CHARGE_DAMAGE if charged else 1.0))
			result.reach = roundi((154 + 19 * step) * (CHARGE_REACH if charged else 1.0))
			result.stun_limit = 2 + step
			result.stun_seconds = STUN_SECONDS
			result.chain_radius = CHARGED_RADIUS if charged else CHAIN_RADIUS
		"thorn":
			result.damage = 32 + 12 * step
			result.reach = 194 + 22 * step
			result.half_width = 26 + 10 * step
			result.root_seconds = 0.9 + 0.3 * step
		_:
			return {}
	return result


## Check active grids only. The interior also charges a swing.
static func near_grid(point: Vector2, bounds: Rect2, circle: bool) -> bool:
	var rect := bounds.abs()
	if circle:
		var radius := rect.size.x * 0.5 + CHARGE_DISTANCE
		return point.distance_squared_to(rect.get_center()) <= radius * radius
	var nearest := point.clamp(rect.position, rect.end)
	return point.distance_squared_to(nearest) <= CHARGE_DISTANCE * CHARGE_DISTANCE


## Origin is the wielder's center. A direct contact must start every chain.
## Maintain each candidate's best link to any struck target in O(N * stun_limit).
static func lightning_targets(
		origin: Vector2, direction: Vector2, positions: PackedVector2Array,
		level: int, charged: bool = false, actual_reach := -1.0) -> PackedInt32Array:
	var hits := PackedInt32Array()
	if positions.is_empty() or direction.is_zero_approx():
		return hits
	var axis := direction.normalized()
	var grip := origin + axis * GRIP_OFFSET
	var data := stats("bolt", level, charged)
	var reach: float = data.reach if actual_reach < 0 else actual_reach
	var jump_sq: float = data.chain_radius * data.chain_radius
	var reach_sq := (reach + 22.0) * (reach + 22.0)
	var slope := 0.39 if charged else 0.28
	var direct := PackedFloat64Array()
	var closest := PackedFloat64Array()
	direct.resize(positions.size())
	closest.resize(positions.size())
	direct.fill(INF)
	closest.fill(INF)
	var first := -1
	var best_score := INF
	var farthest := -1.0
	for i in positions.size():
		var offset := positions[i] - grip
		var along := axis.dot(offset)
		var across := absf(axis.cross(offset))
		if along < -GRIP_OFFSET - 13.0 or along > reach + 13.0:
			continue
		if across > 23.0 + maxf(0.0, along) * slope:
			continue
		var score := across * 0.8 + absf(along - reach * 0.7) * 0.18
		direct[i] = score
		var distance_sq := offset.length_squared()
		var better := score < best_score
		if charged:
			better = distance_sq > farthest or (distance_sq == farthest and better)
		if better:
			first = i
			best_score = score
			farthest = distance_sq
	if first < 0:
		return hits

	hits.append(first)
	while hits.size() < data.stun_limit:
		var last := hits[-1]
		closest[last] = -1.0
		var next := -1
		var fallback := -1
		best_score = INF
		var max_gap := jump_sq
		for i in positions.size():
			if closest[i] < 0.0:
				continue
			if direct[i] < best_score:
				best_score = direct[i]
				fallback = i
			if positions[i].distance_squared_to(grip) > reach_sq:
				continue
			closest[i] = minf(closest[i], positions[i].distance_squared_to(positions[last]))
			if closest[i] <= max_gap:
				max_gap = closest[i]
				next = i
		# A disconnected target still inside the sweep can start a new chain.
		if next < 0:
			next = fallback
		if next < 0:
			break
		hits.append(next)
	return hits


## Front distances are in world pixels along the cast direction, not fractions.
## Clear the caller's seen set once per new wave, never between frames of a wave.
static func thorn_targets(
		origin: Vector2, direction: Vector2, positions: PackedVector2Array,
		level: int, previous_front: float, current_front: float, actual_reach := -1.0) -> PackedInt32Array:
	var hits := PackedInt32Array()
	if positions.is_empty() or direction.is_zero_approx() or current_front < previous_front:
		return hits
	var data := stats("thorn", level)
	var axis := direction.normalized()
	var reach: float = data.reach if actual_reach < 0 else actual_reach
	var start := clampf(previous_front, 0.0, reach) - 18.0
	var end := clampf(current_front, 0.0, reach) + 6.0
	var radius: float = data.half_width + 6.0
	for i in positions.size():
		var offset := positions[i] - origin
		var along := axis.dot(offset)
		if along >= start and along <= end and absf(axis.cross(offset)) <= radius:
			hits.append(i)
	return hits
