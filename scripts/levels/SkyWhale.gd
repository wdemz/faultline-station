extends Node2D
## Side view in logical pixels, nose to the left. Only the peduncle carries
## the tail beat. The near and far flippers pivot independently at the shoulder.
const BACK := [-1, -10, -14, -16, -17, -18, -18, -18, -17, -16, -15, -13, -12, -11, -10, -9, -8, -7, -6, -5, -4, -4, -4, -3, -3, -3, -3]
const BELLY := [3, 11, 15, 18, 20, 21, 22, 22, 21, 21, 20, 19, 17, 15, 13, 10, 9, 8, 7, 6, 6, 5, 5, 4, 4, 3, 3]
const INDIGO := Color("#162442")
const FIN := Color("#214066")
const BLUE := Color("#286985")
const AQUA := Color("#43a6ac")
const PEARL := Color("#bdf5d8")
const GOLD := Color("#ffe29e")
var phase := 0.0
var pod := 0

func swim(t: float, count := 0) -> void:
    var step := floorf(t*18.0)/18.0
    if phase != step or pod != count:
        phase = step
        pod = count
        queue_redraw()

func _stripe(x: int, top: int, bottom: int, tint: Color) -> void:
    if bottom > top:
        draw_rect(Rect2(x,top,1,bottom-top),tint)

func _fin(at: Vector2, swing: float, far: bool) -> void:
    for i in 35:
        var t := i/35.0
        var y := roundi(at.y + swing*t + sin(t*PI)*4)
        var x := int(at.x)+i
        var w := roundi(1+(1-t)*3+sin(t*PI)*3)
        _stripe(x,y-w,y+w,INDIGO)
        _stripe(x,y-w+1,y+w-1,FIN if far else BLUE)
        if not far:
            _stripe(x,y-w+1,y-w+2,AQUA)
            if i%6 == 1: _stripe(x,y+1,y+3,PEARL)
            _stripe(x,y+w-1,y+w,GOLD)

func _draw() -> void:
    var beat := phase*1.65
    _fin(Vector2(33,10),16+sin(beat+.72)*8,true)
    var fork := roundi(sin(beat-1.6)*10)
    for i in 21:
        var t := i / 20.0
        var y := fork-roundi(t*(20+4*cos(beat)))
        var fan := roundi(7*sin(t*PI))
        _stripe(126+i,y-2-fan,y+roundi(8*(1-t)),FIN)
        _stripe(126+i,y-2-fan,y-1-fan,PEARL)
        _stripe(126+i,y-1-fan,y-1,BLUE)
        y = fork+roundi(t*13)
        _stripe(126+i,y-roundi(8*(1-t)),y+2+fan,BLUE)
        _stripe(126+i,y+1+fan,y+2+fan,GOLD)
    for x in 130:
        var k := floori(x/5.0)
        var f := x%5*.2
        var flex := smoothstep(62,130,x)
        var y := roundi(sin(beat-1.6*flex)*10*flex)
        var a := y+roundi(lerpf(BACK[k],BACK[k+1],f))
        var b := y+roundi(lerpf(BELLY[k],BELLY[k+1],f))
        var lip := mini(b-1,y+roundi(2+sin(x*.039)*3))
        if x > 74 and x < 94:
            var ridge := roundi(7*smoothstep(74,88,x)*(1-smoothstep(88,94,x)))
            _stripe(x,a-ridge,a,BLUE)
            _stripe(x,a-ridge,a-ridge+1,PEARL)
        _stripe(x,a,b,INDIGO)
        _stripe(x,a+1,lip,FIN)
        _stripe(x,a+1,roundi(lerpf(a,lip,.38)),BLUE)
        _stripe(x,a,a+1,GOLD if x < 55 else AQUA)
        if x < 83:
            _stripe(x,lip+1,b-1,AQUA)
            if x < 67:
                _stripe(x,lip+2,b-2,PEARL)
                for line in 3:
                    var pleat := roundi(lerpf(lip+1,b-1,(line+1)*.25))
                    _stripe(x,pleat,pleat+1,AQUA)
        if x > 23 and x%4 == 1:
            var spot := a+2+roundi((lip-a-3)*(.48+.43*sin(x*.17)))
            _stripe(x,spot,spot+1,GOLD if x%3 == 0 else PEARL)
    for i in 6:
        var p := Vector2(17+i*9,-9+sin(i*4)*3).round()
        draw_rect(Rect2(p-Vector2(1,0),Vector2(3,1)),PEARL)
        draw_rect(Rect2(p-Vector2(0,1),Vector2(1,3)),GOLD)
    draw_rect(Rect2(23,0,6,5),INDIGO)
    draw_rect(Rect2(24,1,4,2),GOLD)
    draw_rect(Rect2(25,1,1,1),Color.WHITE)
    _fin(Vector2(43,8),15+sin(beat)*12,false)
    for i in 22:
        var t := fposmod(i*.618+phase*.15,1.0)
        var pos := Vector2(85+t*116, fork*.4+sin(i*31.7+phase)*t*26).round()
        draw_rect(Rect2(pos,Vector2(1+i%3,1)),Color(PEARL,1-t))
    for i in pod:
        var p := Vector2(63+i*27+sin(beat+i)*6,36-i*4+cos(beat+i*3)*5).round()
        draw_rect(Rect2(p-Vector2(0,1),Vector2(10,6)),INDIGO)
        draw_rect(Rect2(p,Vector2(10,4)),Color("#ff964b"))
        draw_rect(Rect2(p+Vector2(2,-1),Vector2(6,2)),GOLD)
        draw_rect(Rect2(p+Vector2(1,2),Vector2(2,1)),INDIGO)
        draw_rect(Rect2(p+Vector2(4,3),Vector2(4,2)),GOLD)
        for k in 5:
            var wave := roundf(sin(beat*4+i)*k*.4)
            for side in [-1,1]:
                draw_rect(Rect2(p+Vector2(10+k,1+wave+side*floorf(k*.6)),Vector2(1,2)),GOLD)
