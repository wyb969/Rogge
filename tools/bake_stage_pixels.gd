extends SceneTree
## Legacy ten-row preview only. Rebuild production sheets with node tools/monster_cast/bake.cjs.
## Keep the supplied poses as the masters. No runtime palette or filter pass.
const SOURCE := "res://assest/stage_monsters/"
const DEST := "user://legacy-stage-monsters/"
const FAMILIES := ["appliances","dino","fastfood","furniture","kitchen","stationery","vegetables","zoo"]
const SIZE := 32
const STRIDE := SIZE + 2
const AIR := 0
const INK := 1
const IVORY := 2
const ROSE := 23
const SIDES := [-34,-1,1,34]
const NEAR := [-34,-1,1,34,-35,-33,33,35]
# Each row is an ink, with an upper-left step and a lower-right step.
# Pool low-coverage intermediate shades into solid clusters.
const INKS := [
	["00000000",0,0,[]],
	["191c2d",1,1,["192831"]],
	["fff0c7",24,3,["f4e7c1","d9dcc3","d3bcb8","d9dda6"]],
	["ffce79",2,4,["f4cf82","f4dba1","e4c68f","eeb991"]],
	["e39946",3,5,["d4a65d","cfae86","b49b80"]],
	["b26443",4,6,["aa754b","be9383"]],
	["673941",5,1,["745040"]],
	["ff9360",3,8,["e88c62","daa388"]],
	["de5750",7,9,["c05f4f"]],
	["893249",8,6,["883f45"]],
	["d5e68a",2,11,["bfd38c","c1c994","b5d4bc"]],
	["92bf61",10,12,["8eab68","a6b08a"]],
	["478464",11,13,["587953"]],
	["304956",12,1,["384f40","324451","30636a"]],
	["d6e9d8",24,15,["bed1c5","bac1b1","9bbaa9"]],
	["87b8bd",14,16,["819ba1","a3a89b","92a595","939589","969b80","a3968f"]],
	["516c85",15,13,["526975"]],
	["d8a5d6",2,18,["b392b0","bea8aa","e6b6a8"]],
	["986cbc",17,19,["886a94"]],
	["584372",18,1,["53455e"]],
	["8ee0d3",14,21,["77c1b7"]],
	["35a8a5",20,13,["428e91"]],
	["ffd19b",2,7,[]],
	["ff8591",22,9,["d88590"]],
	["ffffeb",24,2,[]],
]

var _swatch := {}
var _colors: Array[Color] = []

func _init() -> void:
	for i in INKS.size():
		_colors.append(Color(INKS[i][0]))
		for hex in INKS[i][3]:
			_swatch[Color(hex)] = i
	if DirAccess.make_dir_recursive_absolute(DEST) != OK:
		push_error("Cannot create monster atlas directory")
		quit(1)
		return
	var preview := "--preview" in OS.get_cmdline_user_args()
	var proof := Image.create(8 * SIZE, 10 * SIZE, false, Image.FORMAT_RGBA8)
	proof.fill(Color("344b4c"))
	for family in FAMILIES:
		var src := Image.new()
		if src.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE + family + ".png")) != OK or src.get_size() != Vector2i(640,320):
			push_error("Unexpected source atlas " + family)
			quit(1)
			return
		var sheet := Image.create(640,320,false,Image.FORMAT_RGBA8)
		for row in 10:
			var master: Image
			for pose in (1 if preview else 20):
				var base := Vector2i(pose,row) * SIZE
				var tile := _clean(src,base)
				if pose == 0: master = tile.duplicate()
				if pose < 8:
					var key: String = family + str(row)
					for suffix in ["","_far","_end"]:
						_retouch(tile,master,key + suffix)
				sheet.blit_rect(tile,Rect2i(0,0,SIZE,SIZE),base)
				if pose == 0:
					proof.blend_rect(tile,Rect2i(0,0,SIZE,SIZE),Vector2i(FAMILIES.find(family),row)*SIZE)
		if not preview and sheet.save_png(DEST + family + ".png") != OK:
			push_error("Failed to write " + family)
			quit(1)
			return
	if preview:
		proof.resize(1024,1280,Image.INTERPOLATE_NEAREST)
		proof.save_png("user://stage-proof.png")
		print(ProjectSettings.globalize_path("user://stage-proof.png"))
	quit()

func _clean(src: Image, base: Vector2i) -> Image:
	var id := PackedByteArray()
	id.resize(STRIDE * STRIDE)
	var filled := PackedInt32Array()
	for y in SIZE:
		for x in SIZE:
			var c := src.get_pixelv(base + Vector2i(x,y))
			if c.a == 0: continue
			var i := (y+1)*STRIDE+x+1
			id[i] = _swatch[c]
			filled.append(i)
	var clean := id.duplicate()
	var border := PackedByteArray()
	border.resize(STRIDE*STRIDE)
	for i in filled:
		var pigment := id[i]
		var contacts := 0
		var boundary := false
		var votes := {}
		var best := 0
		var common := pigment
		for offset in NEAR:
			var k := id[i+offset]
			if k != AIR: contacts += 1
			elif offset in SIDES: boundary = true
			if k == INK or k == AIR: continue
			votes[k] = votes.get(k,0) + (2 if offset in SIDES else 1)
			if votes[k] > best:
				common = k
				best = votes[k]
		if contacts == 0:
			clean[i] = AIR
		elif boundary:
			border[i] = 1
			clean[i] = INK
		elif pigment != INK and pigment != ROSE:
			# Retain contrasting glints, teeth and the dark facial ink.
			var count: int = votes.get(pigment,0)
			if count < 3 and best >= 4 and (pigment != IVORY or best >= 8):
				clean[i] = common
	var out := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for i in filled:
		var k := clean[i]
		if k == AIR: continue
		var top := border[i-STRIDE] == 1
		var left := border[i-1] == 1
		var bottom := border[i+STRIDE] == 1
		var right := border[i+1] == 1
		if k != INK:
			if top and not bottom and (left or clean[i+1] == k or clean[i-1] == k):
				k = INKS[k][1]
			elif bottom and not top and (right or clean[i+1] == k or clean[i-1] == k):
				k = INKS[k][2]
			elif right and not left and clean[i+STRIDE] == k:
				k = INKS[k][2]
		out.set_pixel(i%STRIDE - 1, i/STRIDE - 1, _colors[k])
	return out

# Artist patches in the local coordinates of pose zero. Match the original
# landmarks in idle and walk cycles. Attack, hurt and defeat have their own
# expressions and must keep them. A dot leaves the underlying ink untouched.
const LETTERS := " #+uytbordWglmABQSNvxEh!*"
const FEATURES := {
	"appliances0": [12,7,["W#WWWWW#W","W##WWW##W","W##WWW##W","WWWWWWWWW","W!!###!!W","WWW#WWWWW"]],
	"appliances1": [10,8,["+oo++++++oo+","+o++####++o+","++++#oo#++++","+++++##+++++"]],
	"appliances6": [11,11,["++++++++++","+##++++##+","+#++++++#+","+!!+##+!!+"]],
	"dino0": [12,4,["ggg##.","g####m","g#*#ul","gg###g","gggggg"]],
	"dino2": [6,17,["gggg.","g###g","g#*#g","gg##g"]],
	"dino7": [7,4,["BB#Em","#*#u#","###u#","E##EE"]],
	"fastfood1": [12,15,["#rrrrrrr#","r##rrr##r","r##rrr##r","rrrrrrrrr","rrr###rrr"]],
	"fastfood5": [12,8,["o#ooo","o##oo","o###o","o#*#o","oo##o","!!ooo"]],
	"fastfood5_far": [21,7,["oo#o","o##o","###o","#*#o","##oo","oo!!"]],
	"kitchen5": [8,9,["+++u++++u+++","+u++u++u++u+","++++++++++++","+++u++++u+++","+u++++++++u+","++++++++++++","+++u++++u+++","+#++++++++#+","+##++++++##+","+##++++++##+","!!++####++!!","++++#oo#++++","+++++##+++++"]],
	"kitchen6": [9,9,["+++u++++u+++","+u+++uu+++u+","++++++++++++","+#++++++++#+","++##++++##++","++##++++##++","!!+++##+++!!","++++#++#++++","++++++++++++"]],
	"vegetables0": [9,15,["oooooor","#ooo##r","#ooo##r","o##oo!!","oooooor"]],
	"vegetables5": [6,16,["u#WW#W","W#WW#W","!W##W!","WWWWWW"]],
	"vegetables5_far": [15,17,["#WW##W","#WWWWW","W##WW!","WWWWWg"]],
	"vegetables5_end": [23,16,["#WW#W","#WW#W","W##W!","WWggg"]],
	"vegetables6": [11,14,["rrrrrrrrrrrr","r#rrrrrrrr#r","rr##rrrr##rr","rr##rrrr##rr","rooorr##rooo","rrrrrrrrrrrr"]],
	"vegetables8": [10,16,["oooooooooooo","o##oooooo##o","oo##oooo##oo","oo##oooo##oo","!!oo####oo!!","ooooo##ooooo"]],
	"zoo1": [15,9,["S##SS","S###S","S#*#S","SS##S","!!SSS"]],
}

func _retouch(img: Image, master: Image, key: String) -> void:
	if not FEATURES.has(key): return
	var mark: Array = FEATURES[key]
	var origin := Vector2i(mark[0],mark[1])
	var size := Vector2i(mark[2][0].length(),mark[2].size())
	var shift := Vector2i.ZERO
	if img != master:
		var best := 100000
		for dy in range(-3,4):
			for dx in range(-2,3):
				var cost := absi(dx) + absi(dy)
				for y in range(-1,size.y + 1):
					for x in range(-1,size.x + 1):
						var p := origin + Vector2i(x,y)
						var expect := master.get_pixelv(p)
						var actual := img.get_pixelv(p + Vector2i(dx,dy))
						if expect != actual:
							cost += 6 if expect == _colors[INK] or actual == _colors[INK] else 1
				if cost < best:
					best = cost
					shift = Vector2i(dx,dy)
	for y in size.y:
		for x in size.x:
			var pos := origin + shift + Vector2i(x,y)
			var idx := LETTERS.find(mark[2][y][x])
			if idx < 0 or img.get_pixelv(pos).a == 0.0: continue
			var interior := true
			for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				if img.get_pixelv(pos+d).a == 0: interior = false
			if interior:
				img.set_pixelv(pos,_colors[idx])
