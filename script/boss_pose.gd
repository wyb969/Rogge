extends Node

const DESIGN_FRAME_HEIGHT := 48.0
const DESIGN_FOOT_OFFSET := 21.0
const DUEL_STRIDE_SCALE := 1.8
const DUEL_MAX_FPS := 12.0
const FALL_MSEC := 1100.0

var clips: SpriteFrames
var sprite: Sprite2D
var actor: CharacterBody2D
var current: StringName
var elapsed := 0.0
var stride := 40.0
var previous: Vector2
var sampled := false
var hurt_left := 0.0
# Only the slide in the pilot's walk command contributes to their gait.
# A dive ending in recovery, a grab or a knockback can also move the body.
var pilot_travel := Vector2.ZERO
var _fall_start := 0

func setup(host: CharacterBody2D, body: Sprite2D, art: String, zoom: float, foot_y: float) -> void:
	actor = host
	sprite = body
	sprite.material = null
	sprite.modulate = Color.WHITE
	clips = load("res://rogge_art/bosses/%s/animations.tres" % art)
	var neutral := clips.get_frame_texture(&"idle", 0) as AtlasTexture
	sprite.frame = 0
	sprite.texture = neutral.atlas
	sprite.hframes = roundi(neutral.atlas.get_width() / neutral.region.size.x)
	sprite.vframes = roundi(neutral.atlas.get_height() / neutral.region.size.y)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var density := neutral.region.size.y / DESIGN_FRAME_HEIGHT
	sprite.scale = Vector2.ONE * zoom / density
	sprite.offset.y = (foot_y / zoom - DESIGN_FOOT_OFFSET) * density
	stride = 12.0 * zoom * host.scale.x
	host.add_child(self)

func _physics_process(delta: float) -> void:
	var travel := actor.global_position - previous if sampled else Vector2.ZERO
	previous = actor.global_position
	sampled = true
	# The treasure guardian shares this renderer and has no reversal state.
	var duel: Node = actor.get(&"reversal")
	var piloted: bool = duel != null and duel.pilot == actor
	if piloted: travel = pilot_travel
	pilot_travel = Vector2.ZERO
	var action: StringName = actor.pose_action()
	if actor.summon_grip != null and action != &"defeat":
		action = &"idle" if actor.summon_grip.inspecting else &"stun"
	elif piloted and action == &"recover" and travel.length_squared() >= 0.0001:
		# Half-speed recovery still has footfalls. Keep the combat state intact.
		action = &"approach"
	if action == &"approach":
		if travel.length_squared() < 0.0001: action = &"idle"
		elif absf(travel.x) > maxf(0.002, absf(travel.y)*0.12): sprite.flip_h = travel.x < 0
	# Repeated hits already flash and deform the sprite. Replacing every
	# stride with the hurt clip would leave it sliding in a single pose.
	if duel != null and action == &"approach":
		hurt_left = 0.0
	elif hurt_left > 0 and actor.summon_grip == null and action in [&"idle", &"approach", &"recover"]:
		action = &"hurt"
	hurt_left = maxf(0, hurt_left-delta)
	if current != action:
		current = action
		if action == &"defeat": _fall_start = Time.get_ticks_msec()
		# Frame zero is shared with idle. Show a lifted foot on the first step.
		elapsed = 1.0 if duel != null and action == &"approach" else 0.0
	var count := clips.get_frame_count(action)
	if action == &"approach":
		var advance := travel.length() * count / stride
		if duel != null:
			advance = minf(advance / DUEL_STRIDE_SCALE, DUEL_MAX_FPS * delta)
		elapsed += advance
	elif action == &"defeat" and piloted and duel.mode == duel.Mode.LOST:
		# Reach the final frame in real time, then hold it until settlement.
		elapsed = (Time.get_ticks_msec() - _fall_start) * (count - 1) / FALL_MSEC
	else:
		var clip_delta := delta / maxf(Engine.time_scale, 0.005) if action == &"defeat" else delta
		elapsed += clip_delta * clips.get_animation_speed(action)
	var index := floori(elapsed) % count if clips.get_animation_loop(action) else mini(floori(elapsed), count-1)
	var tile := clips.get_frame_texture(action,index) as AtlasTexture
	var cell := Vector2i(tile.region.position / tile.region.size)
	if sprite.frame_coords != cell: sprite.frame_coords = cell
