extends Control
## Overlay for the authored route, with the active room highlighted.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const SKY = preload("res://assets/descent/vistas/dusk.png")
const BANDS := [preload("res://assets/descent/rooms/02.png"),
    preload("res://assets/descent/rooms/05.png"), preload("res://assets/descent/rooms/10.png")]
const POSITIONS := {
    Layout.BELFRY: Vector2(314,73), "S3": Vector2(199,73),
    "01": Vector2(199,115), "02": Vector2(291,115),
    "03": Vector2(383,115), "04": Vector2(475,115),
    "S1": Vector2(475,153), "S4": Vector2(570,153),
    "05": Vector2(199,191), "06": Vector2(291,191),
    "07": Vector2(383,191), "08": Vector2(475,191),
    "S2": Vector2(475,230), "12": Vector2(570,230),
    Layout.ANATOMY_CELLAR: Vector2(570,269),
    "09": Vector2(199,269), "10": Vector2(291,269), "11": Vector2(383,269),
    "return": Vector2(84,269), "bridge_gate": Vector2(84,217),
    "B2": Vector2(84,165), "E1": Vector2(44,110), "E2": Vector2(84,110), "E3": Vector2(124,110),
}
const SHORT := {"E1":"座","E2":"镜","E3":"剑","B2":"三岔桥","S1":"上段竖井","S2":"下段竖井",
    "return":"回桥",Layout.ANATOMY_CELLAR:"地窖"}
const COLORS := [Color("#b9e9eb"), Color("#ffd18b"), Color("#f2a4a1")]
const PATH := [Layout.BELFRY, "S3", "01", "02", "03", "04", "S1", "05", "06", "07", "08",
    "S2", "12", Layout.ANATOMY_CELLAR, "11", "10", "09", "return", "bridge_gate"]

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
    if visible and event.physical_keycode in [KEY_B, KEY_Y]:
        hide()
        get_tree().paused = false
        level.journey.menu.open(3 if event.physical_keycode == KEY_Y else 2)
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
            if i != 2: Style.caption(self,["天  界","凡  间"][i],570,y+5,14,COLORS[i])
    var title := "云上钟楼   /   登塔路线" if local_view else "三 界 舆 图"
    draw_string(font,Vector2(34,39),title,0,-1,18,Style.GOLD)
    if not local_view:
        var place: String = Layout.NAMES.get(level.current_room(),"回桥")
        draw_string(font,Vector2(161,38),"当前位置   "+place,0,-1,12,Style.SEA)
    draw_string(font,Vector2(513,38),"M / Esc  返回",0,-1,12,Style.STEEL)
    if level.section == Layout.BELFRY:
        draw_string(font,Vector2(381,38),"空格  " + ("全境地图" if local_view else "登塔路线"),0,-1,12,Style.SEA)
    draw_line(Vector2(32,50),Vector2(608,50),Color(Style.BRASS,0.7))
    draw_line(Vector2(32,315),Vector2(608,315),Color(Style.BRASS,0.7))
    if local_view: _belfry()
    else: _atlas()

func _atlas() -> void:
    var active: String = level.current_room()
    var records: Array = level.journey.book.records
    var ink := Color("#988871")
    for i in range(1,PATH.size()):
        var a: String = PATH[i-1]
        var b: String = PATH[i]
        var start := "12" if a == Layout.ANATOMY_CELLAR else a
        var current := active in [start+"_"+b,b+"_"+start]
        var path := PackedVector2Array([POSITIONS[a]])
        if a == "S1": path.append(Vector2(199,153))
        path.append(POSITIONS[b])
        draw_polyline(path, Style.SEA if current else ink, 2 if current else 1)
        if current: Style.gem(self,(POSITIONS[a]+POSITIONS[b])*0.5,5,Style.SEA)
    for edge in [["S1","S4"],["bridge_gate","B2"],["B2","E1"],["B2","E2"],["B2","E3"]]:
        draw_line(POSITIONS[edge[0]],POSITIONS[edge[1]],ink)
    var loop := active == Layout.ABYSS_LOOP_PASSAGE
    draw_polyline(PackedVector2Array([POSITIONS["09"],Vector2(199,300),Vector2(570,300),
        POSITIONS[Layout.ANATOMY_CELLAR]]),Style.SEA if loop else ink,2 if loop else 1)
    draw_rect(Rect2(343,290,80,20),Style.INK)
    draw_rect(Rect2(450,257,50,24),Color("#321f2e"))
    Style.caption(self,"冥  域",475,274,14,COLORS[2])
    Style.caption(self,"藏货回廊",383,304,12,Style.SEA if loop else Style.STEEL)
    for key: String in POSITIONS:
        var at: Vector2 = POSITIONS[key]
        var label: String = SHORT.get(key, Layout.NAMES.get(key,""))
        var main := key.is_valid_int()
        var tint: Color = COLORS[(int(key)-1)/4] if main else Style.PAPER
        var here := key == active
        var half := 14 if key.begins_with("E") else (43 if key == Layout.BELFRY else 38)
        var box := Rect2(at-Vector2(half,12),Vector2(half*2,24))
        draw_rect(box, Color("#17424b") if here else Color("#101b2b"))
        draw_rect(box, Style.SEA if here else Color(tint,0.46 if main else 0.22),false,2 if here else 1)
        if main:
            var pin := at-Vector2(28,0)
            Style.gem(self,pin,4,Style.GOLD,1.4)
            if key not in records: Style.gem(self,pin,2.6,Style.INK,1.4)
        Style.caption(self,label,at.x+(6 if main else 0),at.y+5,12,Style.SEA if here else tint)
    Style.caption(self,"化 神 桥",84,78,14,Style.GOLD)
    Style.caption(self,"圣器   %02d / 12" % records.size(),487,78,13,Style.GOLD)
    Style.caption(self,"◆  已唤醒      ◇  未唤醒",115,337,12,Style.GOLD)
    Style.caption(self,"B   查阅行记             Y   黎明罗盘",496,337,12,Style.STEEL)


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
    var here := _project(level.player.position)
    here = here.clamp(Vector2(34,64),Vector2(605,288))
    draw_circle(here,8,Color("#132036"))
    draw_circle(here,4,SEA)
    draw_arc(here,10,0,TAU,28,SEA,1.5,true)
    draw_string(font, Vector2(40,72),"◉  你的位置",0,-1,12,SEA)
    draw_string(font, Vector2(40,337),"  ".join(guide.hint),0,-1,12,SEA)
