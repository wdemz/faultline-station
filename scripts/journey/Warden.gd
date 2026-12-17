extends "res://scripts/journey/Witness.gd"
## The sand pit. All target areas are in world pixels, evaluated once at contact.
const Body = preload("res://scripts/journey/WardenBody.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const VIOLET := Color("#e597ff")
const TRACK := 1.12
const LOCK := 0.88
const HALF_GATE := 54.0
const REACH := 156.0
const SHELTER := 64.0
const AFTER := 0.46
enum Move { FIST, GATE, RIFT }

var body := Body.new()
var move := Move.FIST
var next := Move.FIST
var duration := 0.0
var locked := false
var stagger := 0.0
var stride := 0.0
var walking := false
var second := false
var trapped := false
var arrival := 1.15
var departure := 0.0

func _setup_appearance() -> void:
    # Room centre is 38 px to the right of the key. Leave room to read the silhouette.
    position.x = anchor.x + 154
    body.boss = self
    body.z_as_relative = false
    body.z_index = 3 # the knight can stand in front of the cage
    add_child(body)
    escaped.connect(_release_camera)

func _release_camera() -> void:
    actor.camera.position.x = 0

func _hurtbox() -> Rect2:
    return Rect2(position - Vector2(39, 122), Vector2(78, 122))

func _defeated() -> void:
    _release_camera()
    windup = 0
    frozen = 0
    impact = 0
    walking = false
    flash = 0
    # The relic and save have already been awarded. Only the farewell remains.
    departure = 0.001
    queue_redraw()

func _physics_process(delta: float) -> void:
    if departure > 0:
        departure += delta
        body.queue_redraw()
        if departure >= 1.8:
            queue_free()
        return
    super._physics_process(delta)

func _advance(delta: float, distance: float) -> void:
    actor.camera.position.x = clampf(-distance * 0.48, -205, 205)
    body.queue_redraw()
    if frozen > 0:
        return
    elapsed += delta
    if arrival > 0:
        arrival = maxf(0, arrival - delta)
        recovery = 0.15
        return
    if windup > 0:
        windup = maxf(0, windup - delta)
        if move == Move.GATE and not locked:
            aim = actor.position.x
            if windup <= LOCK:
                locked = true
                Soundscape.cue("lock", -9)
        if windup <= 0:
            _contact()
        return
    impact = maxf(0, impact - delta)
    stagger = maxf(0, stagger - delta)
    recovery = maxf(0, recovery - delta)
    if recovery > 0:
        return
    if not second and hp * 2 <= maximum:
        second = true
        next = Move.RIFT
        Soundscape.cue("hurt", -11, 0.6)
    if absf(distance) > 3:
        side = signf(distance)
        body.scale.x = -side
    # Do not pursue indefinitely. The gate can reach a player retreating into the aisle.
    if next == Move.FIST and absf(distance) > 125:
        if absf(distance) < 225:
            walking = true
            var step := delta * 132
            stride += step * TAU / 86.0
            position.x = move_toward(position.x, actor.position.x, step)
            return
        next = Move.GATE
    walking = false
    move = next
    trapped = false
    locked = false
    wave = move != Move.FIST
    match move:
        Move.FIST:
            duration = 0.76 if second else 0.92
            next = Move.GATE
            Soundscape.cue("sweep", -10, 0.55)
        Move.GATE:
            aim = actor.position.x
            duration = TRACK + LOCK
            next = Move.RIFT if second else Move.FIST
            Soundscape.cue("ratchet", -11)
        Move.RIFT:
            duration = 1.14
            next = Move.FIST
            Soundscape.cue("guard", -12, 0.37)
    windup = duration

func _inside_gate(x: float) -> bool:
    return absf(x - aim) <= HALF_GATE

func _contact() -> void:
    impact = AFTER
    recovery = 0.86 if move == Move.FIST else 1.02
    var dx: float = actor.position.x - position.x
    var low: bool = actor.position.y + actor.body_half_height() > anchor.y - 38
    if wave:
        Soundscape.cue("gate", -6, 0.73 if move == Move.RIFT else 1.0)
    else:
        Soundscape.cue("land", -3, 0.92)
    match move:
        Move.FIST:
            if low and dx * side >= 0 and dx * side <= REACH:
                if not actor.try_guard(position.x):
                    actor.take_damage(1, position.x)
                elif actor.perfect_guard:
                    stagger = 1.18
                    recovery = stagger
                    hit(2)
        Move.GATE:
            # Both can be trapped. Jumping does not evade a full-height gate.
            if _inside_gate(actor.position.x):
                actor.take_damage(1, aim, true)
            if _inside_gate(position.x) and actor.health > 0:
                trapped = true
                stagger = 1.6
                recovery = stagger
                Soundscape.cue("guard", -7, 0.43)
                hit(4)
        Move.RIFT:
            if low and absf(dx) > SHELTER:
                actor.take_damage(1, position.x, true)

func subtitle() -> String:
    if frozen > 0: return "冰封"
    if stagger > 0: return "困笼" if trapped else "失衡"
    if windup <= 0: return "断锁" if second else "守闸"
    if move == Move.FIST: return "锁拳"
    if move == Move.RIFT: return "裂地"
    return "落闸" if locked else "点名"

func phase_hint() -> String:
    if frozen > 0: return "冰封结束后，看守会继续刚才的动作"
    if stagger > 0: return "铁闸困住了看守   ·   趁机追击" if trapped else "弹反成功   ·   按 J 反击"
    if windup > 0:
        match move:
            Move.FIST: return "面向看守按 L 格挡   ·   白线合拢时可弹反"
            Move.RIFT: return "跳过紫焰，或贴近看守躲进两拳之间"
            Move.GATE:
                if not locked: return "金线跟着你   ·   可以把它引到看守脚下"
                return "铁闸已锁定   ·   左右跑出紫线，跳跃无效"
    return "断锁   ·   留意双拳落点" if second else "J  斩击     L  格挡     空格  跳跃"

func _draw() -> void:
    if windup <= 0 and impact <= 0:
        return
    var ratio := windup / duration
    var burst := impact / AFTER
    match move:
        Move.FIST:
            _band(0, side * REACH, CRIMSON, ratio, burst)
            if burst > 0:
                _sparks(side * REACH, burst)
        Move.RIFT:
            for d in [-1, 1]:
                _band(d * SHELTER, anchor.x - position.x + d * 330, VIOLET, ratio, burst)
                Style.gem(self, Vector2(d * (SHELTER - 9), -7), 4, Style.SEA, 1.4)
                if burst > 0: _sparks(d * 81, burst)
        Move.GATE:
            _gate(aim - position.x, burst)
            if burst > 0: _sparks(aim - position.x, burst)

func _sparks(x: float, burst: float) -> void:
    var age := 1.0 - burst
    for i in 24:
        var v := Vector2(sin(i*41.0)*105, -45 - fmod(i*61.0,140))
        var tip := Vector2(x,-4) + v*age + Vector2.DOWN*180*age*age
        if tip.y > 0: continue
        var tail := tip - (v + Vector2.DOWN*360*age) * 0.06*burst
        draw_line(tail,tip,Color(Style.GOLD if i%3 else Color.WHITE,burst),1.6)

func _band(a: float, b: float, color: Color, ratio: float, burst: float) -> void:
    var left := minf(a, b)
    var width := absf(a-b)
    var mid := (a+b)*0.5
    draw_rect(Rect2(left, -7, width, 9), Color("#1d0b21d0"))
    draw_rect(Rect2(left, -6, width, 6), Color(color, 0.66))
    draw_rect(Rect2(left, -2, width, 2), color)
    if burst > 0:
        for i in range(0, int(width), 6):
            var height := (18 + 22 * absf(sin(i*4.3))) * burst
            draw_rect(Rect2(left+i, -height, 5, height), Color(color, burst*0.8))
            draw_rect(Rect2(left+i, -height*1.4, 2, 4), Color(Color.WHITE, burst))
        return
    for d in [-1, 1]:
        var x: float = mid + d * width * ratio * 0.5
        draw_line(Vector2(x,-18), Vector2(x,1), Color.WHITE, 2)
        Style.gem(self, Vector2(x,-18), 3, Color.WHITE)

func _gate(x: float, burst: float) -> void:
    var tint := VIOLET if locked else Style.GOLD
    var ratio := windup / LOCK if locked else 1.0
    var caught := _inside_gate(position.x)
    var bottom := -172.0 * smoothstep(0.0, 0.24, windup)
    if burst > 0: bottom = -286 * (1.0 - smoothstep(0.0, 0.83, burst))
    var alpha := smoothstep(0, 0.5, burst) if burst > 0 else 1.0
    var rect := Rect2(x - HALF_GATE, -252, HALF_GATE*2, 252)
    draw_rect(rect, Color(tint, 0.10*alpha))
    for d in [-1, 1]:
        var edge: float = x+d*HALF_GATE
        draw_line(Vector2(edge,-252), Vector2(edge,0), Color(tint, 0.88*alpha), 2)
        for i in 4:
            var y := -fposmod(i*52 - elapsed*84,208)
            draw_line(Vector2(edge-d*5,y-7), Vector2(edge,y), Color(tint,alpha), 2)
    _band(x-HALF_GATE, x+HALF_GATE, tint, ratio, burst)
    if caught and windup > 0:
        Style.gem(self, Vector2(0,-169), 8, Style.INK, 1.25)
        Style.gem(self, Vector2(0,-169), 6, Style.SEA, 1.25)
    draw_texture_rect_region(Body.ATLAS, Rect2(x-80,bottom-156,160,160),
        Rect2(320,160,160,160), Color(tint.lightened(0.55),alpha))
