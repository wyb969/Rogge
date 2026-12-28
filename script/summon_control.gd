extends RefCounted
## Shared authority for one Atlas arm and the Bastion's aggro.
## No group searches, bodies or effect nodes are allocated per target or tick.
## Actors keep their normal damage/death APIs, including duel stance transitions.

# Only the grabbed actor needs pose and collision ownership. Disconnect both
# ends on release, including synchronous teardown from a lethal trial strike.
class Grip:
	var actor: Node2D
	var owner: Node2D
	var art: Node2D
	var angle: float
	var layer: int
	var excepted: CharacterBody2D

	func attach(target: Node2D, controller: Node2D, visual: Node2D) -> void:
		actor = target
		owner = controller
		art = visual
		angle = art.rotation
		layer = art.z_index
		art.z_index = maxi(layer, 12)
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

	func detach() -> void:
		if is_instance_valid(owner) and owner.tree_exiting.is_connected(detach):
			owner.tree_exiting.disconnect(detach)
		if is_instance_valid(art):
			art.rotation = angle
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

static func move_held(target: Node2D, pos: Vector2, tilt := 0.0) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion() or not pos.is_finite(): return
	var grip: Grip = target.get(&"summon_grip")
	if grip == null: return
	target._summon_place(pos)
	if target.summon_grip == grip and is_instance_valid(grip.art): grip.art.rotation = grip.angle + tilt

static func release(target: Node2D, controller: Node2D) -> void:
	if is_instance_valid(target) and target.get(&"summon_grabber") == controller and controller != null:
		target.summon_grip.detach()

static func taunt(target: Node2D, controller: Node2D, shred: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(controller) or target.is_queued_for_deletion(): return
	if not "summon_taunter" in target: return
	if target.summon_taunter != controller:
		target.summon_taunter = controller
		if target.has_method("_begin_taunt"): target._begin_taunt()
	target.summon_shred = clampf(shred, 0.0, 1.0)

static func clear_taunt(target: Node2D, controller: Node2D) -> void:
	if is_instance_valid(target) and controller != null and target.get(&"summon_taunter") == controller:
		target.summon_shred = 0.0
		target.summon_taunter = null
