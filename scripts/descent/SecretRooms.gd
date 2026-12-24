extends Node2D
## A struck seal exposes only this side. The far door is fitted after the climb.
const L = preload("res://scripts/descent/DescentLayout.gd")
const Art = preload("res://scripts/descent/LedgeArt.gd")
const ORGAN_WALL = preload("res://assets/descent/vistas/organ_loft.png")
const VAULT = preload("res://assets/descent/passages/12_09_loop_gallery.png")
const IRON = preload("res://assets/descent/passages/09_10_iron_gallery.png")
const BOXES = preload("res://assets/descent/details/hold_crates.png")
const GEAR = preload("res://assets/descent/cutouts/07_gear_1.png")
const GOLD := Color("#ffc875")
const MINT := Color("#86f6e0")
const INK := Color("#090e1c")
const COPPER := Color("#92512d")
const LABELS := {"double_jump":"二段跳","dash":"冲刺","wall_climb":"攀墙"}
var level
var id: String
var inside: bool
var source: bool
var opened: bool
var broken: bool
var clock := 0.0
var seal_at: Vector2
var flash := 0.0
var linger := 0.0

func setup(scene) -> void:
    level = scene
    name = "SecretRooms"
    inside = scene.section in L.SECRET_ROOMS
    id = scene.section if inside else (L.ORGAN if scene.section in [L.THEATRE_BACKSTAGE,L.ATTIC] else L.HOLD)
    opened = scene.progress.get("pass_"+id)==true
    source = scene.section in [L.THEATRE_BACKSTAGE,"abyss"]
    broken = opened or scene.progress.get("seal_"+id)==true
    seal_at = L.SEALS[id] if source else L.RETURNS[id]
    z_index = -3 if inside else 2
    texture_filter = TEXTURE_FILTER_NEAREST
    if source and not broken:
        scene.player.attack_hit_frame.connect(_strike)
        scene.player.shot_released.connect(_strike)
    if not inside and not source and not opened:
        hide()
        set_process(false)

func _strike(bounds: Rect2) -> void:
    if broken or level.transferring or level.journey.foe or level.journey.rite>=0: return
    var actor = level.player
    var dx: float = seal_at.x-actor.position.x
    if absf(dx)>95 or (absf(dx)>20 and dx*actor.facing<0): return
    if not Rect2(seal_at-Vector2(35,94),Vector2(70,94)).intersects(bounds) and absf(dx)>42: return
    if absf(actor.position.y-seal_at.y)>92: return
    broken = true
    flash = 1.0
    level.progress["seal_"+id] = true
    level._update_route_prompt()
    level.journey.tell("铜扣松了，幕布后有风。" if id==L.ORGAN else "铁栅后传来锁链的摩擦声。")
    if level.save_progress()!=OK:
        level.hud.show_notice("暗门已开启","记录写入失败，请稍后按 F5 重试。")
    queue_redraw()

static func missing(key: String) -> Array[String]:
    var result: Array[String] = []
    for skill: String in L.SKILLS[key]:
        if not AbilityManager.has_ability(skill): result.append(LABELS[skill])
    return result

func can_enter() -> bool:
    return opened or (broken and missing(id).is_empty())

func show_seal_hint() -> bool:
    return broken or linger >= 0.55

func prompt(route: Dictionary) -> String:
    if not broken: return "铜扣有裂纹  ·  面向铜扣按 J"
    if can_enter(): return route.hint
    return "密道尚缺  ·  " + "、".join(missing(id))

func movement_hint() -> String:
    var p: Vector2 = level.player.position
    if p.x >= L.SECRET_WALL: return ""
    if p.x >= L.SECRET_GAPS[id].end.x:
        return "向右贴紧铆钉，按住 D + W 翻上高台"
    if id == L.ORGAN:
        return "踏板起跳  ·  最高处再跳一次，向右按 K 冲过断层"
    if p.x < 256: return "贴住右侧箱壁，按住 D + W 上攀"
    return "在金色踏板上朝右按 K，穿过低梁"

func _process(dt: float) -> void:
    clock += dt
    if source and not broken:
        var near: bool = level.player.position.distance_to(seal_at-Vector2(0,17)) < 42
        linger = linger+dt if near and level.player.is_grounded() and absf(level.player.velocity.x)<5 else 0.0
    flash = maxf(0.0,flash-dt*1.7)
    if floori(clock*24)!=floori((clock-dt)*24):
        queue_redraw()

func _draw() -> void:
    if not inside:
        if broken:
            if id == L.ORGAN and level.section == L.THEATRE_BACKSTAGE:
                _theatre_threshold()
            else:
                _door(seal_at,MINT)
        else: _seal()
        if flash>0:
            for i in 16:
                var d := Vector2.RIGHT.rotated(i*TAU/16)
                var point := seal_at-Vector2(0,54)+d*(1.0-flash)*80
                draw_line(point,point+d*7,Color(GOLD,flash),2)
        return
    var base: int = L.SECRET_BASE[id]
    var gap: Rect2i = L.SECRET_GAPS[id]
    if id == L.ORGAN: _organ()
    else: _hold()
    _block(Rect2(0,base,224 if id==L.ORGAN else 256,624-base))
    _block(Rect2(gap.position.x,gap.end.y,gap.size.x,624-gap.end.y))
    _block(Rect2(gap.end.x,L.SECRET_MID,L.SECRET_WALL-gap.end.x,624-L.SECRET_MID))
    _block(Rect2(L.SECRET_WALL,L.SECRET_TOP,304,464))
    _studs(L.SECRET_WALL,L.SECRET_TOP,L.SECRET_MID)
    if id==L.HOLD:
        _block(Rect2(256,336,144,288))
        _studs(256,336,544)
        # Hanging cargo is the low ceiling of the dash passage.
        Art.facade(self,Rect2(368,0,224,272),Art.STORE,Color("#a1879e"))
        for x in [380,580]:
            Art.chain(self,x,0,255,Color("#946044"))
        Art.span(self,Rect2(368,246,224,26),Rect2(42,920,1170,124))
        draw_rect(Rect2(368,270,224,2),COPPER)
    _door(Vector2(62,base),GOLD)
    _door(Vector2(968,L.SECRET_TOP),MINT if opened else GOLD)
    var takeoff := Vector2(gap.position.x-26,base if id==L.ORGAN else L.SECRET_MID)
    _pad(takeoff,GOLD)
    _pad(Vector2(gap.end.x+26,L.SECRET_MID),MINT)
    var rope_x := gap.get_center().x
    var anchor_y: int = gap.end.y-48
    var hook_y := 272 if id==L.HOLD else gap.position.y+24
    if id==L.ORGAN:
        _chain(rope_x,0,hook_y)
        draw_texture_rect(GEAR,Rect2(rope_x-14,hook_y-14,28,28),false)
    draw_line(Vector2(rope_x,hook_y),Vector2(rope_x,anchor_y),INK,5)
    draw_line(Vector2(rope_x,hook_y),Vector2(rope_x,anchor_y),GOLD,2)
    draw_circle(Vector2(rope_x,anchor_y),7,GOLD,false,2)
    if opened:
        for p in [Vector2(164,base),Vector2(767,L.SECRET_TOP)]:
            _pad(p,MINT)
            _rune(p-Vector2(0,60),MINT)
    for i in 30:
        var u := fposmod(i*.327+clock*.095,1.0)
        var spot := Vector2(16+(i*177)%990+7*sin(i+clock),555-u*532)
        draw_rect(Rect2(spot,Vector2(2,2)),Color(GOLD,sin(PI*u)*0.8))

func _organ() -> void:
    draw_texture_rect(ORGAN_WALL,Rect2(0,0,1024,624),false,Color("#b4c6e5"))
    for x in [119,614]:
        _chain(x,0,448 if x==119 else 336)
    draw_rect(Rect2(0,0,1024,624),Color("#080e2838"))

func _hold() -> void:
    draw_texture_rect(IRON,Rect2(0,0,1024,576),false)
    draw_texture_rect(VAULT,Rect2(24,255,976,360),false,Color("#c79894"))
    draw_rect(Rect2(0,0,1024,624),Color("#130d218c"))
    # Leave the dash gap empty even when the load swings down.
    for x in [98,277,659]:
        var y := roundi(100+0.3*x+10*sin(clock+x))
        _chain(x,0,y)
        draw_texture_rect(BOXES,Rect2(x-46,y,92,85),false,Color("#c59172"))
        draw_rect(Rect2(x-48,y+82,96,6),COPPER)
        for dx in [-42,42]:
            draw_line(Vector2(x,y-35),Vector2(x+dx,y+82),Color("#ad8060"),2)

func _chain(x: int, top: int, bottom: int) -> void:
    draw_line(Vector2(x,top),Vector2(x,bottom),INK,4)
    for y in range(top,bottom,9):
        draw_rect(Rect2(x-2,y,5,6),COPPER,false,1)
        draw_line(Vector2(x-2,y),Vector2(x+1,y),GOLD)

func _block(rect: Rect2) -> void:
    var chapel := id==L.ORGAN
    var tile := Art.CHAPEL if chapel else Art.STORE
    var tint := Color("#c5daef") if chapel else Color("#d1abbc")
    if not chapel and rect.position.y==L.SECRET_BASE[id]: tile = Art.PIPES
    if not chapel and rect.position.x==256: tile = Art.PIPES
    Art.facade(self,rect,tile,tint)
    if not chapel:
        Art.span(self,Rect2(rect.position,Vector2(rect.size.x,28)),Art.STEEL,Color("#c69c86"))
    Art.rim(self,rect,Color("#ffe0a8") if chapel else GOLD)

func _studs(x: int,top: int,bottom: int) -> void:
    draw_rect(Rect2(x,top+16,12,bottom-top-16),INK)
    for y in range(top+20,bottom,18):
        draw_rect(Rect2(x,y,10,6),COPPER)
        draw_rect(Rect2(x,y,10,2),GOLD)

func _pad(p: Vector2,tint: Color) -> void:
    draw_rect(Rect2(p-Vector2(25,3),Vector2(50,6)),tint)
    for i in 3:
        var a := p+Vector2(12*i-14,-13)
        draw_polyline([a-Vector2(4,4),a,a+Vector2(-4,4)],tint,2)

func _rune(at: Vector2,tint: Color) -> void:
    var r := 16+2*sin(3*clock)
    draw_circle(at,r+8,Color(tint,0.09))
    draw_circle(at,r,tint,false,1.5,true)
    draw_colored_polygon([at+Vector2.UP*10,at+Vector2.RIGHT*6,at+Vector2.DOWN*10,at+Vector2.LEFT*6],tint)
    draw_circle(at,3,INK)

func _seal() -> void:
    var at := seal_at-Vector2(0,77)
    var glow := 0.5+0.5*sin(3*clock)
    draw_rect(Rect2(at-Vector2(7,29),Vector2(14,37)),Color("#362420"))
    for dx in [-6,6]:
        draw_line(at+Vector2(dx,-28),at+Vector2(dx,0),COPPER,2)
    draw_circle(at,17,Color("#2a1721"))
    draw_texture_rect(GEAR,Rect2(at-Vector2(15,15),Vector2(30,30)),false,Color("#b4936b"))
    draw_circle(at,16,COPPER,false,2)
    draw_circle(at,15,Color(GOLD,0.35+0.45*glow),false,1)
    var v := at+Vector2(0,-16)
    for step in [Vector2(5,8),Vector2(-8,6),Vector2(6,7),Vector2(-5,11)]:
        draw_line(v,v+step,INK,5)
        draw_line(v,v+step,Color(GOLD,.38+.62*glow),2)
        v += step
    for i in 5:
        var u := fposmod(clock*.5+i*.2,1.0)
        draw_circle(at+Vector2(13*sin(4*u+i),-20-u*33),1.5,Color(GOLD,1-u))

func _theatre_threshold() -> void:
    # Behind the loosened brass clasp is the backstage's own velvet drop.
    # A parted curtain reveals a narrow organ-loft stair instead of the
    # generic glowing doorway used by other passages.
    var x := int(seal_at.x)
    var foot := int(seal_at.y)
    var c := Vector2(x, foot-78)
    # A flattened pool of shadow where the curtain meets the boards.
    draw_set_transform(Vector2(x,foot),0,Vector2(1,.22))
    draw_circle(Vector2.ZERO,54,Color("#090a13",.55))
    draw_set_transform(Vector2.ZERO)
    # Stone surround, cut from the same warm plaster/stone as the backstage.
    draw_circle(c,44,Color("#201824"))
    draw_rect(Rect2(x-44,foot-78,88,78),Color("#201824"))
    draw_arc(c,39,PI,TAU,32,Color("#4f3a3b"),10,true)
    draw_arc(c,35,PI,TAU,32,Color("#8e6d5c"),2,true)
    draw_arc(c,44,PI,TAU,32,Color("#302431"),2,true)
    for side in [-1,1]:
        var jx:int=x+side*39
        draw_rect(Rect2(jx-5,foot-78,10,78),Color("#3e2f35"))
        draw_rect(Rect2(jx-5,foot-78,2,78),Color("#8b6c5e"))
        for k in 4:
            draw_rect(Rect2(jx-6,foot-72+k*18,12,2),Color("#241b27"))
    draw_rect(Rect2(x-46,foot-5,92,5),Color("#241b28"))
    draw_rect(Rect2(x-46,foot-5,92,1),Color("#957466"))
    # Dark recess.
    draw_circle(c,34,Color("#090b14"))
    draw_rect(Rect2(x-34,foot-78,68,78),Color("#090b14"))
    # Teal light and a hint of descending steps in the gap.
    draw_rect(Rect2(x+7,foot-54,25,54),Color("#0e2a31"))
    draw_rect(Rect2(x+9,foot-48,21,47),Color("#17414a"))
    for i in 4:
        draw_rect(Rect2(x+9,foot-13-i*9,23-i*2,4),Color("#2b6067"))
        draw_rect(Rect2(x+9,foot-13-i*9,23-i*2,1),Color("#55a7a5"))
    draw_circle(Vector2(x+21,foot-58),18,Color("#4bd3c4",.11))
    # Heavy crimson curtain, with individual folds hanging from a pelmet.
    for i in 8:
        var fx:float=x-35+i*5.6
        var drift:float=2.3*sin(i*2.05)+1.0
        var sh:Color=[Color("#3a1321"),Color("#571a29"),Color("#701f30"),Color("#4a1625")][i%4]
        draw_polygon([Vector2(fx,foot-76),Vector2(fx+5.7,foot-76),
            Vector2(fx+5.7+drift,foot-10),Vector2(fx+drift,foot-10)],PackedColorArray([sh,sh,sh.darkened(.26),sh.darkened(.26)]))
    # Tarnished gold braid along the pelmet and down the open edge.
    draw_rect(Rect2(x-36,foot-79,57,8),Color("#5a1c2a"))
    draw_rect(Rect2(x-36,foot-79,57,1),Color("#b48754"))
    draw_rect(Rect2(x-36,foot-72,57,2),Color("#9c7444"))
    for i in 9:
        draw_rect(Rect2(x-35+i*6,foot-70,2,3),Color("#d3a65f"))
    draw_line(Vector2(x+20,foot-70),Vector2(x+17,foot-10),Color("#b58a52"),2)
    draw_line(Vector2(x+21,foot-70),Vector2(x+18,foot-10),Color("#5a382e"),1)
    # Brass tie-back and tassel; the glint is the only magical accent left.
    draw_line(Vector2(x+10,foot-40),Vector2(x+22,foot-37),Color("#bc8d4d"),3)
    draw_circle(Vector2(x+22,foot-36),3,Color("#e1b869"))
    draw_line(Vector2(x+22,foot-36),Vector2(x+21,foot-24),Color("#c79a58"),2)
    draw_rect(Rect2(x+19,foot-25,4,6),Color("#b78950"))
    draw_circle(c+Vector2(-5,-20),3,Color("#84e6d5",.45+.15*sin(clock*2.2)))
    if opened:
        for i in 3:
            var u := fposmod(clock*.25+i*.31,1.0)
            draw_rect(Rect2(x+14+i*5,foot-12-u*35,2,2),Color("#8cf3de",1-u))

func _door(p: Vector2,tint: Color) -> void:
    Art.arch(self,p,Color.WHITE if id==L.ORGAN else Color("#eab99f"))
    _rune(p-Vector2(0,62),tint)
