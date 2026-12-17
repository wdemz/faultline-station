extends Node2D
## Articulated at native resolution. Author poses facing left, mirror around the foot.
const ATLAS = preload("res://assets/descent/journey/warden.png")
const SOUL := Color("#6fffe8")
const BRASS := Color("#d88947")
const DARK := Color("#170f24")
var boss
var tint := Color.WHITE

func _part(index: int, at: Vector2, angle := 0.0, flip := false, shade := Color.WHITE) -> void:
    draw_set_transform(at.round(), angle, Vector2(-1 if flip else 1, 1))
    draw_texture_rect_region(ATLAS, Rect2(-80,-80,160,160),
        Rect2(index%4*160, floori(index/4.0)*160,160,160), shade*tint)
    draw_set_transform(Vector2.ZERO)

func _chain(start: Vector2, end: Vector2, slack: float) -> void:
    var links := maxi(4, roundi((start.distance_to(end) + slack) / 7))
    var last := start
    for n in range(1, links+1):
        var f := float(n)/links
        var point := (start.lerp(end, f) + Vector2.DOWN * sin(f*PI) * slack).round()
        var thick := 7 if n%2 else 4
        draw_line(last, point, DARK*tint, thick)
        draw_line(last, point, BRASS*tint, thick-2)
        if n%2: draw_line(last, point, DARK*tint, 2)
        draw_rect(Rect2(point-Vector2(2,2),Vector2(3,2)), Color("#ffdd8c")*tint)
        last = point

func _draw() -> void:
    var death: float = boss.departure
    var t: float = boss.elapsed + death
    var wake := smoothstep(0, 1, boss.arrival)
    var slump := smoothstep(0, 0.4, death)
    var stagger := smoothstep(0, 0.33, boss.stagger)
    var kneel := maxf(slump, maxf(wake, stagger*0.8))
    var swing := sin(boss.stride) if boss.walking else 0.0
    var breath := 2*sin(t*3.6) + 3*absf(swing)
    var prepare: float = 1.0 - boss.windup / boss.duration if boss.windup > 0 else 0.0
    var recover := smoothstep(0, 0.36, boss.impact)
    var release := smoothstep(0.80, 1.0, prepare)
    var load_up := smoothstep(0, 0.6, prepare) * (1.0-release)
    var strike := release + recover
    var lean := -0.06 * swing
    var chest := Vector2(0, -78 + breath + 13*kneel)
    var lead := Vector2(-55, -54 + breath*1.5)
    var back := Vector2(51, -46 - breath)
    var angle := 0.0
    var light := SOUL
    if boss.move == boss.Move.FIST:
        chest += Vector2(9,-4)*load_up + Vector2(-19,7)*strike
        lean += 0.16*load_up - 0.25*strike
        lead += Vector2(38,-15)*load_up + Vector2(-81,27)*strike
        back += Vector2(9,-22)*load_up + Vector2(18,8)*strike
        angle = -1.36 * (load_up + strike)
        if boss.windup > 0: light = boss.CRIMSON
    elif boss.move == boss.Move.GATE:
        var hoist := smoothstep(0, 0.32, prepare)*(1.0-smoothstep(0.88,1.0,prepare))
        lead += Vector2(-9,-100)*hoist + Vector2(0,29)*strike
        back += Vector2(-19,-14)*hoist
        chest.y -= hoist*6 - strike*7
        angle = -2.75*hoist
        if boss.windup > 0: light = boss.VIOLET if boss.locked else Color("#ffcd65")
    else:
        lead += (Vector2(-65,-143)-lead)*load_up + (Vector2(-81,-19)-lead)*strike
        back += (Vector2(65,-143)-back)*load_up + (Vector2(81,-19)-back)*strike
        angle = -2.8*load_up
        chest.y += -9*load_up + 15*strike
        if boss.windup > 0: light = boss.VIOLET
    chest.x += 5 * smoothstep(0, 0.15, boss.flash)
    lead = lead.lerp(Vector2(-49,-19), kneel)
    back = back.lerp(Vector2(50,-19), kneel)
    angle *= 1.0-kneel
    var rear_angle := -angle if boss.move == boss.Move.RIFT else 0.25
    var shoulders := chest + Vector2(0,-20).rotated(lean)
    var head := chest + Vector2(-10,-37 + 16*kneel + breath*0.4).rotated(lean)
    var opacity := (1-smoothstep(0.25, 1.15, boss.arrival)) * (1-smoothstep(0.35,1.25,death))
    tint = Color("#8edbff") if boss.frozen > 0 else Color.WHITE
    tint = tint.lerp(Color(2.8,2.6,2.3), boss.flash*5)
    tint.a = opacity
    draw_set_transform(Vector2.ZERO,0,Vector2(1,0.14))
    for i in 3: draw_circle(Vector2.ZERO, 62-i*10, Color(DARK,opacity*0.28))
    draw_set_transform(Vector2.ZERO)
    _part(0, Vector2(6,-67+breath), 0.04*sin(t*2.8)+lean*0.6)
    for d in [-1,1]:
        var foot := Vector2(d*21 + d*13*swing,-28)
        if boss.walking: foot.y -= 9 * maxf(0, d*cos(boss.stride))
        _part(1,foot, -d*0.09)
    _chain(shoulders+Vector2(-29,0),lead+Vector2(0,-15).rotated(angle),12)
    _part(3,shoulders+Vector2(-33,0),lean,true,Color("#bfb1b5"))
    _part(2,chest,lean)
    _part(3,shoulders+Vector2(33,2),lean)
    var core := chest+Vector2(-5,0)
    for radius in [13,21,30]:
        draw_circle(core,radius,Color(light,opacity*(0.06+0.025*sin(t*6))))
    if boss.second or death > 0:
        # The lock splits, exposing the soul behind the bars.
        for d in [-1,1]:
            var split := PackedVector2Array([core,core+Vector2(d*7,8),core+Vector2(d*4,13),
                core+Vector2(d*11,20),core+Vector2(d*8,26),core+Vector2(d*16,32)])
            draw_polyline(split,DARK*tint,4)
            draw_polyline(split,SOUL*tint,1.5)
        _part(7,core + Vector2(0,2*sin(t*6)))
    _part(4,head,lean-0.43*kneel+0.04*sin(t*2.0))
    _chain(shoulders+Vector2(44,9),back+Vector2(0,-15).rotated(rear_angle),12+3*breath)
    for point in [lead,back]:
        if boss.windup > 0 and (point == lead or boss.move == boss.Move.RIFT):
            for r in [26,31,38]:
                draw_circle(point,r,Color(light,0.11))
            draw_arc(point,24, t*5, t*5+4.4, 30, light, 2)
    _part(5,lead,angle)
    _part(5,back,rear_angle,true)
    if boss.second or death > 0:
        for i in 8:
            var f := fposmod(t*0.85+i*0.125,1.0)
            var spark := core+Vector2(sin(i*13+f*4)*(14+28*f),-94*f)
            draw_rect(Rect2(spark,Vector2(2,4)),Color(SOUL,(1-f)*opacity))
    if death <= 0: return
    for i in 5:
        var f := clampf((death-0.12*i)/1.28,0.0,1.0)
        var lane: int = [-2,1,-1,2,0][i]
        var at := core + Vector2(lane*54*f+15*sin(f*8+i)*f,-190*f*f-22*f)
        tint = Color(Color.WHITE,sin(f*PI))
        if i == 4:
            draw_circle(at,14,Color(SOUL,tint.a*0.47))
            draw_arc(at,15,0,TAU,32,Color(Color("#ffe49f"),tint.a),1)
        for radius in [12,18,24]:
            draw_circle(at,radius,Color(SOUL,tint.a*0.11))
        _part(7,at)
