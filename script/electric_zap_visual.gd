extends RefCounted
## Silhouette, articulating bones, highlights and arcs share one baked cel.
## A profile is sampled once at admission. No joints or contours are built on draw.
const SHEET := preload("res://assest/overdrive/zap.png")
const ENEMY := preload("res://script/enemy_shell.gd")
const BOSS := preload("res://script/boss.gd")
const HEROES := preload("res://script/hero_roster.gd").FRAMES
const FRAMES := 16
const CELL := 128
const KINDS := [&"person", &"small", &"runner", &"tank", &"eye", &"knight",
	&"dinosaur", &"elephant", &"lion", &"bird", &"turtle", &"personB", &"personC", &"personD"]

func profile(actor: Node2D) -> Dictionary:
	var boss := actor is BOSS
	var sprite: Node2D
	var row := 0
	var height := 28.0
	var feet := 16.0
	var reverse := false
	var hero := false
	if actor is ENEMY:
		sprite = actor.sprite_2d
	elif boss:
		sprite = actor.mirror if "mirror" in actor else actor.sprite_2d
	else:
		sprite = actor.animated_sprite_2d
	if sprite is AnimatedSprite2D:
		hero = true
		var index := HEROES.find(sprite.sprite_frames)
		if index > 0: row = 10 + index
		var unit: float = sprite.scale.y if boss else actor._visual_base_scale.y
		height = unit * 17.0
		feet = unit * 10.0
	elif boss or actor.has_method("configure_guardian"):
		# BossPose anchors the toes 21/48 of a cell below centre, including
		# the offset of the atlas within the sprite, not the collision origin.
		if "role" in actor: row = 9
		elif "element" in actor: row = 7 + actor.element
		elif "attack_state" in actor or "rig" in actor: row = 5
		elif not boss: row = 3
		else: row = 6
		if sprite is Sprite2D:
			var rect: Rect2 = sprite.get_rect()
			var unit := sprite.global_scale.abs().y
			if boss: unit = absf(actor.base_sprite_scale.y * actor.global_scale.y)
			height = rect.size.y * unit * (0.76 if row == 9 else 0.62)
			feet = (rect.position.y + rect.size.y * 0.9375) * unit
			if actor.has_method("configure_guardian"): feet = 10.0 * absf(actor.global_scale.y)
	else:
		row = 1 + actor.archetype
		var unit := clampf(absf(actor.global_scale.y),0.4,3.0)
		height = 22.0 * unit
		feet = 10.0 * unit
		reverse = actor._source_facing < 0
	var span := maxf(38.0,roundf(height * 2.0))
	return {"kind":KINDS[row],"row":row,"boss":boss,"hero":hero,"sprite":sprite,
		"size":Vector2.ONE*height,"span":span,"feet":feet,"reverse":reverse,
		"phase":0 if hero or boss else actor.get_instance_id() % FRAMES}

func region(row: int, tick: int) -> Rect2:
	return Rect2((tick % FRAMES)*CELL,row*CELL,CELL,CELL)

func draw(canvas: Node2D, actor: Node2D, data: Dictionary, clock: float) -> void:
	var sprite = data.sprite
	if not is_instance_valid(sprite) or sprite.visibility_layer == 0: return
	var at: Vector2 = sprite.global_position + Vector2(0,data.feet)
	var left: bool = actor._facing_left if data.hero else sprite.flip_h != data.reverse
	var span: float = data.span
	var tick := floori(clock*FRAMES) + int(data.phase)
	var dst := Rect2((at - Vector2(0.5,0.75)*span).round(), Vector2(-span if left else span,span))
	canvas.draw_texture_rect_region(SHEET,dst,region(data.row,tick))
