extends Node2D

# Three scraps of plant or mineral litter per terrain. Each group occupies
# 17 x 10 pixels. Transparent gutters isolate the silhouettes and their shadows.
const LITTER := [
	# Fallen leaves
	[
		".............++.. ...........x..... .++..............",
		"..........+++#o.. ..........x...... ..###+++.........",
		"......+++##+ooo.. .......+xx....... ..++###++..++....",
		"....++##+o++oo... ......x##xx...... ...+++o###+++....",
		"...+##+o+++o....x .+...x++#x++..... ...ooo+++##x+....",
		"...++o++oo......o .o+..##x#+xxo.... .....o++ooo##....",
		"..o+ooo.......... ..o.++##x+xoo..x. ......ooo++oo+x..",
		".x............... ....+x+xo+oo..oo. .x+......oooo..x.",
		"x......x++....... ...+#xxooo....... .o#x++..........x",
		"........oo....... ...ooo........... ...oo............",
	],
	# Chipped flagstones
	[
		"............#+... ................. .................",
		"............o.... ....x++........+. ..####++.........",
		".........##++.... ...#++ooo......o. .+#++o+++........",
		".......##+++o.... ..++ooooo........ .ooooooo.........",
		".....+#+++oo..... ..ooooo.......... ...........xx+...",
		"....++ooo........ .........###++... .......+..+o++...",
		"..x+ooo.......... ........+ooooo... .....#+o..ooo....",
		".ooo........#++.. ..++o....ooo..... ...++o...........",
		"............oo... ................. ..ooo............",
		"................. ................. .................",
	],
	# Scallops and sea glass
	[
		"................. ................. .................",
		"......xx......... .......###++..... .........+xx.....",
		"....#x+#+#....... .......+#o++o.... .......+#x#x.....",
		"...xx+x#++x...... .......+ox+o..... ......#+x+x+o....",
		"...+x+#+#++...... ...+...oo+o...... ......++x+xoo....",
		"....o+++x+o...++o .+#o....oo....... ..x....+o++o.....",
		".....oo++o....oo. .oo.........+.... .++.....oo+..+...",
		".++....oox....... ...........+#++.. .oo.........#++..",
		".o............... ...........ooo... ............oo...",
		"................. ................. .................",
	],
	# Forking mineral seams
	[
		"............+o... ................. ....+o...........",
		"...........xo.... ..+o........#.... .....xo..........",
		".......+..xo..... ...++......+o.... .....+o.......+..",
		"......xo#xo...... .....o...xo...... ......xxo...xo...",
		".....+ooo..xo.... .....oxxo........ .........xxxo....",
		"...xxo.......o++o .....o..oo....... ........xo..+o...",
		"..oo............. ...x+o....+++.... ....#xxo.........",
		".+o.............. .+oo........oo... ...+oo...........",
		"................. ................. .xo..............",
		"................. ................. .................",
	],
	# Dry seed heads
	[
		"................. ..........+...... .................",
		"...........+++#.. .........x+...... .#x..............",
		".......+x#+#xo... .........+o...... ..x++............",
		"......+##+oo..... ..++...++x....... ...#+o...........",
		"....++xoo....++.. ...#x..#x+....... ...x#+o.....+#x..",
		"...+o.......oo... ....o..#xo....... .....+x....ox....",
		".++.............. ......+oo........ ......x+..++.....",
		"o......++#....... ......x.....++... .......o+o.......",
		".......oo........ .....o........... .........xx......",
		"................. ................. .................",
	],
	# Flaked slate
	[
		"................. ................. .................",
		"....##........... ..........+...... .........xx......",
		"....o............ .......##++...... .......##+++.....",
		"......x+++....... ......++ooo..+... .......+++ooo....",
		"....+##++o...++.. .....+ooo....o... ..+....oooo......",
		"...+++ooo....o... ....ooo.......... .xo..............",
		"...oooo....++x... .........xx++.... ....++.....###++.",
		".#.......+#++o... ..#.....+ooo..... ..+ooo.....ooooo.",
		".o.......ooo..... .+oo............. .................",
		"................. ................. .................",
	],
]
const INKS := [
	[Color("36513b"), Color("78994d"), Color("b7c564"), Color("b78c48")],
	[Color("323647"), Color("586077"), Color("8a95a2"), Color("bb9e71")],
	[Color("384949"), Color("658780"), Color("97b7b1"), Color("ceb795")],
	[Color("191c2e"), Color("607489"), Color("93a4ae"), Color("c69b5c")],
	[Color("424833"), Color("7b7b45"), Color("bfaf60"), Color("a48745")],
	[Color("313747"), Color("5c6675"), Color("879498"), Color("ae8b6c")],
]
const VARIANTS := 3
const SIZE := Vector2i(21, 15)
const CHIP_SIZE := Vector2i(48, 22)
const CHIPS := 4
const CONTACT := [4, 6, 7, 6, 4]
static var _atlas: ImageTexture
var _anchors := PackedVector3Array()
var _stage := 0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(bake_atlas())

static func bake_atlas() -> Image:
	var image := Image.create(SIZE.x * VARIANTS * LITTER.size(), SIZE.y + CHIPS * CHIP_SIZE.y, false, Image.FORMAT_RGBA8)
	for stage in LITTER.size():
		for variant in VARIANTS:
			var left := (stage * VARIANTS + variant) * SIZE.x + 2
			for y in LITTER[stage].size():
				var row: String = LITTER[stage][y].get_slice(" ", variant)
				for x in row.length():
					var ink := "o+#x".find(row[x])
					if ink == -1: continue
					image.set_pixel(left + x, y + 2, INKS[stage][ink])
					image.set_pixel(left + x, y + 3, GamePalette.shadow(0.48))
	# Bake a stepped contact shadow and irregular pebbles into the same batch.
	for k in CHIPS:
		var base := Vector2i(CHIP_SIZE.x / 2, SIZE.y + CHIP_SIZE.y * k + 10)
		for row in CONTACT.size():
			var width: int = CONTACT[row]
			var center := base + Vector2i(0, row - 2)
			image.fill_rect(Rect2i(center - Vector2i(width, 0), Vector2i(width * 2, 1)), GamePalette.shadow(0.11 + 0.035 * (width - 4)))
		for n in 4:
			var chip := base + Vector2i((10 + (k * 3 + n * 7) % 11) * (1 if (n + k) % 3 else -1), (k * 13 + n * 11) % 17 - 8)
			var size := Vector2i(1 + (k + n) % 3, 1)
			image.fill_rect(Rect2i(chip + Vector2i.DOWN, size), GamePalette.shadow(0.27))
			image.fill_rect(Rect2i(chip, size), Color(0.60, 0.66, 0.58, 0.16))
			if size.x > 1:
				image.set_pixelv(chip + Vector2i.UP, Color(0.67, 0.79, 0.66, 0.22))
	return image

# The crop height sets both the contact shadow and projected shadow anchors.
static func foot_offset(sprite: Sprite2D) -> Vector2:
	return Vector2.DOWN * minf(13.0, sprite.texture.get_height() * 0.45) * sprite.scale

func refresh(sprites: Array[Sprite2D], count: int, stage: int) -> void:
	_stage = stage % LITTER.size()
	_anchors.resize(count)
	for i in count:
		var sprite := sprites[i]
		var at := sprite.position + foot_offset(sprite)
		_anchors[i] = Vector3(at.x, at.y, absi(int(at.x) * 13 + int(at.y) * 19) % 31)
	queue_redraw()

func _draw() -> void:
	for point in _anchors:
		var at := Vector2(point.x, point.y).round()
		var seed_i := int(point.z)
		if seed_i < 7:
			# Vary shape and placement locally without touching the combat RNG.
			var h := hash(Vector2i(at))
			var side := 1 if seed_i % 2 == 0 else -1
			var source := Rect2i((_stage * VARIANTS + h % VARIANTS) * SIZE.x, 0, SIZE.x, SIZE.y)
			var offset := Vector2(side * (15 + (h >> 4) % 10) - 10, (h >> 9) % 19 - 20)
			draw_texture_rect_region(_atlas, Rect2(at + offset, SIZE), source, Color(1, 1, 1, 0.45))
		var chips := Rect2(0, SIZE.y + CHIP_SIZE.y * (seed_i % CHIPS), CHIP_SIZE.x, CHIP_SIZE.y)
		draw_texture_rect_region(_atlas, Rect2(at - Vector2(24,10), Vector2(CHIP_SIZE)), chips)
