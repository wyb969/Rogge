extends CanvasLayer
## The encounter already owns the result. This view never rolls or unpauses.
signal landed

const LAYOUT := preload("res://script/boss_hud_layout.gd")
const TOSS := preload("res://assest/sounds/pulse/coin_soft.wav")
const CATCH := preload("res://assest/sounds/pulse/coin.wav")
const SWAP := preload("res://assest/sounds/pulse/impact_steel.wav")
const GOLD := GamePalette.COIN_GOLD
const INK := GamePalette.INK
const LIGHT := GamePalette.HIT_FLASH_WHITE
const CONTACT := 1.02
const END := 2.10
const RADIUS := 21

# Left halves of two embossed dies, including their center column.
# Ink / shade / enamel / bevel / gleam / gold.
const HELM := [
	"...........g",
	"..........gw",
	".........gwl",
	".......sllwg",
	"w....sllwllg",
	"wwl.slwwllcg",
	".lwwlcllcccg",
	".sllwlscccsw",
	"..lllcsgsggl",
	"...ccgwwgllg",
	"..ssgssskkkg",
	"....skkkkkks",
	"....skkwwlks",
	"....ckkkkksg",
	"...slsskkksg",
	"...sllcssssg",
	"...cllckckck",
	"..ssccckckck",
	"....sslkckck",
	"......slclcl",
	".......ssclc",
	".........sss",
]
const MASK := [
	"..g.........",
	".gw.......g.",
	".gl......gwg",
	".gl.....glgl",
	".gll...scssg",
	".sgglsllclls",
	"..sgggcccclw",
	"...ssccsscll",
	"..cclllccscc",
	"....sccclcsc",
	"..sskkksclss",
	"..cskwglkscc",
	"...sckwwgksl",
	"...scckkkssc",
	"....glccskks",
	"....gllsclcc",
	".....glkkkks",
	".....sckgwgw",
	"......cskkkk",
	".......csccc",
	".......sccls",
	".........scc",
]
var suspended := false:
	set(value):
		suspended = value
		_sound.stream_paused = value
var _panel := Control.new()
var _sound := AudioStreamPlayer.new()
var _faces: Array[Texture2D] = []
var _rim: Texture2D
var _stage := 1
var _tails := false
var _age := 0.0
var _unit := 1.0
var _safe_top := 0.0

func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	hide()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(_paint)
	_panel.resized.connect(_fit)
	get_node("/root/AudioManager").configure_sfx(_sound)
	add_child(_sound)
	for tails in [false,true]:
		_faces.append(ImageTexture.create_from_image(_mint(tails)))
	_rim = ImageTexture.create_from_image(_mill())
	_fit()

func play(stage: int, reversed: bool) -> void:
	_stage = stage
	_tails = reversed
	_age = 0.0
	show()
	set_process(true)
	_panel.queue_redraw()
	_cue(TOSS,1.24,-6)

func _cue(stream: AudioStream, pitch: float, db: float) -> void:
	if get_node("/root/SettingsStore").sfx_linear <= 0.001: return
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.volume_db = db
	_sound.play()
	_sound.stream_paused = suspended

func _process(delta: float) -> void:
	if suspended or not is_processing(): return
	var prev := _age
	_age += delta
	if _age >= END:
		set_process(false)
		hide()
		_sound.stop()
		landed.emit()
		return
	if prev < CONTACT and _age >= CONTACT:
		if _tails: _cue(SWAP,0.83,-5)
		else: _cue(CATCH,0.86,-4)
	_panel.queue_redraw()

func _fit() -> void:
	# Limit the projection to a centered, CSS-scaled 320 x 280 design.
	var ui := LAYOUT.display_scale(self)
	_safe_top = 50*ui
	_unit = minf(1.55*ui,minf(_panel.size.x/320.0,(_panel.size.y-_safe_top)/280.0))
	_panel.queue_redraw()

# Mint the 43px coins just once, then project the textured faces during flight.
static func _mint(tails: bool) -> Image:
	var n := 2*RADIUS+1
	var image := Image.create(n,n,false,Image.FORMAT_RGBA8)
	var hue := GamePalette.ENEMY_RED if tails else GamePalette.PLAYER_CYAN
	var glint := GOLD.lightened(0.68)
	var bronze := GOLD.lerp(GamePalette.ENEMY_ORANGE,0.49).darkened(0.42)
	var die := MASK if tails else HELM
	var enamel := {"k":INK,"s":hue.darkened(0.53),"c":hue,"l":hue.lightened(0.42),"g":GOLD,"w":LIGHT}
	for y in range(-RADIUS,RADIUS+1):
		for x in range(-RADIUS,RADIUS+1):
			var r := Vector2(x,y).length()
			if r > RADIUS+0.33: continue
			var gleam := (x+y < -8 or absi(x+y-18)<3)
			var tint := INK.lerp(hue,0.14 if y<1 else 0.23)
			if r >= 20.2: tint = INK
			elif r >= 19.2: tint = glint if gleam else GOLD
			elif r >= 17.5: tint = GOLD if gleam else bronze
			elif r >= 16.4: tint = bronze.darkened(0.47)
			elif r >= 15.5: tint = GOLD if gleam else glint
			elif r >= 14.7: tint = INK
			elif absi(x)<=11 and y>=-11 and y<11:
				var mark: String = die[y+11][11-absi(x)]
				if enamel.has(mark): tint = enamel[mark]
			image.set_pixel(x+RADIUS,y+RADIUS,tint)
	for i in 24:
		var bead := Vector2i((Vector2.RIGHT.rotated(TAU*i/24)*18.4).round()) + Vector2i.ONE*RADIUS
		image.set_pixelv(bead,LIGHT if i%3==0 else glint)
	return image

static func _mill() -> Image:
	var n := 2*RADIUS+1
	var image := Image.create(n,n,false,Image.FORMAT_RGBA8)
	for y in range(-RADIUS,RADIUS+1):
		for x in range(-RADIUS,RADIUS+1):
			var r := Vector2(x,y).length()
			if r>RADIUS+0.33: continue
			var color := GOLD if x%3 else GOLD.darkened(0.38)
			if absi(x+6)<3: color = color.lightened(0.46)
			if absi(x)>15 or x>0: color = color.lerp(GamePalette.ENEMY_ORANGE,0.49).darkened(0.22)
			image.set_pixel(x+RADIUS,y+RADIUS,INK if r>=20.4 else color)
	return image

func _caption(copy: String, y: float, height: float, hue: Color) -> void:
	var font := UiFonts.ui_bold()
	var w := 300.0*_unit
	var px := maxi(1,roundi(height*_unit))
	var width := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while width>w and px>1:
		px = maxi(1,mini(px-1,floori(px*w/width)))
		width = font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var pos := ((_panel.size-Vector2(w,-_safe_top))*0.5+Vector2.DOWN*(y*_unit+0.5*(font.get_ascent(px)-font.get_descent(px)))).round()
	_panel.draw_string_outline(font,pos,copy,HORIZONTAL_ALIGNMENT_CENTER,w,px,maxi(2,roundi(2*_unit)),Color(INK,hue.a))
	_panel.draw_string(font,pos,copy,HORIZONTAL_ALIGNMENT_CENTER,w,px,hue)

func _spark(at: Vector2, size: float, color: Color) -> void:
	var arm := Vector2(size,size*0.22)
	_panel.draw_rect(Rect2(at-arm,arm*2),color)
	_panel.draw_rect(Rect2(at-Vector2(arm.y,arm.x),Vector2(arm.y,arm.x)*2),color)
	_panel.draw_rect(Rect2(at-arm*Vector2(0.41,1.86),arm*Vector2(0.82,3.72)),color)

func _impact(accent: Color, elapsed: float) -> void:
	var t := clampf(elapsed/0.62,0.0,1.0)
	if t >= 1.0: return
	var spread := 1.0-pow(1.0-t,3)
	_panel.draw_arc(Vector2.ZERO,43+55*spread,0,TAU,48,Color(accent,0.46*(1-t)),3*(1-t))
	for i in 24:
		var v := Vector2.RIGHT.rotated(TAU*i/24+0.16)
		v.y *= 0.68
		var radius := 47+(43+(i*31)%41)*spread
		var tint := Color(GOLD if i%3 else LIGHT,1.0-t)
		_panel.draw_line(v*radius,v*(radius+17-15*t),tint,1+i%2)
		if i%3==0: _spark(v*(radius-5),3*(1.0-t),tint)

func _paint() -> void:
	if _unit<=0.0 or _faces.size()!=2: return
	var entry := smoothstep(0.0,0.12,_age)
	var exit := smoothstep(END-0.14,END,_age)
	_panel.modulate.a = entry if _tails else entry*(1.0-exit)
	_panel.draw_rect(Rect2(Vector2.ZERO,_panel.size),Color(INK,0.79))
	var center := ((_panel.size+Vector2.DOWN*_safe_top)*0.5).round()
	var u := clampf((_age-0.07)/(CONTACT-0.07),0.0,1.0)
	var rise := 4.0*u*(1.0-u)
	var elapsed := _age-CONTACT
	var caught := elapsed>=0
	var accent := (GamePalette.HURT_FLASH_RED if _tails else GamePalette.PLAYER_CYAN) if caught else GOLD
	var bounce := sin(42.0*elapsed)*exp(-13.0*elapsed) if caught else 0.0
	var position := Vector2(12*sin(TAU*u)*rise,-5-54*rise-14*bounce)
	var tr := Vector2.ONE*_unit
	_panel.draw_set_transform(center,0,tr)
	for direction in [-1,1]:
		_panel.draw_rect(Rect2(126*direction-19,-126,38,1),Color(GOLD,0.45))
		_spark(Vector2(111*direction,-125.5),3.5,GOLD)
	_panel.draw_set_transform(center+Vector2.DOWN*47*_unit,0,Vector2(1,0.12)*_unit)
	_panel.draw_circle(Vector2.ZERO,41-15*rise,Color(Color.BLACK,0.57-0.32*rise))
	var axis := center+position*_unit
	_panel.draw_set_transform(axis,0,tr)
	for i in 4:
		_panel.draw_circle(Vector2.ZERO,49+7*i,Color(accent,0.041))
	if caught: _impact(accent,elapsed)
	# A complete turn always exposes both dies. An extra half turn lands tails.
	var turn := PI*(7 if _tails else 6)*u
	var face := cos(turn)
	var thickness := 3+8*absf(sin(turn))
	var size := 94.0*(0.76+0.24*entry+0.10*rise+0.12*bounce)
	var h := maxf(1.5,absf(face)*size)
	var rect := Rect2(-size/2,-(h+thickness)/2,size,h)
	_panel.draw_set_transform(axis,0.14*sin(PI*3*u)*rise,tr)
	# The milled rim must stay visible when the coin is edge-on.
	var die := _faces[int(face<0)]
	for i in range(ceili(thickness),0,-1):
		var band := rect
		band.position.y+=i
		_panel.draw_texture_rect(_rim,band,false)
	_panel.draw_texture_rect(die,rect,false)
	if caught:
		_spark(Vector2(-33,-32),4.4+2.1*cos(12.0*elapsed),LIGHT)
		_spark(Vector2(36,26),3.0+1.6*sin(12.0*elapsed),LIGHT)
	_panel.draw_set_transform_matrix(Transform2D.IDENTITY)
	_caption(L10n.text("第 %d 关 · 命运硬币") % _stage,-125.5,13.0,GOLD.lightened(0.58))
	if not caught:
		_caption(L10n.text("正面迎战 · 反面互换"),81,16.0,LIGHT)
	else:
		var title := L10n.text("反面 · 化身首领") if _tails else L10n.text("正面 · 迎战首领")
		_caption(title,(75 if _tails else 85)+8*(1-smoothstep(0.0,0.12,elapsed)),22,accent)
		if _tails: _caption(L10n.text("击败对手，选一张卡升一级"),105,14,LIGHT)
	if _tails and exit > 0.0:
		_panel.draw_rect(Rect2(Vector2.ZERO, _panel.size), Color("090928", exit))
