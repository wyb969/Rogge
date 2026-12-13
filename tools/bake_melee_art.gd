## Run from the project root with godot --headless -s tools/bake_melee_art.gd
## Optional -- --proof=/tmp/melee.png writes a nearest-neighbor contact sheet.
extends SceneTree

const ART := "res://rogge_art/melee/"
const INK := Color("16202c")
# Shared forged steel and leather. Each family gets its own four-step enamel.
const COLORS := {
	"#": INK, "n": Color("2a384a"), "s": Color("475e71"), "a": Color("7e9da7"),
	"w": Color("c8d8ce"), "W": Color("fff5d8"),
	"b": Color("724630"), "c": Color("ad6d40"), "g": Color("e1a451"), "G": Color("ffda81"),
	"t": Color("1f545d"), "j": Color("348689"), "J": Color("69cabb"), "T": Color("b5f6dc"),
	"h": Color("823e2f"), "f": Color("ca5b2b"), "F": Color("ff9233"), "Y": Color("ffcd53"),
	"p": Color("4b4574"), "l": Color("7867ad"), "L": Color("bca1e2"), "P": Color("e0d9fc"),
	"i": Color("5983bc"), "I": Color("91c5e5"),
}


func _stamp(canvas: Image, x: int, y: int, lines: Array, mirror := false) -> void:
	for row in lines.size():
		for col in lines[row].length():
			var key: String = lines[row][col]
			if key != ".":
				var px: int = canvas.get_width() - 1 - x - col if mirror else x + col
				assert(px > 0 and px < canvas.get_width() - 1)
				assert(y + row > 0 and y + row < canvas.get_height() - 1)
				canvas.set_pixel(px, y + row, COLORS[key])


func _outline(canvas: Image) -> Image:
	var out := canvas.duplicate() as Image
	for y in range(1, canvas.get_height() - 1):
		for x in range(1, canvas.get_width() - 1):
			if canvas.get_pixel(x, y).a == 0.0:
				continue
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var p := Vector2i(x, y) + step
				if canvas.get_pixelv(p).a == 0.0:
					out.set_pixelv(p, INK)
	return out


# +X poses. Anchor (6,10), tip (31,5).
func _fang() -> Image:
	var canvas := Image.create(32, 20, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 8, [
		".Gg",
		"GTc#aasaas",
		"gJb#ssnssn",
		"cbn#nn#nn#",
		".b",
	])
	_stamp(canvas, 11, 5, [
		"...................W",
		"..................TW",
		".................JT",
		"................JJT",
		"..............jJJT",
		"tt.........tjjJJTT",
		"jjjtttttttjjJJJTT",
		"JjjjjjJJjjJJJJTT",
		"JJJJJTTJJJJJTTW",
		"TTTJTTJJJJTTWW",
		".WWTTTTTTTWW",
		"...WWWWWWW",
	])
	_stamp(canvas, 9, 4, [
		"...G",
		"..Gg",
		".Gg",
		".Gg#",
		"Gc###",
		"g#WTj#",
		"c#TJt#",
		".b#t#",
		"..ggb",
		"...Ggc",
		"....cb",
		"....b",
	])
	return _outline(canvas)


# Anchor (8,15), star (35,15), outer edge (47,15).
func _maul() -> Image:
	var canvas := Image.create(48, 30, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 12, [
		".GGg..............GGgg",
		"WGgc#ccbccbccbcc#Ggc#aawaa",
		"Ggcc#cbccbccbccb#ggc#ssaas",
		"gYfb#bccbccbccbc#gcb#nnssn",
		"cfhb#bbbcbbcbbcb#ccb#nnnnn",
		".bbn..............bbbn",
	])
	_stamp(canvas, 24, 2, [
		"..WWGGGGGGGGGGGGGGWW",
		".WGggggccccccccggggGG",
		"GWggcaaaaaaaaaaaacgggG",
		"Ggcassssssssssssssacgg",
		"gcnsnnnssssssssnnnnscc",
		".b#hfffffYYYYfffffh#b",
		"..#nhhhhfYWWYfhhhhn#",
		"..asnssssFYYFssssnsn",
		"..assssnnfFYfnnssssn",
		".assnnnnhfYYfhnnnsssn",
		"assnnnnhfYWWYfhnnnsssn",
		"asnnnhfFYWWWWYFfhnnnsna",
		"snhffFYYWWWWWWYYFffhnns",
		"nnhffFYYWWWWWWYYFffhnnn",
		"nnnnhhfFYWWWWYFfhhnnnnn",
		".nnnnnnhfYWWYfhnnnnnnn",
		"..nnnnnnhfYYfhnnnnnnn",
		"..nnnnnnnfFYfnnnnnnn",
		"..nnnnnnnFYYFnnnnnnn",
		"..#nhhhhfYWWYfhhhhn#",
		".b#hfffffYYYYfffffh#b",
		"gcnsnnnnnnnnnnnnnnnscc",
		"GGcgassssssssssssagcgg",
		"Ggggcnnnnnnnnnnnncgggc",
		".ggcccccccccccccccccb",
		"..bbbbbbbbbbbbbbbbbb",
	])
	return _outline(canvas)


# Anchor (10,10), tip (71,10). The curling silk has a separate contour.
func _pike() -> Image:
	var canvas := Image.create(72, 20, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 1, 8, [
		"....Gg.............Gg..........................GGg",
		"..Wagc#asaasaasaasaGc#IIPPPPIIIIIIIIIIIIIIPPIIIggc",
		"PILscb#snsnnsnnsnnscc#iiIIIiiiiiiiiiiiiiiIIiiiiccb",
		"..spbb#nn#nn#nn#nn#bb#pppppppppppppppppppppppppbbb",
		"....cb.............cb..........................cbb",
	])
	_stamp(canvas, 27, 2, [
		"............PPP",
		"...........PLllLP",
		"......P...PLp..lLP",
		"......LPPPPL...lLP",
		".......LLLl...lLPPPL",
		"............lLPPPLllL",
		"...........lpplllllpgG",
		"....................cg",
		"....................bc",
		".............pllLLLPbc",
		"...........lLPPPLLllp",
		"..........LPLLllp..lp",
		".P...PPP.PPLllp...ll",
		".PP.PLLPPPLlp...ppl",
		"..LLLlpLLLlp",
		"....pp..pp",
	])
	_stamp(canvas, 47, 5, [
		"...G",
		"...GgPPI",
		".G.g#WPWWWWWW",
		".Ggc#IIPPPPPWWWWWW",
		"Gg#pgWIIIIIIPPPPPWWWWW",
		"gg#WPWPPPPPPPPWWWWWWWWWW",
		"cc#LgiilllliiiiiiiIIII",
		".cbp#LpppplllllliI",
		".c.b#LliiiiiI",
		"...cblL",
		"...b",
	])
	return _outline(canvas)


# Draw icons on their final grid so turns and diagonals keep even pixel widths.
func _fang_icon() -> Image:
	var shape := [
		".......................W",
		".......................T",
		"......................JT",
		"......................JT",
		".....................jJT",
		"....................jJJT",
		"...................jJJTW",
		"..................jJJTT",
		".................jJJJTW",
		"................tjJJTT",
		"...............tjJTTTW",
		"..............tjJTTTW",
		".............tjTTJTW",
		"............tjJJJTTW",
		"......GG...tjJJJTTW",
		".......gg#tjJJTTWW",
		".......Gc#jJJTTW",
		".......g#WTj#WW",
		"......a##TJ#c",
		".....asn##gc",
		"....asnsn.Gc",
		"...asnns...gb",
		".Ggasnn",
		"GTc#nn",
		"gJbb",
		".cb",
	]
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 3, 3, shape, true)
	canvas = _outline(canvas)
	var front := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(front, 3, 3, shape)
	canvas.blend_rect(_outline(front), Rect2i(0, 0, 32, 32), Vector2i.ZERO)
	return canvas


func _maul_icon() -> Image:
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 2, 12, [
		"............GGg",
		"...........Gaagc",
		"..........gcsssgc",
		".........cbccnncb",
		"........cbcbccbb",
		".......ccbbbbb",
		"......cbccbcb",
		".....cbbcccb",
		"....ccbcbcb",
		"...Gccbbcb",
		"..GGgcbcb",
		".GGggcbb",
		"WgFFccb",
		"GgYYhcb",
		".gfhbb",
		"..ccb",
		"...b",
	])
	_stamp(canvas, 3, 2, [
		".............GGG",
		"............WWggG",
		"...........GWgaga",
		"..........GWgasa#",
		".........Ggasns##..aa",
		"........Ggasnnh#nsaaas",
		".......GgasnnfFhnsassn",
		"......GgasnnnfYhnnssn",
		".....GgasnnnhFYFhnnnn",
		"....GgasnnnhFYWWFhnnsn#GG",
		"...GgasnhhfFYWWWWFfhh#aGc",
		"...ggsnhfFYYWWWWWWYYFfhsGc",
		"...gc#hhfFYYWWWWWWYYFfhngc",
		"....b#nnhhfFYWWWWFfhhnsgcc",
		".......ssnnhFWWYFhnnnsgcc",
		"........snnnhFYFhnnnsgcc",
		".......assnnnhYhnnnsgcc",
		".......nsssnnhFfnnsgcc",
		"........nnnn#nhnnsgcc",
		"............##nnsagc",
		".............b#sagc",
		".............cggGc",
		"..............ccc",
	])
	return _outline(canvas)


func _pike_icon() -> Image:
	var canvas := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_stamp(canvas, 2, 11, [
		"................I",
		"...............IIi",
		"..............IIip",
		".............IIip",
		"............IIip",
		"...........IIip",
		"..........IIip",
		".........IIip",
		"........GIip",
		".......aGgp",
		"......asnb",
		".....asn#",
		"....asnn",
		"...Ggsn",
		"..IGcg",
		".PIlp",
		"Ilp",
		"p",
	])
	_stamp(canvas, 2, 5, [
		".........PP",
		"........PLL",
		".......PLp",
		"........LLPP",
		"....PP..pLLPP",
		"...PPLP..pPLLP",
		".P.Pp.LPPPPlll",
		".LPP..pLLLLplpp",
		"..ll...ppplLLPpg",
		"..............LPg",
		"...............lPL",
		"...............LLP",
		"...............pLP",
		"...............LP",
		".............PLLP..P",
		"............PLLp..LLP",
		"............LLp...pLP",
		"............pLLlplLP",
		".............pLLLPP",
		"...............pp",
	])
	_stamp(canvas, 13, 2, [
		"................W",
		"..............PWI",
		"............PPWW",
		"..........PPWWIi",
		"........PPWWWIi",
		".......PPWWWIip",
		"......PPWWWIIl",
		".....PPWWIIilp",
		"....PPWWIillp",
		".G..WPWIillp",
		".Gg#WPIlllp",
		"..gc#Iillp",
		".G#Wgc#lp",
		"gg#PLgc",
		".cb#cGGg",
		"..bc...c",
	])
	return _outline(canvas)


func _proof(path: String, poses: Array, icons: Array) -> Error:
	var out := Image.create(256, 120, false, Image.FORMAT_RGBA8)
	out.fill(Color("213435"))
	for i in 3:
		var pose: Image = poses[i]
		var icon: Image = icons[i]
		var center := Vector2i(40, 20 + 40*i)
		out.blend_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), center - pose.get_size()/2)
		out.blend_rect(icon, Rect2i(0, 0, 32, 32), center + Vector2i(40, -16))
		pose = pose.duplicate() as Image
		pose.resize([45, 68, 113][i], roundi(pose.get_height()*[45.0, 68.0, 113.0][i]/pose.get_width()), Image.INTERPOLATE_NEAREST)
		out.blend_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), Vector2i(185, center.y) - pose.get_size()/2)
	out.resize(1536, 720, Image.INTERPOLATE_NEAREST)
	return out.save_png(path)


func _init() -> void:
	var names := ["twin_fangs", "star_maul", "cloud_pike"]
	var poses := [_fang(), _maul(), _pike()]
	var icons := [_fang_icon(), _maul_icon(), _pike_icon()]
	var err := DirAccess.make_dir_recursive_absolute(ART)
	for i in names.size():
		if err == OK:
			err = poses[i].save_png(ART + names[i] + ".png")
		if err == OK:
			err = icons[i].save_png(ART + names[i] + "-icon.png")
	for argument in OS.get_cmdline_user_args():
		if err == OK and argument.begins_with("--proof="):
			err = _proof(argument.trim_prefix("--proof="), poses, icons)
	if err != OK:
		push_error(error_string(err))
	quit(err)
