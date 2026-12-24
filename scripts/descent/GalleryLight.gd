extends Node2D
const Style = preload("res://scripts/ui/BelfryStyle.gd")
var clock := 0.0

func _process(delta: float) -> void:
    clock += delta
    queue_redraw()

func _draw() -> void:
    var level = get_parent().get_parent()
    if not level.journey: return
    var lit: bool = level.journey.book.gallery_open()
    var tint := Style.SEA if lit else Style.GOLD
    for x in [76,884]:
        var color := tint if x == 884 or lit else Style.STEEL
        var at := Vector2(x,212)
        if x == 76 and not lit:
            for i in [-1,1]:
                draw_line(at-Vector2(32,i*28),at+Vector2(32,i*28),Color("#171427"),5)
                draw_dashed_line(at-Vector2(32,i*28),at+Vector2(32,i*28),color,2,4)
        else:
            draw_rect(Rect2(x-32,187,64,101),Color(color,.09))
        draw_circle(at,14,Style.INK)
        draw_arc(at,12,0,TAU,32,color,1.2,true)
        Style.gem(self,at,5,color,1.6)
    for i in 152:
        var x := fposmod(127*i+7*clock+12*sin(clock+i),960)
        var y := 300-fposmod(71*i+clock*(6+i%7),654)
        draw_circle(Vector2(x,y),1.3 if i%5==0 else .7,Color(tint,.45+.32*sin(i+clock)))
    var center := Vector2(480,117+sin(clock*1.6)*3)
    for r in range(5,40,5):
        draw_circle(center,r,Color(tint,.055))
    draw_arc(center,17,0,TAU,40,tint,2,true)
    for i in 6:
        var d := Vector2.from_angle(i*TAU/6+clock*.2)
        Style.gem(self,center+d*30,3,tint,1.5)
    Style.gem(self,center,8,tint,1.8)
    Style.gem(self,center,4,Color.WHITE,1.6)
