extends Node2D
## Local X is the locked attack direction. Units in this encounter are low-resolution pixels.
## The caller advances one tick at 60 Hz, samples try_hit(), then advances again.
## Use a separate transform for the moving actor and the stationary attack origin.

const DANGER_ART := preload("res://script/danger_art.gd")
const DB = preload("res://shuo/timing.gd").CLIPS
const BODY := preload("res://shuo/frames.gd")
const FX = [preload("res://shuo/art/tide_fx.png"), preload("res://shuo/art/bolt_fx.png"),
    preload("res://shuo/art/scar_fx.png"),null,
    preload("res://shuo/art/twins_fx.png"),
    preload("res://shuo/art/rift_fx.png"),
    preload("res://shuo/art/tempest_fx.png"),
    preload("res://shuo/art/awaken_fx.png"),
    preload("res://shuo/art/bolt_fx.png")]
const PERSPECTIVE := 1.0 / 3.0
const MOVE_TIDE := 0
const MOVE_BOLT := 1
const MOVE_SCAR := 2
const IDLE := 3
const TWINS := 4
const RIFT := 5
const TEMPEST := 6
const AWAKEN := 7
const CHARGED_BOLT := 8
# All bolt frames refer to the original 60 Hz animation. The rig samples it at 2x.
const BOLT_SPEED := 2
const BOLT_LOCK := 36
const BOLT_RELEASE := 68
const BOLT_LAND := 86
const BOLT_FLASH := 114
const BOLT_TARGET := Vector2(110,0)
const BOLT_HALF_WIDTH := 13.5
const BOLT_RADIUS := 22.5
# X reach, depth and half-angle in ellipse space. A committed arc is anchored
# at the first cutting pose, so its outer edge cannot drift during the lunge.
const SWEEPS := {
    MOVE_TIDE: [Vector3(118,64,63), Vector3(130,70,68), Vector3(154,79,72)],
    TWINS: [Vector3(143,72,68), Vector3(169,85,75)],
    TEMPEST: [Vector3(128,70,65), Vector3(148,78,69), Vector3(176,90,75)]
}
const CUTS := {MOVE_SCAR: Vector2(212,32), RIFT: Vector2(270,41)}
const ARC_STEPS := 40
# A negative value selects a standard action. Frames 12–131 are the vulnerable hold.
var stagger_frame := -1
var _previous := -1
var _height := 0.0
var storm := false

var ability := 3
var frame := 0
var clip: Dictionary = DB[IDLE]
var show_fx := true
var warn := true
var ended := false
var stride := 0
var defeated := false
var paid: Dictionary = {}
var damage_flash := 0
var cooldown := 0
var _subframe := 0.0
var _arcs: Array[PackedVector2Array] = []
var _pivots: Array[Vector2] = []
var _slope: Array[float] = []

func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func begin(index: int) -> void:
    if defeated: return
    ability = clampi(index, 0, CHARGED_BOLT)
    clip = DB[ability]
    frame = 0
    ended = false
    paid.clear()
    _subframe = 0.0
    _arcs.clear()
    _pivots.clear()
    _slope.clear()
    if ability in SWEEPS:
        for group in clip.groups.size():
            var shape: Vector3 = SWEEPS[ability][group]
            var pivot := Vector2(root_x(clip.groups[group][0]),0)
            var arc := PackedVector2Array()
            var angle := deg_to_rad(shape.z)
            for i in ARC_STEPS+1:
                var theta := angle * (2.0*i/ARC_STEPS - 1.0)
                arc.append(pivot + Vector2(cos(theta)*shape.x,sin(theta)*shape.y))
            _arcs.append(arc)
            _pivots.append(pivot)
            _slope.append(tan(angle))
    queue_redraw()

func is_bolt() -> bool:
    return ability==MOVE_BOLT or ability==CHARGED_BOLT

func tempo() -> float:
    if is_bolt(): return BOLT_SPEED
    if ability in [IDLE,AWAKEN]: return 1.0
    return 1.28 if storm else 1.16

func _lock_frame(group: int) -> int:
    # Give at least 16 physics ticks of frozen aim before the first flight segment.
    return BOLT_LOCK if is_bolt() else clip.locks[mini(group,clip.locks.size()-1)]

func tracking_group() -> int:
    # The interval between two separate telegraphs is a new aiming window.
    if ended or ability in [IDLE,AWAKEN]: return -1
    for i in clip.locks.size():
        if frame < _lock_frame(i):
            return i if i==0 or frame>clip.groups[i-1][1] else -1
    return -1

func warned_group() -> int:
    if not warn or ended or defeated: return -1
    for i in clip.groups.size():
        if frame <= clip.groups[i][1]:
            return i if frame >= _lock_frame(i) else -1
    return -1

func advance_one() -> void:
    if ended or defeated: return
    damage_flash = maxi(0,damage_flash-1)
    cooldown = maxi(0,cooldown-1)
    if has_opening() and ability != AWAKEN:
        # Still play the whole sheathing pose, compress only the long inactive tail.
        frame += ceili(float(clip.frames-clip.open)/(9.0 if storm else 13.0))
    else:
        _subframe += tempo()
        var steps := floori(_subframe)
        _subframe -= steps
        frame += steps
    if frame >= clip.frames:
        if ability == IDLE: frame = 0
        else:
            frame = clip.frames-1
            ended = true
    queue_redraw()

func is_armored() -> bool:
    return not (ended or defeated) and frame >= clip.armor[0] and frame < clip.armor[1]

func has_opening() -> bool:
    return not (ended or defeated) and ability != IDLE and frame >= clip.open

func root_x(at: int = -1) -> float:
    return float(clip.offset[frame if at < 0 else at][0])

func _active_group() -> int:
    if ended or defeated: return -1
    if ability in [MOVE_TIDE,TEMPEST]:
        for k in range(clip.marks.size()):
            var passed: int = frame - clip.marks[k]
            if passed >= 0 and passed <= (5 if k == 7 else 2):
                return 0 if k < 2 else (1 if k < 7 else 2)
    else:
        for k in range(clip.groups.size()):
            if frame >= clip.groups[k][0] and frame <= clip.groups[k][1]:
                return k
    return -1

func _arrow_x(at: int) -> float:
    var t := float(at-BOLT_RELEASE)/(BOLT_LAND-BOLT_RELEASE)
    return lerpf(-6.0,BOLT_TARGET.x,clampf(t,0,1))

func _crosses_arrow(p: Vector2, previous: Vector2) -> bool:
    # Intersect the arrow and the player's relative path over both sampled frames.
    # A one-frame test would leave a gap on every second source pixel interval.
    if not previous.is_finite(): previous = p
    var x0 := previous.x-_arrow_x(frame-BOLT_SPEED)
    var x1 := p.x-_arrow_x(frame)
    if x0 < -0.0001 or x1 > 0.0001: return false
    var t := clampf(x0/maxf(x0-x1,.0001),0.0,1.0)
    return absf(lerpf(previous.y,p.y,t))<=BOLT_HALF_WIDTH+.0001

func _contains_ground(p: Vector2, group: int, previous := Vector2.INF) -> bool:
    # p is the unprojected target center. Dimensions already include the hurtbox allowance.
    if ability in SWEEPS:
        var shape: Vector3 = SWEEPS[ability][group]
        var d := (p-_pivots[group])/Vector2(shape.x,shape.y)
        return d.x >= 0.0 and absf(d.y) <= d.x*_slope[group] and d.length_squared() <= 1.00001
    if ability in CUTS:
        var size: Vector2 = CUTS[ability]
        return p.x >= 0.0 and p.x <= size.x and absf(p.y) <= size.y
    if is_bolt():
        if group == 1:
            return p.distance_to(BOLT_TARGET) <= BOLT_RADIUS+.0001
        return _crosses_arrow(p,previous)
    return false

func follows_arrow(group: int) -> bool:
    return is_bolt() and group==1 and paid.has(0)

func try_hit(center: Vector2, invulnerable := false, previous := Vector2.INF) -> int:
    # One adversary. A miss or an immune contact spends no hit group.
    var group := _active_group()
    if group < 0 or paid.has(group) or invulnerable: return 0
    # The shock is a separate pulse. The hero still owns damage immunity.
    if cooldown>0 and not follows_arrow(group): return 0
    if not _contains_ground(center,group,previous): return 0
    paid[group] = true
    cooldown = 27
    return int(clip.groups[group][2])

func _telegraph() -> void:
    var group := warned_group()
    if group<0: return
    var active := _active_group()==group
    # Follow the actual locked window, including the return stroke.
    var start := _lock_frame(group)
    if group > 0: start = maxi(start, clip.groups[group-1][1] + 1)
    var progress := clampf(float(frame-start) / maxi(1,clip.groups[group][0]-start),0.0,1.0)
    var charge := Color("81eaff") if storm else Color("ffc36a")
    draw_set_transform(Vector2.ZERO,0,Vector2(1,PERSPECTIVE))
    if ability in SWEEPS:
        if not active:
            var shape: Vector3 = SWEEPS[ability][group]
            var pivot := _pivots[group]
            draw_set_transform(Vector2(pivot.x,0),0,Vector2(1,PERSPECTIVE*shape.y/shape.x))
            DANGER_ART.sector(self,Vector2.ZERO,shape.x,0,deg_to_rad(shape.z),progress)
        if active:
            # The wave is drawn all the way to the cutting edge of the hitbox.
            draw_polyline(_arcs[group],Color(charge,.48),6.0)
            draw_polyline(_arcs[group],Color("fffbe5"),2.5)
            for i in range(4,ARC_STEPS,8):
                var tip: Vector2 = _arcs[group][i]
                draw_line(tip.lerp(_pivots[group],.35),tip,Color(charge,.75),1.5)
    elif ability in CUTS:
        var size: Vector2 = CUTS[ability]
        var tip := Vector2(size.x,0)
        if active:
            draw_line(Vector2.ZERO,tip,Color("7a0613"),13)
            draw_line(Vector2.ZERO,tip,Color("ff293d"),7)
            draw_line(Vector2.ZERO,tip,Color("fff6cf"),2)
        else:
            DANGER_ART.lane(self,Vector2.ZERO,tip,size.y,progress)
    elif is_bolt():
        if frame<BOLT_LAND:
            var arrow := Vector2(_arrow_x(frame),0)
            DANGER_ART.lane(self,arrow,BOLT_TARGET,BOLT_HALF_WIDTH,progress,true,true)
        var grounded := frame>=BOLT_LAND
        draw_circle(BOLT_TARGET,BOLT_RADIUS,Color("ef472d70") if grounded else Color("d1232c45"))
        draw_arc(BOLT_TARGET,BOLT_RADIUS,0,TAU,48,Color("ffd578") if grounded else Color("ff7335"),1.8)
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _bolt_ring() -> void:
    # The inner ring in the original sprite is a charge cue. The outer line is
    # the exact boundary, drawn after the impact sprite even at low effect levels.
    if not is_bolt() or not warn or ended or frame<BOLT_LAND or frame>=128: return
    var age := frame-BOLT_FLASH
    var fade := 1.0-smoothstep(2.0,14.0,float(age))
    var color := Color("74eaff")
    draw_set_transform(BOLT_TARGET,0,Vector2(1,PERSPECTIVE))
    if age<0:
        var progress := float(frame-BOLT_LAND)/(BOLT_FLASH-BOLT_LAND)
        draw_arc(Vector2.ZERO,BOLT_RADIUS,-PI/2,-PI/2+TAU*maxf(progress,.01),48,Color.WHITE,2.6)
    else:
        draw_circle(Vector2.ZERO,BOLT_RADIUS,Color(color,.29*fade))
        draw_arc(Vector2.ZERO,BOLT_RADIUS,0,TAU,48,Color(color,fade),3)
        for i in 8:
            var dir := Vector2.from_angle(i*TAU/8.0)
            var bend := dir*11.0+dir.orthogonal()*sin(frame*2.0+4*i)*5
            draw_polyline(PackedVector2Array([Vector2.ZERO,bend,dir*BOLT_RADIUS]),Color(Color.WHITE,.92*fade),1.6)
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _blade_wave() -> void:
    if not show_fx or not warn: return
    var group := warned_group()
    if group<0 or (ability not in SWEEPS and ability not in CUTS): return
    var first: int = clip.groups[group][0]
    var mark := group
    if ability in [MOVE_TIDE,TEMPEST] and frame>=first:
        for j in clip.marks.size():
            if clip.marks[j]>frame: break
            first = clip.marks[j]
            mark = j
    var age := frame-first
    var color := Color("83edff") if storm else Color("ffbf62")
    if age<0:
        # Telegraph the next edge on the weapon just before impact, including the echo.
        if age>=-8:
            var point := Vector2(root_x()+8,-21)
            var span := 12.0+age
            draw_line(point-Vector2(span,0),point+Vector2(span,0),color,1)
            draw_line(point-Vector2(0,span*.5),point+Vector2(0,span*.5),Color.WHITE,1)
        return
    if age>6: return
    var fade := 1.0-smoothstep(2.0,7.0,float(age))
    var line := PackedVector2Array()
    if ability in SWEEPS:
        var shape: Vector3 = SWEEPS[ability][group]
        var x := _pivots[group].x
        var h := -17.0 if mark%2==0 else 14.0
        for i in 21:
            var t := float(i)/20.0
            line.append(Vector2(x+shape.x*t,-16+h*(1.0-t+age*.09)-sin(PI*t)*8.0))
        draw_polyline(line,Color(color,.27*fade),5)
        draw_polyline(line,Color(color,fade),2)
        draw_polyline(line,Color(Color.WHITE,fade),.8)
    else:
        var tip: Vector2 = CUTS[ability]
        var y := -14.0 if group==0 else -9.0
        line = PackedVector2Array([Vector2(2,y+6),Vector2(tip.x*.35,y),Vector2(tip.x*.8,y-1),Vector2(tip.x,y-7)])
        draw_polyline(line,Color(Color("460813"),.78*fade),9)
        draw_polyline(line,Color(Color("f72842"),fade),4)
        draw_polyline(line,Color(Color("fff3a6"),fade),1.5)
    if storm:
        # Fixed sample count and deterministic jitter keep thunder independent of gameplay RNG.
        var spark := PackedVector2Array()
        var a := line[0]
        var b := line[-1]
        for j in 25:
            var point := a.lerp(b,j/24.0)
            if j>0 and j<24: point.y += float((17*j*j+7*j+frame*11)%19)-9.0
            spark.append(point)
        draw_polyline(spark,Color(color,.43*fade),3)
        draw_polyline(spark,Color(Color.WHITE,.95*fade),1)

func _pose_id(at: int) -> int:
    if stagger_frame >= 0:
        return BODY.TRACKS[13 if storm else 12][stagger_frame]
    if ability == IDLE:
        if stride > 0: return BODY.TRACKS[11 if storm else 10][stride%14]
        if storm: return BODY.TRACKS[9][at]
    return BODY.TRACKS[ability][at]

func break_stance() -> void:
    # The owner has already advanced to the real lunge position. Drop only the
    # old local root offset. Carry the last pose and jump height into the landing.
    _previous = _pose_id(frame)
    _height = float(clip.offset[frame][1])
    begin(IDLE)
    stride = 0
    stagger_frame = 0
    warn = false

func regain_stance() -> void:
    stagger_frame = -1
    _previous = -1
    warn = true
    begin(IDLE)

func _draw_pose(id: int, pos: Vector2, tint: Color) -> void:
    var r: Array = BODY.RECTS[id]
    draw_texture_rect_region(BODY.PAGES[r[0]],Rect2(pos+Vector2(r[5],r[6]),Vector2(r[3],r[4])),Rect2(r[1],r[2],r[3],r[4]),tint)

func _body(at: int, tint: Color) -> void:
    var pos := Vector2(clip.offset[at][0],clip.offset[at][1])
    if stagger_frame >= 0:
        var fade := smoothstep(0.0,7.0,float(stagger_frame))
        pos.y = roundf(_height*(1.0-smoothstep(0.0,11.0,float(stagger_frame))))
        if fade < 1 and _previous >= 0:
            _draw_pose(_previous,pos,Color(1,1,1,1-fade))
        tint.a *= fade
    _draw_pose(_pose_id(at),pos,tint)

func _draw() -> void:
    if defeated: return
    _telegraph()
    var z: int = clip.offset[frame][1]
    draw_set_transform(Vector2(root_x(),1),0,Vector2(1,.145))
    draw_circle(Vector2.ZERO,22.0+z*.2,Color("060b18a6"))
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
    if show_fx and ((ability==MOVE_SCAR and frame>=74 and frame<=86) or (ability==RIFT and frame>=53 and frame<=62) or (ability in [TWINS,TEMPEST,MOVE_TIDE] and _active_group()>=0) or (ability in [MOVE_BOLT,CHARGED_BOLT] and frame>=22 and frame<=38)):
        for j in [6,4,2]:
            _body(maxi(0,frame-j),Color(1,1,1,0.32-j*.035))
    _blade_wave()
    _body(frame, Color(1.45,1.22,1.05) if damage_flash > 0 else Color.WHITE)
    if show_fx and ability != IDLE and not ended:
        var r: Array = clip.regions[frame]
        if not r.is_empty():
            draw_texture_rect_region(FX[ability],Rect2(r[4],r[5],r[2],r[3]),Rect2(r[0],r[1],r[2],r[3]))
    _bolt_ring()
