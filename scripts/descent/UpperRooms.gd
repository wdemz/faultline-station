extends Node2D
## Side spaces share their architecture, light and details with the rooms below.
const L = preload("res://scripts/descent/DescentLayout.gd")
const CATHEDRAL = preload("res://assets/descent/parallax/02/overview_rose.png")
const ARCHES = preload("res://assets/descent/church_puzzle/wall_cathedral.png")
const BELL = preload("res://assets/sky_belfry/belfry_bell_atlas.png")
const GALLERY = preload("res://assets/descent/parallax/04/moon_gallery.png")
const IVY = preload("res://assets/descent/parallax/04/gallery_ivy.png")
const BEDS = preload("res://assets/descent/cutouts/04_middle.png")
const LILY = preload("res://assets/descent/details/infirmary_spider_lily.png")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const RAIL = preload("res://assets/descent/details/balcony_open_rail.png")
const STONE = preload("res://assets/descent/details/stone_heaven.png")
const INK := Color("#10162e")
const SUN := Color("#ffe49c")
const MOON := Color("#95edff")
const BRASS := Color("#aa7642")
const NOTES := {
    L.ROSE_WINDOW:"窗沿刻字  ·  空床的被子别收。她每晚都沿着高廊回来看月亮。",
    L.ATTIC:"钟梁刻字  ·  风穿过第四扇窗，钟绳就会轻轻地晃。",
    L.WARD_LOFT:"窗台刻字  ·  把窗留一条缝，蝴蝶认得回来的路。",
    L.HIDDEN_LEDGE:"石阶刻字  ·  走到半圈，抬头还能看见天光。"
}
var level
var clock := 0.0
var cache := ""
var revealed := false

func setup(scene) -> void:
    level = scene
    name = "UpperRooms"
    z_index = -1
    texture_filter = TEXTURE_FILTER_NEAREST
    match level.section:
        L.ATTIC:
            cache = L.ATTIC
            add_platform(self,L.ATTIC_DECK)
        L.WARD_LOFT:
            cache = L.WARD_LOFT
            add_platform(self,L.WARD_DECK)
        "S4":
            cache = L.HIDDEN_LEDGE
            add_platform(self,L.SHAFT_STEP)
            add_platform(self,L.SHAFT_CACHE)
            var visited: Variant = level.progress.get("atlas_rooms")
            revealed = (visited is Dictionary and visited.get(cache)==true) or level.player.position.y < L.SHAFT_STEP.position.y
        "heaven":
            cache = L.ROSE_WINDOW
            for deck: Rect2 in [L.CHURCH_SILL,L.WARD_SILL,L.FEATHER_DECK]:
                add_platform(self,deck)

static func add_platform(layer: Node, deck: Rect2) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = preload("res://scripts/utils/Constants.gd").GROUND
    body.collision_mask = 0
    var collision := CollisionShape2D.new()
    collision.one_way_collision = true
    var slab := RectangleShape2D.new()
    slab.size = deck.size
    collision.shape = slab
    collision.position = deck.get_center()
    body.add_child(collision)
    layer.add_child(body)

func read_inscription(route: Dictionary) -> void:
    var key := "cache_"+cache
    level.journey.tell(NOTES[cache])
    level.journey.message_left = 4.0
    if level.progress.get(key)==true: return
    var bag: Dictionary = level.journey.book.bag
    if bag.tonic >= 99:
        level.hud.show_notice("药剂已满","留在原处，稍后可回来取。")
        return
    bag.tonic += 1
    level.progress[key] = true
    if level.save_progress()!=OK:
        level.progress.erase(key)
        bag.tonic -= 1
        level.hud.show_notice("存档写入失败","药剂仍在原处，按 W 重试。")
        return
    route.hint = "W  重读刻字"
    level.player.cue_action(&"pickup",0.32)
    level.hud.show_notice("露水药剂 +1","已记录旅程")
    queue_redraw()

func _process(dt: float) -> void:
    clock += dt
    if cache == L.HIDDEN_LEDGE and level.player.position.y < L.SHAFT_STEP.position.y:
        revealed = true
    if floori(clock*24) != floori((clock-dt)*24):
        queue_redraw()

func _draw() -> void:
    match level.section:
        "heaven":
            if level.journey: _rose_landings()
            return
        L.ATTIC: _attic()
        L.WARD_LOFT: _ward()
        "S4":
            _shaft_balcony(L.SHAFT_STEP,504)
            _dust(Vector2(462,485),SUN)
            if not revealed: return
            _shaft_balcony(L.SHAFT_CACHE,225)
    var spot: Vector2 = L.CACHE_SPOTS[cache]
    var tint := MOON if cache==L.WARD_LOFT else SUN
    _dust(spot,tint)
    _tablet(spot,tint,level.progress.get("cache_"+cache)==true)

func _rose_landings() -> void:
    var opened: bool = level.journey.book.gallery_open()
    var x: float = level.player.position.x
    if x < L.TREASURY_START_X:
        _door(L.ATTIC_X,L.FLOOR,SUN,true)
        _sill(L.CHURCH_SILL,L.GALLERY_WEST_X,opened,true)
        if opened:
            _tablet(L.CACHE_SPOTS[cache],SUN,level.progress.get("cache_"+cache)==true)
        else:
            draw_texture_rect(LILY,Rect2(L.GALLERY_WEST_X+76,134,32,42),false)
    elif x < L.TREASURY_DOOR_X:
        _balcony(L.FEATHER_DECK,MOON)
        if not AbilityManager.has_ability("double_jump"):
            var at := L.FEATHER_DECK.get_center()-Vector2(0,34)
            _glow(at,MOON,52)
            draw_arc(at,26,0,TAU,48,MOON,1.5,true)
            _dust(at+Vector2(0,24),MOON)
        var lowered: bool = level.progress.get(L.HOIST_OPEN)==true
        _basket(L.HOIST_X,288 if lowered else 114,lowered)
    else:
        _door(L.WARD_LOFT_X,L.FLOOR,MOON,false)
        _sill(L.WARD_SILL,L.GALLERY_EAST_X,opened,false)
        if not opened: _dust(Vector2(L.GALLERY_EAST_X,L.FLOOR),MOON)

func _sill(deck: Rect2,x: int,opened: bool,west: bool) -> void:
    var y := int(deck.position.y)
    var tint := SUN if west else MOON
    var center := Vector2(x,y-62)
    # The rose-latch window is part of the chapel wall before it is a way out.
    # Build it as a carved stone opening, and keep it dark and shuttered while
    # the latch is still turned away; the glow only wakes after the player has
    # actually opened the Rose Gallery.
    draw_circle(center,35,Color("#0a1120"))
    draw_rect(Rect2(x-35,y-62,70,62),Color("#0a1120"))
    for side in [-1,1]:
        var px: int = x+side*32
        for k in 4:
            draw_rect(Rect2(px-5,y-58+k*15,10,13),Color("#2e405a"))
            draw_rect(Rect2(px-5,y-58+k*15,10,1),Color("#7185a1"))
            draw_rect(Rect2(px-5,y-58+k*15,1,13),Color("#17243a"))
        draw_rect(Rect2(px-7,y-8,14,6),Color("#465a77"))
        draw_rect(Rect2(px-7,y-8,14,1),Color("#93a8c0"))
    for j in 3:
        draw_arc(center,30+j*2,PI,TAU,36,Color("#1c2c46") if j==0 else Color("#354a68"),2+j%2,true)
    draw_rect(Rect2(x-36,y-4,72,4),Color("#0b1220"))
    draw_rect(Rect2(x-36,y-4,72,1),Color("#7c92ad"))
    draw_circle(center,28,Color("#0d192b"))
    draw_rect(Rect2(x-28,y-62,56,60),Color("#0d192b"))
    if opened:
        # Moonlit leaded glass after the latch is released.
        draw_circle(center,27,Color("#294766"))
        draw_rect(Rect2(x-27,y-62,54,60),Color("#294766"))
        draw_circle(center+Vector2(0,-6),21,Color("#426987"))
        draw_circle(center+Vector2(0,-6),14,Color("#7cb3c7"))
        draw_circle(center+Vector2(0,-6),7,Color("#c3eaf1"))
        draw_arc(center,56,PI*1.13,PI*1.87,42,Color(tint,0.30),3,true)
        draw_arc(center,76,PI*1.20,PI*1.80,42,Color(tint,0.13),5,true)
        draw_line(Vector2(x-23,y-15),Vector2(x+23,y-15),Color("#0a1628"),2)
        _glow(center,tint,18)
    else:
        # Closed: a dark iron shutter with diagonal stays and a ring pull.
        draw_rect(Rect2(x-25,y-60,50,56),Color("#182232"))
        for k in 5:
            var px := x-23+k*11
            draw_rect(Rect2(px,y-58,1,52),Color("#0c1320"))
            draw_rect(Rect2(px+1,y-58,1,52),Color("#2e3c50"))
        for k in 3:
            draw_rect(Rect2(x-25,y-46+k*16,50,2),Color("#3e4e62"))
        draw_line(Vector2(x-22,y-50),Vector2(x+22,y-10),Color("#0b111c"),3)
        draw_line(Vector2(x+22,y-50),Vector2(x-22,y-10),Color("#0b111c"),3)
        draw_circle(Vector2(x,y-24),5,Color("#0a111c"))
        draw_arc(Vector2(x,y-24),4,0,TAU,18,Color("#a58a60"),1,true)
    for i in 6:
        var dir := Vector2.from_angle(i*TAU/6)
        draw_arc(center+dir*10,8,0,TAU,20,Color(tint,0.75 if opened else 0.24),1,true)
    draw_circle(center,5,Color("#0e1a2a") if not opened else Color("#d8f2f4"))
    draw_arc(center,24,PI,TAU,30,Color(tint,0.55 if opened else 0.20),1.5,true)
    if west and not opened:
        for s in [-1,1]:
            var a := Vector2(x-31,y-32-s*22)
            var b := Vector2(x+31,y-32+s*22)
            draw_line(a,b,INK,4)
            draw_dashed_line(a,b,Color(SUN,0.55),1,5)
    if opened:
        for h in range(y+16,L.FLOOR-6,8):
            draw_rect(Rect2(x-2,h,5,9),INK,false,3)
            draw_rect(Rect2(x-2,h,5,9),tint,false)
    _balcony(deck,tint if opened else Color("#7d8ba1"))

func _basket(x: int,y: int,lowered: bool) -> void:
    var tint := MOON if lowered else SUN
    for side in [-1,1]:
        var dx: int = x+side*37
        draw_line(Vector2(dx,-150),Vector2(dx,y),INK,6)
        draw_dashed_line(Vector2(dx,-150),Vector2(dx,y),BRASS,3,6)
        draw_circle(Vector2(dx,y-62),7,INK)
        draw_circle(Vector2(dx,y-62),6,tint,false,2)
    draw_texture_rect(RAIL,Rect2(x-37,y-39,74,39),false)
    draw_arc(Vector2(x,y-62),37,PI,TAU,40,tint,2,true)
    draw_rect(Rect2(x-43,y-8,86,8),INK)
    draw_rect(Rect2(x-43,y-8,86,2),tint)
    var at := Vector2(x,205 if lowered else 214)
    _glow(at,tint,30)
    for i in 2:
        var p := at+Vector2(0,i*10+sin(clock*3)*3)
        draw_polyline([p+Vector2(-9,8),p,p+Vector2(9,8)],INK,6)
        draw_polyline([p+Vector2(-9,8),p,p+Vector2(9,8)],tint,2)

func _glow(at: Vector2, tint: Color, size: float) -> void:
    for i in 7:
        draw_circle(at,size*(1-i*0.12),Color(tint,0.045))

func _dust(at: Vector2, tint: Color) -> void:
    for i in 21:
        var u := fposmod(i*0.37+clock*0.18,1.0)
        var p := at + Vector2(47*sin(i*73+u*2),-122*u)
        draw_rect(Rect2(p.floor(),Vector2(2,2)),Color(tint,sin(u*PI)*0.8))

func _door(x: int, y: int, tint: Color, wall: bool) -> void:
    var c := Vector2(x,y-69)
    # A cut-stone stair door in the same blue-grey masonry as the ward. It is
    # an opening in the wall first, and only a soft moonlight accent second.
    draw_circle(c,36,Color("#080f1c"))
    draw_rect(Rect2(x-36,y-69,72,69),Color("#080f1c"))
    draw_circle(c,30,Color("#0b1424"))
    draw_rect(Rect2(x-30,y-69,60,69),Color("#0b1424"))
    for i in 5:
        var sw := 23+i*4
        draw_rect(Rect2(x-sw*0.5,y-5-i*6,sw,5),Color("#263955"))
        draw_rect(Rect2(x-sw*0.5,y-5-i*6,sw,1),Color("#7c91ab"))
        draw_rect(Rect2(x-sw*0.5,y-1-i*6,sw,1),Color("#18253b"))
    draw_circle(c+Vector2(0,-5),7,Color(tint,0.22))
    draw_arc(c,27,PI,TAU,30,Color(tint,0.26),1.5,true)
    for i in 9:
        var a := PI+PI*(i+0.5)/9.0
        var p := c+Vector2.from_angle(a)*33.0
        draw_rect(Rect2(p.x-4,p.y-3,8,6),Color("#3c5271") if i%2 else Color("#2b3d58"))
        draw_rect(Rect2(p.x-4,p.y-3,8,1),Color("#7f95b0"))
    for side in [-1,1]:
        var jx: float=x+side*33.0
        for k in 5:
            draw_rect(Rect2(jx-4,y-66+k*13,8,11),Color("#3c5271") if k%2 else Color("#2b3d58"))
            draw_rect(Rect2(jx-4,y-66+k*13,8,1),Color("#7f95b0"))
        draw_rect(Rect2(jx-6,y-5,12,5),Color("#4c6482"))
    _glow(c,tint,12)
    if wall:
        for j in 4:
            draw_rect(Rect2(x-6+(j%2)*5,y-78+j*7,8,3),Color(tint,0.72))
    else:
        for h in [0,8]:
            draw_polyline([c+Vector2(-7,h),c+Vector2(0,h-6),c+Vector2(7,h)],Color(tint,0.85),2)

func _balcony(rect: Rect2, light: Color) -> void:
    Art.ledge(self,rect,light)

func _shaft_balcony(deck: Rect2, jamb: int) -> void:
    # Corbels bolt into the existing window jamb, not into the open shaft.
    var socket := Vector2(jamb,deck.position.y+55)
    for edge in [deck.position.x+12,deck.end.x-12]:
        var tip := Vector2(edge,deck.position.y+8)
        draw_line(socket,tip,INK,8)
        draw_line(socket,tip,Color("#886347"),4)
        draw_line(socket-Vector2(0,2),tip-Vector2(0,2),SUN,1)
    Art.pier(self,jamb,int(deck.position.y)+9,int(socket.y)+8,Art.CHAPEL,Color("#f0c995"),21)
    Art.span(self,Rect2(deck.position,Vector2(deck.size.x,32)),Art.IVY,Color("#fff1cb"))
    Art.rim(self,deck,SUN)

func _attic() -> void:
    draw_texture_rect_region(CATHEDRAL,Rect2(0,0,640,568),Rect2(414,105,970,861),Color("#e0d2c6"))
    draw_rect(Rect2(0,0,640,568),Color("#14163142"))
    for i in 4:
        var x := 267.0+16*i
        draw_polygon([Vector2(x,158),Vector2(x+9,158),Vector2(x-91,488),Vector2(x-137,488)],
            [Color(SUN,0.14),Color(SUN,0.1),Color(SUN,0),Color(SUN,0)])
    draw_texture_rect_region(ARCHES,Rect2(432,208,208,288),Rect2(1040,70,560,776))
    draw_rect(Rect2(432,223,12,273),Color("#503e34"))
    draw_rect(Rect2(445,223,3,273),BRASS)
    Art.facade(self,Rect2(0,496,640,72),Art.CHAPEL,Color("#d5ad82"),3)
    Art.rim(self,Rect2(0,496,640,1),SUN)
    Art.ledge(self,L.ATTIC_DECK,SUN)
    draw_texture_rect_region(Art.WALLS,Rect2(432,208,208,16),Rect2(3,3,620,48),Color("#efd19e"))
    Art.pier(self,432,208,233,Art.CHAPEL,Color("#ffe1ac"),15)
    Art.rim(self,Rect2(432,208,208,1),SUN)
    for x in [175,389]:
        Art.chain(self,x,0,208,BRASS)
    for y in range(235,493,19):
        draw_rect(Rect2(432,y,11,7),BRASS)
        draw_rect(Rect2(432,y,10,2),SUN)
    draw_line(Vector2(348,0),Vector2(348,55),BRASS,5)
    draw_texture_rect_region(BELL,Rect2(318,40,60,66),Rect2(135,0,30,33))
    draw_line(Vector2(348,103),Vector2(348,174),BRASS,2)
    draw_circle(Vector2(348,178),5,SUN,false,2)
    _door(80,496,SUN,false)

func _ward() -> void:
    draw_texture_rect_region(GALLERY,Rect2(0,0,640,360),Rect2(45,0,1260,710))
    draw_texture_rect(IVY,Rect2(0,0,640,360),false,Color("#aecafa"))
    for x in [236,356,476]:
        Art.pier(self,x,191,288,Art.SPRING,Color("#8195c7"),22)
    draw_texture_rect(BEDS,Rect2(182,231,414,57),false,Color("#749ac5"))
    draw_texture_rect(RAIL,Rect2(220,112,210,64),false,Color("#7ca6cf"))
    Art.span(self,Rect2(L.WARD_DECK.position,Vector2(L.WARD_DECK.size.x,46)),Art.IVY,Color("#acc5ef"))
    Art.rim(self,L.WARD_DECK,MOON)
    Art.facade(self,Rect2(0,288,640,72),Art.SPRING,Color("#93a6d2"),3)
    Art.rim(self,Rect2(0,288,640,1),MOON)
    for x in [232,479]:
        draw_texture_rect(LILY,Rect2(x-15,135,30,42),false)
    _door(80,288,MOON,false)

func _tablet(at: Vector2, tint: Color, taken: bool) -> void:
    draw_texture_rect_region(STONE,Rect2(at-Vector2(16,35),Vector2(32,35)),Rect2(0,0,32,35))
    draw_rect(Rect2(at-Vector2(11,30),Vector2(22,23)),INK)
    for i in 3:
        draw_line(at+Vector2(-7,i*5-24),at+Vector2(7-i*2,i*5-24),BRASS,2)
    if taken: return
    var p := at+Vector2(0,-56+sin(clock*2)*3)
    _glow(p,tint,36)
    draw_circle(p,6,INK)
    draw_circle(p,5,tint)
    draw_rect(Rect2(p-Vector2(2,10),Vector2(4,7)),tint)
    draw_rect(Rect2(p-Vector2(3,11),Vector2(6,3)),BRASS)
    draw_circle(p+Vector2(-2,-1),2,Color.WHITE)
