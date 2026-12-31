extends RefCounted
## Shared authority for one Atlas arm and the Bastion's aggro.
## No group searches, bodies or effect nodes are allocated per target or tick.
## Actors keep their normal damage/death APIs, including duel stance transitions.

# One grid per captive sprite. Replace only its quad during the draw signal
# so the actor keeps its material, animation frame, tint and visibility rules.
class ElasticSkin:
	const ART := preload("res://script/summon_art.gd")
	const N := 8
	const ROW := N + 1
	var sprite: Sprite2D
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	static var indices := PackedInt32Array()
	var bend := 0.0
	var colors := PackedColorArray([Color.WHITE])
	var axis := Vector2.DOWN
	var force := 0.0
	var stroke := -1
	var age := -1.0
	var rest := Vector2.ONE
	var rest_basis: Transform2D

	func _init(body: Sprite2D) -> void:
		sprite = body
		rest_basis = Transform2D(body.rotation, Vector2.ONE, body.skew, Vector2.ZERO)
		points.resize(ROW * ROW)
		uv.resize(ROW * ROW)
		if indices.is_empty():
			for y in N:
				for x in N:
					var i := y * ROW + x
					indices.append_array(PackedInt32Array([i, i+1, i+ROW, i+1, i+ROW+1, i+ROW]))
		sprite.draw.connect(paint)

	func deform(strain: float, direction: Vector2, curve: float, clock := -1.0, size := Vector2.ONE) -> void:
		age = clock
		stroke = ART.crossing(age) if not is_zero_approx(size.x * size.y) else -1
		rest = size
		force = strain
		axis = direction
		bend = curve
		sprite.queue_redraw()

	func restore() -> void:
		if not is_instance_valid(sprite): return
		sprite.draw.disconnect(paint)
		sprite.queue_redraw()

	func build_grid() -> void:
		var rect := sprite.get_rect()
		var tex_size := sprite.texture.get_size()
		var cell := tex_size / Vector2(sprite.hframes, sprite.vframes)
		var src := Vector2(sprite.frame_coords) * cell
		var across := axis.orthogonal()
		var half := rect.size * 0.5
		var center := rect.get_center()
		var weight := 0.0
		if stroke == 0:
			weight = smoothstep(0.0, 0.047, age - ART.impact_age(stroke))
		elif stroke > 0:
			weight = smoothstep(0.047, 0.076, age - ART.impact_age(stroke))
		for y in ROW:
			for x in ROW:
				var i := y * ROW + x
				var f := Vector2(x, y) / float(N)
				var texel := f
				if sprite.flip_h: texel.x = 1.0 - texel.x
				if sprite.flip_v: texel.y = 1.0 - texel.y
				uv[i] = (src + Vector2.ONE*0.5 + texel*(cell - Vector2.ONE)) / tex_size
				if weight >= 1.0: continue
				var p := f * 2.0 - Vector2.ONE
				var along := p.dot(axis)
				var side := p.dot(across)
				if force > 0.0:
					# Pinch near the palm. The loose outer mass lags behind it.
					var drag := minf(p.length_squared(), 1.0)
					var bow := 0.47 * bend * minf(1.0, along * along)
					p += force * (across * (bow - 0.30 * side * (1.0 - drag)) - axis * (0.27 * drag + 0.10))
				else:
					# Spill sideways and curl the edges up on the floor.
					var spread := 0.25 * side * maxf(0.0, 1.0 - along * along)
					p -= force * (across * spread + axis * (0.38 - 0.32 * side * side))
				points[i] = center + half * p
		if weight > 0.0: _sweep(rect, weight)

	# Sweep the texture in strips around a flexible spine. The middle row
	# stays in the fist. Rest lengths come from the actor, never its hitbox.
	func _sweep(rect: Rect2, weight: float) -> void:
		var pin := N >> 1
		var step := absf(rest.y) * rect.size.y / N
		var radius := absf(rest.x) * rect.size.x * 0.5
		var inverse := sprite.transform.affine_inverse() * rest_basis
		# Give light minions enough travel for the delayed feet to read at game scale.
		var small := 1.0 - smoothstep(20.0, 64.0, step * N)
		var pose := ART.follow(age, stroke, 0.0)
		var spine := Vector2.ZERO
		var width := radius * 0.9 / sqrt(pose.y)
		var normal := Vector2.from_angle(pose.x)
		# The head turns with the collar. The waist and legs are free to lag.
		for y in pin:
			var neck := Vector2.DOWN.rotated(pose.x) * ((y - pin) * step * (1.0 + 0.18 * (pose.y - 1.0)))
			_strip(y, inverse, neck, width * normal, weight)
		for y in range(pin + 1, ROW):
			var next := ART.follow(age, stroke, float(y - pin) / pin)
			var turn := clampf(next.x - pose.x, -0.51, 0.51) * weight
			next.x = pose.x + turn
			var stretch := (pose.y + next.y) * 0.5
			var length := step * stretch * (1.0 + 0.88 * small * smoothstep(1.1, 1.85, stretch))
			var tangent := Vector2.DOWN.rotated(pose.x + turn * 0.5)
			var reach := radius * (0.9 + 0.12 * float(y - pin) / pin) / sqrt(next.y)
			# A wide corner must not turn inside out at the inner elbow.
			var limit := 0.87 * length / maxf(0.001, 2.0 * absf(sin(turn * 0.5)))
			_strip(y - 1, inverse, spine, minf(width, limit) * normal, weight)
			width = minf(reach, limit)
			spine += tangent * length
			normal = Vector2.from_angle(next.x)
			pose = next
		_strip(N, inverse, spine, width * normal, weight)

	func _strip(row: int, inverse: Transform2D, center: Vector2, span: Vector2, weight: float) -> void:
		var origin := inverse.basis_xform(center) * signf(rest.y)
		var edge := inverse.basis_xform(span) * signf(rest.x)
		for x in ROW:
			var i := row * ROW + x
			var point := origin + edge * (2.0 * x / N - 1.0)
			points[i] = point if weight >= 1.0 else points[i].lerp(point, weight)

	func paint() -> void:
		if (stroke < 0 and absf(force) < 0.01) or sprite.texture == null or sprite.region_enabled: return
		build_grid()
		var item := sprite.get_canvas_item()
		RenderingServer.canvas_item_clear(item)
		RenderingServer.canvas_item_add_triangle_array(item, indices, points, colors, uv,
				PackedInt32Array(), PackedFloat32Array(), sprite.texture.get_rid())


# Only the grabbed actor needs pose and collision ownership. Disconnect both
# ends on release, including synchronous teardown from a lethal trial strike.
class Grip:
	var actor: Node2D
	var owner: Node2D
	var art: Node2D
	var angle: float
	var size: Vector2
	var skew: float
	var layer: int
	var excepted: CharacterBody2D
	var skin: ElasticSkin
	var inspecting := false
	var original_flip := false

	func attach(target: Node2D, controller: Node2D, visual: Node2D) -> void:
		actor = target
		owner = controller
		art = visual
		angle = art.rotation
		size = art.scale
		skew = art.skew
		layer = art.z_index
		art.z_index = maxi(layer, 12)
		if art is Sprite2D and art.texture != null and not art.region_enabled and not art.texture is AtlasTexture:
			skin = ElasticSkin.new(art)
			original_flip = art.flip_h
		# Keep weapon collision intact while allowing the pilot to move through
		# their own captive. Existing duel exceptions belong to the duel.
		var pilot: CharacterBody2D = actor._summon_pilot()
		if is_instance_valid(pilot) and not pilot.get_collision_exceptions().has(actor):
			pilot.add_collision_exception_with(actor)
			excepted = pilot
		actor.summon_grabber = owner
		actor.summon_grip = self
		actor.tree_exiting.connect(detach)
		owner.tree_exiting.connect(detach)

	# Apply strain in the direction of travel, after rotation. Never shear
	# the actor, the hitbox, or the HUD, and never accumulate prior poses.
	func pose(tilt: float, strain: float, axis: float, look: bool, curve: float, age: float) -> void:
		if skin:
			if look and not inspecting:
				if actor.has_method("_face"): actor._face(Vector2.LEFT, false)
				else: art.flip_h = true
			var signs := size.sign()
			skin.deform(strain, Vector2.from_angle(axis - angle - tilt) * signs, curve * signs.x * signs.y, age, size)
		inspecting = look
		if is_zero_approx(strain):
			_relax(tilt)
			return
		var basis := Transform2D(angle + tilt - axis, size, skew, Vector2.ZERO)
		var width := 1.0 / (1.0 + strain) if strain > 0.0 else 1.0 - 0.88 * strain
		basis = basis.scaled(Vector2(1.0 + strain, width)).rotated(axis)
		basis.origin = art.position
		art.transform = basis

	func _relax(tilt: float) -> void:
		# Matrix decomposition can turn a negative X scale into a half turn
		# and a negative Y scale. Restore the rig's original signed axes.
		art.scale = size
		art.skew = skew
		art.rotation = angle + tilt

	func resize(factor: float) -> void:
		# Pocket shrink can start or expire while a mirror holds the hero.
		size *= factor
		art.transform = art.transform.scaled_local(Vector2.ONE * factor)

	func detach() -> void:
		if is_instance_valid(owner) and owner.tree_exiting.is_connected(detach):
			owner.tree_exiting.disconnect(detach)
		if skin:
			skin.restore()
			skin = null
			if is_instance_valid(art): art.flip_h = original_flip
		if is_instance_valid(art):
			_relax(0.0)
			art.z_index = layer
		if not is_instance_valid(actor): return
		if is_instance_valid(excepted): excepted.remove_collision_exception_with(actor)
		if actor.tree_exiting.is_connected(detach): actor.tree_exiting.disconnect(detach)
		actor.summon_grabber = null
		actor.summon_grip = null

static func can_grab(target: Node2D) -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_inside_tree() \
		and target.has_method("_summon_can_grab") and target.summon_grip == null and target._summon_can_grab()

static func try_grab(target: Node2D, controller: Node2D) -> bool:
	if not can_grab(target) or not is_instance_valid(controller) or not controller.is_inside_tree() or controller.is_queued_for_deletion(): return false
	var visual: Node2D = target._summon_capture()
	if not is_instance_valid(visual): return false
	Grip.new().attach(target, controller, visual)
	return true

static func is_held(target: Node2D, controller: Node2D) -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion() and is_instance_valid(controller) and target.get(&"summon_grabber") == controller

static func move_held(target: Node2D, pos: Vector2, tilt := 0.0,
		strain := 0.0, axis := 0.0, look := false, curve := 0.0, age := -1.0) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion() or not pos.is_finite(): return
	var grip: Grip = target.get(&"summon_grip")
	if grip == null: return
	target._summon_place(pos)
	if target.summon_grip == grip and is_instance_valid(grip.art): grip.pose(tilt, strain, axis, look, curve, age)

static func release(target: Node2D, controller: Node2D) -> void:
	if is_instance_valid(target) and target.get(&"summon_grabber") == controller and controller != null:
		target.summon_grip.detach()

static func taunt(target: Node2D, controller: Node2D, shred: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(controller) or target.is_queued_for_deletion(): return
	if not "summon_taunter" in target: return
	if target.has_method("rejects_taunt") and target.rejects_taunt():
		if target.has_method("counter_taunt"): target.counter_taunt(controller,true)
		return
	if target.summon_taunter != controller:
		target.summon_taunter = controller
		if target.has_method("_begin_taunt"): target._begin_taunt()
	target.summon_shred = clampf(shred, 0.0, 1.0)

static func clear_taunt(target: Node2D, controller: Node2D) -> void:
	if is_instance_valid(target) and target.has_method("counter_taunt"):
		target.counter_taunt(controller,false)
	if is_instance_valid(target) and controller != null and target.get(&"summon_taunter") == controller:
		target.summon_shred = 0.0
		target.summon_taunter = null
