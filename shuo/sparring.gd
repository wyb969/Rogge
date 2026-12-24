extends RefCounted
## Exhibition only. Read the visible telegraph and send ordinary stick, dash
## and guardian commands. Never move the player directly or change damage.
var rng := RandomNumberGenerator.new()
var warned := -1
var last_move := -1
var reaction_ticks := 0
var evade := true
var sidestep := 1.0

func _init() -> void:
	rng.randomize()

func step(game: Node, enemy: Node) -> void:
	if enemy.is_dying:
		MobileInput.clear_move()
		return
	var player: Node = game.player
	var rig: Node = enemy.rig
	var delta: Vector2 = enemy.global_position - player.global_position
	var target: Vector2 = enemy.board.player_on_bridge()
	var cut: bool = rig.ability in rig.CUTS
	var gap: float = (target.x - (enemy.origin.x if cut else enemy.feet.x)) * enemy.side
	var move := delta.normalized() if delta.length() > 3.0 else Vector2.ZERO
	var group: int = rig.warned_group() if enemy.stance == enemy.Stance.FIGHT else -1
	if group != warned or rig.ability != last_move:
		warned = group
		last_move = rig.ability
		reaction_ticks = rng.randi_range(5,10)
		evade = rng.randf() < 0.98
		sidestep = -1.0 if target.y>0 else 1.0
	elif reaction_ticks>0:
		reaction_ticks -= 1
	MobileInput.controls_enabled = true
	if group>=0 and reaction_ticks==0 and evade:
		move = Vector2(-enemy.side,0) if gap>=-6.0 or rig.is_bolt() else Vector2.ZERO
		if not rig.is_bolt():
			if player.can_dash and not player.is_dash_invulnerable() and gap>(14.0 if cut else 21.0) and rig._active_group()<0:
				MobileInput.set_move_vector(Vector2(-enemy.side,0.0 if cut else sidestep*1.5))
				MobileInput.request_dash()
			elif cut and gap>=23.0 and not player.can_dash:
				move = Vector2(0,sidestep)
	MobileInput.set_move_vector(move)
	var powers: Node = game.beast_powers
	if player.player_health <= player.max_player_health*0.6 and powers.cooldowns[0]<=0:
		powers.cast(0)
	if powers.cooldowns[3]<=0 and group>=0 and (not player.can_dash or gap>48) and not player.is_dash_invulnerable() and not rig.is_bolt() and gap>15:
		powers.cast(3)
	if powers.cooldowns[1]<=0 and game.trials.elapsed>1.0:
		powers.cast(1)

func stop() -> void:
	MobileInput.clear_move()
	MobileInput.clear_dash()
	MobileInput.controls_enabled = false
