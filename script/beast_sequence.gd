extends RefCounted
## One immutable pattern per cast. Only the next beat may sample a new position.
## No timers, per-frame allocations or combat RNG. Wind has its own two-body AI.
const FIRST := [
	[["bubble", "charge"], ["charge"], ["flood", "ebb"]],
	[["cross", "fork"], ["pounce"], ["mark", "pounce"]],
	[["gale"],["gale"],["dive"]],
	[["ember", "roll"], ["roll"], ["rim", "core"]],
]
const SECOND := [
	[["bubble", "charge", "breaker"], ["charge", "flood", "ebb"], ["flood", "ebb", "breaker"]],
	[["cross", "fork", "pounce"], ["pounce", "fork", "pounce"], ["mark", "pounce", "echo"]],
	[["gale"],["gale"],["dive"]],
	[["ember", "roll", "core"], ["roll", "rim", "core"], ["rim", "core", "rim"]],
]
const MOVES := {
	"gale":[&"wind_blades","风刃"], "dive":[&"dive","俯冲"],
	"charge":[&"tidal_charge","潮涌冲锋"], "bubble":[&"bubble_fall","水泡落点"],
	"flood":[&"tidal_lane","潮汐水道"], "ebb":[&"tidal_lane","回潮换道"], "breaker":[&"tidal_lane","横浪断流"],
	"pounce":[&"lightning_pounce","雷跃突袭"], "cross":[&"cross_lightning","交叉落雷"],
	"fork":[&"cross_lightning","旋转雷网"], "mark":[&"tracking_mark","雷印追击"], "echo":[&"tracking_mark","回雷"],
	"roll":[&"shell_roll","熔壳滚动"], "ember":[&"falling_ember","火种坠落"],
	"rim":[&"lava_ring","熔岩环"], "core":[&"falling_ember","熔心爆发"],
}
var moves: Array = []
var step := 0
var origin := Vector2.ZERO
var axis := Vector2.RIGHT
var mark := Vector2.ZERO
var hearth := Vector2.ZERO

func start(element: int, phase: int, pattern: int) -> void:
	moves = (SECOND if phase == 2 else FIRST)[element][pattern % 3]
	step = 0

func advance() -> bool:
	if step + 1 >= moves.size(): return false
	step += 1
	return true

func clear() -> void:
	moves = []
	step = 0

func _circle(out: Array[Dictionary], at: Vector2, radius: float) -> void:
	out.append({"kind":"circle","center":at,"radius":radius})

func _lane(out: Array[Dictionary], at: Vector2, dir: Vector2, width: float) -> void:
	out.append({"kind":"lane","a":at-dir*282.0,"b":at+dir*282.0,"width":width})

func build(out: Array[Dictionary], at: Vector2, target: Vector2, motion: Vector2, phase: int) -> Vector2:
	var move: String = moves[step]
	var aim := at.direction_to(target)
	if aim.is_zero_approx(): aim = Vector2.DOWN
	if step == 0:
		mark = target
		hearth = at
		axis = aim
	match move:
		"dive": return target
		"gale":
			var count := 3 if phase == 1 else 5
			for i in count: _lane(out,target+aim.orthogonal()*65.0*(i-count/2),aim,20.0)
		"charge","roll":
			# A retreating player must change lanes after the lock. The
			# extra distance is included in the telegraph, never added later.
			return target + aim*clampf(motion.dot(aim)*1.15,0,195)
		"pounce":
			# Lead a running target, but never track a dodge during the tell.
			var radius := at.distance_to(target)
			var tangent := aim.orthogonal()
			var lateral := motion.dot(tangent)
			if radius > 85.0 and absf(lateral) > absf(motion.dot(aim))*1.7:
				# Project a short arc for circling heroes. Straight-line
				# extrapolation would overshoot the circle by a full body.
				var radians := clampf(lateral * (0.73 if phase == 2 else 0.81) / radius,-1.15,1.15)
				return at + aim.rotated(-radians)*radius
			return target + (motion * (0.68 if phase == 2 else 0.78)).limit_length(112.0)
		"flood","ebb","breaker":
			# The return wave covers the old gaps. A third, perpendicular wave
			# blocks simply running with the flow in the second phase.
			if move == "flood":
				origin = target
				axis = aim
			if move == "breaker":
				origin = target
				axis = axis.orthogonal()
			var count := 4 if move == "ebb" else 3
			for i in count:
				var side := (float(i) - (count-1)*0.5) * 94.0
				_lane(out,origin+axis.orthogonal()*side,axis,24.0)
		"cross","fork":
			var direction := axis.rotated(PI/4) if move == "fork" else axis
			for dir: Vector2 in [direction,direction.orthogonal()]:
				_lane(out,target,dir,24.0)
			if phase == 2 and target.distance_to(mark) > 90.0: _circle(out,mark,33.0)
		"mark","echo":
			_circle(out,target,38.0)
			if move == "echo" and mark.distance_to(target) > 80.0: _circle(out,mark,36.0)
			if motion.length_squared() > 100.0:
				_circle(out,target+motion.normalized()*83.0,36.0)
			else:
				for sign_x in [-1.0,1.0]: _circle(out,target+axis.orthogonal()*sign_x*88,32.0)
		"rim","core":
			# Keep the same furnace center for the whole exchange. A player
			# standing at its heart can walk out before the next release.
			if step == 0 or moves[step-1] == "roll": hearth = at
			if move == "rim":
				out.append({"kind":"ring","center":hearth,"inner":64.0,"radius":144.0})
			else:
				_circle(out,hearth,49.0)
				out.append({"kind":"ring","center":hearth,"inner":138.0,"radius":190.0})
			if target.distance_to(hearth) > 200.0:
				_circle(out,target+(motion*0.64).limit_length(164.0),38.0)
		"bubble","ember":
			_circle(out,target,37.0)
			var count := 4 if phase == 2 else 2
			for i in count:
				_circle(out,target+aim.rotated(PI*0.5+TAU*i/count)*103.0,34.0)
	return target
