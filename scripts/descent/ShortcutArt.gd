extends Node2D
## Painted scenery behind the traversable rails. The cage shares the ride tween.
const L = preload("res://scripts/descent/DescentLayout.gd")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const GIRDER := Rect2(42,920,1170,124)
const SHAFT = preload("res://assets/descent/vistas/bed_shaft.png")
const CART = preload("res://assets/descent/anatomy_theatre/instrument_cart.png")
const BED = preload("res://assets/descent/cutouts/08_middle.png")
const LOFT_VISTA = preload("res://assets/descent/details/fly_loft_vista.png")
const IRON := Color("#191421")
const BRONZE := Color("#864525")
const GOLD := Color("#e89c49")
const LIGHT := Color("#fff0aa")
const JADE := Color("#85efe1")
const RUST := Color("#bf5941")
var section: String
var ladder_open: bool
var cage_open: bool
var cage_y := 640.0:
    set(value):
        cage_y = value
        queue_redraw()

func setup(level) -> void:
    name = "ShortcutArt"
    section = level.section
    ladder_open = level.progress.get(L.LADDER_OPEN) == true
    cage_open = level.progress.get(L.CAGE_OPEN) == true
    if section == L.BED_SHAFT and cage_open and level.player.position.y < 200:
        cage_y = L.CAGE_TOP
    # The clinic cabinet is a foreground cutout. Keep its hatch behind the player.
    z_index = 3 if section == L.CLINIC else -1
    texture_filter = TEXTURE_FILTER_NEAREST

func _draw() -> void:
    match section:
        L.FLY_LOFT: _loft()
        L.BED_SHAFT: _shaft()
        "mortal":
            _ladder(L.STREET_LADDER, 86, 281 if ladder_open else 149, true)
            _wheel(Vector2(L.STREET_LADDER,86),14,Color("#b7895c"))
            _beacon(Vector2(L.STREET_LADDER, 155 if not ladder_open else 216), JADE if ladder_open else GOLD)
        L.WORKSHOP:
            _ladder(L.WORKSHOP_LADDER, 62, 281)
            _wheel(Vector2(L.WORKSHOP_LADDER,64),16)
            _beacon(Vector2(L.WORKSHOP_LADDER,188),GOLD)
        L.CLINIC: _clinic_lift(L.CLINIC_CAGE,L.FLOOR,cage_open)
        "abyss": _abyss_lift(L.CHASM_DOOR,L.CELLAR_FLOOR)


func _wheel(p: Vector2, radius: int, brass := GOLD) -> void:
    draw_circle(p,radius+2,IRON)
    draw_circle(p,radius,BRONZE.lerp(brass,0.25),false,3)
    draw_circle(p,radius-2,brass,false,1)
    for i in 8:
        var axis := Vector2.RIGHT.rotated(i*PI/4)
        draw_line(p,p+axis*(radius-3),BRONZE.lerp(brass,0.32),3)
        draw_rect(Rect2(p+axis*(radius+1)-Vector2(2,2),Vector2(4,4)),brass)
    draw_circle(p,5,brass)
    draw_circle(p,3,IRON)

func _chain(x: int, top: int, bottom: int) -> void:
    draw_line(Vector2(x,top),Vector2(x,bottom),IRON,3)
    for y in range(top,bottom,7):
        draw_rect(Rect2(x-2,y,5,5),BRONZE,false,1)
        draw_line(Vector2(x-2,y),Vector2(x+1,y),GOLD)

func _ladder(x: int, top: int, bottom: int, street := false) -> void:
    # The rain quay keeps its fittings out of sight: tarred wood and oxidised
    # iron instead of bright brass, with small bolted collars joining the rails.
    var edge := Color("#5d4140") if street else BRONZE
    var glint := Color("#a6775a") if street else GOLD
    for dx in [-13,13]:
        draw_rect(Rect2(x+dx-3,top,6,bottom-top),IRON)
        draw_rect(Rect2(x+dx-1,top,3,bottom-top),edge)
        draw_line(Vector2(x+dx-1,top),Vector2(x+dx-1,bottom),glint)
        if street:
            for y in range(top+18,bottom,38):
                draw_rect(Rect2(x+dx-4,y,8,4),IRON)
                draw_rect(Rect2(x+dx-2,y+1,4,2),Color("#8e664d"))
    for y in range(top+5,bottom,12):
        draw_rect(Rect2(x-14,y,29,4),IRON)
        draw_rect(Rect2(x-13,y,27,2),glint)
        if street:
            draw_rect(Rect2(x-11,y+2,9,1),Color("#3b2d39"))

func _beacon(at: Vector2, tint: Color) -> void:
    for r in [30,22,14,8]:
        draw_circle(at,r,Color(tint,0.08))
    draw_rect(Rect2(at-Vector2(5,7),Vector2(10,14)),IRON)
    draw_rect(Rect2(at-Vector2(3,5),Vector2(6,10)),tint)
    draw_rect(Rect2(at-Vector2(1,4),Vector2(2,8)),LIGHT)


func _clinic_lift(x: int, floor_y: int, open: bool) -> void:
    # A mahogany service dumbwaiter built into the apothecary cabinet. The
    # old brass box with a stamped "37" belonged to no room in particular;
    # this one borrows the cabinet's timber, glass and warm instruments.
    var top := floor_y-104
    draw_rect(Rect2(x-37,top+3,75,101),Color("#090b1488"))
    draw_rect(Rect2(x-36,top,72,103),Color("#241419"))
    draw_rect(Rect2(x-33,top+3,66,97),Color("#5c382c"))
    draw_rect(Rect2(x-33,top+3,66,1),Color("#b68656"))
    draw_rect(Rect2(x-33,top+99,66,2),Color("#231319"))
    for side in [-1,1]:
        draw_rect(Rect2(x+side*32-2,top+4,3,96),Color("#38211d"))
        draw_rect(Rect2(x+side*32-2,top+4,1,96),Color("#946746"))
    # crown with a little brass carry-handle
    draw_rect(Rect2(x-39,top-3,78,6),Color("#3b2421"))
    draw_rect(Rect2(x-39,top-3,78,1),Color("#c0925c"))
    draw_rect(Rect2(x-14,top-8,28,5),Color("#3b2421"))
    draw_rect(Rect2(x-14,top-8,28,1),Color("#c0925c"))
    draw_arc(Vector2(x,top+9),8,PI,TAU,18,Color("#c29257"),2,true)
    draw_circle(Vector2(x,top+11),2,Color("#e6c17c"))
    if open:
        draw_rect(Rect2(x-27,top+16,54,78),Color("#0b1620"))
        for r in [22,15,8]:
            draw_circle(Vector2(x,top+47),r,Color("#62d9ce",0.06))
        for i in 3:
            var yy := top+34+i*16
            draw_polyline([Vector2(x-9,yy),Vector2(x,yy+9),Vector2(x+9,yy)],Color("#8debe0"),2)
        draw_rect(Rect2(x-27,top+16,54,2),Color("#4a9ca0"))
    else:
        draw_rect(Rect2(x-27,top+16,54,78),Color("#2a171a"))
        for side in [-1,1]:
            var dx:int=x+side*14
            draw_rect(Rect2(dx-11,top+20,22,70),Color("#4a2a25"))
            draw_rect(Rect2(dx-11,top+20,22,1),Color("#a47853"))
            draw_rect(Rect2(dx-11,top+20,1,70),Color("#80573e"))
            # frosted glass with a faint bottle-green light
            draw_rect(Rect2(dx-7,top+28,14,24),Color("#1e3c3d"))
            draw_rect(Rect2(dx-7,top+28,14,1),Color("#5d9a91"))
            for k in 3:
                draw_rect(Rect2(dx-5+k*4,top+40,2,8),Color("#3b7e76"))
            # brass drop handle
            draw_arc(Vector2(dx+side*3,top+61),5,0,PI,10,Color("#d2a563"),1.5,true)
        draw_rect(Rect2(x-1,top+20,2,70),Color("#160d13"))
        _wheel(Vector2(x,top+90),9,Color("#c69a64"))
    draw_rect(Rect2(x-38,floor_y-2,76,3),Color("#1a1019"))
    draw_rect(Rect2(x-38,floor_y-2,76,1),Color("#a17651"))

func _abyss_lift(x: int, floor_y: int) -> void:
    # The lift to the bed shaft is a wrought-iron reliquary cage now: pointed
    # gothic ironwork, tarnished copper and the cold corpse-light of the crypt.
    var top := floor_y-124
    var c := Vector2(x,top+32)
    draw_set_transform(Vector2(x,floor_y+2),0,Vector2(1,.24))
    draw_circle(Vector2.ZERO,54,Color("#06030b",.55))
    draw_set_transform(Vector2.ZERO)
    var hanger := 500 if section==L.BED_SHAFT else top-56
    for post in [x-33,x+33]:
        _chain(post,hanger,top+24)
        draw_circle(Vector2(post,top+24),4,BRONZE)
    # pointed arch cavity
    draw_colored_polygon(PackedVector2Array([Vector2(x,top-12),Vector2(x+37,top+36),
        Vector2(x+37,floor_y-2),Vector2(x-37,floor_y-2),Vector2(x-37,top+36)]),Color("#0f0a17"))
    draw_circle(c,37,Color("#0f0a17"))
    # cold light deep inside and steps
    for r in [27,18]:
        draw_circle(Vector2(x,floor_y-46),r,Color("#34b9b5",0.07))
    for i in 4:
        var sy:=floor_y-14-i*7
        draw_rect(Rect2(x-14-i*3,sy,28+i*6,4),Color("#2b3a4d"))
        draw_rect(Rect2(x-14-i*3,sy,28+i*6,1),Color("#6c7b92"))
    # cage bars
    for bx in range(x-30,x+31,10):
        draw_rect(Rect2(bx-1,top+30,3,floor_y-top-33),Color("#1d1224"))
        draw_rect(Rect2(bx-1,top+30,1,floor_y-top-33),Color("#5b3853"))
    for by in [top+50, top+82]:
        draw_rect(Rect2(x-35,by,70,2),Color("#1d1224"))
        draw_rect(Rect2(x-35,by,70,1),Color("#8a5650"))
    # pointed iron tracery on top
    draw_arc(c,37,PI,TAU,30,Color("#39202d"),7,true)
    draw_arc(c,34,PI,TAU,30,Color("#bb7b58"),2,true)
    for side in [-1,1]:
        var a: float = PI/2+side*0.45
        draw_line(Vector2(x,top-15),c+Vector2.from_angle(a)*34.0,Color("#b77559"),3)
        draw_rect(Rect2(x+side*34-2,top+30,4,floor_y-top-33),Color("#3d2230"))
        draw_rect(Rect2(x+side*34-2,top+30,1,floor_y-top-33),Color("#b0785a"))
        draw_circle(Vector2(x+side*37,top+29),4,Color("#d7a365"))
    # little copper windlass wheel at the crown
    draw_circle(Vector2(x,top+1),12,Color("#1d111d"))
    draw_circle(Vector2(x,top+1),11,Color("#a16a47"),false,2)
    for i in 6:
        var axis:=Vector2.RIGHT.rotated(i*PI/3)
        draw_line(Vector2(x,top+1),Vector2(x,top+1)+axis*9,Color("#7e563e"),3)
        draw_circle(Vector2(x,top+1)+axis*10,1.5,Color("#d3a165"))
    draw_circle(Vector2(x,top+1),3,Color("#d6a569"))
    # iron shoe / threshold
    draw_rect(Rect2(x-43,floor_y-6,86,5),Color("#21141f"))
    draw_rect(Rect2(x-43,floor_y-6,86,1),Color("#b07759"))
    for k in range(-36,37,12):
        draw_rect(Rect2(x+k,floor_y-4,2,2),Color("#dcb078"))
    # a tallow lamp pinned to the lintel
    draw_circle(Vector2(x,top+24),4,Color("#f0c376"))
    for r in [8,14,20]:
        draw_circle(Vector2(x,top+24),r,Color("#e1a55d",.05))

func _loft_backdrop() -> void:
    # A purpose-painted backstage: painted-brick ceiling, cold rainy windows,
    # hanging velvet drops, scenery flats and dust in the moon shafts. It gives
    # the rig depth and a palette other than gold-on-black.
    draw_texture_rect(LOFT_VISTA,Rect2(0,0,1152,360),false)

func _loft() -> void:
    _loft_backdrop()
    # Main posts continue through the proscenium to the footings in the dark.
    for x in [10,199,521,824,1116]:
        Art.pier(self,x,0,360,Art.STORE,Color("#ab7b77"),27)
    for x in range(0,1152,288):
        Art.span(self,Rect2(x,6,288,31),GIRDER,Color("#9e7564"))
    for x in [68,165,262,452,555,757,866,1078]:
        Art.chain(self,x,28,L.TRACK_Y,Color("#80543e"))
    # Solid wall ends either side of the drop. The darker lintel is exactly
    # flush with the low ceiling, leaving a 64 px opening above the track.
    for x in [L.GAP_LEFT-15,L.GAP_RIGHT+15]:
        Art.pier(self,x,L.TRACK_Y,360,Art.STORE,Color("#a58593"),30)
    draw_rect(Rect2(L.GAP_LEFT,L.TRACK_Y,160,112),Color("#0d0c1b91"))
    Art.span(self,Rect2(L.GAP_LEFT,320,160,34),Art.STEEL)
    Art.rim(self,Rect2(L.GAP_LEFT,320,160,1),GOLD)
    for deck: Rect2 in [Rect2(0,L.TRACK_Y,199,37),Rect2(199,L.TRACK_Y,L.GAP_LEFT-199,51),
            Rect2(L.GAP_RIGHT,L.TRACK_Y,244,43),Rect2(980,L.TRACK_Y,172,36)]:
        Art.span(self,deck,Art.VELVET)
        Art.rim(self,deck,Color("#ffe4ab"))
    for x in [555,757]:
        _beacon(Vector2(x,190),JADE)
        draw_rect(Rect2(x-20,208,40,3),LIGHT)
    Art.facade(self,Rect2(544,-82,224,226),Art.STORE,Color("#95718e"))
    for x in [562,656,750]:
        Art.chain(self,x,0,126,Color("#85544a"))
    Art.span(self,Rect2(544,120,224,24),GIRDER,Color("#b99680"))
    if ladder_open:
        Art.span(self,Rect2(L.GAP_LEFT,L.TRACK_Y,160,36),Art.STEEL)
        Art.rim(self,Rect2(L.GAP_LEFT,L.TRACK_Y,160,1),JADE)
    else:
        Art.chain(self,656,144,268,Color("#c18c49"))
        draw_circle(Vector2(656,274),7,LIGHT,false,2)
    for x in [105,361,1044]:
        draw_rect(Rect2(x-30,L.TRACK_Y-2,60,3),Color("#d7a066"))
        draw_line(Vector2(x,35),Vector2(x,144),Color("#382035"),3)
        _beacon(Vector2(x,147),JADE if x==361 or ladder_open else GOLD)
    _ladder(1044,208,360,true)
    _ladder(105,208,360 if ladder_open else 245,true)
    _wheel(Vector2(105,181),15)
    for y in [165,173]:
        draw_polyline(PackedVector2Array([Vector2(354,y),Vector2(361,y+5),Vector2(368,y)]),LIGHT,2)

func _shaft() -> void:
    draw_texture_rect(SHAFT,Rect2(0,0,640,L.CELLAR_FLOOR),false,Color("#c2d3e8"))
    # Two receding freight racks. Their chains continue to the same ceiling joist.
    for x in [50,209]:
        Art.chain(self,x,190,488,Color("#614039"))
    for y in [337,488]:
        if y == 337:
            draw_texture_rect(CART,Rect2(110,y-51,46,51),false,Color("#946b78"))
        else:
            draw_texture_rect_region(BED,Rect2(56,y-72,135,76),Rect2(0,0,206,116),Color("#a97985"))
        Art.span(self,Rect2(40,y,183,20),GIRDER,Color("#755055"))
    # The pipe riser is the structural face of the climbable bank.
    var wall := L.SHAFT_WALL
    Art.facade(self,Rect2(wall,L.CAGE_TOP,240,232),Art.PIPES,Color("#c9adbd"))
    Art.facade(self,Rect2(wall,408,240,L.CELLAR_FLOOR-408),Art.STORE,Color("#92768b"))
    Art.span(self,Rect2(wall,398,240,26),GIRDER,Color("#584257"))
    Art.facade(self,Rect2(0,L.CELLAR_FLOOR,640,64),Art.PIPES,Color("#b8857a"),3)
    Art.rim(self,Rect2(0,L.CELLAR_FLOOR,640,1),LIGHT)
    Art.span(self,Rect2(wall,L.CAGE_TOP,240,36),Art.STEEL)
    Art.rim(self,Rect2(wall,L.CAGE_TOP,240,1),JADE)
    draw_rect(Rect2(wall,L.CAGE_TOP+15,13,449),IRON)
    for y in range(L.CAGE_TOP+20,L.CELLAR_FLOOR,22):
        draw_rect(Rect2(wall,y,13,7),BRONZE)
        draw_rect(Rect2(wall,y,10,3),GOLD)
        draw_rect(Rect2(wall+1,y,3,2),LIGHT)
    for y in [230,414,594]:
        draw_polyline(PackedVector2Array([Vector2(420,y),Vector2(426,y-6),Vector2(432,y)]),GOLD,2)
    _abyss_lift(94,L.CELLAR_FLOOR)
    _clinic_lift(554,L.CAGE_TOP,cage_open)
    if not cage_open: _beacon(Vector2(554,L.CAGE_TOP-55),GOLD)
    _cage(roundi(cage_y))

func _cage(base: int) -> void:
    var x := L.CAGE_X
    var signal_color := JADE if cage_open else RUST
    for side in [-1,1]:
        var rail: int = x+side*39
        Art.chain(self,rail,0,base-94,Color("#8c654c"))
        Art.pier(self,rail,base-92,base,Art.PIPES,Color("#c59d81"),11)
        draw_line(Vector2(rail,base-89),Vector2(rail-side*23,base-65),BRONZE,4)
        _wheel(Vector2(rail,base-94),8)
    Art.span(self,Rect2(x-46,base-100,92,12),GIRDER,Color("#c69a83"))
    Art.span(self,Rect2(x-52,base,104,24),Art.STEEL)
    Art.rim(self,Rect2(x-52,base,104,1),signal_color)
    _beacon(Vector2(x,base-79),signal_color)
