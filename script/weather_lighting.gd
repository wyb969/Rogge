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
	shafts.hide()
	scenery.hide()
	set_process(false)

func sync() -> void:
	if not weather.running:
		stop()
		return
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
	if scenery.visible:
		_shadow_left = 0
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
	_shadow_left -= _delta
	var version: int = weather._background.decoration_rebuilds
	var moved := rain_amount>0.001 and lamp.global_position.distance_squared_to(_shadow_center)>64
	if _shadow_left<=0 or version!=_decor_version or moved:
		_shadow_left = 1.0/30.0 if rain_amount>0.001 else 0.1
		_shadow_center = lamp.global_position
		_decor_version = version
		scenery.queue_redraw()

func projection_at(at: Vector2, allow_lamp: bool = true) -> Vector3:
	var offset: Vector2 = at - lamp.global_position
	var radial := 0.0
	if allow_lamp and rain_amount>0 and offset.length_squared()<LIGHT_RADIUS*LIGHT_RADIUS:
		radial = rain_amount*(1.0-smoothstep(35.0,LIGHT_RADIUS,offset.length()))
	var direction := sun_direction
	if radial > 0.001 and offset.length_squared() > 1.0: direction = offset.normalized()
	return Vector3(direction.x, direction.y, maxf(sun_amount, radial))

func project_sprite(canvas: Node2D, sprite: Node2D, feet: Vector2, allow_lamp: bool = true, art_rotation: float = 0.0) -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree(): return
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
	var length := clampf(size.y * 0.95, 12.0, 70.0)
	var projection_transform := Transform2D(side, -direction * length / maxf(size.y, 1.0), feet)
	canvas.draw_set_transform_matrix(projection_transform * Transform2D(art_rotation,Vector2(0,-size.y*0.5)))
	canvas.draw_texture_rect_region(texture, Rect2(-size*0.5, size), region, GamePalette.shadow(0.34 * projection.z))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_scenery(canvas: Node2D) -> void:
	decor_shadows_last = 0
	const DECOR_RANGE_SQ := (LIGHT_RADIUS+16)*(LIGHT_RADIUS+16)
	for sprite in weather._background._decor_sprites:
		if not sprite.visible: break # Background fills a contiguous active prefix.
		if sun_amount<=0.001 and sprite.global_position.distance_squared_to(lamp.global_position)>DECOR_RANGE_SQ: continue
		# Small tufts and stones are tightly cropped. Project from their own
		# base rather than the old fixed height of the full-size grass tile.
		var feet: Vector2 = sprite.global_position + RELIEFS.foot_offset(sprite)
		project_sprite(canvas, sprite, feet, true, sprite.rotation)
		decor_shadows_last += 1
		if decor_shadows_last >= MAX_DECOR_SHADOWS: break
