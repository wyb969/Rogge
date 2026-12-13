## From project root: godot --headless --rendering-method gl_compatibility -s tools/bake_dragon_art.gd
## Add -- --proof=/tmp/dragon.png for a nearest-neighbor inspection sheet.
extends SceneTree

const ART := "res://rogge_art/dragon/"
const INK := Color("142032")
const UMBER := Color("422331")
# Steel, jade, ember and silk use separate ramps with a shared highlight.
const COLORS := {
	"#": INK, "n": Color("263451"), "s": Color("475b76"), "a": Color("84a5b8"),
	"w": Color("d5ecf3"), "W": Color("fffaf0"),
	"i": Color("265093"), "I": Color("498edf"),
	"t": Color("165269"), "j": Color("1899a6"), "J": Color("55e5e0"),
	"T": Color("a2ffef"), "e": Color("7ff4d4"),
	"b": UMBER, "c": Color("7a3630"), "g": Color("bf6426"),
	"G": Color("f8a433"), "Y": Color("ffdb66"), "H": Color("fff4bf"),
	"h": Color("b34525"), "f": Color("e36123"), "F": Color("ff9436"),
	"r": Color("8b2838"), "R": Color("d93c3e"), "P": Color("ff8061"),
}


func _stamp(canvas: Image, x: int, y: int, lines: Array, mirror := false) -> void:
	for row in lines.size():
		for col in lines[row].length():
			var key: String = lines[row][col]
			if key == ".": continue
			var px: int = canvas.get_width() - 1 - x - col if mirror else x + col
			assert(px > 0 and px < canvas.get_width() - 1, "%d,%d outside %d" % [px, row, canvas.get_width()])
			assert(y + row > 0 and y + row < canvas.get_height() - 1)
			canvas.set_pixel(px, y + row, COLORS[key])


func _outline(canvas: Image, ink := INK) -> Image:
	var out := canvas.duplicate() as Image
	for y in range(1, canvas.get_height()-1):
		for x in range(1, canvas.get_width()-1):
			if canvas.get_pixel(x, y).a == 0.0: continue
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var p := Vector2i(x, y) + step
				if canvas.get_pixelv(p).a == 0.0: out.set_pixelv(p, ink)
	return out


# Left jab in +X pose. Anchor the wrist at (5,10), impact at (23,9).
func _jab() -> Image:
	var canvas := Image.create(24, 20, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 2, [
		".............wWWWww",
		"...........wWTWTJJJwa",
		"..........wTWTJJJJJJj",
		"...aaww..wTWTJJjjtttn",
		"..wWwIa#wTWTJJjtnaJTTw",
		".wWwIia#TTJJJJjtnJJJJj",
		".awIiii#TJJJJjjnttjjjt",
		".aIiiia#JJJJjjtnnnttt",
		".siiIwa#JJjjjjtnawTJJj",
		".siIWat#jjjjtttnjJJjjj",
		".sIIsin#jjtttttnttttn",
		".sniIsn#tttttnnn#wTJJ",
		"aiiinss#tttn#wTTTJJjt",
		"Iin.isa#ttt#JJJjjjtt",
		"i...sns#nnnntttttnn",
		"...nn",
	])
	return _outline(canvas)


# Right cross in +X pose. Anchor the wrist at (6,12), impact at (27,11).
func _cross() -> Image:
	var canvas := Image.create(28, 24, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 2, [
		"..............WWYYYYYY",
		"............HHFFffFFFGg",
		"...........HYFFffhhhhhgc",
		"..........HYFFffhbbbbbcb",
		".aWWwYYg.HYFFfhbYYHYYYYYg",
		"awsswYggg#YFFfhbYFFFFFGGgc",
		"wGgnsGGgc#YFFfhbgFffhhggcc",
		"wGbnsaGgc#FFffhcgcbbbbbbb",
		"asssnaGgc#FffhccbgYHHYYYgg",
		"snssnaGgc#ffhhcbbgFFFFFGgc",
		"snsYsaGgc#ffhhcbcgffhhhggc",
		"snsGsaGgc#fhccbhhhcbbbbbb",
		"swgnsaGgc#hccbhhhccgYHYYGg",
		"sGbnsaGgc#cbbccbbbbgFFffgc",
		"nnnnsaggc#cbccbgYYGGggggc",
		".snsaggcc#ccbgYHFFffhhhhc",
		".bggggcc.#cbgYFFffhhcccb",
		"..ccccc...bccchhhcccc",
		"...........bbbbbbbb",
	])
	return _outline(canvas)


# Icons use independent diagonals, avoiding resampling the horizontal poses.
func _jab_icon() -> Image:
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 2, 2, [
		"..............wwWWW",
		"............wWTWTJJw",
		"..........wWTWTTJJjjwWa",
		".........wTWTTJJjt#aWTJw",
		"........wTTTJJjjtnwTTJJj",
		".......wTTJJjjttnwTTJJjt",
		"......wTTJJjjttnwTJJjjtns",
		".....wTWTJJjttnwTJJjtnwTTw",
		".....wTWTJJjtnjJJjjtnwTJJj",
		"....wTWTJJjtnjJJjjtnjJJjjt",
		"....wTTJJjjnjJJjjtnjJjjttn",
		"....wTJJJjjtjjjttnjJjtnwTw",
		"....wTJJjjtjjjttnjjjtnwTJj",
		"...awTJJjjtjjttnjjjtnjJJjt",
		"..wWwaJJjjjjtttnjtntjJjjt",
		".awWWwaJJjjttttntntjjjtnt",
		".aIIWWwaJJtttttntntttnjjj",
		"aIiiIWWwaJtttnn#swTTJJJjt",
		"iiiIiIWWwattnn#wTTTJJjjt",
		".iITJjiWwaan#swtJJjjjtt",
		"..iJjiIIiwsn#jtjjjtttn",
		".iinIiiniisnntttttnn",
		"IIiiinIIiiannnnn",
		"IiinnIIiisannn",
		"i....nIiisnn",
		"....iinasn",
		"...ii.nsn",
		"..i....n",
	], true)
	return _outline(canvas)


func _cross_icon() -> Image:
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 2, 2, [
		".............WYYg",
		"...........WHHFFYg",
		".........WHYYYFFfgbYYYg",
		"........HYFFFFffhbgYHFFg",
		".......HYFFffhhbbgYHFFffg",
		"......HYFFfhhbcfgYFFffhhc",
		".....HYFFfhhbfffgYffhccbbg",
		"....HYFFfhbcfffhhghcbgYHYGg",
		"....YFFfhbcfffhhcbcgYHFFfgc",
		"...aYFffhbfFfhhcbcgYFffhhc",
		"...wwYfhbfFfhcbhhhgffhhcbgg",
		"..wWWwgcbffhcbhfhcbccbgYHFGg",
		".awsswYgbhhcbffhcbhffgYFffgc",
		".wYYnswYgbcbffhcbhffhghhhcb",
		"agGgnnswYgbhhccbhffhhcbccg",
		"wsbnnnnswYgbccbbhfhccbbgYGg",
		"assnssnnswYgcbbcccbggfgFffc",
		"snnsYYsnnswYgbbbbgYHFFfhcc",
		".snsGgsnnswYgbbgYHFFffhc",
		"..snssnnnswYgbgYFFFffhc",
		".gGsnnsaswYGgbYFFffhhc",
		".gGgsnaawYGgccffhhccc",
		"..gGgaawYGgccchcccc",
		"...gGgwYGgcc.bbbb",
		"....gGgggcc",
		".....gggcc",
		"......gcc",
		".......c",
	])
	return _outline(canvas)


func _amp_icon() -> Image:
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 2, 3, [
		".......HHYYYYYYYYYYYg",
		"......YGggggggggggggGc",
		"......Gg............gc",
		".....YGGc..........YGGc",
		".HHYYYYYnnnssssssnnnYYYYYGg",
		"YGGGGgggnnnnnnnnnnnngggggggc",
		"Ggsssssssssssssssssssssssncg",
		"GsnnnnnnnnnnnnnnnnnnnnYYnnsg",
		"Gsnnnnnnnnnnnnnnnnnnnnggnnsg",
		"Gs########################sg",
		"Gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"Gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"Gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gs#nnnnnnnnnnnnnnnnnnnnnn#sg",
		"gc########################cg",
		"cgGGGgggggggggggggggggggGGgc",
		".cccccccccccccccccccccccccc",
		"..nnnn................nnnn",
	])
	var cone := [
		"...YHYYGg",
		"..Yggggggc",
		".Yg#saas#gc",
		"Yg#asnnns#gc",
		"Ggss#tt##sgc",
		"ggan#TJt#ngc",
		"ggsn#Jjt#ngc",
		"ggnn#tt##ngc",
		"gg#sn##nn#gc",
		".gg#nnnn#gc",
		"..gggggggc",
		"...cccccc",
	]
	_stamp(canvas, 4, 13, cone)
	_stamp(canvas, 16, 13, cone)
	# Gilt antlers frame the bridge. The red ribbon trails past the top edge.
	_stamp(canvas, 10, 6, [
		".H........H",
		".GH.H..H.HG",
		"..GYG..GYG.",
		"...YYHHYY",
		".GggYYYYggG",
		"..bGGYYGGb",
		"..#TeGGTe#",
		"...bYYYYb",
		"....g##g",
		".....GG",
	])
	_stamp(canvas, 1, 2, [
		"...........PP",
		"...PRR....PRR",
		"..PRrRR..PRRr",
		"..Rr.rR.PRrr",
		"..r.RPRRPRr",
		"....PRRRRr",
		"...PRrrRr",
		"..PRRrrRr",
		".PRRrrRr",
		"PRRr.Rr",
		"RRr.rr",
		"Rr",
		"r",
	])
	return _outline(canvas)


# Golden eastern dragon in profile. The neck socket at (9,14) overlaps the
# curved in-game body. Keep the antler, moustache and jaw on separate contours.
func _head() -> Image:
	var canvas := Image.create(36, 26, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 1, [
		".....H...............Y",
		"......HY...H........Y",
		".......HHY.YY......YG",
		".Y.......GYYYG....YG..G",
		"..YG.......GGYG..YG.YG",
		"...YGGGG....gYGGGGGG",
		".....GGGgg..bgGgggb",
		".......cggggggGGGgc",
	])
	_stamp(canvas, 1, 5, [
		"..............Y",
		"..Y..........YG",
		"...GYGGgggggYYGY",
		"....fgGGGghYGGFGg",
		"......hhfgYGFffFggg",
		".gggggggGYGffhhffggg",
		"..GGGGggGffhhccfffgc",
		"....ghhGgghhccggfhcc",
		"......hggchcgGGGGccc",
		"..GGGgggcccgGGGGgccc",
		"GGggffhhhhcgYYYggccc",
		".gffhhhccgGGYGGgccg",
		".....cgGGGgggghcgf",
		"...gGGGgggghhhggg",
		"..gFfffhhhhcgGGg",
		"......hhcgGGGgg",
		"........gGGgh",
		".......gg",
	])
	_stamp(canvas, 10, 7, [
		".....HHY....Y",
		"...HHYYYG..YG",
		".HHYYYGGYYYGg",
		"YGGGGggGGGYGgg....HHHY",
		"..gGcbWTe#gggGGYHHYggYG",
		"..gGbTJe#bGYYHHYGGGbbgGG",
		"...ggbbbbGGYGGGGGGGGGGgG",
		"...YGGGGYYGgggggggggggg",
		"..gHHYYGGgbWHbbbbbbbHW",
		".YYGGgggbbbHbbrrrrbbH",
		"GGGgggcbbrbrrRRPPRr",
		"..ggcbbbrrRRPrrrbbH",
		"....bcggggggggGGYYYg",
		"...gYYYYYYGGGGGGggg",
		"...gGgggggggggcc",
		"..gGgc",
		".gc",
	])
	# Two tapering, gold feelers, one extending above the snout.
	_stamp(canvas, 24, 3, [
		"......H",
		".......H",
		".......H",
		"......H",
		"....HY",
		"...Y",
		"..Y",
		".Y",
		"Y",
	])
	_stamp(canvas, 2, 12, [
		".H",
		"..H",
		"...HH.................HHH",
		".....HH............HHY",
		".......HH.......HHY",
		".........HHHHHHY",
	])
	_stamp(canvas, 21, 15, ["WH", "H"])
	return _outline(canvas, UMBER)


func _proof(path: String, sprites: Dictionary) -> Error:
	var sheet := Image.create(sprites.size()*40, 40*4, false, Image.FORMAT_RGBA8)
	var colors := ["203432", "172333", "cab991", "5a5a5a"]
	for bg in colors.size():
		sheet.fill_rect(Rect2i(0, bg*40, sheet.get_width(), 40), Color(colors[bg]))
		for i in sprites.size():
			var sprite: Image = sprites.values()[i]
			var pos := Vector2i(i*40+20, bg*40+20) - sprite.get_size()/2
			sheet.blend_rect(sprite, Rect2i(Vector2i.ZERO, sprite.get_size()), pos)
	for y in range(120, 160):
		for x in sheet.get_width():
			var v := sheet.get_pixel(x, y).srgb_to_linear().get_luminance()
			sheet.set_pixel(x, y, Color(v, v, v).linear_to_srgb())
	sheet.resize(sheet.get_width()*5, sheet.get_height()*5, Image.INTERPOLATE_NEAREST)
	return sheet.save_png(path)


func _init() -> void:
	var sprites := {
		"left_fist-icon": _jab_icon(), "right_fist-icon": _cross_icon(),
		"dragon_amp-icon": _amp_icon(), "dragon_head": _head(),
		"left_fist": _jab(), "right_fist": _cross(),
	}
	var err := DirAccess.make_dir_recursive_absolute(ART)
	for key: String in sprites:
		if err == OK: err = sprites[key].save_png(ART+key+".png")
	for argument in OS.get_cmdline_user_args():
		if err == OK and argument.begins_with("--proof="):
			err = _proof(argument.trim_prefix("--proof="), sprites)
	if err != OK: push_error(error_string(err))
	quit(err)
