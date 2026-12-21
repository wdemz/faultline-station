extends Control
## Overlay for the authored route, with the active room highlighted.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SKY = preload("res://assets/descent/vistas/dusk.png")
const BANDS := [preload("res://assets/descent/rooms/02.png"),
    preload("res://assets/descent/rooms/05.png"), preload("res://assets/descent/rooms/10.png")]
const POSITIONS := {
    Layout.BELFRY: Vector2(280,73), "S3": Vector2(182,73), Layout.GALLERY:Vector2(434,73),
    "01": Vector2(182,115), Layout.HEAVEN_CLOISTER: Vector2(266,115), "02": Vector2(350,115),
    "03": Vector2(434,115), "04": Vector2(518,115),
    "S1": Vector2(518,153), "S4": Vector2(587,153),
    "05": Vector2(182,191), "06": Vector2(266,191), Layout.THEATRE_BACKSTAGE: Vector2(350,191),
    "07": Vector2(434,191), "08": Vector2(518,191),
    "S2": Vector2(518,230), "12": Vector2(587,230),
    Layout.ANATOMY_CELLAR: Vector2(587,269),
    "09": Vector2(182,269), "10": Vector2(266,269), "11": Vector2(350,269),
    "return": Vector2(84,269), "bridge_gate": Vector2(84,217),
    "B2": Vector2(84,165), "E1": Vector2(44,110), "E2": Vector2(84,110), "E3": Vector2(124,110),
}
const SHORT := {"E1":"座","E2":"镜","E3":"剑","B2":"三岔桥","S1":"上段竖井","S2":"下段竖井",
    "return":"回桥",Layout.ANATOMY_CELLAR:"地窖","12":"剧场","S4":"半圈台",Layout.THEATRE_BACKSTAGE:"后台"}
const COLORS := [Color("#b9e9eb"), Color("#ffd18b"), Color("#f2a4a1")]
const PATH := [Layout.BELFRY, "S3", "01", Layout.HEAVEN_CLOISTER, "02", "03", "04", "S1",
    "05", "06", Layout.THEATRE_BACKSTAGE, "07", "08", "S2", "12", Layout.ANATOMY_CELLAR,
    "11", "10", "09", "return", "bridge_gate", "B2"]
# Outbound gates without a walk-back route. The cellar has stairs back to the stage.
const ONE_WAY := [Layout.BELFRY, "S3", "04", "S1", "08", "S2", "09", "return", "bridge_gate"]
const LAMPS := {Layout.BELFRY_CP_WEST:Layout.BELFRY, Layout.BELFRY_CP_EAST:Layout.BELFRY,
    Layout.BELFRY_CP_TOWER:Layout.BELFRY, "玫瑰窗":"02", "白石医室":"04", "半圈平台":"S4",
    "雨巷":"05", Layout.WORKSHOP_CHECKPOINT:"07", "冷光":"12", Layout.CELLAR_CHECKPOINT:Layout.ANATOMY_CELLAR,
    "黑石祭坛":"11", "桥外石阶":"bridge_gate"}
const LANDINGS := {"heaven":Layout.HEAVEN_CLOISTER, "mortal":"05", Layout.WORKSHOP:"07",
    Layout.CLINIC:"08", "abyss":"12"}
const TRAVEL := Color("#95ceff")
const RESPAWN := Color("#83f5c3")

var level: Node
var font: Font
var local_view := false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    font = get_theme_default_font()
    hide()


func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if visible and event.physical_keycode in [KEY_B, KEY_Y, KEY_N]:
        hide()
        get_tree().paused = false
        var page := {KEY_B:2,KEY_Y:3,KEY_N:4}
        level.journey.menu.open(page[event.physical_keycode])
    elif visible and event.physical_keycode in [KEY_ESCAPE, KEY_M]:
        hide()
        get_tree().paused = false
    elif visible and level.section == Layout.BELFRY and event.physical_keycode == KEY_SPACE:
        local_view = not local_view
        queue_redraw()
    elif event.physical_keycode == KEY_M and not get_tree().paused:
        local_view = level.section == Layout.BELFRY
        show()
        queue_redraw()
        get_tree().paused = true
    else:
        return
    Soundscape.cue("tick",-16)
    get_viewport().set_input_as_handled()


func _draw() -> void:
    if not is_instance_valid(level): return
    draw_rect(Rect2(Vector2.ZERO,size),Color("#050915d9"))
    draw_set_transform(((size-Vector2(640,360))*0.5).floor())
    Style.panel(self,Rect2(15,11,610,338))
    if local_view:
        draw_texture_rect(SKY,Rect2(17,51,606,264),false,Color(1,1,1,0.19))
        Style.dial(self,Vector2(288,178),116,Color("#ebbe752f"))
    else:
        Style.dial(self,Vector2(84,165),57,Color("#ebbe7538"))
        for i in 3:
            var y: int = [115,191,269][i]
            var rect := Rect2(151,y-18,462,36)
            draw_texture_rect_region(BANDS[i],rect,Rect2(0,114,640,52),Color(1,1,1,0.31))
            Style.fade(self,rect,Color(Style.INK,0.67),Color(COLORS[i],0.08))
            if i != 2: Style.caption(self,["天  界","凡  间"][i],584,y+5,14,COLORS[i])
    var title := "云上钟楼   /   登塔路线" if local_view else "三 界 舆 图"
    draw_string(font,Vector2(34,39),title,0,-1,18,Style.GOLD)
    if not local_view:
        var place: String = Layout.NAMES.get(level.current_room(),"回桥")
        draw_string(font,Vector2(153,38),"所在  "+place,0,-1,12,Style.SEA)
        draw_string(font,Vector2(302,38),"复活  "+_respawn_label(),0,-1,12,RESPAWN)
    draw_string(font,Vector2(513,38),"M / Esc  返回",0,-1,12,Style.STEEL)
    if level.section == Layout.BELFRY:
        var switch_at := Vector2(381,38) if local_view else Vector2(42,304)
        draw_string(font,switch_at,"空格  " + ("全境地图" if local_view else "登塔路线"),0,-1,12,Style.SEA)
    draw_line(Vector2(32,50),Vector2(608,50),Color(Style.BRASS,0.7))
    draw_line(Vector2(32,315),Vector2(608,315),Color(Style.BRASS,0.7))
    if local_view: _belfry()
    else: _atlas()

func _waypoint_room(id: String) -> String:
    if id == "abyss" and level.cellar_waypoint_active():
        return Layout.ANATOMY_CELLAR
    return LANDINGS.get(id,id)

func _retrying() -> bool:
    return level.journey.fighting_warden()

func _respawn_room() -> String:
    if _retrying(): return "10"
    if level.checkpoint_id in LAMPS: return LAMPS[level.checkpoint_id]
    if level.section == "heaven":
        var x: float = level.data.spawn[0]
        if x >= Layout.INFIRMARY_START: return "04"
        if x >= Layout.TREASURY_START_X: return "03"
        if x >= Layout.ROOM_STRIDE: return "02"
    if level.section == "mortal" and level.entry == "backstage_left": return "06"
    if level.section == "abyss" and level.data.spawn[1] > Layout.CELLAR_TOP: return "10"
    return LANDINGS.get(level.section, level.section)

func _respawn_label() -> String:
    if _retrying():
        return "斗兽场 · 左侧" if level.journey.warden_retry_position().x < level.journey.stones["10"].x else "斗兽场 · 右侧"
    if not level.checkpoint_id.is_empty(): return level.checkpoint_id
    if level.section == Layout.BELFRY: return "黄昏桥台"
    if level.section == "S1" and level.entry == "landing": return "竖井 · 半圈门"
    var room := _respawn_room()
    return SHORT.get(room, Layout.NAMES.get(room, "区域")) + "入口"

func _arrow(at: Vector2, direction: Vector2) -> void:
    var wing := direction.orthogonal()*3.5
    draw_colored_polygon(PackedVector2Array([at+direction*4,at-direction*3+wing,
        at-direction,at-direction*3-wing]),Style.GOLD)

func _compass(at: Vector2) -> void:
    draw_circle(at,7,Style.INK)
    draw_arc(at,5.5,0,TAU,24,TRAVEL,1.2,true)
    var needle := Vector2(3,-3)
    var base := Vector2(1.6,1.6)
    draw_colored_polygon(PackedVector2Array([at+needle,at+base,at-needle,at-base]),TRAVEL)

func _lamp(at: Vector2, lit: bool) -> void:
    var tint := RESPAWN if lit else Style.STEEL
    draw_circle(at,7,Style.INK)
    if lit:
        draw_arc(at,6.3,0,TAU,24,tint,1.3,true)
    draw_circle(at-Vector2(0,1),2.8,tint,lit,-1.0 if lit else 1.2,true)
    draw_line(at+Vector2(-3.5,3),at+Vector2(3.5,3),tint,1.3)

func _atlas() -> void:
    var active: String = level.current_room()
    var records: Array = level.journey.book.records
    var ink := Color("#988871")
    var opened: bool = level.journey.book.gallery_open()
    var high := POSITIONS[Layout.GALLERY] as Vector2
    draw_polyline(PackedVector2Array([high,Vector2(518,73),POSITIONS["04"]]),Style.SEA if opened else ink)
    if opened:
        draw_polyline(PackedVector2Array([high,Vector2(350,73),POSITIONS["02"]]),Style.SEA,1.5)
    else:
        draw_dashed_line(high,Vector2(350,73),Style.BRASS,1,4)
        draw_dashed_line(Vector2(350,73),POSITIONS["02"],Style.BRASS,1,4)
        draw_rect(Rect2(345,72,10,8),Style.GOLD)
        draw_arc(Vector2(350,72),3,PI,TAU,12,Style.GOLD,1.5)
    for i in range(1,PATH.size()):
        var a: String = PATH[i-1]
        var b: String = PATH[i]
        var start := "12" if a == Layout.ANATOMY_CELLAR else a
        var current := active in [start+"_"+b,b+"_"+start]
        var path := PackedVector2Array([POSITIONS[a]])
        if a == "S1": path.append(Vector2(182,153))
        path.append(POSITIONS[b])
        draw_polyline(path, Style.SEA if current else ink, 2 if current else 1)
        if a in ONE_WAY:
            var middle := (path[0]+path[1])*0.5
            if a == "S2": middle.x += 4.5
            _arrow(middle,path[0].direction_to(path[1]))
        if current: Style.gem(self,(POSITIONS[a]+POSITIONS[b])*0.5,5,Style.SEA)
    for edge in [["S1","S4"],["B2","E1"],["B2","E2"],["B2","E3"]]:
        draw_line(POSITIONS[edge[0]],POSITIONS[edge[1]],ink)
    var loop := active == Layout.ABYSS_LOOP_PASSAGE
    draw_polyline(PackedVector2Array([POSITIONS["09"],Vector2(182,300),Vector2(587,300),
        POSITIONS[Layout.ANATOMY_CELLAR]]),Style.SEA if loop else ink,2 if loop else 1)
    draw_rect(Rect2(343,290,80,20),Style.INK)
    draw_rect(Rect2(450,257,50,24),Color("#321f2e"))
    Style.caption(self,"冥  域",475,274,14,COLORS[2])
    Style.caption(self,"藏货回廊",383,304,12,Style.SEA if loop else Style.STEEL)
    var stops := []
    if opened: stops.append("04")
    for id: String in level.journey.book.visited:
        stops.append(_waypoint_room(id))
    var respawn := _respawn_room()
    for key: String in POSITIONS:
        var at: Vector2 = POSITIONS[key]
        var label: String = SHORT.get(key, Layout.NAMES.get(key,""))
        var relic := "12" if key == Layout.ANATOMY_CELLAR else key
        var main := relic.is_valid_int() and key != "12"
        var tint: Color = COLORS[(int(relic)-1)/4] if main else Style.PAPER
        var here := key == active
        var half := 14 if key.begins_with("E") else (43 if key == Layout.BELFRY else 35)
        if key in ["S4","12",Layout.ANATOMY_CELLAR]: half = 26
        if key in ["S1","S2"]: half = 31
        var box := Rect2(at-Vector2(half,12),Vector2(half*2,24))
        draw_rect(box, Color("#17424b") if here else Color("#101b2b"))
        draw_rect(box, Style.SEA if here else Color(tint,0.46 if main else 0.22),false,2 if here else 1)
        if main:
            var pin := at-Vector2(half-8,0)
            Style.gem(self,pin,4,Style.GOLD,1.4)
            if relic not in records: Style.gem(self,pin,2.6,Style.INK,1.4)
        Style.caption(self,label,at.x+(6 if main else 0),at.y+5,12,Style.SEA if here else tint)
        if key in stops: _compass(box.position + Vector2(5,0))
        if key in LAMPS.values() or key == respawn:
            _lamp(at+Vector2(half-5,-12), key == respawn)
    Style.caption(self,"化 神 桥",84,78,14,Style.GOLD)
    Style.caption(self,"圣器 %02d/12" % records.size(),572,78,12,Style.GOLD)
    Style.caption(self,"N  六陆遗闻  %d / 6" % level.journey.book.leaves.size(),263,235,12,Style.SEA)
    _lamp(Vector2(40,332),false)
    Style.caption(self,"存档",65,336,11,Style.STEEL)
    _lamp(Vector2(102,332),true)
    Style.caption(self,"当前复活",137,336,11,RESPAWN)
    _compass(Vector2(188,332))
    Style.caption(self,"罗盘落点",223,336,11,TRAVEL)
    _arrow(Vector2(272,332),Vector2.RIGHT)
    Style.caption(self,"单向门",301,336,11,Style.GOLD)
    Style.caption(self,"◆ 已唤醒   ◇ 未唤醒",391,336,11,Style.GOLD)
    Style.caption(self,"B  行记    Y  罗盘",547,336,12,Style.STEEL)


func _project(at: Vector2) -> Vector2:
    return (Vector2(41, -145) + at * Vector2(0.53, 0.49)).round()


func _belfry() -> void:
    const GOLD := Color("#f2c986")
    const SEA := Color("#91ece2")
    const STONE := Color("#646678")
    var guide = level.guide
    var rung: bool = level.progress.get(level.BELL_RUNG) == true
    for platform in level.get_node("Platforms").get_children():
        var shape: CollisionShape2D = platform.get_node("Collision")
        var half: float = shape.shape.size.x / 2
        var foot := shape.global_position - Vector2(0, shape.shape.size.y / 2)
        var left := _project(foot - Vector2(half,0))
        var right := _project(foot + Vector2(half,0))
        draw_rect(Rect2(left, Vector2(right.x - left.x, 7)), STONE)
        draw_line(left, right, GOLD, 2)
    for vine in level.vines:
        var top := _project(vine.position)
        var bottom := _project(vine.position + Vector2(0, vine.height))
        draw_line(top, bottom, SEA, 2)
        for y in range(int(top.y)+8, int(bottom.y), 12):
            var tip := Vector2(top.x, y)
            draw_polyline(PackedVector2Array([tip + Vector2(-4,4),tip,tip + Vector2(4,4)]), SEA, 2)
    var rope := _project(level.rope.position)
    draw_line(rope, rope + Vector2(0,86), GOLD, 2)
    draw_circle(rope + Vector2(0,86), 4, GOLD)
    draw_polyline(PackedVector2Array([Vector2(212,180),Vector2(248,159),Vector2(289,182),
        Vector2(324,157),Vector2(363,180)]),Color(SEA,0.6),1.5,true)
    draw_string(font, Vector2(153,166),"西台",0,-1,12,GOLD)
    draw_string(font, Vector2(299,135),"荡绳",0,-1,12,GOLD)
    draw_string(font, Vector2(353,166),"东台",0,-1,12,GOLD)
    draw_string(font, Vector2(196,306),"黄昏桥台",0,-1,12,GOLD)
    if guide.spar:
        var done: bool = level.progress.get(guide.spar.REWARD) == true
        draw_string(font, _project(guide.spar.position) + Vector2(-26,28),
            "陪练已完成" if done else "旧影陪练",0,-1,12,SEA if done else GOLD)
    for i in guide.shelves.size():
        if level.progress.get(guide.HERBS[i]) == true:
            continue
        var herb := _project(guide.shelves[i])
        draw_circle(herb - Vector2(0,7), 4, Color("#b4e787"))
        draw_string(font, herb + Vector2(25,-5), "药草",0,-1,12,Color("#b4e787"))
    draw_string(font, Vector2(300,69),"W  前往短梯" if rung else "J  敲响铜钟",0,-1,13,GOLD)
    var shoal = guide.shoal
    for i in shoal.SITES.size():
        var point := _project(shoal.SITES[i])
        point.y = maxf(65,point.y)
        if shoal.found(i):
            Style.gem(self,point,4,SEA)
        else:
            shoal.fish(self,point,0)
    shoal.fish(self,Vector2(479,68),0)
    draw_string(font,Vector2(495,72),"归潮   %d / 3" % shoal.count_found(),0,-1,12,GOLD)
    Style.caption(self,"靠近金鱼即可带它归队",508,302,11,Style.STEEL)
    var marker_offset := Vector2(0,-14)
    for point: Dictionary in level.data.checkpoints:
        var at := _project(Vector2(point.position[0],point.position[1])) + marker_offset
        _lamp(at,point.id == level.checkpoint_id)
    if level.checkpoint_id.is_empty():
        _lamp(_project(Layout.BELFRY_SPAWN) + Vector2(20,0),true)
    if Layout.BELFRY in level.journey.book.visited:
        _compass(_project(Layout.BELFRY_SPAWN) + Vector2(-20,0))
    var here := _project(level.player.position)
    here = here.clamp(Vector2(34,64),Vector2(605,288))
    draw_circle(here,8,Color("#132036"))
    draw_circle(here,4,SEA)
    draw_arc(here,10,0,TAU,28,SEA,1.5,true)
    draw_string(font, Vector2(40,72),"◉  你的位置",0,-1,12,SEA)
    draw_string(font, Vector2(40,337),"  ".join(guide.hint),0,-1,12,SEA)
