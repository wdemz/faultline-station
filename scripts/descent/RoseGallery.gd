extends Node2D
## A raised votive balcony with a clear lower path, even without the second jump.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const MOON = preload("res://assets/descent/parallax/04/moon_gallery.png")
const STONE = preload("res://assets/descent/details/stone_heaven.png")
const SUN = Color("#ffda8d")
const NIGHT = Color("#111830")

func _ready() -> void:
    z_index = -4
    _wall(0,260,1350,510)
    _wall(260,700,0,1377)
    var ledge := StaticBody2D.new()
    ledge.collision_layer = preload("res://scripts/utils/Constants.gd").GROUND
    var shape := CollisionShape2D.new()
    var slab := RectangleShape2D.new()
    slab.size = Vector2(192,10)
    shape.shape = slab
    shape.one_way_collision = true
    shape.position = Layout.GALLERY_ALTAR + Vector2(0,5)
    ledge.add_child(shape)
    add_child(ledge)
    add_child(preload("res://scripts/descent/GalleryLight.gd").new())

func _wall(x: int,width: int,u: int,span: int) -> void:
    # Align the open bays with the shrine and keep the closed bays behind both exits.
    var wall := Sprite2D.new()
    wall.name = "Gallery%d"%x
    wall.texture = MOON
    wall.centered = false
    wall.region_enabled = true
    wall.region_rect = Rect2(u,0,span,724)
    wall.position.x = x
    wall.scale = Vector2(width,368)/wall.region_rect.size
    wall.show_behind_parent = true
    wall.set_meta(&"pcg_surface",true)
    add_child(wall)

func _draw() -> void:
    draw_rect(Rect2(0,0,960,360),Color("#0c123438"))
    for x in [76,884]:
        var p := Vector2(x,288)
        for i in 4:
            var color := [Color("#20223e"),Color("#856d55"),NIGHT,Color("#363659")][i] as Color
            var radius := 41.0 - i*2
            draw_rect(Rect2(p+Vector2(-radius,-90),Vector2(radius*2,90)),color)
            draw_circle(p+Vector2(0,-90),radius,color)
        for k in 11:
            draw_line(p+Vector2(-30+k*6,-95),p+Vector2(-30+k*6,0),Color("#151831"),4)
        for h in [0,5,96,102]:
            draw_rect(Rect2(x-38,286-h,76,2),Color("#af9569"))
        for s in [-1,1]:
            draw_rect(Rect2(x+s*38-5,193,10,95),Color("#555475"))
            for y in [190,196,275,282]:
                draw_rect(Rect2(x+s*38-8,y,16,3),SUN)
    for x in [397,563]:
        for y in range(0,174,8):
            draw_rect(Rect2(x-2,y,4,7),Color("#0a1227"),false)
            draw_line(Vector2(x,y),Vector2(x,y+5),SUN)
    draw_rect(Rect2(380,176,200,19),NIGHT)
    for i in 12:
        draw_texture_rect(STONE,Rect2(384+i*16,176,16,16),false,Color("#9284a3"))
        Style.gem(self,Vector2(392+i*16,185),2,SUN)
    for y in [176,178,192]:
        draw_line(Vector2(380,y),Vector2(580,y),SUN,1.5)
    for x in [398,562]:
        for i in 3:
            var height: int = [11,19,14][i]
            var at := Vector2(x-7+i*7,176-height)
            draw_rect(Rect2(at,Vector2(4,height)),Color("#f2d8b1"))
            Style.gem(self,at+Vector2(2,-4),2.6,SUN,1.7)
    for i in 5:
        draw_rect(Rect2(442+i*5,171-i*5,76-i*10,5),NIGHT)
        draw_line(Vector2(442+i*5,171-i*5),Vector2(518-i*5,171-i*5),SUN)
    draw_arc(Vector2(480,117),38,0,TAU,64,SUN,1.2,true)
    for i in 12:
        var d := Vector2.from_angle(i*TAU/12)
        draw_arc(Vector2(480,117)+d*22,12,0,TAU,24,Color("#f3bb70"),1,true)
    for x in range(0,960,32):
        draw_rect(Rect2(x,287,31,2),Color("#e2d1a2"))
        draw_rect(Rect2(x+2,293,28,1),Color("#6f7784"))

