extends RefCounted
## Shared brass inlay, dial and selection geometry in logical pixels.
const GOLD := Color("#ffd99a")
const PAPER := Color("#fff3da")
const SEA := Color("#92ebde")
const STEEL := Color("#abbccd")
const INK := Color("#0b1221")
const BRASS := Color("#9f805a")

static func fade(c: CanvasItem, box: Rect2, left: Color, right: Color) -> void:
    var a := box.position
    var b := box.end
    c.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),
        PackedColorArray([left,right,right,left]))

static func gem(c: CanvasItem, at: Vector2, r: float, color: Color, stretch := 1.0) -> void:
    c.draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r*stretch,at+Vector2.RIGHT*r,
        at+Vector2.DOWN*r*stretch,at+Vector2.LEFT*r]),color)

static func dial(c: CanvasItem, center: Vector2, r: float, color: Color, angle := 0.0) -> void:
    for radius in [r, r-5, r*0.75]:
        c.draw_arc(center,radius,0,TAU,128,color,1,true)
    for i in 60:
        var ray := Vector2.from_angle(angle + i*TAU/60.0)
        var major := i%5 == 0
        c.draw_line(center+ray*(r-5),center+ray*(r-(14 if major else 8)),color,1,true)
        if major:
            gem(c,center+ray*r,3,color)
            c.draw_line(center+ray*r*0.22, center+ray*r*0.75, Color(color,color.a*0.38),1,true)

static func panel(c: CanvasItem, box: Rect2) -> void:
    c.draw_rect(box, INK)
    fade(c, box, Color("#1c2b3a"), Color("#10172600"))
    c.draw_rect(box,BRASS,false)
    for x in [-1,1]:
        for y in [-1,1]:
            var p := box.get_center() + box.size * Vector2(x,y)*0.5
            c.draw_line(p,p-Vector2(x*23,0),GOLD)
            c.draw_line(p,p-Vector2(0,y*16),GOLD)
            gem(c,p-Vector2(x*5,y*5),2.5,GOLD)

static func select(c: CanvasItem, box: Rect2) -> void:
    var mid := box.get_center()
    var half := Rect2(box.position,Vector2(box.size.x/2,box.size.y))
    fade(c,half,Color("#a4584100"),Color("#91452fd9"))
    half.position.x += half.size.x
    fade(c,half,Color("#91452fd9"),Color("#a4584100"))
    for d in [-1,1]:
        var center := mid + Vector2(0,d*box.size.y/2)
        c.draw_line(center-Vector2(box.size.x*0.34,0),center+Vector2(box.size.x*0.34,0),Color(GOLD,0.68))
        gem(c,mid+Vector2(box.size.x*0.34*d,0),3,GOLD,1.4)

static func caption(c: Control, msg: String, x: float, y: float, px := 12, tint := PAPER) -> void:
    var width := c.get_theme_default_font().get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    c.draw_string(c.get_theme_default_font(),Vector2(roundf(x-width/2),y),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)
