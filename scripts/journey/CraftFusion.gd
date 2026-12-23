extends RefCounted
## Logical-pixel choreography. All times are in seconds, independent of the game pause.
const Art = preload("res://scripts/journey/CraftArt.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const CENTER := Vector2(427,139)
const RESULT := Rect2(397,109,60,60)
const DRAW_BACK := 0.23
const IMPACT := 0.65
const END := 1.10

static func _path(start: Vector2, direction: Vector2, time: float) -> Vector2:
    var far := CENTER + direction*Vector2(109,38)
    if time < DRAW_BACK:
        var t := clampf(time/DRAW_BACK,0,1)
        return start.lerp(far,1.0-pow(1.0-t,3)) + Vector2.UP*12*sin(t*PI)
    var t := clampf((time-DRAW_BACK)/(IMPACT-DRAW_BACK),0,1)
    var arc := Vector2(direction.y*17,direction.x*21)
    return far.lerp(CENTER,t*t) + arc*sin(t*PI)

static func _star(c: CanvasItem, pos: Vector2, radius: int, color: Color) -> void:
    var p := pos.round()
    for d in range(-radius,radius+1):
        var half := int(radius*0.38*pow(1.0-absf(d)/radius,4))
        c.draw_rect(Rect2(p+Vector2(-half,d),Vector2(1+2*half,1)),color)
        c.draw_rect(Rect2(p+Vector2(d,-half),Vector2(1,1+2*half)),color)

static func converge(c: CanvasItem, starts: Array[Vector2], ids: Array[String], icons: Dictionary, time: float) -> void:
    var progress := clampf((time-DRAW_BACK)/(IMPACT-DRAW_BACK),0,1)
    var radius := 36 - int(30*progress*progress)
    for i in 12:
        var ray := Vector2.from_angle(i*TAU/12+progress*PI/3)
        c.draw_rect(Rect2((CENTER+ray*radius).round(),Vector2(2,2)),Style.BRASS if i%3 else Style.GOLD)
    _star(c,CENTER,3+int(progress*5),Style.PAPER)
    for i in starts.size():
        var dir := Vector2.LEFT if i == 0 else Vector2.RIGHT
        if i == 1 and starts.size() == 3: dir = Vector2.UP
        var id := ids[i]
        var tint := Color(icons.get(id,{}).get("tint","#95ded3"))
        for j in range(1,10):
            var past := time-j*0.019
            if past < 0: break
            var p := _path(starts[i],dir,past)
            p.y += (j%3-1)*j*0.8
            var side := 4 - j/3
            c.draw_rect(Rect2(p.round(),Vector2.ONE*side),Color(tint.lightened(0.35),1.0-j/11.0))
        Art.icon(c,_path(starts[i],dir,time).round(),id,icons,2 if time >= 0.10 else 1)

static func reveal(c: CanvasItem, product: String, icons: Dictionary, time: float, held: bool, hover: bool) -> void:
    var t := clampf((time-IMPACT)/(END-IMPACT),0,1)
    var tint := Color(icons.get(product,{}).get("tint","#95ded3"))
    if t > 0.16:
        var box := RESULT.grow(roundi(6*(1-t)))
        c.draw_rect(box,Style.INK)
        c.draw_rect(box,Style.SEA if hover else Style.GOLD,false)
        c.draw_rect(box.grow(-4),Style.BRASS,false)
        for sign_x in [-1,1]:
            Style.gem(c,CENTER+Vector2(sign_x*box.size.x/2,0),3,Style.GOLD,1.4)
        if not held:
            var lift := roundi(-9*sin(PI*pow(t,0.7))*(1-t))
            Art.icon(c,CENTER+Vector2(0,lift),product,icons,2)
    if t < 0.36:
        var r := maxi(1,roundi(32*(1.0-t/0.36)))
        _star(c,CENTER,r,Style.GOLD)
        _star(c,CENTER,maxi(1,int(r*0.75)),Style.PAPER)
    if t < 1:
        for i in 20:
            var ray := Vector2.from_angle(i*TAU/20)
            var dist := 12+(1-pow(1-t,3))*(33+i%4*9)
            var point := CENTER+ray*Vector2(1.55,0.70)*dist+Vector2.DOWN*10*t*t
            var spark := Style.GOLD if i%2 else tint.lightened(0.45)
            if i%4 == 0:
                _star(c,point,maxi(1,roundi(5*(1-t))),spark)
            else:
                var side := maxi(1,roundi(4*(1-t)))
                c.draw_rect(Rect2(point.round(),Vector2.ONE*side),spark)
