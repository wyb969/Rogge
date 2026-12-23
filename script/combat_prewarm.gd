extends Sprite2D

# Compatibility compiles a shader when a visible item first draws with it.
# Draw one tiny sample per menu frame, below the opaque summit art. No changes
# to combat state, no sound, no game RNG and no retained pool of extra sprites.
const COIL := preload("res://script/dragon_fist_art.gd")
const FIELD := preload("res://rogge_art/environment-ui/field.png")
const VORTEX := preload("res://script/blood_vortex_fx.gd")
const ELITE := preload("res://shaders/rainbow_outline.tres")
var _samples: Array[Array] = []
var _index := 0
var _first_frame := 0

func prepare(game: Node) -> void:
	var background := game.get_node("InfiniteBackground")
	_samples = [
		[COIL.BODY, null],
		[FIELD, null],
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
	_index += 1
