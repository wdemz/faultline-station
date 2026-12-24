extends Node2D
## The lanterns can only be lit from the far side of each arch.
const L = preload("res://scripts/descent/DescentLayout.gd")
const Upper = preload("res://scripts/descent/UpperRooms.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const WELL = preload("res://assets/descent/vistas/wells.png")
const IVY = preload("res://assets/descent/parallax/04/gallery_ivy.png")
const ARCH = preload("res://assets/descent/details/stair_doorway.png")
const RAIL = preload("res://assets/descent/details/balcony_open_rail.png")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const GOLD := Color("#ffc472")
const MINT := Color("#86fff0")
const DARK := Color("#071528")
const COPPER := Color("#996338")
var level
var lit: Array[String]
var time := 0.0

func setup(scene) -> void:
    level = scene
    name = "WaterCourt"
    lit = L.lit_ports(level.progress)
    texture_filter = TEXTURE_FILTER_NEAREST
    z_index = 2
    if level.section==L.COURT:
        z_index = -2
        for rect: Rect2 in L.COURT_STEPS:
            Upper.add_platform(self,rect)
        if lit.size()==4: Upper.add_platform(self,L.CROWN)

func take_lens(route: Dictionary) -> void:
    if lit.size()!=4 or level.progress.get(L.LENS)==true: return
    level.progress[L.LENS] = true
    if level.save_progress()!=OK:
        level.progress.erase(L.LENS)
        level.hud.show_notice("寻宝镜仍在石台上","写入失败，请按 W 重试。")
        return
    route.hint = ""
    level.player.cue_action(&"pickup",0.32)
    level.hud.show_notice("获得寻宝镜","按 M 查看走过的房间，金色宝箱表示尚未领取的武器。")
    queue_redraw()

func hint() -> String:
    if level.progress.get(L.LENS)==true:
        return "寻宝镜  ·  按 M 查看已探索房间中的武器宝箱"
    if lit.size()==4:
        return "四灯齐明  ·  从上层向中央二段跳，取得寻宝镜"
    return "水灯  %d / 4  ·  在另一侧点亮水灯，四灯齐明时石台升起" % lit.size()

func _process(delta: float) -> void:
    time += delta
    if int(time*24)!=int((time-delta)*24): queue_redraw()

func _draw() -> void:
    var key: String = level.section
    if key==L.COURT:
        _garden()
    elif key in L.HAUL:
        var pos: Vector2 = L.HAUL[key]
        for side in [-1,1]:
            var foot := pos+Vector2(side*44,0)
            var hanger := foot-Vector2(0,95)
            draw_line(hanger-Vector2(0,145),foot,DARK,5)
            draw_line(hanger-Vector2(0,145),foot,COPPER,2)
            for y in range(0,140,9):
                draw_line(hanger-Vector2(3,y),hanger-Vector2(-3,y),GOLD,2)
            draw_line(hanger,pos-Vector2(0,116),COPPER,4)
            draw_circle(hanger,7,DARK)
            draw_circle(hanger,6,GOLD,false,2)
            _beacon(foot-Vector2(0,53),MINT)
        draw_rect(Rect2(pos-Vector2(52,6),Vector2(104,6)),COPPER)
        draw_line(pos-Vector2(50,6),pos+Vector2(50,-6),MINT,2)
    else:
        var at: Vector2 = L.PORT_OUTSIDE[key]
        var tint := MINT if key in lit else GOLD
        draw_line(at-Vector2(0,47),at,DARK,6)
        draw_line(at-Vector2(0,47),at,COPPER,3)
        draw_rect(Rect2(at-Vector2(11,5),Vector2(22,5)),DARK)
        draw_line(at-Vector2(10,5),at+Vector2(10,-5),GOLD,2)
        _beacon(at-Vector2(0,51),tint)
        _spray(at-Vector2(0,16),tint,16)
        for side in [-1,1]:
            var wing := at+Vector2(31*side,-12)
            Style.gem(self,wing,5,DARK,1.5)
            Style.gem(self,wing,3,tint,1.5)
            _glow(wing,13,tint)

func _glow(p: Vector2, r: float, tint: Color) -> void:
    for j in 8:
        draw_circle(p,r*(1.0-j*0.116),Color(tint,0.05))

func _beacon(p: Vector2, tint: Color) -> void:
    draw_circle(p,14,DARK)
    draw_arc(p,13,0,TAU,24,COPPER,2)
    for s in [-1,1]:
        draw_polyline([p+Vector2(-9,s*8),p+Vector2(0,s*18),p+Vector2(9,s*8)],GOLD,1.5)
    _glow(p,32+4*sin(time*3+p.x),tint)
    var v := p+Vector2(0,roundf(sin(time*3+p.x)*1.5))
    draw_colored_polygon([v+Vector2(0,-9),v+Vector2(5,2),v+Vector2(0,7),v+Vector2(-5,2)],tint)
    draw_circle(v+Vector2(0,2),2,Color.WHITE)

func _spray(p: Vector2, tint: Color, count: int) -> void:
    for j in count:
        var t := fposmod(j*0.37+time*0.26,1.0)
        var offset := Vector2(sin(j*42+t*3)*23,-t*74)
        draw_rect(Rect2((p+offset).round(),Vector2(2,2)),Color(tint,0.8*sin(t*PI)))

func _platform(rect: Rect2, tint: Color) -> void:
    var height := clampf(roundf(rect.size.x*0.22),24,42)
    Art.span(self,Rect2(rect.position,Vector2(rect.size.x,height)),Art.IVY,Color("#b0dbe8"))
    Art.rim(self,rect,tint)

func _aqueduct() -> void:
    # The fountain niches sit behind the stair, never across the central jump.
    for side in [0,1]:
        var x := 0 if side==0 else 464
        Art.facade(self,Rect2(x,256,176,176),Art.SPRING,Color("#6d98a9"))
        var outer := 42 if side==0 else 598
        var inner := 190 if side==0 else 450
        var middle := 140 if side==0 else 500
        Art.pier(self,outer,0,256,Art.SPRING,Color("#7196a7"),27)
        Art.pier(self,inner,0,256,Art.SPRING,Color("#688298"),18)
        Art.pier(self,middle,264,432,Art.SPRING,Color("#729ba7"),20)
        Art.pier(self,inner,265,432,Art.SPRING,Color("#496d83"),17)
        Art.pier(self,247 if side==0 else 393,384,432,Art.SPRING,Color("#81aabc"),15)
    # The dial is mounted on a fountain at the foot of the aqueduct.
    draw_texture_rect_region(Art.WALLS,Rect2(282,288,76,144),Rect2(809,729,256,486),Color("#8ebecb"))
    for x in [286,354]:
        Art.pier(self,x,290,432,Art.SPRING,Color("#6990a0"),14)
    for i in 14:
        var drop := fposmod(i*.381+time*.86,1.0)
        var x := roundf(320+sin(i*5.7)*(2+drop*2))
        draw_rect(Rect2(x,roundf(354+drop*48),1,5),Color(MINT,sin(PI*drop)*.67))
    if lit.size()==4:
        for x in [257,383]: Art.chain(self,x,0,144,Color("#81714c"))

func _dial() -> void:
    var center := Vector2(320,268)
    var tint := GOLD if lit.size()==4 else MINT
    draw_circle(center,58,Color(DARK,0.59))
    Style.dial(self,center,57,Color(GOLD,0.7),time*0.05)
    for key: String in L.PORTS:
        var lead: Vector2 = (L.PORT_INSIDE[key]-Vector2(320,344)).sign()
        var p := center+lead*29
        var on := key in lit
        draw_line(center,p,Color(tint,0.72 if on else 0.15),2)
        draw_circle(p,8,DARK)
        draw_circle(p,8,COPPER,false,1.5)
        Style.gem(self,p,4,MINT if on else Color("#505c72"),1.4)
        if on: _glow(p,18,MINT)
    draw_circle(center,13,DARK)
    _glow(center,6+4*lit.size(),tint)
    Style.gem(self,center,7,tint,1.5)
    if lit.size()==4:
        for j in 16:
            var t := fposmod(time*0.5+j/16.0,1.0)
            var point := center+Vector2(6*sin(2*time+TAU*t),-62-46*t)
            Style.gem(self,point,2,Color(GOLD,sin(PI*t)),1.4)

func _garden() -> void:
    draw_texture_rect_region(WELL,Rect2(0,0,640,504),Rect2(1049,450,563,433),Color("#c5d2ee"))
    draw_rect(Rect2(0,0,640,504),Color("#05132c42"))
    for j in 12:
        var x := 320+sin(j*14.3)*91
        var y := fposmod(time*(81+17*(j%5))+j*93,530.0)
        draw_rect(Rect2(roundf(x),roundf(y),1,32+j*3),Color(MINT,0.27))
    _aqueduct()
    draw_texture_rect(IVY,Rect2(0,0,640,346),false,Color("#8fcabd"))
    _dial()
    for x in [32,440]:
        draw_texture_rect(RAIL,Rect2(x,212,168,44),false,Color("#8aa9b1"))
        draw_texture_rect(RAIL,Rect2(x,388,168,44),false,Color("#638790"))
    for key: String in L.PORTS:
        var p: Vector2 = L.PORT_INSIDE[key]
        var on := key in lit
        draw_texture_rect(ARCH,Rect2(p-Vector2(41,119),Vector2(82,119)),false,
            Color.WHITE if on else Color("#8a99ac"))
        if on:
            _glow(p-Vector2(0,36),43,MINT)
            _spray(p,MINT,17)
        else:
            for x in range(-18,19,9):
                draw_line(p+Vector2(x,-76),p+Vector2(x,0),DARK,4)
                draw_line(p+Vector2(x,-76),p+Vector2(x,0),COPPER,1)
            draw_line(p+Vector2(-22,-37),p+Vector2(22,-37),COPPER,3)
        _beacon(p-Vector2(0,80),MINT if on else Color("#70839c"))
    for step: Rect2 in L.COURT_STEPS: _platform(step,MINT)
    if lit.size()==4:
        _platform(L.CROWN,GOLD)
        if level.progress.get(L.LENS)!=true:
            var center := Vector2(320,111+roundf(3*sin(time*2)))
            _glow(center,54,GOLD)
            draw_line(center+Vector2(9,9),center+Vector2(19,19),COPPER,6)
            draw_circle(center,14,DARK)
            draw_circle(center,13,GOLD,false,3)
            draw_circle(center,10,Color("#208599"))
            draw_arc(center,7,PI,1.5*PI,9,Color.WHITE,2)
            _spray(Vector2(320,140),GOLD,16)
    for x in range(0,640,160):
        Art.span(self,Rect2(x,432,160,45),Art.IVY,Color("#9fb7ba"))
    Art.rim(self,Rect2(0,432,640,12),GOLD)
    draw_rect(Rect2(0,453,640,51),Color("#052039ab"))
    for j in 40:
        var y := 454+roundf(1.5*sin(j*0.8+time*2))
        draw_rect(Rect2(16*j,y,16,1),Color(MINT,0.32+0.15*sin(j+time*3)))
    for j in 104:
        var x := fposmod(j*43+sin(j+time)*12,640)
        var y := 450+fposmod(j*19.4+time*4,56)
        draw_rect(Rect2(roundf(x),roundf(y),4+j%19,1),Color(MINT,0.12+0.09*sin(j+time*3)))

