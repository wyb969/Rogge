extends SceneTree

# Run with godot --headless --script tools/bake_boss_pixels.gd, then --import.
# The supplied sheets stay untouched. Reuse their action lists and cell indices.
# The source was already indexed and had binary alpha. Sample whole swatches
# instead of averaging edges into intermediary colours.
const FRAME := 144
const GRID := 4
const SOURCE := "res://rogge_art/bosses/"
const DEST := "res://rogge_art/pixel-bosses/"
# Pixel pitch follows the hero: 5/3 world units. Choose an even cell size for
# a stable centred pivot. BossPose scales each cell to its original footprint.
const CELLS := {
	"lizard":102, "knight":88, "tide":88, "thunder":88,
	"wind-ranged":66, "wind-melee":66, "aegis":88, "guardian":46,
}
const INK := Color("19252b")
# Each material has a short light ramp selected from the original inks.
const RAMPS := {
	"30343a": ["202729", "433b35", "443b41"],
	"634939": ["65454a"],
	"a98450": ["866341"],
	"dfbf80": ["d5bc85", "c5a566"],
	"718958": ["97ab72"],
	"4c6976": ["344a56"],
	"83bab0": ["74939a","a2b8b0","b7d7c4"],
	"9c819a": ["745c78"],
	"f7e7c4": ["d0d9c6"]
}
const NEIGHBORS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT,
	Vector2i(-1,-1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(1,1)]
var _swatches := {}

func _init() -> void:
	for pigment in RAMPS:
		for value in RAMPS[pigment]:
			_swatches[Color(value)] = Color(pigment)
	for art in CELLS:
		var cell: int = CELLS[art]
		var original := Image.new()
		var data := FileAccess.get_file_as_bytes(SOURCE + art + "/poses.png")
		if original.load_png_from_buffer(data) != OK or original.get_size() != Vector2i.ONE * GRID * FRAME:
			push_error("Unexpected boss source " + art)
			quit(1)
			return
		var output := Image.create(GRID * cell, GRID * cell, false, Image.FORMAT_RGBA8)
		for i in GRID * GRID:
			var tile := Vector2i(i % GRID, i / GRID)
			var source := original.get_region(Rect2i(tile * FRAME, Vector2i.ONE * FRAME))
			var pixels := _clean(_resample(source, cell))
			_touch_up(pixels, art, i)
			output.blit_rect(pixels, Rect2i(Vector2i.ZERO, pixels.get_size()), tile * cell)
		var folder: String = DEST + art
		var error := DirAccess.make_dir_recursive_absolute(folder)
		if error == OK: error = output.save_png(folder + "/poses.png")
		if error != OK:
			push_error("Could not write " + art + " " + error_string(error))
			quit(1)
			return
		print(art, " ", cell, "px x 16")
	quit()

# Integrate the exact area of source pixels inside each destination pixel.
# All overlap calculations use an integer common grid to avoid frame seams.
func _resample(source: Image, cell: int) -> Image:
	var out := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	var votes := {}
	for y in cell:
		var y0 := y * FRAME
		var y1 := y0 + FRAME
		for x in cell:
			var x0 := x * FRAME
			var x1 := x0 + FRAME
			votes.clear()
			var covered := 0
			for sy in range(y0 / cell, (y1 + cell - 1) / cell):
				var height := mini(y1, (sy + 1) * cell) - maxi(y0, sy * cell)
				for sx in range(x0 / cell, (x1 + cell - 1) / cell):
					var pixel := source.get_pixel(sx, sy)
					if pixel.a < 0.5: continue
					var area := height * (mini(x1, (sx + 1) * cell) - maxi(x0, sx * cell))
					covered += area
					var color: Color = _swatches.get(pixel, pixel)
					votes[color] = votes.get(color, 0) + area
			if covered * 2 < FRAME * FRAME: continue
			var best := 0.0
			var winner := INK
			for color: Color in votes:
				# Preserve slim ivory highlights, eyes and fine metal trim.
				var score: float = votes[color] * (1.28 if color.get_luminance() > 0.76 else 1.0)
				if score > best:
					best = score
					winner = color
			out.set_pixel(x, y, winner)
	return out

# Shape the single-pixel contour, then consolidate isolated midtones without
# deleting diagonal strokes, specular points or deliberate dark line work.
func _clean(input: Image) -> Image:
	var out := input.duplicate() as Image
	var counts := {}
	for y in range(1, input.get_height()-1):
		for x in range(1, input.get_width()-1):
			var point := Vector2i(x,y)
			var center := input.get_pixelv(point)
			if center.a == 0: continue
			var edge := false
			var adjacent := 0
			var same_side := false
			counts.clear()
			var best := 0
			var winner := center
			for d: Vector2i in NEIGHBORS:
				var color := input.get_pixelv(point + d)
				if color.a == 0:
					if d.x == 0 or d.y == 0: edge = true
					continue
				adjacent += 1
				if color == center and (d.x == 0 or d.y == 0): same_side = true
				var n: int = counts.get(color,0) + 1
				counts[color] = n
				if n > best:
					winner = color
					best = n
			var value := center.get_luminance()
			if adjacent == 0 and value < 0.5:
				out.set_pixelv(point,Color.TRANSPARENT)
			elif edge and value < 0.53 and adjacent >= 3:
				out.set_pixelv(point,INK)
			elif counts.get(center,0) < 3 and best >= (4 if same_side else 2) and value > 0.18 and value < 0.82:
				if absf(winner.get_luminance() - value) < 0.23:
					out.set_pixelv(point,winner)
	return out

# These shapes are smaller than a sampling footprint. Restore hand-placed
# pinlights and visor slots at matched anchors on the moving face.
const PINS := {
	"guardian": {
		0:Vector2i(25,26), 1:Vector2i(26,25), 2:Vector2i(26,26),
		3:Vector2i(24,23), 4:Vector2i(25,26), 5:Vector2i(24,19),
		6:Vector2i(25,16), 7:Vector2i(23,28), 8:Vector2i(22,19),
		10:Vector2i(25,17), 12:Vector2i(25,27), 15:Vector2i(24,29)
	},
	"knight": {0:Vector2i(44,48), 1:Vector2i(45,48), 2:Vector2i(46,50), 12:Vector2i(44,50)},
	"tide": {0:Vector2i(57,52), 1:Vector2i(57,52), 2:Vector2i(57,53), 12:Vector2i(57,53)},
	"wind-melee": {0:Vector2i(48,25), 1:Vector2i(51,30), 2:Vector2i(51,29), 12:Vector2i(48,27)},
	"wind-ranged": {0:Vector2i(40,19), 1:Vector2i(37,21), 2:Vector2i(40,21), 12:Vector2i(40,21)},
}
const DETAILS := {
	"guardian":["#tttt#", "#TW#T#", "##WT##", "..##.."],
	"knight":["##G##G#", "##G##G#", "##G##G#", "#GG#GG#"],
	"tide":["###.", "W###", "WW##", "..#."],
	"wind-melee":["W##", ".##"],
	"wind-ranged":["####", ".#T#", "..##"],
}
const INKS := {"#":INK, "W":Color("f7e7c4"), "G":Color("718958"), "T":Color("83bab0"), "t":Color("386b6c")}

func _touch_up(image: Image, art: String, frame: int) -> void:
	if not PINS.has(art) or not PINS[art].has(frame): return
	var origin: Vector2i = PINS[art][frame]
	var shape: Array = DETAILS[art]
	for y in shape.size():
		for x in shape[y].length():
			var stroke: String = shape[y][x]
			if stroke != ".":
				image.set_pixelv(origin + Vector2i(x,y), INKS[stroke])
