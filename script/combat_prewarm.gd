extends Sprite2D

# Compatibility compiles a shader when a visible item first draws with it.
# Stagger tiny samples across menu frames, below the opaque summit art. No changes
# to combat state, no sound, no game RNG and no retained pool of extra sprites.
const COIL := preload("res://script/dragon_fist_art.gd")
const FIELD := preload("res://rogge_art/environment-ui/field.png")
const VORTEX := preload("res://script/blood_vortex_fx.gd")
const ELITE := preload("res://shaders/rainbow_outline.tres")
const GUN_SAMPLES := {
	1: preload("res://assest/weaponR1.png"),
	3: preload("res://assest/summon/units.png"),
	6: preload("res://assest/muzzle.png"),
	9: preload("res://assest/beams.png"),
	11: preload("res://assest/summon/effects.png"),
}
const FIELD_SAMPLES := {
	2: preload("res://script/horizon_fx.gd").DISK,
	5: preload("res://script/horizon_fx.gd").STORM,
	8: preload("res://script/horizon_fx.gd").PULSE,
	10: preload("res://script/horizon_fx.gd").MIASMA,
	12: preload("res://script/horizon_fx.gd").REMNANT,
}
var _gun := Sprite2D.new()
var _ink := MultiMeshInstance2D.new()
var _samples: Array[Array] = []
var _index := 0
var _first_frame := 0

func prepare(game: Node) -> void:
	var background := game.get_node("InfiniteBackground")
	_samples = [
		[COIL.BODY, null],
		[FIELD, game.damage_flash._rect.material],
		[preload("res://script/terrain_tiles.gd").SHEET, null],
		[preload("res://script/draw_slash_fx.gd").EDGE, null],
		[COIL.HEAD, game.weather.lighting.shader_material],
		[COIL.AMP, background._shader_mat],
		[COIL.GLOVES.left_fist, GamePalette.body_material(&"enemy")],
		[COIL.GLOVES.right_fist, ELITE],
		[VORTEX.VORTEX, null],
		[VORTEX.CLEAVE, null],
		[preload("res://rogge_art/combat-fx/ice-wave/prism.png"), null],
		[preload("res://script/ghost_dash_fx.gd").PHANTOM, null],
		[VORTEX.VORTEX, game.combat_feedback.impact_feedback.material],
		[FIELD, background._snow_material],
		[FIELD, game.combat_lighting._fields[2].material],
	]
	_index = 0
	z_index = -4000
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	region_enabled = true
	region_rect = Rect2(0,0,2,2)
	centered = false
	position = Vector2(2,2)
	_gun.region_enabled = true
	_gun.region_rect = region_rect
	_gun.centered = false
	add_child(_gun)
	# Use the instanced shader path without emitting a real combat stain.
	var source: MultiMeshInstance2D = game.combat_feedback.death_stains
	var sample := MultiMesh.new()
	sample.transform_format = MultiMesh.TRANSFORM_2D
	sample.use_colors = true
	sample.use_custom_data = true
	sample.mesh = source.multimesh.mesh
	sample.instance_count = 1
	sample.set_instance_transform_2d(0,Transform2D(0.0,Vector2.ONE/16.0,0.0,Vector2.ONE))
	sample.set_instance_color(0,Color.WHITE)
	sample.set_instance_custom_data(0,Color.TRANSPARENT)
	_ink.multimesh = sample
	_ink.texture = source.texture
	_ink.material = source.material
	add_child(_ink)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_first_frame = Engine.get_process_frames()
	_submit()

func _process(_delta: float) -> void:
	if Engine.get_process_frames()!=_first_frame: _submit()

func _submit() -> void:
	if _index>=_samples.size() or not is_visible_in_tree():
		queue_free()
		return
	texture = _samples[_index][0]
	material = _samples[_index][1]
	_gun.texture = GUN_SAMPLES.get(_index, FIELD_SAMPLES.get(_index))
	_ink.visible = _index == 12
	_index += 1
