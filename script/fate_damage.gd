extends RefCounted
## Enemy-side settlement only. Stage bosses and surviving wave enemies are
## direct children of their own run; never search for another run's player.
const RULE := preload("res://script/fate_symbols.gd")
const EXECUTE_FRACTION := 0.08

static func _blessing(actor: Node2D) -> Node:
	var run := actor.get_parent()
	if run == null: return null
	var reversal: Node = run.get(&"reversal")
	return reversal.get(&"blessing") if reversal != null else null

# A fan echoes the already mitigated tick. Snapshot its damage bonus here;
# the final hit must not roll a second bonus or execute during this preview.
static func echo(actor: Node2D, amount: float) -> float:
	var blessing := _blessing(actor)
	if blessing != null and (blessing.rule == RULE.LAST_STAND or blessing.rule == RULE.SPEED):
		return amount * blessing.damage_scale()
	return amount

static func resolve(actor: Node2D, amount: float, hp: float, maximum: float, final_hit := false) -> float:
	if amount <= 0.0 or hp <= 0.0: return amount
	var blessing := _blessing(actor)
	if blessing == null: return amount
	match blessing.rule:
		RULE.LAST_STAND, RULE.SPEED:
			if not final_hit: return amount * blessing.damage_scale()
		RULE.DRAGON:
			# Use the post-hit fraction. Tolerate only roundoff from the
			# subtraction at exactly 8%, including difficulty-scaled bosses.
			if amount < hp and hp - amount < maximum * (EXECUTE_FRACTION - 1e-12):
				blessing.execution(actor.global_position)
				return hp
	return amount
