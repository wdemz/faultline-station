extends Node2D
## Western branches share the same star and tide inlays on both sides of each latch.
const L = preload("res://scripts/descent/DescentLayout.gd")
const Upper = preload("res://scripts/descent/UpperRooms.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SKY = preload("res://assets/descent/vistas/vaults.png")
const QUAY = preload("res://assets/descent/vistas/rain_quay.png")
const SHAFT = preload("res://assets/descent/vistas/shafts.png")
const ARCH = preload("res://assets/descent/details/stair_doorway.png")
const AWNING_LEDGE := preload("res://assets/descent/details/street_awning_ledge.png")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const RAIL = preload("res://assets/descent/details/balcony_open_rail.png")
const GOLD := Color("#ffce7b")
const COPPER := Color("#a4663c")
const SEA := Color("#6bffef")
const NIGHT := Color("#0b1026")
var level
var section: String
var clock := 0.0
var water := 300.0
var shutter: StaticBody2D
var mist_broken := false

func has(key: String) -> bool:
    return level.progress.get(key)==true

func setup(scene) -> void:
    level = scene
    section = scene.section
    name = "StarTide"
    z_index = -2 if section in L.WEST else 2
    texture_filter = TEXTURE_FILTER_NEAREST
    match section:
        "mortal": Upper.add_platform(self,L.AWNING)
        "heaven","abyss":
            if not has("link_"+L.WEST_MOUTHS[section]):
                hide()
                set_process(false)
        L.STARS:
            for i in L.STAR_STEPS.size():
                if i==0 or has(L.STAR_KEYS[i-1]): Upper.add_platform(self,L.STAR_STEPS[i])
        L.WELL:
            for step: Rect2 in L.WELL_STEPS: Upper.add_platform(self,step)
        L.PORT:
            if has("sluice_open"):
                water = 441
            else:
                shutter = StaticBody2D.new()
                shutter.collision_layer = preload("res://scripts/utils/Constants.gd").GROUND
                var shape := CollisionShape2D.new()
                var slab := RectangleShape2D.new()
                slab.size = L.BULKHEAD.size
                shape.shape = slab
                shape.position = L.BULKHEAD.get_center()
                shutter.add_child(shape)
                add_child(shutter)

func activate(route: Dictionary) -> void:
    var flag: String = route.west_action
    if has(flag): return
    level.progress[flag] = true
    if level.save_progress()!=OK:
        level.progress.erase(flag)
        level.hud.show_notice("尚未保存","请稍后按 W 重试。")
        return
    level.player.cue_action(&"pickup",0.3)
    if flag in L.STAR_KEYS:
        Upper.add_platform(self,L.STAR_STEPS[L.STAR_KEYS.find(flag)+1])
        level.journey.tell("星光在右上方凝成了石阶。")
    elif flag=="sluice_open":
        shutter.queue_free()
        level.journey.tell("水位降下了。沿右岸的铜钉攀上码头。")
    else:
        level.journey.update_stats()
        level.hud.show_notice("获得"+L.WEST_PRIZES[section],L.WEST_EFFECTS[section])
        if section==L.WELL:
            level.journey.tell("星索已垂至井底，按 W 可在两端往返。")
        elif L.well_open(level.progress):
            level.journey.tell("星与潮在井底相遇。下到两岸之间，寻找蓝色双环。")
        else:
            level.journey.tell("另一半藏在桥门前的水雾里。" if section==L.STARS else "另一半藏在长街雨棚上方。")
    # Rebuild interactions immediately so a newly lit well works without re-entering.
    level.data.routes = L.build(section,level.entry,level.profession_id,level.progress).routes
    level.nearby_route = {}
    level._update_route_prompt()

func hint() -> String:
    if not level.nearby_route.is_empty(): return ""
    match section:
        L.STARS:
            if not has("align_east"): return "沿星光向右上方二段跳  ·  站上石阶转动星盘"
            if not has("gift_"+section): return "最上层的金光中藏着星砂坠"
        L.PORT:
            if not has("sluice_open"): return "落到左岸下方  ·  找到闸前的绞轮"
            if level.player.position.y>210: return "贴住岸壁，按住方向键与 W 上攀"
        L.WELL:
            if not has("gift_"+section): return "左壁有一颗红星  ·  从中层向左二段跳"
    return ""

func _process(dt: float) -> void:
    clock += dt
    if section=="bridge_gate" and not has("tide_reveal") and not level.transferring:
        var actor = level.player
        if actor.motion_action==&"dash" and actor.position.distance_to(L.WEST_SPOTS[section]-Vector2(0,17))<43:
            mist_broken = true
        if mist_broken and level._standing_on_floor(288) and actor.motion_action!=&"dash":
            mist_broken = false
            level.progress.tide_reveal = true
            if level.save_progress()!=OK:
                level.progress.erase("tide_reveal")
                level.hud.show_notice("尚未保存","请重新冲过水雾。")
            else:
                level.journey.tell("潮纹散开了，回到蓝色圆环前按 W。")
            level._update_route_prompt()
    if section==L.PORT and has("sluice_open"): water = move_toward(water,441,150*dt)
    if int(clock*24)!=int((clock-dt)*24): queue_redraw()

func _draw() -> void:
    match section:
        L.STARS: _stars()
        L.PORT: _port()
        L.WELL: _well()
        _:
            var p: Vector2 = L.WEST_SPOTS[section]
            if section=="mortal":
                # The old gold filigree looked like a piece of the heaven vault
                # dropped into the rain. This is a patched, wet timber eave
                # hung on the street's own ironwork, with rain still running off it.
                for x in [349,463]:
                    Art.chain(self,x,0,176,Color("#6d4a40"))
                draw_texture(AWNING_LEDGE,Vector2(L.AWNING.position.x-4,L.AWNING.position.y))
                for i in 3:
                    var t := fposmod(clock*.62+i*.31,1.0)
                    var dx: float = L.AWNING.position.x+[24,63,98][i]
                    var dy: float = 192+t*28
                    draw_rect(Rect2(roundf(dx),roundf(dy),1,3),Color("#a9e8f0",.7*(1-t)))
                    if t>.68:
                        draw_rect(Rect2(roundf(dx)-1,roundf(dy)+4,3,1),Color("#a9e8f0",.35*(1-t)))
                _dust(p,Color("#d2a05d"),30)
            if section=="bridge_gate" and not has("tide_reveal"):
                draw_rect(Rect2(p-Vector2(30,4),Vector2(60,4)),NIGHT)
                for j in 3:
                    var q := p-Vector2(18-j*14,13)
                    draw_polyline([q+Vector2(-4,-4),q,q+Vector2(-4,4)],Color("#164062"),4)
                    draw_polyline([q+Vector2(-4,-4),q,q+Vector2(-4,4)],SEA,2)
                _dust(p,SEA,30)
            else:
                var mark := GOLD if L.WEST_MOUTHS[section]==L.STARS else SEA
                if section=="mortal": mark=Color("#c7985c")
                _sigil(p-Vector2(0,38),mark)

func _glow(p: Vector2, hue: Color, radius: float) -> void:
    for j in 8: draw_circle(p,radius*(1.0-j*0.11),Color(hue,0.054))

func _dust(p: Vector2, hue: Color, radius: int) -> void:
    for i in 26:
        var t := fposmod(i*0.284+clock*0.27,1.0)
        var q := p+Vector2(radius*sin(i*17+t*1.8),-t*77)
        Style.gem(self,q,1.8,Color(hue,sin(t*PI)),1.5)

func _sigil(p: Vector2, hue: Color) -> void:
    draw_circle(p,17,NIGHT)
    draw_circle(p,16,COPPER,false,2)
    draw_circle(p,12,hue,false,1.3)
    _glow(p,hue,26)
    Style.gem(self,p,5,hue,1.65)
    if hue==GOLD: Style.gem(self,p,9,hue,0.24)

func _arch(p: Vector2, hue: Color) -> void:
    draw_texture_rect(ARCH,Rect2(p-Vector2(38,108),Vector2(76,108)),false)
    _sigil(p-Vector2(0,60),hue)

func _gift(p: Vector2,hue: Color) -> void:
    draw_rect(Rect2(p-Vector2(19,22),Vector2(38,22)),NIGHT)
    draw_rect(Rect2(p-Vector2(22,24),Vector2(44,5)),COPPER)
    draw_rect(Rect2(p-Vector2(21,25),Vector2(42,2)),hue)
    if has("gift_"+section): return
    # Let the relic hover beside the hero when standing directly on the pedestal.
    var side := 1.0 if section==L.STARS else -1.0
    var near := 1.0-smoothstep(8,62,level.player.position.distance_to(p-Vector2(0,17)))
    var q := p+Vector2(roundf(48*side*near),-53+roundf(3*sin(clock*3)))
    _glow(q,hue,42)
    draw_circle(q,16,Color(NIGHT,0.88))
    draw_circle(q,16,GOLD,false,1.2)
    if section==L.WELL:
        for x in [-5,5]: draw_circle(q+Vector2(x,-4),6,hue)
        draw_colored_polygon([q+Vector2(-10,-1),q+Vector2(10,-1),q+Vector2(0,11)],hue)
        draw_line(q+Vector2(-7,-6),q+Vector2(-4,-7),Color.WHITE,2)
    elif section==L.PORT:
        draw_circle(q,9,hue,false,3)
        draw_line(q+Vector2(-9,0),q+Vector2(3,0),Color.WHITE,2)
        Style.gem(self,q+Vector2(8,0),4,GOLD,1.5)
    else:
        Style.gem(self,q,12,hue,0.31)
        Style.gem(self,q,5,hue,2.75)
        Style.gem(self,q,3,Color.WHITE,1.7)
    _dust(p,hue,23)

func _well_door(p: Vector2) -> void:
    var open := L.well_open(level.progress)
    var hue := SEA if open else COPPER
    var hub := p-Vector2(0,44)
    draw_circle(hub,39,Color(NIGHT,0.83))
    draw_circle(hub,38,COPPER,false,2)
    for j in 24:
        var ray := Vector2.from_angle(j*TAU/24)
        draw_line(hub+ray*34,hub+ray*38,hue,2)
    for side in [1,-1]:
        draw_line(p+Vector2(0,-3),p+Vector2(side*46,-3),COPPER,4)
        Style.gem(self,p+Vector2(side*42,-6),4,hue,1.8)
    for i in [0,1]:
        var c := p+Vector2(-12+i*24,-44)
        var active := has("gift_"+[L.STARS,L.PORT][i])
        draw_circle(c,19,hue,false,2)
        Style.gem(self,c,6,(GOLD if i==0 else SEA) if active else COPPER,1.6)
    if open: _dust(p,SEA,34)

func _stars() -> void:
    draw_texture_rect_region(SKY,Rect2(0,0,960,552),Rect2(894,4,873,433))
    draw_rect(Rect2(0,0,960,552),Color("#080f395a"))
    for j in 56:
        var p := Vector2((j*319+59)%950,(j*171+5)%373)
        Style.gem(self,p,1.5+sin(clock*1.7+j),Color("#ffe6a6ca"),1.4)
    draw_texture_rect(RAIL,Rect2(0,420,226,60),false,Color("#8395dd"))
    Art.masonry(self,Rect2(0,480,960,72),GOLD)
    _arch(Vector2(86,480),GOLD)
    _well_door(Vector2(490,480))
    var prev := Vector2(86,430)
    for i in 3:
        var step: Rect2 = L.STAR_STEPS[i]
        var at := step.position+Vector2([86,84,70][i],-46)
        var solid := i==0 or has(L.STAR_KEYS[i-1])
        # Leave the unlit constellation as a hint, without painting a false floor.
        for j in range(1,12):
            var t := j/12.0
            var point := (prev.lerp(at,t)-Vector2(0,sin(t*PI)*14)).round()
            var pulse := pow(maxf(0,cos(t*TAU-clock*2.6)),6)
            Style.gem(self,point,1.2+pulse*1.4,Color(GOLD,0.58+pulse*0.4 if solid else 0.25),1.4)
        if solid:
            if i == 2:
                draw_texture_rect(RAIL,Rect2(step.position-Vector2(0,44),Vector2(step.size.x,44)),false,Color("#7884c2"))
            Art.ledge(self,step,GOLD)
        else:
            Style.gem(self,at,5,Color(SEA,0.6),1.6)
        if i<2 and solid:
            for side in [-1,1]:
                var foot := at+Vector2(side*22,46)
                draw_line(at,foot,NIGHT,8)
                draw_line(at,foot,COPPER,4)
                draw_rect(Rect2(foot-Vector2(6,4),Vector2(12,4)),GOLD)
            draw_circle(at,28,Color(NIGHT,0.83))
            Style.dial(self,at,26,GOLD,clock*0.21)
            Style.gem(self,at,6,SEA if has(L.STAR_KEYS[i]) else GOLD,1.6)
        prev = at
    if has("align_east"):
        _gift(Vector2(632,144),GOLD)
        _arch(Vector2(884,144),SEA if has("link_"+L.STARS) else GOLD)
    if has("link_"+L.STARS):
        _sigil(Vector2(206,440),SEA)
        _sigil(Vector2(766,104),SEA)

func _port() -> void:
    draw_texture_rect(QUAY,Rect2(-104,0,1168,520),false,Color("#c7d4ec"))
    draw_rect(Rect2(0,0,960,520),Color("#0e112973"))
    for bank: Rect2 in [Rect2(0,208,224,240),Rect2(704,208,256,240)]:
        # Two bays per pier. Keep a single tall arch at the climbable edge.
        draw_rect(bank,NIGHT)
        var side := 1 if bank.position.x==0 else -1
        var start := bank.end.x-148 if side==1 else bank.position.x
        var offset := bank.position.x if side==1 else bank.position.x+148
        draw_texture_rect_region(Art.SHEET,Rect2(offset,208,bank.size.x-148,240),Rect2(421,839,410,290),Color("#797ba3"))
        draw_texture_rect_region(Art.SHEET,Rect2(start,208,148,240),Rect2(40,839,413,290))
        Art.rim(self,bank,SEA)
    Art.masonry(self,Rect2(0,448,960,72),SEA)
    draw_rect(Rect2(224,water,480,448-water),Color("#05516bab"))
    draw_rect(Rect2(0,water,960,448-water),Color("#063b6045"))
    for i in 54:
        var x := 226+fposmod(113*i+9*sin(clock+i),445)
        var y := water+fposmod(19*i+clock*9,448-water)
        draw_rect(Rect2(x,y,3+i%20,1),Color(SEA,0.47))
    for i in 60:
        var y := roundf(water+sin(clock*2+i*0.45)*1.4)
        draw_rect(Rect2(224+8*i,y,8,2),Color(SEA,0.62+0.32*sin(i+clock*3)))
        if i%3==1: draw_rect(Rect2(224+8*i,y+4,5,1),Color(SEA,0.57))
    for x in [216,706]:
        for y in range(223,444,18):
            draw_rect(Rect2(x,y,7,6),COPPER)
            draw_rect(Rect2(x,y,7,2),GOLD)
    var lift := (water-300)*3.25
    for x in [448,464,480]:
        draw_rect(Rect2(x-5,-lift,10,448),NIGHT)
        draw_rect(Rect2(x-2,-lift,4,448),COPPER)
    for y in range(0,449,48):
        draw_rect(Rect2(440,y-lift,48,6),COPPER)
        draw_rect(Rect2(440,y-lift,48,1),GOLD)
        for x in [448,464,480]: draw_circle(Vector2(x,y-lift+3),2,NIGHT)
    if lift<300:
        _sigil(Vector2(464,345-lift),GOLD)
    Art.chain(self,336,0,399,COPPER)
    draw_texture_rect_region(Art.SHEET,Rect2(310,408,52,40),Rect2(40,839,90,290))
    draw_circle(Vector2(336,399),32,NIGHT)
    Style.dial(self,Vector2(336,399),31,GOLD,lift*0.01)
    Style.gem(self,Vector2(336,399),7,SEA if has("sluice_open") else GOLD)
    _arch(Vector2(86,208),SEA)
    _arch(Vector2(884,208),SEA if has("link_"+L.PORT) else GOLD)
    _gift(Vector2(800,208),SEA)
    _well_door(Vector2(578,448))
    if has("link_"+L.PORT):
        draw_line(Vector2(178,132),Vector2(752,132),COPPER,3)
        for x in [178,752]: _sigil(Vector2(x,155),SEA)

func _well() -> void:
    draw_texture_rect_region(SHAFT,Rect2(0,0,640,696),Rect2(1118,4,408,434),Color("#aaa3d9"))
    draw_rect(Rect2(0,0,640,696),Color("#110d2852"))
    # The two currents meet at the height of the hidden west ledge.
    for side: int in [-1,1]:
        var tint := GOLD if side<0 else SEA
        for i in 90:
            var t := fposmod(i*0.379+clock*0.067,1.0)
            var y := 256+side*t*(288 if side<0 else 390)
            var x := 197+sin(t*7+side*clock*0.5)*42*t+sin(i*37)*(6+t*26)
            var p := Vector2(x,y).round()
            var alpha := 0.38+0.34*sin(clock*2+i)
            draw_line(p,p+Vector2(0,side*(3+i%13)),Color(tint,alpha*0.47))
            Style.gem(self,p,1.8,Color(tint,alpha),1.5)
    _glow(Vector2(197,256),SEA,54)
    for i in 3:
        Style.gem(self,Vector2(166+i*15,256),3,Color(GOLD,0.75+0.25*sin(3*clock+i)),1.7)
    Art.masonry(self,Rect2(0,624,640,72),SEA)
    for x in [0,610]:
        for y in range(0,624,156):
            draw_texture_rect_region(Art.SHEET,Rect2(x,y,30,156),Rect2(44,873,74,253),Color("#776684"))
    for x in [262,430]: Art.chain(self,x,0,176,Color("#795a50"))
    _arch(Vector2(337,176),GOLD)
    _arch(Vector2(546,624),SEA)
    for i in L.WELL_STEPS.size():
        Art.ledge(self,L.WELL_STEPS[i],GOLD if i>=3 else SEA,i!=3)
    _gift(Vector2(72,288),Color("#ff8094"))
    if has("gift_"+L.WELL):
        draw_line(Vector2(273,136),Vector2(416,584),GOLD,2)
        for p in [Vector2(273,136),Vector2(416,584)]: _sigil(p,SEA)
