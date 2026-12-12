extends Node2D
# Low-contrast paving marks, grouped with the plants growing through them.
# Build the six reliefs once. Only a change of occupied cells rebuilds the batch.
# Sprout, blade, tide, thunder, gale, aegis.
const STAMPS := [
	".........#### ......#...... ............. .......###... ............. ......#......",
	"......####.## .....###..... .....####.... ......###.... ........###.. ....#####....",
	"....####..### .....###..... ...########.. .....###..... .......#...#. ..####.####..",
	"...####..###. .....###..... ..####...##.. ....###...... ...........#. ###..#.#..###",
	"..####..####. .....###..... .####.....#.. ...###....... ..#########.. ##...#.#...##",
	".####..####.. .....###..... .###......... ..#########.. ............. ##...###...##",
	".###..#####.. ..#..###..#.. ####......##. .#########... ##########... ##..#####..##",
	".##..#####... ..#########.. #####....###. ......###.... ..........#.. .###########.",
	".##.#####.... .....###..... .#########... .....###..... ...####...#.. .###.....###.",
	"...####...... ......#...... ...####...... ....###...... .......#..#.. ..##.....##..",
	"..#.......... ......#...... ..##...##..## ...###....... ...#...#..... ...##...##...",
	".#........... .....###..... ##..###..##.. ..###........ ....###...... ....##.##....",
	"#............ ......#...... ............. ..#.......... ............. .....###.....",
]
const STAGE_COUNT := 6
const SIZE := 27
const CHIPS := 4
const CHIP_SIZE := Vector2i(48, 22)
static var _atlas: ImageTexture
var _anchors := PackedVector3Array()
var _stage := 0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if _atlas != null: return
	var image := Image.create(SIZE * STAGE_COUNT, SIZE + CHIPS * CHIP_SIZE.y, false, Image.FORMAT_RGBA8)
	for i in STAGE_COUNT:
		for y in SIZE:
			for x in SIZE:
				var dx := absi(x - 13)
				var dy := absi(y - 13)
				# Broken corners and flecks keep the engraving distinct from a warning ring.
				var frame := (maxi(dx,dy) == 11 and mini(dx,dy) <= 6) or (dx + dy == 17 and mini(dx,dy) >= 6)
				if frame and (x * 13 + y * 11) % 7 > 1:
					image.set_pixel(i * SIZE + x, y, Color(0.8,0.9,0.78,0.52))
				if dx > 6 or dy > 6 or STAMPS[y - 7][i * 14 + x - 7] != "#": continue
				image.set_pixel(i * SIZE + x, y, Color(0.88,0.92,0.78))
				image.set_pixel(i * SIZE + x, y+1, Color(0.04,0.12,0.16))
	# Bake contact shade and loose stone clusters into the same texture.
	for k in CHIPS:
		var base := Vector2i(CHIP_SIZE.x / 2, SIZE + CHIP_SIZE.y * k + 10)
		image.fill_rect(Rect2i(base - Vector2i(8,2), Vector2i(16,4)), GamePalette.shadow(0.22))
		image.fill_rect(Rect2i(base + Vector2i(-6,2), Vector2i(12,1)), GamePalette.shadow(0.15))
		for n in 5:
			var chip := base + Vector2i((9 + (k * 3 + n * 7) % 11) * (1 if (n + k) % 3 else -1), (k*13 + n*11) % 17 - 9)
			var size := Vector2i(1 + (k + n * 5) % 4, 1 + n % 2)
			image.fill_rect(Rect2i(chip + Vector2i.DOWN, size),GamePalette.shadow(0.34))
			image.fill_rect(Rect2i(chip, size),Color(0.67,0.79,0.66,0.27))
	_atlas = ImageTexture.create_from_image(image)

# The crop height sets both the contact shadow and projected shadow anchors.
static func foot_offset(sprite: Sprite2D) -> Vector2:
	return Vector2.DOWN * minf(13.0, sprite.texture.get_height() * 0.45) * sprite.scale

func refresh(sprites: Array[Sprite2D], count: int, stage: int) -> void:
	_stage = stage % STAGE_COUNT
	_anchors.resize(count)
	for i in count:
		var sprite := sprites[i]
		var at := sprite.position + foot_offset(sprite)
		_anchors[i] = Vector3(at.x, at.y, abs(int(at.x) * 13 + int(at.y) * 19) % 31)
	queue_redraw()

func _draw() -> void:
	var source := Rect2(_stage * SIZE, 0, SIZE, SIZE)
	for point in _anchors:
		var at := Vector2(point.x, point.y)
		var seed_i := int(point.z)
		var side := 1 if seed_i % 2 == 0 else -1
		if seed_i < 7:
			draw_texture_rect_region(_atlas, Rect2(at + Vector2(side * 23 - 27,-42),Vector2(54,54)),source,Color(1,1,1,0.18))
		var chips := Rect2(0, SIZE + CHIP_SIZE.y * (seed_i % CHIPS), CHIP_SIZE.x, CHIP_SIZE.y)
		draw_texture_rect_region(_atlas, Rect2(at - Vector2(24,10), Vector2(CHIP_SIZE)), chips)
