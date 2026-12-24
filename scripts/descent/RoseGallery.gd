extends Node2D
## An open floor under the shrine, with two branches above the west window.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Upper = preload("res://scripts/descent/UpperRooms.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const MOON = preload("res://assets/descent/parallax/04/moon_gallery.png")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const SUN = Color("#ffda8d")
const NIGHT = Color("#111830")

func _ready() -> void:
    texture_filter = TEXTURE_FILTER_NEAREST
    z_index = -4
    _wall(0,260,1350,510)
    _wall(260,700,0,1377)
    for deck: Rect2 in [Rect2(384,176,192,10),Layout.ROSE_FORK,Layout.ROSE_WINCH,
            Layout.ROSE_BEAM,Layout.ROSE_CROWN]:
        Upper.add_platform(self,deck)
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
    _vault()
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
        Art.chain(self,x,0,176,Style.BRASS)
    Art.ledge(self,Rect2(384,176,192,10),SUN)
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

func _vault() -> void:
    var roof := Rect2(0,Layout.GALLERY_TOP,960,-Layout.GALLERY_TOP)
    draw_texture_rect_region(Upper.CATHEDRAL,roof,Rect2(52,0,1560,572),Color("#7285c0"))
    draw_rect(roof,Color("#080e3266"))
    # Fall into shadow between the two painted vaults. No continuous bright rim here.
    for side in [-1,1]:
        draw_polygon([Vector2(0,0),Vector2(960,0),Vector2(960,side*58),Vector2(0,side*58)],
            [NIGHT,NIGHT,Color(NIGHT,0),Color(NIGHT,0)])
    for x in range(0,960,240):
        draw_texture_rect_region(Art.SHEET,Rect2(x,-7,240,43),Art.SPIRE,Color("#353255"))
    draw_texture_rect(Upper.IVY,Rect2(0,Layout.GALLERY_TOP,960,460),false,Color("#9d95b6"))
    for deck: Rect2 in [Layout.ROSE_FORK,Layout.ROSE_WINCH,Layout.ROSE_BEAM,Layout.ROSE_CROWN]:
        var p := deck.position
        var tint := SUN if deck in [Layout.ROSE_WINCH,Layout.ROSE_FORK] else Style.SEA
        for x in [p.x+9,deck.end.x-9]:
            Art.chain(self,x,Layout.GALLERY_TOP,int(p.y),Color("#76604d"))
        Art.ledge(self,deck,tint)
    var center := Vector2(Layout.ROSE_WINCH.get_center().x,Layout.ROSE_WINCH.position.y-38)
    draw_circle(center,29,NIGHT)
    Style.dial(self,center,28,SUN)
    for s in [-1,1]:
        draw_line(center+Vector2(s*16,18),center+Vector2(s*23,37),Style.BRASS,6)
    var open: bool = get_parent().progress.get(Layout.HOIST_OPEN)==true
    var handle := center+Vector2(29,22 if open else -28)
    draw_line(center,handle,SUN,5)
    draw_circle(handle,7,Style.SEA if open else SUN)
    Style.gem(self,center,7,Style.SEA if open else SUN)

