extends Node2D

const TILES := preload("res://script/terrain_tiles.gd")
const PERIOD := 0.5
const WARNING := 0.75
const LIVE := 0.32
const CHAIN_RADIUS := 42.0
const MAX_ACTORS := 512
const MAX_ZAPS := 64
const MAX_LINKS := 128
const FOOT := Vector2(0,12)
const ZONE_COUNT := 4
const ESCAPE_GRACE := 0.5
const STUN_SECONDS := 1.0
const ZAP_VISUAL := preload("res://script/electric_zap_visual.gd")
const ENEMY := ZAP_VISUAL.ENEMY
const BOSS := ZAP_VISUAL.BOSS
var zones: Array[Dictionary] = []
var _explore_at := Vector2.ZERO
var _zap_visual := ZAP_VISUAL.new()
var _rng := RandomNumberGenerator.new()
var _stage := -1
var _running := false
var _clock := 0.0
var _cycle := -1
var _scan_left := 0.0
var _player_ready := 0.0
var _player_hit := false
var _player_at := Vector2.ZERO
var _hit_ids: Dictionary = {}
var _previous: Dictionary = {}
var _ready_ids: Dictionary = {}
var _stunned: Dictionary = {}
var _expired: Array[int] = []
var _zap_by_id: Dictionary = {}
var _targets: Array[Node2D] = []
# Reuse a bounded BFS snapshot. A cell holds only the index of the head
# of its list; removing a discovered neighbour never shifts a crowded array.
var _actors: Array[Node2D] = []
var _positions := PackedVector2Array()
var _buckets: Dictionary = {}
var _next := PackedInt32Array()
var _seeds := PackedByteArray()
var _queue: Array[int] = []
var _batch: Array[Node2D] = []
var _next_previous: Dictionary = {}
var _next_ready: Dictionary = {}
var _zaps: Array[Dictionary] = []
var _links: Array[Vector4] = []
var _link_until := PackedFloat64Array()
var _overlay_tick := -1
var _overlay: ZapOverlay
var _had_overlay := false
var _link_lines := PackedVector2Array()
var _tiles := PackedInt32Array()
var _audio := preload("res://script/terrain_audio.gd").new(
	preload("res://assest/sounds/terrain_electric.wav"),
	preload("res://assest/sounds/terrain_electric_player.wav"), -11.0)
var audio_events: int:
	get: return _audio.events
var scans := 0
var last_batch := 0
@onready var weather: Node = get_parent()
@onready var game: Node = weather.get_parent()

class ZapOverlay extends Node2D:
	var grid: Node2D
	func _draw() -> void: grid.draw_zaps(self)

func _ready() -> void:
	z_index = -7
	add_child(_audio)
	_rng.randomize()
	_tiles.resize(ZONE_COUNT)
	_actors.resize(MAX_ACTORS)
	_positions.resize(MAX_ACTORS)
	_next.resize(MAX_ACTORS)
	_seeds.resize(MAX_ACTORS)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay = ZapOverlay.new()
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_overlay.grid = self
	_overlay.z_index = 25
	add_child(_overlay)
	stop()

func reset_run() -> void:
	stop()
	zones.clear()
	_stage = -1

func stop() -> void:
	for key in _stunned:
		var actor = _stunned[key]
		if is_instance_valid(actor): actor.electric_stun_left = 0
	_stunned.clear()
	_running = false
	_clock = 0
	_cycle = -1
	_scan_left = 0
	_player_ready = 0
	_player_hit = false
	_hit_ids.clear()
	_ready_ids.clear()
	_previous.clear()
	_targets.clear()
	_actors.fill(null)
	_next_previous.clear()
	_next_ready.clear()
	_expired.clear()
	_batch.clear()
	_queue.clear()
	_buckets.clear()
	for zap in _zaps: _restore_zap(zap)
	_zaps.clear()
	_audio.reset()
	_links.clear()
	_link_until.clear()
	_overlay_tick = -1
	_had_overlay = false
	_tiles.fill(-1)
	hide()
	queue_redraw()
	if _overlay != null: _overlay.queue_redraw()

func make_zone(bounds: Rect2, circle: bool, armed_at: float = 0) -> Dictionary:
	return {"bounds":bounds,"circle":circle,"armed_at":armed_at}

func _new_zone(origin: Vector2, index: int, heading: Vector2 = Vector2.ZERO) -> Dictionary:
	var circle := _rng.randf()<0.5
	var width := _rng.randf_range(76,108)
	var size := Vector2(width,width if circle else _rng.randf_range(70,108))
	var angle := TAU*float(index)/ZONE_COUNT+_rng.randf_range(-0.28,0.28)
	if not heading.is_zero_approx(): angle = heading.angle()+_rng.randf_range(-1.3,1.3)
	var direction := Vector2.from_angle(angle)
	var center := origin+direction*_rng.randf_range(150,220)
	var rect := Rect2(center-size*0.5,size)
	for attempt in 24:
		var blocked := rect.grow(65).has_point(origin)
		for j in zones.size():
			if j!=index and rect.grow(16).intersects(zones[j].bounds): blocked = true
		if not blocked: return make_zone(rect,circle,_clock+WARNING)
		direction = direction.rotated(0.65)
		center = origin+direction*(170+float(attempt/8)*55)
		rect.position = center-size*0.5
	# Keep the original offscreen slot if no safe placement is available.
	return zones[index] if index<zones.size() else make_zone(Rect2(origin+Vector2(350+index*150,0),size),circle,_clock+WARNING)

func _layout(origin: Vector2) -> void:
	zones.clear()
	for i in ZONE_COUNT: zones.append(_new_zone(origin,i))
	_explore_at = origin

func _refresh_exploration() -> void:
	var at: Vector2 = game.player.global_position
	if at.distance_squared_to(_explore_at)<64.0*64.0: return
	var heading := (at-_explore_at).normalized()
	_explore_at = at
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse()*get_viewport().get_visible_rect()
	view = view.grow(90)
	for i in zones.size():
		var bounds: Rect2 = zones[i].bounds
		# Existing visible terrain never slides with the player or disappears under actors.
		if bounds.get_center().distance_squared_to(at)<420.0*420.0 or view.intersects(bounds): continue
		zones[i] = _new_zone(at,i,heading)
		queue_redraw()

func practice_zone(origin: Vector2) -> void:
	# The first fight must show charging without a random grid killing the targets.
	_stage = weather.stage
	_explore_at = origin
	zones.clear()
	for offset in [Vector2(-90,0), Vector2(15,-185), Vector2(15,185), Vector2(400,0)]:
		zones.append(make_zone(Rect2(origin + offset - Vector2(45,45), Vector2(90,90)), true, WARNING))
	queue_redraw()

# A deployed grid remains a power source during the short gap between pulses.
# Warning tiles and the cached layout of an inactive stage never power a lash.
func whip_source(point: Vector2) -> Variant:
	if not _running or not weather.hazard_enabled(weather.Hazard.ELECTRIC): return null
	for zone in zones:
		if _clock < maxf(WARNING, zone.armed_at): continue
		if preload("res://script/whip_rules.gd").near_grid(point, zone.bounds, zone.circle):
			return zone.bounds.get_center()
	return null

func owns_stun(actor: Node2D) -> bool:
	return _stunned.has(actor.get_instance_id())

func zone_live(zone: Dictionary) -> bool:
	return energized() and _clock>=float(zone.armed_at)

func player_damage() -> float: return 18.0+3.0*maxi(0,weather.stage-1)
func enemy_damage() -> float: return player_damage()*3.0
func phase() -> float: return fposmod(maxf(0,_clock-WARNING),PERIOD)
func energized() -> bool: return _clock>=WARNING and phase()<LIVE

func _crosses(before: Vector2, after: Vector2, live_only: bool = true) -> bool:
	if before.distance_squared_to(after)>300.0*300.0: before = after
	for zone in zones:
		if live_only and not zone_live(zone): continue
		var rect: Rect2 = zone.bounds
		if zone.circle:
			var near := Geometry2D.get_closest_point_to_segment(rect.get_center(),before,after)
			if near.distance_squared_to(rect.get_center())<=pow(rect.size.x*0.5+5,2): return true
			continue
		var bounds := rect.grow(5)
		if bounds.has_point(before) or bounds.has_point(after): return true
		if before==after: continue
		var a := bounds.position
		var b := Vector2(bounds.end.x,bounds.position.y)
		var c := bounds.end
		var d := Vector2(bounds.position.x,bounds.end.y)
		if Geometry2D.segment_intersects_segment(before,after,a,b)!=null or Geometry2D.segment_intersects_segment(before,after,b,c)!=null or Geometry2D.segment_intersects_segment(before,after,c,d)!=null or Geometry2D.segment_intersects_segment(before,after,d,a)!=null: return true
	return false

func _restore_zap(zap: Dictionary) -> void:
	_zap_by_id.erase(zap.id)
	var sprite = zap.profile.sprite
	if not is_instance_valid(sprite): return
	var actor = zap.actor
	if is_instance_valid(actor) and actor is ENEMY and actor.pocket_rolling:
		# A pocket launched during the zap must stay hidden until it lands.
		actor.pocket_sprite_visible = true
	else:
		sprite.show()
	_overlay_tick = -1

# Captives must keep their deformable sprite, and a rolling pocket owns
# its own visibility until landing. Both still receive damage and stun.
func _art_busy(actor: Node2D) -> bool:
	if actor is ENEMY: return actor.pocket_rolling or actor.summon_grip != null
	if actor is BOSS: return actor.summon_grip != null
	return false

func _zap(actor: Node2D, allow_visual := true) -> void:
	if actor.is_queued_for_deletion(): return
	if actor is ENEMY:
		if actor._death_started: return
	elif actor is BOSS:
		# Let the guardian observe each live pulse before it refuses stun.
		if actor.is_dying: return
	elif actor != game.player: return
	actor.apply_electric_stun(STUN_SECONDS)
	if actor.electric_stun_left <= 0: return
	var id := actor.get_instance_id()
	_stunned[id] = actor
	if _zap_by_id.has(id):
		_zap_by_id[id].until = _clock + STUN_SECONDS
		return
	# Full visuals are budgeted separately from stun and damage. Important
	# actors can displace one regular mob even after a chain fills every slot.
	var priority: bool = actor == game.player or actor is BOSS
	if not priority and (not allow_visual or _zaps.size() >= MAX_ZAPS): return
	if _art_busy(actor): return
	var data := _zap_visual.profile(actor)
	if not is_instance_valid(data.sprite) or not data.sprite.visible: return
	if _zaps.size() >= MAX_ZAPS:
		for i in range(_zaps.size()-1,-1,-1):
			if _zaps[i].priority: continue
			_restore_zap(_zaps[i])
			_zaps.remove_at(i)
			break
		if _zaps.size() >= MAX_ZAPS: return
	data.sprite.hide()
	var zap := {"actor":actor,"id":id,"priority":priority,"until":_clock+STUN_SECONDS,"profile":data}
	_zaps.append(zap)
	_zap_by_id[id] = zap
	_overlay_tick = -1

func _touch_player() -> void:
	var p: Node = game.player
	var at: Vector2 = p.global_position+FOOT
	var before := _player_at
	_player_at = at
	if not energized() or _player_hit or _clock<_player_ready or p.movement_locked: return
	if p.is_dash_invulnerable() or p.hurt_lock>0 or p.arsenal_shield_active: return
	if not _crosses(before,at): return
	_player_hit = true
	_player_ready = _clock+STUN_SECONDS+ESCAPE_GRACE # One second paralysis, then half a second escape grace.
	_audio.impact(_clock,true,0)
	p.receive_attack(player_damage())
	if p.player_health>0: _zap(p)

func _scan_enemies() -> void:
	scans += 1
	last_batch = 0
	_targets.clear()
	CombatTargets.fill_in_radius(Vector2.ZERO,INF,game,_targets)
	# Bound work and memory even in synthetic overload; rotate coverage after each cycle.
	var total := _targets.size()
	var count := mini(total,MAX_ACTORS)
	_next_previous.clear()
	_next_ready.clear()
	_queue.clear()
	var offset := (_cycle*MAX_ACTORS)%maxi(total,1) if total>MAX_ACTORS else 0
	var live := energized()
	for i in count:
		var actor := _targets[(i+offset)%total]
		var id := actor.get_instance_id()
		var at := actor.global_position+FOOT
		_actors[i] = actor
		_positions[i] = at
		_next_previous[id] = at
		var ready: float = _ready_ids.get(id,0.0)
		if ready > _clock: _next_ready[id] = ready
		_seeds[i] = 0
		if live and not _hit_ids.has(id) and _clock>=ready and _crosses(_previous.get(id,at),at):
			_seeds[i] = 1
			_queue.append(i)
	var old := _previous
	_previous = _next_previous
	_next_previous = old
	old = _ready_ids
	_ready_ids = _next_ready
	_next_ready = old
	if _queue.is_empty(): return
	# Every seed is already reached. A later neighbour can serve as a bridge
	# even during its cooldown, matching the original transitive chain.
	_buckets.clear()
	for i in count:
		if _seeds[i]: continue
		var key := Vector2i((_positions[i]/CHAIN_RADIUS).floor())
		_next[i] = _buckets.get(key,-1)
		_buckets[key] = i
	var head := 0
	while head < _queue.size() and not _buckets.is_empty():
		var index := _queue[head]
		head += 1
		var cell := Vector2i((_positions[index]/CHAIN_RADIUS).floor())
		for y in range(-1,2):
			for x in range(-1,2):
				var key := cell+Vector2i(x,y)
				var neighbor: int = _buckets.get(key,-1)
				var previous := -1
				while neighbor >= 0:
					var following := _next[neighbor]
					if _positions[index].distance_squared_to(_positions[neighbor]) <= CHAIN_RADIUS*CHAIN_RADIUS:
						_queue.append(neighbor)
						if previous >= 0: _next[previous] = following
						elif following >= 0: _buckets[key] = following
						else: _buckets.erase(key)
						if _links.size()<MAX_LINKS:
							var a := _positions[index]-FOOT
							var b := _positions[neighbor]-FOOT
							_links.append(Vector4(a.x,a.y,b.x,b.y))
							_link_until.append(_clock+0.25)
							_overlay_tick = -1
					else:
						previous = neighbor
					neighbor = following
	_batch.clear()
	for index in _queue:
		var actor := _actors[index]
		var id := actor.get_instance_id()
		if _hit_ids.has(id) or _ready_ids.has(id): continue
		_hit_ids[id] = true
		_ready_ids[id] = _clock+PERIOD
		_batch.append(actor)
	last_batch = _batch.size()
	_audio.impact(_clock,false,last_batch)
	var view := _visible_world().grow(80)
	var crowded := _zaps.size()+last_batch > MAX_ZAPS
	if not weather.surface.active(): return
	var hit := {"damage":enemy_damage(),"direction":Vector2.ZERO,"effect":"electric_grid","from_status":true,"damage_is_final":true,"terrain_feedback":true,"source":self}
	for actor in _batch:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion(): continue
		actor.apply_hit(hit)
		# Death callbacks can end a wave, switch hazards or clear the arena.
		if not _running or not weather.surface.active(): break
		if is_instance_valid(actor): _zap(actor,not crowded or view.has_point(actor.global_position))

func _visible_world() -> Rect2:
	return get_viewport().get_canvas_transform().affine_inverse()*get_viewport().get_visible_rect()

func _physics_process(delta: float) -> void:
	# Pause freezes pulses; stage-hazard/lifecycle changes cancel owned effects.
	if get_tree().paused: return
	if not weather.hazard_enabled(weather.Hazard.ELECTRIC):
		if _running: stop()
		return
	if not _running or _stage!=weather.stage:
		stop()
		if zones.is_empty() or _stage!=weather.stage: _layout(game.player.global_position)
		else:
			for zone in zones: zone.armed_at = WARNING
			_explore_at = game.player.global_position
		_stage = weather.stage
		_running = true
		_player_at = game.player.global_position+FOOT
		show()
	_clock += maxf(delta,0)
	var cycle := int(maxf(0,_clock-WARNING)/PERIOD)
	if cycle!=_cycle:
		_cycle = cycle
		_hit_ids.clear()
		_player_hit = false
	_refresh_exploration()
	_touch_player()
	if not _running: return
	for i in range(_zaps.size()-1,-1,-1):
		var actor = _zaps[i].actor
		if _zaps[i].until<=_clock or not is_instance_valid(actor) or actor.is_queued_for_deletion() \
				or actor.electric_stun_left<=0 or (actor is BOSS and actor.is_dying) or _art_busy(actor):
			_restore_zap(_zaps[i])
			_zaps.remove_at(i)
	if not _link_until.is_empty() and _link_until[0] <= _clock:
		for i in range(_links.size()-1,-1,-1):
			if _link_until[i] <= _clock:
				_links.remove_at(i)
				_link_until.remove_at(i)
		_overlay_tick = -1
	_scan_left -= delta
	if _scan_left<=0:
		_scan_left = 0.1
		# The independent cleanup list also includes stunned actors outside
		# the overlay budget. Poll at scan frequency, not each physics tick.
		_expired.clear()
		for id in _stunned:
			var actor = _stunned[id]
			if not is_instance_valid(actor) or actor.electric_stun_left<=0: _expired.append(id)
		for id in _expired: _stunned.erase(id)
		if energized(): _scan_enemies()
		else: _previous.clear()
	if not _running: return
	var changed := false
	for i in zones.size():
		var frame := _tile(zones[i])
		if i >= _tiles.size() or _tiles[i] != frame:
			if i < _tiles.size(): _tiles[i] = frame
			changed = true
	if changed: queue_redraw()
	var has_overlay := not _links.is_empty() or not _zaps.is_empty()
	var tick := floori(_clock * ZAP_VISUAL.FRAMES)
	if has_overlay != _had_overlay or (has_overlay and tick != _overlay_tick):
		_overlay_tick = tick
		_overlay.queue_redraw()
	_had_overlay = has_overlay

func _tile(zone: Dictionary) -> int:
	var base := 32 if zone.circle else 48
	var remaining := maxf(WARNING, float(zone.armed_at)) - _clock
	if remaining > 0.0: return base + TILES.step(remaining, WARNING, 4)
	var tick := phase()
	if tick < LIVE: return base + 4 + TILES.step(LIVE - tick, LIVE, 8)
	return base + 12 + TILES.step(PERIOD - tick, PERIOD - LIVE, 4)

func _draw() -> void:
	if not _running: return
	for zone in zones:
		var rect: Rect2 = zone.bounds
		TILES.stamp(self, _tile(zone), rect.get_center(), rect.size / TILES.GRID_SPAN)

func draw_zaps(canvas: Node2D) -> void:
	var view := _visible_world()
	if not _links.is_empty():
		var link_bounds := view.grow(CHAIN_RADIUS+5.0)
		var bend := Vector2(sin(_clock*80)*4,cos(_clock*65)*4)
		_link_lines.resize(_links.size()*4)
		var n := 0
		for link in _links:
			var a := Vector2(link.x,link.y)
			if not link_bounds.has_point(a): continue
			var b := Vector2(link.z,link.w)
			var mid := (a+b)*0.5+bend
			_link_lines[n] = a
			_link_lines[n+1] = mid
			_link_lines[n+2] = mid
			_link_lines[n+3] = b
			n += 4
		if n > 0:
			_link_lines.resize(n)
			canvas.draw_multiline(_link_lines, Color("#169fffd4"), 4)
			canvas.draw_multiline(_link_lines,GamePalette.HIT_FLASH_WHITE,1.2)
	var bounds := view.grow(96)
	for zap in _zaps:
		var actor = zap.actor
		if not is_instance_valid(actor) or actor.electric_stun_left <= 0: continue
		if not zap.priority and not bounds.has_point(actor.global_position): continue
		_zap_visual.draw(canvas,actor,zap.profile,_clock)
