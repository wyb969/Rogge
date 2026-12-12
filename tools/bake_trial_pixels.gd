extends SceneTree
# Two original front views. Draw once in integer coordinates at the hero's
# pixel pitch. Nothing in the game needs to rasterize paths or read pixels.
const ART := "res://rogge_art/pixel-bosses/trials/"
const PALETTE := {
	"#":"19252b","x":"30343a","p":"384454","s":"4c6976","S":"74939a","a":"a2b8b0","A":"d0d9c6",
	"b":"634939","r":"8b5147","o":"b5634c","O":"d48159","B":"a98450","g":"c5a566","G":"dfbf80","Y":"f1d999","W":"f7e7c4",
	"t":"254c51","T":"386b6c","u":"569494","U":"83bab0","C":"70e3ed","I":"d9fbff",
	"d":"2e2745","v":"4d3864","V":"765192","l":"9c71bc","L":"d0a4df"
}
var pic: Image
var ink := {}

func _init() -> void:
	for key in PALETTE: ink[key] = Color(PALETTE[key])
	DirAccess.make_dir_recursive_absolute(ART)
	pic = Image.create(66,66,false,Image.FORMAT_RGBA8)
	_octopus()
	if not _finish("clockwork_octopus"):
		quit(1)
		return
	pic = Image.create(54,54,false,Image.FORMAT_RGBA8)
	_wizard()
	quit(0 if _finish("blink_wizard") else 1)

func _finish(id: String) -> bool:
	var base := pic.duplicate() as Image
	for y in range(1,pic.get_height()-1):
		for x in range(1,pic.get_width()-1):
			var at := Vector2i(x,y)
			if base.get_pixelv(at).a > 0: continue
			for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if base.get_pixelv(at+delta).a > 0:
					pic.set_pixelv(at,ink["#"])
					break
	var result := pic.save_png(ART + id + ".png")
	if result != OK:
		push_error("Could not write %s: %s" % [id, error_string(result)])
	return result == OK

func _dot(color: String, x: int,y: int) -> void:
	pic.set_pixel(x,y,ink[color])

func _oval(color: String, x: int, y: int, w: int, h: int) -> void:
	for j in range(-h,h+1):
		for i in range(-w,w+1):
			if i*i/((w+0.25)*(w+0.25)) + j*j/((h+0.25)*(h+0.25)) <= 1:
				_dot(color,x+i,y+j)

func _line(color: String, points: Array) -> void:
	for k in range(2,points.size(),2):
		var a := Vector2(points[k-2],points[k-1])
		var b := Vector2(points[k],points[k+1])
		var length := int(maxf(absf(b.x-a.x),absf(b.y-a.y)))
		for i in length + 1:
			pic.set_pixelv(a.lerp(b,i/float(maxi(1,length))).round(),ink[color])

func _shape(color: String, points: Array) -> void:
	var poly := PackedVector2Array()
	for n in range(0,points.size(),2):
		poly.append(Vector2(points[n],points[n+1]))
	for y in pic.get_height():
		for x in pic.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x,y),poly):
				_dot(color,x,y)
	_line(color,points+[points[0],points[1]])

func _rivet(x: int,y: int) -> void:
	_oval("#",x,y,2,2)
	_oval("B",x,y,1,1)
	_line("Y",[x-1,y,x,y-1])

# Tapered, curling chains of overlapping armoured vertebrae.
func _arm(points: Array, size: int, bright: bool) -> void:
	for layer in 2:
		for k in range(0,points.size(),2):
			var x: int = points[k]
			var y: int = points[k+1]
			var r := maxi(1,roundi(size * (1.0 - k / float(points.size()))))
			if layer == 0:
				_oval("#",x,y,r+1,r+1)
				continue
			if k >= 2 and r >= 2: _oval("#",x,y,r+1,r+1)
			_oval("p" if bright else "x",x,y,r,r)
			_oval("s" if bright else "t",x,y-1,r,maxi(r-1,0))
			if k % 6 == 0 and r >= 2:
				_oval("b",x,y,r-1,r)
				_oval("B",x,y-1,r-1,r-1)
				_line("G",[x-1,y,x-1,y-r+1,x,y-r])
			elif r >= 2:
				_line("a" if bright else "S",[x-r+1,y-1,x-1,y-r+1,x,y-r+1])
			if bright and r >= 3: _line("U",[x+1,y,x+1,y+1])

func _octopus() -> void:
	# Four pairs with independent curls. Deeper arms are blue-grey.
	_arm([22,38,19,44,13,43,8,39,6,34,7,30,10,29,11,31],4,false)
	_arm([43,37,49,40,55,39,59,36,60,32,59,29,56,30],4,false)
	_arm([29,44,28,50,28,54,26,57,23,57,21,55],4,false)
	_arm([37,44,36,50,37,55,40,58,43,57,43,55],4,false)
	_arm([20,37,15,40,11,45,8,49,5,48,3,45,4,42],4,true)
	_arm([46,37,51,41,54,45,57,48,61,47,62,43,60,41],4,true)
	_arm([24,43,20,48,18,54,15,59,10,60,7,58,7,55,10,54],5,true)
	_arm([41,43,45,48,47,54,50,59,55,60,58,58,58,55,55,54],5,true)
	# Brass wind-up key and its two lobes.
	_line("g",[32,6,32,12,33,12,33,6])
	for x in [28,37]:
		_oval("b",x,7,5,4)
		_oval("G",x,6,5,4)
		_oval("b",x,6,3,2)
		_oval("#",x,7,2,2)
		_line("W",[x-3,4,x-1,3,x+1,3])
	_rivet(33,8)
	# Mantle, cool shaded belly and sunlit helmet.
	_oval("#",33,30,19,20)
	_oval("p",33,30,18,19)
	_oval("s",32,28,17,17)
	_oval("S",31,25,15,13)
	_oval("a",29,23,11,11)
	_shape("A",[19,23,22,17,28,14,28,16,23,21,23,23])
	_line("I",[22,19,24,17,26,16])
	_shape("p",[28,12,37,12,39,20,27,20])
	_shape("g",[29,12,36,12,37,19,28,19])
	_line("W",[30,12,29,16])
	_line("b",[34,13,35,18])
	_line("s",[39,15,43,18])
	_line("p",[43,16,45,19])
	_line("W",[25,17,26,17])
	_dot("Y",31,16)
	_shape("b",[25,10,40,10,39,12,27,12])
	_line("Y",[26,10,36,10])
	# Front band, bolted cheeks, vents.
	_shape("#",[16,21,27,18,39,18,49,21,50,24,16,24])
	_shape("B",[17,21,26,19,39,19,49,21,49,23,17,23])
	_line("Y",[17,22,26,20,38,20,47,22])
	_line("W",[21,21,25,20])
	for x in [16,50]:
		_oval("#",x,32,5,10)
		_oval("b",x,32,4,9)
		_oval("B",x-1,31,3,8)
		_oval("G",x-1,29,3,5)
		_rivet(x,28)
		for y in [33,36]:
			_line("b",[x-2,y,x+2,y])
			_line("G",[x-2,y+1,x,y+1])
		_rivet(x,41)
	_shape("b",[23,43,42,43,40,48,27,48])
	_line("G",[25,45,40,45])
	for x in [28,31,34,37]:
		_line("#",[x,46,x,47])
	# Central optical drum. The bright emitter is on the beam origin.
	_oval("#",33,32,13,13)
	_oval("b",33,32,12,12)
	_oval("G",32,31,11,11)
	_oval("B",33,32,11,11)
	_oval("p",33,32,10,10)
	_oval("#",33,32,9,9)
	_oval("t",33,32,7,7)
	_oval("T",33,32,6,6)
	_oval("u",34,33,5,5)
	_oval("C",34,34,4,4)
	_oval("#",33,32,2,5)
	_oval("I",31,29,2,2)
	_line("I",[36,35,37,34])
	_line("C",[28,31,28,33])
	_line("U",[36,28,37,29])
	_line("U",[28,35,30,37])
	for at in [Vector2i(33,20),Vector2i(33,44),Vector2i(21,32),Vector2i(45,32)]:
		_rivet(at.x,at.y)

func _wizard() -> void:
	# Tattered violet train and deep folds, floating above a split hem.
	_shape("d",[17,26,34,26,37,38,45,46,36,44,38,48,30,46,26,50,17,45,7,47,12,40,15,34])
	_shape("v",[17,30,31,29,33,36,41,45,32,42,33,45,22,44,15,42,9,46])
	_shape("V",[18,30,30,30,29,36,33,41,24,40,15,42,18,37,13,40])
	_shape("l",[19,31,22,35,18,39,19,36,15,38])
	_shape("d",[21,34,29,33,33,44,26,49,17,44])
	_shape("B",[22,35,28,35,31,43,26,48,20,43])
	_shape("v",[23,35,27,35,30,43,26,46,21,43])
	_line("Y",[21,43,25,47])
	_line("G",[24,39,26,42,27,40])
	_line("l",[15,42,12,44])
	_line("V",[30,36,35,40])
	_line("l",[29,36,32,39])
	_line("B",[32,42,37,43])
	_line("Y",[33,42,34,42])
	_shape("V",[6,43,12,38,16,34,13,40])
	# Dark hood inside a crooked, crescent-clasped hat.
	_shape("d",[15,21,33,20,36,29,31,34,19,34,13,30])
	_shape("v",[16,23,20,26,22,30,27,31,33,26,34,30,27,34,18,32,15,30])
	_shape("#",[17,21,32,20,32,27,28,31,23,31,18,28])
	_line("T",[20,25,24,26,23,28,20,27])
	_line("T",[27,26,31,25,30,27,27,28])
	for x in [21,28]:
		_line("C",[x,26,x+2,26,x+1,27,x,27])
		_dot("I",x,26)
	_shape("V",[12,19,17,12,23,4,29,2,36,6,31,6,32,12,37,20])
	_shape("l",[14,18,21,10,24,5,29,3,25,7,24,12,21,16])
	_shape("v",[22,16,28,10,29,6,31,7,30,12,35,18])
	_shape("d",[14,16,22,14,31,14,34,17,18,20])
	_line("g",[16,16,23,15,31,15,33,16])
	_shape("d",[4,22,12,18,19,16,33,16,43,20,40,23,27,22,14,24,7,24])
	_shape("V",[5,21,13,18,20,16,33,16,41,20,27,19,13,22])
	_line("L",[6,21,14,18,22,17])
	_line("l",[28,17,34,18,38,20])
	_line("B",[9,23,21,21,35,21])
	# Gold crescent and hanging gemstone.
	_oval("b",24,14,5,5)
	_oval("Y",23,14,4,4)
	_oval("v",25,12,3,4)
	_line("W",[20,12,20,15,22,17])
	_dot("W",26,15)
	_line("L",[23,6,20,10])
	_dot("L",24,6)
	_line("V",[27,8,29,5])
	_line("L",[29,3,32,4])
	_line("C",[31,9,31,11])
	_line("U",[30,10,32,10])
	_dot("I",31,10)
	_line("B",[9,23,9,28])
	_oval("Y",9,29,1,2)
	_dot("W",9,28)
	# Left sleeve and floating rune.
	_shape("d",[16,29,11,32,7,33,8,39,15,37,20,32])
	_shape("V",[16,30,10,33,11,36,16,35,18,32])
	_line("L",[12,33,16,31,17,32])
	_line("G",[9,33,10,37])
	_oval("p",6,33,3,2)
	_line("a",[4,32,6,33,8,32])
	_line("C",[4,25,4,29])
	_line("C",[2,27,6,27])
	_dot("I",4,27)
	_dot("C",5,23)
	_dot("U",2,30)
	# Right cuff, leather grip and hooked frost blade.
	_shape("d",[33,28,38,32,42,32,41,38,33,36,29,32])
	_shape("V",[33,29,37,32,39,32,38,36,33,34,31,32])
	_line("l",[34,30,38,33])
	_line("G",[39,32,38,36])
	_shape("b",[37,40,43,30,45,31,39,41])
	_line("g",[38,39,43,32])
	_oval("s",41,35,2,2)
	_line("A",[40,34,42,34])
	_shape("s",[42,30,48,23,50,14,51,21,50,28,46,33])
	_shape("C",[43,30,48,24,50,18,50,25,46,31])
	_line("I",[50,16,50,23,48,28,46,31])
	_shape("B",[39,28,42,29,48,33,48,35,43,32,40,32])
	_line("Y",[39,28,42,30,47,33])
	_dot("W",44,31)
	# Double mantle, trim and pinned brooch.
	_shape("v",[14,29,25,32,35,28,33,33,25,37,17,34])
	_line("l",[15,29,19,31,25,33,33,30])
	_line("Y",[17,33,24,35,32,32])
	_oval("b",25,34,3,3)
	_oval("G",25,34,3,2)
	_oval("t",25,34,1,2)
	_line("C",[25,33,25,34])
	_dot("W",24,33)
