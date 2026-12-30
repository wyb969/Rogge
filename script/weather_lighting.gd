extends Node2D
# One lamp, one world-space shaft pass and one decoration batch. No shadow maps.
const RELIEFS := preload("res://script/ground_reliefs.gd")
const LIGHT_RADIUS := 135.0
const MAX_DECOR_SHADOWS := 32
const GLOW := preload("res://script/combat_lighting.gd")
var lamp: PointLight2D
var _glow: Sprite2D
var _shadow_left := 0.0
var _shadow_center := Vector2.INF
var _decor_version := -1
var shafts: Field
var scenery: Field
var shader_material: ShaderMaterial
var sun_amount := 0.0
var rain_amount := 0.0
var decor_shadows_last := 0
var sun_direction := Vector2(0.65, 0.76)
@onready var weather: Node = get_parent()
@onready var game: Node = weather.get_parent()

class Field:
	extends Node2D
	var lighting: Node2D
	var is_scenery := false
	func _draw() -> void:
		if is_scenery: lighting.draw_scenery(self)
		else:
			var bounds: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
			draw_rect(bounds.grow(8), Color.WHITE)

func _ready() -> void:
	lamp = PointLight2D.new()
	lamp.name = "RainLantern"
	lamp.texture = GLOW.glow_texture()
	lamp.texture_scale = LIGHT_RADIUS / 32.0
	lamp.color = GamePalette.WEATHER_LAMP
	lamp.shadow_enabled = false
	lamp.range_z_min = -60
	lamp.range_z_max = 0
	add_child(lamp)
	# WebGL compiles lit variants of every affected material when the first
	# point light appears. A single radial sprite keeps that pass unlit.
	if OS.has_feature("web"): use_canvas_lamp()
	shafts = Field.new()
	shafts.lighting = self
	shafts.z_index = -4 # Under enemies, player and all attack warnings.
	shader_material = ShaderMaterial.new()
	shader_material.shader = preload("res://shaders/weather_shafts.gdshader")
	shader_material.set_shader_parameter("shaft_color", GamePalette.WEATHER_SUN)
	shafts.material = shader_material
	add_child(shafts)
	scenery = Field.new()
	scenery.lighting = self
	scenery.is_scenery = true
	scenery.z_index = -32 # Ground is -50; decoration art is -30.
	add_child(scenery)
	stop()

func use_canvas_lamp() -> void:
	if _glow != null: return
	lamp.enabled = false
	_glow = Sprite2D.new()
	_glow.name = "RainGlow"
	_glow.texture = lamp.texture
	_glow.scale = Vector2.ONE*lamp.texture_scale
	_glow.z_index = -33
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = additive
	_glow.hide()
	add_child(_glow)

func stop() -> void:
	sun_amount = 0
	rain_amount = 0
	lamp.enabled = false
	if _glow != null: _glow.hide()
	_shadow_left = 0.0
	_shadow_center = Vector2.INF
	_decor_version = -1
	decor_shadows_last = 0
	shafts.hide()
	scenery.hide()
	set_process(false)

func sync() -> void:
	if not weather.running:
		stop()
		return
	var old_sun := sun_amount
	var old_rain := rain_amount
	var old_direction := sun_direction
	var intensity: float = SettingsStore.weather_intensity
	sun_amount = weather._weights[0] * weather.daylight * intensity
	rain_amount = weather._weights[2] * intensity
	sun_direction = weather.sun_direction
	var rain_on := rain_amount > 0.001
	lamp.enabled = rain_on and _glow == null
	if _glow != null:
		_glow.visible = rain_on
		_glow.modulate = Color(GamePalette.WEATHER_LAMP,0.17*rain_amount)
	else:
		lamp.energy = 0.8 * rain_amount
	shader_material.set_shader_parameter("strength", sun_amount)
	shader_material.set_shader_parameter("sun_direction", sun_direction)
	shafts.visible = sun_amount > 0.001
	scenery.visible = shafts.visible or rain_on
	set_process(scenery.visible)
	if not scenery.visible:
		decor_shadows_last = 0
		return
	if old_sun != sun_amount or old_rain != rain_amount or (shafts.visible and old_direction != sun_direction):
		_decor_version = -1
	_process(0)

func _process(_delta: float) -> void:
	# Position follows the real actor every render frame; no 10 Hz lamp stepping.
	lamp.global_position = game.player.global_position + Vector2(0, 4)
	if _glow != null and _glow.visible: _glow.global_position = lamp.global_position
	if shafts.visible:
		shader_material.set_shader_parameter("clock", weather.elapsed)
		shafts.queue_redraw()
	# Static scenery does not need a fresh projection on every display frame.
	# A new decoration layout or fast movement invalidates it immediately.
	_shadow_left = maxf(0, _shadow_left - _delta)
	var version: int = weather._background.decoration_rebuilds
	var travel := lamp.global_position.distance_squared_to(_shadow_center) if rain_amount > 0.001 else 0.0
	if version != _decor_version or travel > 64.0 or (travel > 0.0 and _shadow_left <= 0):
		_shadow_left = 1.0/30.0
		_shadow_center = lamp.global_position
		_decor_version = version
		scenery.queue_redraw()

func projection_at(at: Vector2, allow_lamp: bool = true) -> Vector3:
	var sun := Vector3(sun_direction.x, sun_direction.y, sun_amount)
	if not allow_lamp or rain_amount <= 0.001: return sun
	var offset := at - lamp.global_position
	var d2 := offset.length_squared()
	if d2 >= LIGHT_RADIUS * LIGHT_RADIUS or d2 < 0.0001: return sun
	var distance := sqrt(d2)
	# A lamp directly overhead leaves only the contact patch. During a weather
	# transition opposing lights cancel instead of flipping a full-strength cast.
	var radial := rain_amount * smoothstep(0.0, 14.0, distance) * (1.0 - smoothstep(35.0, LIGHT_RADIUS, distance))
	var direction := offset / distance
	if sun_amount <= 0.001: return Vector3(direction.x, direction.y, radial)
	var combined := sun_direction * sun_amount + direction * radial
	var strength := combined.length()
	if strength <= 0.001: return Vector3.ZERO
	return Vector3(combined.x / strength, combined.y / strength, minf(strength, 1.0))

func project_sprite(canvas: Node2D, sprite: Node2D, feet: Vector2, allow_lamp: bool = true, opacity: float = 1.0, ground_ratio: float = 1.0) -> void:
	# The caller filters hidden actors and supplies the foot row of the frame.
	var projection := projection_at(feet, allow_lamp)
	if projection.z <= 0.001: return
	var texture: Texture2D
	var region: Rect2
	var flip := false
	if sprite is Sprite2D:
		texture = sprite.texture
		if texture == null: return
		var size: Vector2 = texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
		region = sprite.region_rect if sprite.region_enabled else Rect2(Vector2(sprite.frame_coords) * size, size)
		flip = sprite.flip_h
	elif sprite is AnimatedSprite2D:
		texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if texture == null: return
		region = Rect2(Vector2.ZERO, texture.get_size())
		flip = sprite.flip_h
	else: return
	var size := region.size * sprite.global_scale.abs()
	var direction := Vector2(projection.x, projection.y)
	var side := Vector2(direction.y, -direction.x)
	if flip: side *= -1.0
	# Clamp tall bosses; contact shadow stays separately anchored beneath each actor.
	var length := clampf(size.y * 0.68, 9.0, 62.0)
	canvas.draw_set_transform_matrix(Transform2D(side, -direction * length / maxf(size.y, 1.0), feet))
	canvas.draw_texture_rect_region(texture, Rect2(Vector2(-size.x * 0.5, -size.y * ground_ratio), size), region, GamePalette.shadow(0.29 * projection.z * opacity))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_scenery(canvas: Node2D) -> void:
	decor_shadows_last = 0
	var bg: Node = weather._background
	var patches: RELIEFS = bg._reliefs
	var sheet: Texture2D = bg.decoration_texture
	var view := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(40)
	for i in patches._anchors.size():
		var point := patches._anchors[i]
		var feet := Vector2(point.x, point.y)
		if not view.has_point(feet): continue
		var projection := projection_at(feet)
		if projection.z <= 0.001: continue
		# The whole ground batch shares one texture. Only the offset changes
		# with the light, never the long axis or the left/right cut end.
		var variant := patches._variants[i]
		var frame := patches._footprints[i]
		var center := feet - Vector2(0, frame.w) + Vector2(projection.x, projection.y) * frame.z
		var rect := Rect2(center - Vector2(absf(frame.x), frame.y) * 0.5, Vector2(frame.x, frame.y))
		canvas.draw_texture_rect_region(sheet, rect, RELIEFS.REGIONS[variant], GamePalette.shadow(RELIEFS.SHAPES[variant].w * projection.z))
		decor_shadows_last += 1
		if decor_shadows_last >= MAX_DECOR_SHADOWS: break
