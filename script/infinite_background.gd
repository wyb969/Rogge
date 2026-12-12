extends Node2D



@export var ground_texture: Texture2D
@export var decoration_texture: Texture2D
@export var tint: Color = Color(0.227451, 0.321569, 0.415686, 1.0)
@export var tile_size: float = 16.0
@export var cover_margin: float = 1.45
@export var decor_cell: float = 84.0
@export var decor_chance: float = 0.32

@onready var ground: Node2D = $GroundPoly
@onready var decor_root: Node2D = $DecorRoot

var _shader_mat: ShaderMaterial
var _snow_material: ShaderMaterial
var _reliefs: Node2D
var snow_cover := 0.0
var _ice_cover := 0.0
var _decor_sprites: Array[Sprite2D] = []
var _decor_regions: Array[Rect2] = []
var _decor_atlases: Array[AtlasTexture] = []
var _decor_modulate: Color
var stage_grade: float = 0.0
var _coverage_half: = Vector2(-1, -1)
var _coverage_center: = Vector2(INF, INF)
var _decor_min := Vector2i.ZERO
var _decor_max := Vector2i.ZERO
var _decor_dirty: = true
var coverage_rebuilds: = 0
var decoration_rebuilds: = 0


# Quiet edges on the moss painting; plain flagstones inside the tide painting's frame.
const MOSS_FLOOR_REGION := Vector4(38, 60, 860, 530)
const TIDE_FLOOR_REGION := Vector4(228, 130, 668, 474)
# Mean source RGB for each crop isolates the brush detail from the palette.
const MOSS_MEAN := Vector3(0.253, 0.324, 0.253)
const TIDE_MEAN := Vector3(0.110, 0.193, 0.252)
const PALETTE_NAMES: Array[String] = GamePalette.STAGE_NAMES
var PALETTE_TINTS: Array[Color]:
	get:
		return GamePalette.STAGE_TINTS
static var _last_opening_palette: int = -1
var palette_id: int = 0
var _stage_palettes: Dictionary = {}

func _ready() -> void :
	z_index = -20
	_setup_ground()

	_apply_palette(palette_id)
	_setup_decor_pool()
	set_process(true)
	_update_coverage()

func _setup_ground() -> void :
	var shader: = load("res://shaders/infinite_ground.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
	_shader_mat.set_shader_parameter("ground_values", preload("res://script/visual_style.gd").GROUND_VALUES)
	_shader_mat.set_shader_parameter("ground_tex", ground_texture)
	_shader_mat.set_shader_parameter("atlas_tex_size", Vector2(128, 240))
	_shader_mat.set_shader_parameter("tile_pixel_size", Vector2(16, 16))
	_shader_mat.set_shader_parameter("base_tile_offset", Vector2(16, 16))
	_shader_mat.set_shader_parameter("variant_a_offset", Vector2(80, 0))
	_shader_mat.set_shader_parameter("variant_b_offset", Vector2(80, 16))
	_shader_mat.set_shader_parameter("world_tile_size", tile_size)
	_shader_mat.set_shader_parameter("tint", Vector4(tint.r, tint.g, tint.b, tint.a))
	_shader_mat.set_shader_parameter("snow_tint", GamePalette.SNOW_GROUND)
	_shader_mat.set_shader_parameter("ice_reflection_tint",GamePalette.ICE_REFLECTION)
	ground.material = _shader_mat
	ground.draw.connect(_draw_floor)
	ground.z_index = -30
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw_floor() -> void:
	# A rectangle needs no Polygon2D index uploads on WebGL, even when the
	# viewport invalidates the draw list after an orientation change.
	ground.draw_rect(Rect2(-1,-1,2,2),Color.WHITE)

func _setup_decor_pool() -> void :
	_snow_material = ShaderMaterial.new()
	_snow_material.shader = preload("res://shaders/snow_decor.gdshader")
	_snow_material.set_shader_parameter("snow_tint", GamePalette.SNOW_GROUND)
	_reliefs = preload("res://script/ground_reliefs.gd").new()
	_reliefs.z_index = -20 # -40 in world space, under tracks and projections.
	add_child(_reliefs)
	# Whole clumps, wet timber, wildflowers, stone and rushes. Only the
	# last crop needs its quarter turn to stand upright.
	_decor_regions = [
		Rect2(12, 0, 36, 32),
		Rect2(72, 0, 44, 32),
		Rect2(135, 8, 18, 16),
		Rect2(168, 108, 18, 13),
		Rect2(64, 64, 32, 32),
		Rect2(0, 32, 32, 32),
	]
	for region in _decor_regions:
		var atlas: = AtlasTexture.new()
		atlas.atlas = decoration_texture
		atlas.region = region
		_decor_atlases.append(atlas)
	for i in 72:
		var spr: = Sprite2D.new()
		spr.material = _snow_material
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.visible = false
		spr.z_index = -10
		decor_root.add_child(spr)
		_decor_sprites.append(spr)

func _process(_delta: float) -> void :
	_update_coverage()

func _update_coverage() -> void :
	var cam: = get_viewport().get_camera_2d()
	if cam == null or ground == null:
		return

	var center: = cam.get_screen_center_position()
	var vp: = get_viewport().get_visible_rect().size
	var zoom: = cam.zoom
	var half: = Vector2(
		(vp.x / maxf(zoom.x, 0.001)) * 0.5 * cover_margin, 
		(vp.y / maxf(zoom.y, 0.001)) * 0.5 * cover_margin
	)


	var snapped_center: = Vector2(
		floor(center.x / tile_size) * tile_size, 
		floor(center.y / tile_size) * tile_size
	)
	var moved: = not snapped_center.is_equal_approx(_coverage_center)
	var resized: = not half.is_equal_approx(_coverage_half)
	if moved:
		ground.global_position = snapped_center
		_coverage_center = snapped_center
	if resized:
		_coverage_half = half
		# The shader uses MODEL_MATRIX so texture scale stays in world units.
		ground.scale = half
		coverage_rebuilds += 1
	if moved or resized or _decor_dirty:
		_update_decorations(snapped_center, half)
		_decor_dirty = false

func _update_decorations(center: Vector2, half: Vector2) -> void :
	if decoration_texture == null or _decor_sprites.is_empty():
		return

	var min_c: = Vector2i(
		int(floor((center.x - half.x) / decor_cell)), 
		int(floor((center.y - half.y) / decor_cell))
	)
	var max_c: = Vector2i(
		int(floor((center.x + half.x) / decor_cell)), 
		int(floor((center.y + half.y) / decor_cell))
	)

	if not _decor_dirty and min_c == _decor_min and max_c == _decor_max:
		return
	_decor_min = min_c
	_decor_max = max_c
	decoration_rebuilds += 1
	var idx: = 0
	for cy in range(min_c.y, max_c.y + 1):
		for cx in range(min_c.x, max_c.x + 1):
			if idx >= _decor_sprites.size():
				break
			var h := cell_hash(cx + 53 * palette_id, cy - 23 * palette_id)
			if (cx == 0 and cy == 0) or (h % 1000) / 1000.0 > decor_chance:
				continue
			var spr: = _decor_sprites[idx]
			idx += 1
			var variant := (h >> 16) % _decor_atlases.size()
			# Flagstones favour rock and small weeds over fallen trees.
			if palette_id % 2 != 0 and variant < 2: variant += 2
			spr.texture = _decor_atlases[variant]
			spr.rotation = PI*0.5 if variant == 5 else 0.0 # Side-facing foliage tip becomes upright; reset reused slots.
			var jitter: = Vector2(
				float((h >> 3) % 40) - 20.0, 
				float((h >> 7) % 40) - 20.0
			)
			spr.global_position = Vector2(float(cx) * decor_cell, float(cy) * decor_cell) + jitter
			spr.modulate = _decor_modulate
			spr.flip_h = variant != 5 and (h & 1024) != 0
			spr.scale = Vector2.ONE * (0.75 if variant < 2 else 1.0)
			spr.visible = true

	_reliefs.refresh(_decor_sprites, idx, palette_id)
	while idx < _decor_sprites.size():
		_decor_sprites[idx].visible = false
		idx += 1

func begin_run() -> void :
	_stage_palettes.clear()
	apply_stage(1)

func apply_stage(stage_num: int) -> void :
	var stage_i: = maxi(stage_num, 1)
	if not _stage_palettes.has(stage_i):
		_stage_palettes[stage_i] = GamePalette.stage_index(stage_i)
		if stage_i == 1:
			_last_opening_palette = GamePalette.STAGE_ONE
	_apply_palette(int(_stage_palettes[stage_i]))

func _apply_palette(idx: int) -> void :
	palette_id = idx
	stage_grade = 1.0

	var color: = PALETTE_TINTS[idx]
	_decor_modulate = Color(color.r + 0.70, color.g + 0.66, color.b + 0.73, 0.79)
	_decor_dirty = true
	set_stage_tint(color)
	if _shader_mat:
		var use_moss := idx % 2 == 0
		_shader_mat.set_shader_parameter("painted_region_px", MOSS_FLOOR_REGION if use_moss else TIDE_FLOOR_REGION)
		_shader_mat.set_shader_parameter("paint_mean", MOSS_MEAN if use_moss else TIDE_MEAN)
		_shader_mat.set_shader_parameter("painted_ground", preload("res://script/painted_ui.gd").MOSS_GROUND if use_moss else preload("res://script/painted_ui.gd").TIDE_GROUND)
		_shader_mat.set_shader_parameter("grade", stage_grade)
		_shader_mat.set_shader_parameter("vignette", GamePalette.stage_vignette(idx))

func set_stage_tint(color: Color) -> void :
	tint = color
	if _shader_mat:
		_shader_mat.set_shader_parameter("tint", Vector4(color.r, color.g, color.b, color.a))

func set_environment_light(ambient: Color, sun: float, direction: Vector2, clock: float, cloud: float) -> void :
	if _shader_mat == null: return
	_shader_mat.set_shader_parameter("ambient_light", Vector3(ambient.r, ambient.g, ambient.b))
	_shader_mat.set_shader_parameter("sun_strength", sun)
	_shader_mat.set_shader_parameter("sun_direction", direction)
	_shader_mat.set_shader_parameter("environment_time", clock)
	_shader_mat.set_shader_parameter("cloud_strength", cloud)
	decor_root.modulate = ambient
	_reliefs.modulate = ambient
	_snow_material.set_shader_parameter("environment_time", clock)
	_snow_material.set_shader_parameter("snow_tint", GamePalette.SNOW_GROUND * ambient)

func set_breeze(amount: float) -> void:
	_snow_material.set_shader_parameter("breeze", amount)

func cell_hash(x: int, y: int) -> int:
	var n: = x * 374761393 + y * 668265263 + 2027
	n = (n ^ (n >> 13)) * 1274126177
	return abs(n)

func set_snow_cover(amount: float) -> void:
	snow_cover = clampf(amount, 0, 1)
	_update_relief_cover()
	_shader_mat.set_shader_parameter("snow_cover", snow_cover)
	_snow_material.set_shader_parameter("snow_cover", snow_cover)

func set_ice_cover(amount: float) -> void:
	_ice_cover = clampf(amount, 0, 1)
	_update_relief_cover()
	_shader_mat.set_shader_parameter("ice_cover", _ice_cover)
	_shader_mat.set_shader_parameter("ice_tint", GamePalette.ICE_GROUND)

func _update_relief_cover() -> void:
	_reliefs.self_modulate.a = clampf(1.0 - snow_cover * 0.86 - _ice_cover * 0.73, 0.0, 1.0)

func set_ice_view(center: Vector2, tilt: Vector2, gloss: float) -> void:
	_shader_mat.set_shader_parameter("ice_view_position",center)
	_shader_mat.set_shader_parameter("ice_view_tilt",tilt)
	_shader_mat.set_shader_parameter("ice_gloss_strength",clampf(gloss,0,1))
