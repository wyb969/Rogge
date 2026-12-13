## godot --headless --rendering-method gl_compatibility -s tools/bake_rest_icons.gd
extends SceneTree

const OUT := "res://rogge_art/rest/"
const PALETTE := {
	"#": Color("142032"), "n": Color("263451"), "s": Color("475b76"),
	"a": Color("84a5b8"), "w": Color("d5ecf3"), "W": Color("fffaf0"),
	"b": Color("542233"), "g": Color("bf6426"), "G": Color("f8a433"),
	"Y": Color("ffdb66"), "H": Color("fff4bf"),
	"d": Color("842544"), "r": Color("c52847"), "R": Color("f54250"),
	"P": Color("ff806c"), "p": Color("ffc6a6"),
	"i": Color("234a90"), "I": Color("3278ce"), "C": Color("5ec8ea"),
	"t": Color("165269"), "j": Color("118c8d"), "J": Color("4ad6b1"),
	"T": Color("a2ffdf"),
	"v": Color("422967"), "u": Color("7343b3"), "V": Color("ad74ee"),
	"L": Color("e5bdff"),
}


func _pixels(icon: Image, x: int, y: int, rows: Array) -> void:
	for row in rows.size():
		for col in rows[row].length():
			var key: String = rows[row][col]
			if key == ".": continue
			assert(x + col > 0 and x + col < 31 and y + row > 0 and y + row < 31)
			icon.set_pixel(x + col, y + row, PALETTE[key])


func _outlined(icon: Image) -> Image:
	var out := icon.duplicate() as Image
	for y in range(1, 31):
		for x in range(1, 31):
			if icon.get_pixel(x, y).a == 0.0: continue
			for step: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
				var p := Vector2i(x, y) + step
				if icon.get_pixelv(p).a == 0.0:
					out.set_pixelv(p, PALETTE["#"])
	return out


func _heart() -> Image:
	var icon := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_pixels(icon, 2, 4, [
		".....PPPPPP......PPPPPr",
		"...PppppppPRr..PppppppPRr",
		"..PppWWWPPRRRrrPPPPPPPPPRr",
		".PpWWWPPPRRRRrRPRRRRRRRRPRr",
		".pWWWPPRRRRRRRRRRRRRRRRRRPr",
		"PpWWPPRRRRRRRRRRRRRRRRRRRRrd",
		"PpWPPRRRRRRRRRRRRRRRRRRRRRrd",
		"PpPPRRRRRRRRRRRRRRRRRRRRRrrd",
		"PpPRRRRRRRRRRRRRRRRRRRRRRrrd",
		"PPPRRRRRRRRRRRRRRRRRRRRRrrrd",
		".PPRRRRRRRRRRRRRRRRRRRRrrrd",
		".rPRRRRRRRRRRRRRRRRRRRrrrrd",
		"..rPRRRRRRRRRRRRRRRRRrrrrd",
		"...rRRRRRRRRRRRRRRRRrrrrd",
		"....rRRRRRRRRRRRRRRrrrrd",
		".....rRRRRRRRRRRRRrrrrd",
		"......rRRRRRRRRRRrrrrd",
		".......rRRRRRRRRrrrrd",
		"........rRRRRRRrrrrd",
		".........rRRRRrrrrd",
		"..........rRRrrrrd",
		"...........rrrrrd",
		"............rrrd",
		".............dd",
	])
	_pixels(icon, 9, 8, [
		".....bbbb",
		"....bWHHYb",
		"....bHYYGb",
		"....bHYYGb",
		".bbbbHYYGbbbb",
		"bWHHHHYYYYYYGb",
		"bHYYYYYYYYYYGb",
		"bHYYYYYYYYYYGb",
		"bYGGGYYYYGGGgb",
		".bbbbHYYGbbbb",
		"....bHYYGb",
		"....bHYYGb",
		"....bYGGgb",
		".....bbbb",
	])
	return _outlined(icon)


func _shield() -> Image:
	var icon := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_pixels(icon, 3, 2, [
		"...........WWWW",
		".........WWWWwwww",
		".......WWWWwwwwaaaa",
		"....WWWWWwwannnsaaaaaw",
		"WWWWWWwwwsnCCInnnssaawwwww",
		"WwwwwssnCCCCCIIiiinnnnsaaw",
		"WWasnCCCCCCCCIIiiiiiiinssa",
		"WWanCCwCCCCCCIIiiiiiiinsaa",
		"WwanCwCCCCCCIIiiiiiiiinsas",
		"wwsnCCCCCCCIIiiiiiiiiinsas",
		"wwsnCCCCCCIIIiiiiiiiiinsas",
		"wwsnCCCCCIIIHGiiiiiiiinsas",
		"wwsnCCCCIIIYHHGiiiiiiinsas",
		".wwsnCCIIIYHWYGgiiiiinsas",
		".wwsnCIIIYHYYYGGgiiiinsas",
		".wwanCIIIIGYYGGgniiiinsas",
		"..wwsnIIIIIGYGgniiiinsas",
		"..wwsnIIIIIIGgniiiiinsas",
		"...wwsnIIIIIIniiiiinsas",
		"...wwasnIIIIIiiiiinsaas",
		"....wwasnIIIIiiiinsaas",
		".....wwasnIIIiiinsaas",
		"......wwasnnnnnnsaas",
		".......wwassssssaas",
		"........wwaaaasaas",
		"..........wwaass",
		"...........wass",
		"............ss",
	])
	return _outlined(icon)


func _boot() -> Image:
	var icon := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_pixels(icon, 3, 4, [
		"...........WWTTTTJJJJJjt",
		"..........WTJJJJJJJJJJjt",
		"..........TJJJJjjjjjjjjt",
		".........TJJjjjtttttttt",
		".........jjttttJJJJJjt",
		".........ttJJJJJHYYYgt",
		"........TJJJJJJJGGGgt",
		"........TJJJJJjjjjjjt",
		".......TJJJJjjjHYYYgt",
		".......TJJjjjjjGGGgt",
		"......TJJjjjjjjjjjjt",
		"......TJJjjjtjjHYYYgt",
		".....TJJjjjttjjGGGGgt",
		".....TJjjjtttjjjjjjjtTTTTJ",
		"....TJJjjtttjjjjjjJJTTJJJJj",
		"....TJjjttttjjjjJJJTJJJJJJjt",
		"...jJjjtttttjjJJJJJJJJJJJjjt",
		"...jjjttttttjJJJJJJJJJJjjjjt",
		"..jjjttttttttjjjjjjjjjjjjtt",
		"..tttttttttttttttttttttttgg",
		"..GGGGGGGGGggGGGGGGGGYYYYGg",
		"..gggggggttggggggggggggggg",
		"..ttttttt..tttttttttttttt",
	])
	_pixels(icon, 2, 3, [
		"WW",
		"wWWW",
		"wWWWWW",
		".wWWWWWW",
		".awWWWWWWW",
		"..awWWWWWWWW",
		"...awwwWWWWWW",
		"....saawwWWWWW",
		".WWWWWwawwwWWWw",
		"..wWWWWWWwwWWWw",
		"...aawwwwwwWwwa",
		".....saaawwwwa",
		"...WWWwwWWwasa",
		".....aaawwasa",
		"........saas",
		".........ss",
	])
	_pixels(icon, 11, 13, [
		"..###",
		".#HHY#",
		"#HYGGg#",
		"#YYGGg#",
		"#GGggg#",
		".#ggg#",
		"..###",
	])
	return _outlined(icon)


func _hourglass() -> Image:
	var icon := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_pixels(icon, 5, 2, [
		".WWLLLLLLLLLLLLLLLLLV",
		"WLWLVVVVVVVVVVVVVVVVVu",
		"LLVVuuuuuuuuuuuuuuuVVv",
		".uvvVVVVVVVVVVVVVvvvv",
		"..#LLLLLLLLLLLLLLLV#",
		"..#LWLVuuuuuuuuVVLu#",
		"..#LWLVuuuuuuuuVVLu#",
		"...LWVuuuuuuuuuVVuv",
		"...LWVHHYYYYYYYGVuv",
		"....LVWHYYYYYYGGuv",
		".....LVWHYYYYGguv",
		"......LVWHYYGguv",
		".......LVWYGguv",
		"........LWYGuv",
		"........LWYGuv",
		".......LWVYVuvv",
		"......LWVuGuuVuv",
		".....LWVuuYuuuVuv",
		"....LWVuuuHuuuuVuv",
		"...LWVuuuuYuuuuuVuv",
		"...LWVuuuHHGuuuuVuv",
		"..#LWVuuHHYYGuuuVVu#",
		"..#LVuHHYYYYYGGuVVu#",
		"..#LVHYYYYYYYYYGGuV#",
		".LLLLLLLLLLLLLLLLLLLV",
		"WLLLVVVVVVVVVVVVVVVVVu",
		"LVVVuuuuuuuuuuuuuuuVuv",
		".uvvvvvvvvvvvvvvvvvvv",
	])
	_pixels(icon, 2, 11, [
		"..L",
		"..W",
		"LWWWL",
		"..W",
		"..L",
	])
	_pixels(icon, 23, 15, [
		"...L",
		"...W",
		"..LWL",
		"LWWWWWL",
		"..LWL",
		"...W",
		"...L",
	])
	return _outlined(icon)


func _init() -> void:
	var icons := {
		"max_hp": _heart(), "defense": _shield(),
		"move_speed": _boot(), "cooldown": _hourglass(),
	}
	var err := DirAccess.make_dir_recursive_absolute(OUT)
	for key: String in icons:
		if err == OK: err = icons[key].save_png(OUT + key + ".png")
	if err != OK: push_error(error_string(err))
	quit(err)
