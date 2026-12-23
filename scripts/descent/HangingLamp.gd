extends Node2D
## A brass cage hung on a single link. The glass stays upright beneath the pivot.
const INK := Color("#101326")
const BRONZE := Color("#86432f")
const BRASS := Color("#e99043")
const GOLD := Color("#ffe095")
const GLASS := [
    "        xgx        ",
    "       xgogx       ",
    "       xoxox       ",
    "      xxgggxx      ",
    "      xboogbx      ",
    "  g  xoohhhbox  g  ",
    "  oxoohgggggoboxo  ",
    "  xohgobbbbbbgoxx  ",
    "xxogboooooooobbboxx",
    "xghhhhhgggggggggoxx",
    " xxoxxxbbbbbxxxoxx ",
    "  xgscttgtttccsgx  ",
    "  xgcctwgwttccsbx  ",
    "  xgcctwwwttccsbx  ",
    "  xocctwwwttccsbx  ",
    "  xocctwwwttccsbx  ",
    "   xbcttgwttcsbx   ",
    "   xgbctgttcsgox   ",
    "    xgbscccsgbx    ",
    "    xohgggggbox    ",
    "     xobbbbbox     ",
    "      xxghgxx      ",
    "        xox        ",
]
var anchor: Vector2
var length: float
var hue: Color
var angle := 0.0
var velocity := 0.0
var time := 0.0
var flash := 0.0
var bloom: Texture2D
var reference: Vector2
var phase_origin: float
var body := Node2D.new()
var sway := 0.0
var chime := false
var armed := true
var rang := -5.0

func setup(at: Vector2, drop: float, color: Color, glow: Texture2D) -> void:
    reference = at
    phase_origin = at.x
    length = drop
    anchor = at - Vector2(0,drop)
    position = anchor
    hue = color
    bloom = glow
    add_child(body)
    body.draw.connect(_glass)
    body.position.y = length
    preload("res://scripts/pcg/PropIndex.gd").mark(self,"lamp/"+str(at),"悬灯",Rect2(-15,drop-15,30,30))

func excite(force: float) -> void:
    velocity = clampf(velocity+force,-1.7,1.7)
    flash = 1.0

func step(dt: float, seconds: float) -> void:
    time = seconds
    flash = maxf(0,flash-dt*1.65)
    # Limit the integration step on a slow frame. Short suspensions swing faster.
    var drive := sin(time*1.92+phase_origin*.16)*.039+sin(time*3.1)*.012
    var delta := minf(dt,.05)
    velocity += ((drive-angle)*(1340./length)-velocity*1.28)*delta
    angle = clampf(angle+velocity*delta,-.39,.39)
    sway = sin(time*3.3+phase_origin)*2+velocity*6
    if floori(time*24)!=floori((time-dt)*24):
        body.position = (Vector2(sin(angle),cos(angle))*length).round()
        queue_redraw()

func _glass() -> void:
    var palette := {
        "x":INK,"g":GOLD,"o":BRASS,"b":BRONZE,"h":Color("#fff9d0"),
        "w":Color.WHITE,"s":hue.darkened(.56),"t":hue.lightened(.4),"c":hue,
    }
    for y in GLASS.size():
        for x in GLASS[y].length():
            var key: String = GLASS[y][x]
            if key!=" ": body.draw_rect(Rect2(x-9,y-12,1,1),palette[key])

func _draw() -> void:
    var end := body.position
    var link := end-Vector2(0,11)
    draw_line(Vector2.ZERO,link,INK,3)
    for i in range(0,int(link.y),6):
        var p := (link*i/link.y).round()
        draw_rect(Rect2(p-Vector2(2,0),Vector2(5,4)),INK)
        draw_rect(Rect2(p-Vector2(1,0),Vector2(3,1)),BRASS)
        draw_rect(Rect2(p-Vector2(1,-1),Vector2(1,2)),BRONZE)
        if i%24==0: draw_rect(Rect2(p,Vector2(1,1)),GOLD)
    var power := .73+.08*sin(time*4.1+phase_origin)+.04*sin(time*7.4)+flash*.35
    var extent := Vector2(52,65)*power
    draw_texture_rect(bloom,Rect2(end-extent,extent*2),false,Color(hue,.46*power))
    if chime:
        draw_circle(Vector2.ZERO,5,INK)
        draw_circle(Vector2.ZERO,4,BRONZE)
        draw_arc(Vector2.ZERO,3,PI,TAU,12,BRASS)
        draw_rect(Rect2(-1,-1,3,3),GOLD)
        _pipes(end)
        return
    for k in 4:
        var d := -1 if k<2 else 1
        var reach := 12+k%2*8
        for y in range(0,reach,2):
            var at := end+Vector2(roundf(d*(1+y*.12)+sway*y*.07+sin(y*.23+time*2)*y*.17),10+y)
            draw_rect(Rect2(at,Vector2(2,3)),INK)
            draw_rect(Rect2(at,Vector2(1,2)),BRASS if k%2 else hue)
            if y==reach-2: draw_rect(Rect2(at,Vector2(2,2)),GOLD)
    for i in 6:
        var u := fposmod(time*.41+i*.39,1)
        var p := end+Vector2(sin(i*9+u*4)*(12+u*11),10-43*u)
        draw_rect(Rect2(p.round(),Vector2(1,2)),Color(hue,sin(u*PI)*.77))

func _pipes(end: Vector2) -> void:
    for i in range(-2,3):
        var top := end+Vector2(i*4,11)
        var foot := top+Vector2(roundf(sway*.47+flash*sin(time*14.+i)*2.),23-abs(i)*4)
        draw_line(top,foot,INK,4)
        draw_line(top,foot,BRONZE,2)
        draw_line(top+Vector2(0,3),foot,BRASS)
        draw_rect(Rect2(foot-Vector2(1,1),Vector2(3,2)),GOLD)
    var age := time-rang
    if age>=1. or age<0.: return
    var pulse := end+Vector2(0,19)
    for i in 2:
        var t := clampf(age*1.25-i*.21,0.,1.)
        draw_arc(pulse,12+51*t,0,TAU,52,Color(hue,.74*(1.-t)))
    for i in 12:
        var ray := Vector2.from_angle(TAU*i/12.+.17)
        var at := pulse+ray*(13.+age*(32.+(i%3)*17)) + Vector2(0,32*age*age)
        draw_line(at,at+ray*4,Color(GOLD,1.-age),2)
