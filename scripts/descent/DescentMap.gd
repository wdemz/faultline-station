extends Control
## Overlay for the authored route, with the active room highlighted.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Chests = preload("res://scripts/weapon/WeaponChests.gd")
const SKY = preload("res://assets/descent/vistas/dusk.png")
const BANDS := [preload("res://assets/descent/rooms/02.png"),
    preload("res://assets/descent/rooms/05.png"), preload("res://assets/descent/rooms/10.png")]
# Fixed lanes keep new discoveries from moving already charted rooms.
const POSITIONS := {
    Layout.STARS:Vector2(130,150),Layout.WELL:Vector2(130,188),Layout.PORT:Vector2(130,224),
    Layout.COURT:Vector2(582,188), Layout.ORGAN:Vector2(313,150), Layout.HOLD:Vector2(237,224),
    Layout.BELFRY:Vector2(275,74),"S3":Vector2(199,74),Layout.GALLERY:Vector2(427,74),
    Layout.ATTIC:Vector2(351,74),Layout.WARD_LOFT:Vector2(506,74),Layout.HIDDEN_LEDGE:Vector2(582,112),
    "01":Vector2(199,112),Layout.HEAVEN_CLOISTER:Vector2(275,112),"02":Vector2(351,112),
    "03":Vector2(427,112),"04":Vector2(506,112),"S1":Vector2(506,150),"S4":Vector2(582,150),
    "05":Vector2(199,188),"06":Vector2(275,188),Layout.THEATRE_BACKSTAGE:Vector2(351,188),
    "07":Vector2(427,188),"08":Vector2(506,188),
    Layout.FLY_LOFT:Vector2(332,224),Layout.BED_SHAFT:Vector2(427,224),
    "S2":Vector2(506,224),"12":Vector2(582,224),Layout.ANATOMY_CELLAR:Vector2(582,260),
    "09":Vector2(199,260),"10":Vector2(275,260),"11":Vector2(351,260),
    "return":Vector2(61,260),"bridge_gate":Vector2(61,224),
    "B2":Vector2(61,150),"E1":Vector2(35,112),"E2":Vector2(62,112),"E3":Vector2(89,112),
}
const SHORT := {Layout.COURT:"水庭","E1":"座","E2":"镜","E3":"剑","B2":"三岔桥","S1":"上段竖井","S2":"下段竖井",
    Layout.ATTIC:"阁楼",Layout.WARD_LOFT:"医室上层",Layout.HIDDEN_LEDGE:"隐台",
    Layout.FLY_LOFT:"吊轨", Layout.BED_SHAFT:"运床井",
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
var west_notes := false

func _rose_area() -> bool:
    return level.current_room() in ["02","02_03","03","03_04","04",Layout.GALLERY]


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
    elif visible and not local_view and event.physical_keycode==KEY_TAB and _west_known():
        west_notes = not west_notes
        queue_redraw()
    elif visible and west_notes and event.physical_keycode==KEY_ESCAPE:
        west_notes = false
        queue_redraw()
    elif visible and event.physical_keycode in [KEY_ESCAPE, KEY_M]:
        hide()
        get_tree().paused = false
    elif visible and (level.section == Layout.BELFRY or _rose_area() or level.section in Layout.WEST) and event.physical_keycode == KEY_SPACE:
        west_notes = false
        local_view = not local_view
        queue_redraw()
    elif event.physical_keycode == KEY_M and not get_tree().paused:
        west_notes = false
        local_view = level.section == Layout.BELFRY or _rose_area()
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
        draw_texture_rect(SKY,Rect2(17,51,606,264),false,Color(0.45,0.54,0.81,0.11))
        if _seen("B2"): Style.dial(self,Vector2(61,150),43,Color("#ebbe752c"))
        for i in 3:
            if not _known_band(i): continue
            var y: int = [112,188,260][i]
            var rect := Rect2(165,y-21,372,42)
            draw_texture_rect_region(BANDS[i],rect,Rect2(0,114,640,52),Color(1,1,1,0.13))
            Style.fade(self,rect,Color(Style.INK,0.6),Color(COLORS[i],0.035))
    if local_view and _rose_area():
        _rose_map()
        return
    if local_view and level.section in Layout.WEST:
        _tide_map()
        return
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
    else:
        _atlas()
        if _west_known():
            Style.caption(self,"Tab  星潮手记",231,304,12,Style.GOLD)
            if west_notes: _notes()
        if _rose_area() and not west_notes:
            Style.caption(self,"空格  玫瑰回廊",368,304,12,Style.SEA)
        elif level.section in Layout.WEST and not west_notes:
            Style.caption(self,"空格  星潮剖面",368,304,12,Style.SEA)

func _waypoint_room(id: String) -> String:
    if id == "abyss" and level.cellar_waypoint_active():
        return Layout.ANATOMY_CELLAR
    return LANDINGS.get(id,id)

func _retrying() -> bool:
    return level.journey.fighting_warden()

func _respawn_room() -> String:
    if _retrying(): return "10"
    if level.checkpoint_id in LAMPS: return LAMPS[level.checkpoint_id]
    if level.entry==Layout.COURT: return Layout.PORT_ROOMS.get(level.section,level.section)
    if level.entry==Layout.PORT and level.section=="abyss": return Layout.ABYSS_LOOP_PASSAGE
    if level.section == "heaven":
        var x: float = level.data.spawn[0]
        if x >= Layout.INFIRMARY_START: return "04"
        if x >= Layout.TREASURY_START_X: return "03"
        if x >= Layout.ROOM_STRIDE: return "02"
    if level.section == "mortal" and level.entry in ["backstage_left","box"]: return "06"
    if level.section == "abyss" and level.entry == "shaft": return "10_11"
    if level.section == "abyss" and level.entry == Layout.HOLD: return "09_10"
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

func _shortcut_line(points: PackedVector2Array, opened: bool) -> void:
    if opened:
        draw_polyline(points,Style.SEA,1.5)
    else:
        for i in range(1,points.size()):
            draw_dashed_line(points[i-1],points[i],Style.BRASS,1,4)
        var latch := points[0].lerp(points[1],0.6)
        draw_rect(Rect2(latch-Vector2(4,3),Vector2(8,6)),Style.GOLD)
        draw_arc(latch-Vector2(0,3),2.6,PI,TAU,10,Style.GOLD,1.4)

func _seen(key: String) -> bool:
    return level.atlas.seen(key)

func _known_band(index: int) -> bool:
    for key: String in [["01","02","03","04",Layout.HEAVEN_CLOISTER,Layout.ATTIC,Layout.WARD_LOFT,Layout.GALLERY],
            ["05","06","07","08",Layout.THEATRE_BACKSTAGE,Layout.FLY_LOFT],
            ["09","10","11","12",Layout.ANATOMY_CELLAR,Layout.BED_SHAFT,"10_11"]][index]:
        if _seen(key): return true
    return false

func _pin(at: Vector2, ability: String, ready: bool) -> void:
    var tint := RESPAWN if ready else Style.GOLD
    var glyph: String = {"double_jump":"跳","dash":"冲","wall_climb":"攀"}[ability]
    draw_circle(at,10,Style.INK)
    draw_circle(at,9,tint,false,1.25,true)
    Style.caption(self,glyph,at.x,at.y+4,11,tint)
    if ready: Style.gem(self,at+Vector2(7,-7),3,RESPAWN)

func _marks() -> void:
    for id: String in Layout.GATE_ABILITIES:
        if not level.atlas.unresolved(level,id): continue
        var p: Vector2 = POSITIONS[id]
        if _seen(id):
            p += Vector2(34 if id in [Layout.GALLERY,Layout.WARD_LOFT] else 27,-8)
        var ability: String = Layout.GATE_ABILITIES[id]
        _pin(p,ability,AbilityManager.has_ability(ability))

func _secret_paths() -> void:
    for key: String in Layout.SECRET_ROOMS:
        if not _seen(key) and level.progress.get("seal_"+key)!=true: continue
        var at: Vector2 = POSITIONS[key]
        var opened: bool = level.progress.get("pass_"+key)==true
        var ink := Style.SEA if opened else Style.BRASS
        if key==Layout.ORGAN:
            if _seen(Layout.THEATRE_BACKSTAGE):
                _route([at,Vector2(351,150),POSITIONS[Layout.THEATRE_BACKSTAGE]],ink)
            if opened and _seen(Layout.ATTIC):
                _route([at,Vector2(313,93),Vector2(351,93),POSITIONS[Layout.ATTIC]],ink)
        else:
            if _seen("09_10"):
                _route([at,Vector2(237,260)],ink)
                if _respawn_room()=="09_10": _lamp(Vector2(237,247),true)
            if opened and _seen("05"):
                _route([at,Vector2(237,206),Vector2(199,206),POSITIONS["05"]],ink)
        if not _seen(key):
            var skills: Array = Layout.SKILLS[key]
            for i in skills.size():
                _pin(at+Vector2((i-(skills.size()-1)*0.5)*22,0),skills[i],AbilityManager.has_ability(skills[i]))

func _west_known() -> bool:
    for key in Layout.WEST:
        if _seen(key) or level.atlas.marks.get(key)==true: return true
    return false

func _notes() -> void:
    draw_rect(Rect2(16,51,608,263),Color("#060c19db"))
    Style.panel(self,Rect2(72,62,496,242))
    Style.caption(self,"星 潮 手 记",320,90,18,Style.GOLD)
    var clues := ["长街雨棚上方，有一颗星没有倒影。","桥外石阶的雾，能被冲刺带起的风吹散。",
        "两枚信物相遇时，井底的双环便会亮起。"]
    if _seen(Layout.STARS): clues[0] = "转动两座星盘，沿亮起的石阶向上。"
    if _seen(Layout.PORT): clues[1] = "在左岸转动绞轮，再攀上对岸的码头。"
    if Layout.well_open(level.progress): clues[2] = "从双环入井，在西侧的暗台上寻找红星。"
    for i in Layout.WEST.size():
        var key: String = Layout.WEST[i]
        var found: bool = level.progress.get("gift_"+key)==true
        var y := 120+i*51
        var tint := Style.SEA if found else Style.GOLD
        Style.gem(self,Vector2(105,y+4),6,tint,1.6)
        if not found: Style.gem(self,Vector2(105,y+4),4,Style.INK,1.6)
        var title: String = Layout.WEST_PRIZES[key] if found else ["星纹","潮纹","双环"][i]
        draw_string(font,Vector2(127,y),title,0,-1,14,tint)
        var detail: String = Layout.WEST_EFFECTS[key] if found else clues[i]
        draw_string(font,Vector2(127,y+20),detail,0,-1,12,Style.PAPER)
        if i<2 and _seen(key):
            var linked: bool = level.progress.get("link_"+key)==true
            Style.caption(self,"两端贯通" if linked else "远门未开",498,y,12,Style.SEA if linked else Style.STEEL)
    Style.caption(self,"Tab  返回舆图",320,284,12,Style.STEEL)

func _west_paths() -> void:
    var stars: Vector2 = POSITIONS[Layout.STARS]
    var port: Vector2 = POSITIONS[Layout.PORT]
    var well: Vector2 = POSITIONS[Layout.WELL]
    var ink := Style.SEA
    if _seen(Layout.STARS):
        if _seen("05"): _route([stars,Vector2(167,150),Vector2(167,188),POSITIONS["05"]],ink)
        if level.progress.get("link_"+Layout.STARS)==true and _seen(Layout.HEAVEN_CLOISTER):
            _route([stars,Vector2(130,131),Vector2(275,131),POSITIONS[Layout.HEAVEN_CLOISTER]],ink)
    elif level.atlas.marks.get(Layout.STARS)==true:
        if _seen("05"):
            draw_dashed_line(stars,Vector2(167,150),Style.BRASS,1,3)
            draw_dashed_line(Vector2(167,150),Vector2(167,188),Style.BRASS,1,3)
            draw_dashed_line(Vector2(167,188),POSITIONS["05"],Style.BRASS,1,3)
        _pin(stars,"double_jump",AbilityManager.has_ability("double_jump"))
    if _seen(Layout.PORT):
        if _seen("bridge_gate"): _route([POSITIONS["bridge_gate"],port],ink)
        if level.progress.get("link_"+Layout.PORT)==true and _seen(Layout.ABYSS_LOOP_PASSAGE):
            _route([port,Vector2(130,282),Vector2(400,282)],ink)
    elif level.atlas.marks.get(Layout.PORT)==true:
        if _seen("bridge_gate"): draw_dashed_line(POSITIONS["bridge_gate"],port,Style.BRASS,1,3)
        var ability := "wall_climb" if level.progress.get("tide_reveal")==true else "dash"
        _pin(port,ability,AbilityManager.has_ability(ability))
    if not Layout.well_open(level.progress): return
    if _seen(Layout.STARS):
        _route([stars,well],ink)
    if _seen(Layout.PORT): _route([well,port],ink)
    if not _seen(Layout.WELL):
        draw_circle(well,9,Style.INK)
        Style.gem(self,well,5,Style.GOLD,1.5)

func _court_paths() -> void:
    if Layout.haul_open(level.progress) and _seen(Layout.FLY_LOFT) and _seen(Layout.BED_SHAFT):
        _route([POSITIONS[Layout.FLY_LOFT],POSITIONS[Layout.BED_SHAFT]],Style.SEA)
        Style.gem(self,Vector2(378,224),3,Style.GOLD)
    if not _seen(Layout.COURT): return
    var lit := Layout.lit_ports(level.progress)
    var garden: Vector2 = POSITIONS[Layout.COURT]
    var bends := {Layout.WARD_LOFT:[Vector2(546,74),Vector2(546,179),Vector2(582,179)],
        "S4":[Vector2(614,112),Vector2(614,188)],Layout.CLINIC:[],
        "abyss":[Vector2(614,260),Vector2(614,196),Vector2(582,196)]}
    for port: String in Layout.PORTS:
        var room: String = Layout.PORT_ROOMS[port]
        if not _seen(room): continue
        var points := PackedVector2Array([POSITIONS[room]])
        for corner: Vector2 in bends[port]: points.append(corner)
        points.append(garden)
        draw_polyline(points,Style.INK,3)
        if port in lit:
            draw_polyline(points,Style.SEA,1.5)
        else:
            for i in range(1,points.size()):
                draw_dashed_line(points[i-1],points[i],Style.GOLD,1.2,3)
    Style.caption(self,"水灯 %d/4" % lit.size(),581,304,12,Style.SEA)

func _unclaimed_rooms() -> Dictionary:
    var counts := {}
    if level.progress.get(Layout.LENS)!=true: return counts
    for id: String in Chests.SITES:
        if level.journey.book.armory.claimed(id): continue
        var section: String = Chests.SITES[id][0]
        var room: String = "09" if section=="abyss" else LANDINGS.get(section,section)
        if _seen(room): counts[room] = counts.get(room,0)+1
    return counts

func _chest(at: Vector2) -> void:
    draw_rect(Rect2(at-Vector2(8,6),Vector2(16,12)),Style.INK)
    draw_rect(Rect2(at-Vector2(6,4),Vector2(12,9)),Style.GOLD)
    draw_line(at-Vector2(6,1),at+Vector2(6,-1),Style.INK)
    draw_rect(Rect2(at-Vector2(1,0),Vector2(3,3)),Style.INK)

# The ink border separates crossing paths from actual junctions.
func _route(points: PackedVector2Array, color: Color) -> void:
    draw_polyline(points,Style.INK,5)
    draw_polyline(points,color,2)

func _atlas() -> void:
    var active: String = level.current_room()
    var records: Array = level.journey.book.records
    var ink := Color("#b29c79")
    var opened: bool = level.journey.book.gallery_open()
    var high := POSITIONS[Layout.GALLERY] as Vector2
    if _seen(Layout.GALLERY):
        if _seen("04"):
            _route([high,Vector2(449,74),Vector2(449,93),Vector2(486,93),Vector2(486,112)],Style.SEA if opened else ink)
        if _seen("03") and (level.atlas.marks.get(Layout.ROSE_HOIST)==true or level.progress.get(Layout.HOIST_OPEN)==true):
            _shortcut_line([Vector2(427,84),Vector2(427,102)],level.progress.get(Layout.HOIST_OPEN)==true)
        if _seen("02"):
            _shortcut_line([Vector2(369,93),Vector2(408,93),Vector2(408,74)],opened)
            draw_line(Vector2(369,93),Vector2(369,112),ink,2)
    for pair in [["02",Layout.ATTIC],["04",Layout.WARD_LOFT],["S4",Layout.HIDDEN_LEDGE]]:
        if _seen(pair[0]) and (_seen(pair[1]) or level.atlas.unresolved(level,pair[1])):
            _route([POSITIONS[pair[0]],POSITIONS[pair[1]]],ink)
    for i in range(1,PATH.size()):
        var a: String = PATH[i-1]
        var b: String = PATH[i]
        var start := "12" if a == Layout.ANATOMY_CELLAR else a
        var current := active in [start+"_"+b,b+"_"+start]
        var p: Vector2 = POSITIONS[a]
        var q: Vector2 = POSITIONS[b]
        if not (_seen(a) and _seen(b)):
            if current:
                Style.gem(self,p.lerp(q,0.5),5,Style.SEA)
            elif _seen(a) and a in ["01",Layout.HEAVEN_CLOISTER,"02","03","05","06","07","10","11"]:
                draw_dashed_line(p,p+p.direction_to(q)*41,Style.BRASS,1,3)
            continue
        var path := PackedVector2Array([p])
        if a == "S1":
            path.append_array([Vector2(506,169),Vector2(199,169)])
        path.append(q)
        _route(path,Style.SEA if current else ink)
        if a in ONE_WAY:
            var middle := p.lerp(q,0.5)
            if a=="S1":
                _arrow(Vector2(402,169),Vector2.LEFT)
                _arrow(Vector2(253,169),Vector2.LEFT)
            else:
                _arrow(middle,p.direction_to(q))
        if current: Style.gem(self,p.lerp(q,0.5),5,Style.SEA)
    for edge in [["S1","S4"],["B2","E1"],["B2","E2"],["B2","E3"]]:
        if _seen(edge[0]) and _seen(edge[1]):
            _route([POSITIONS[edge[0]],POSITIONS[edge[1]]],ink)
    var rail: Vector2 = POSITIONS[Layout.FLY_LOFT]
    var shaft: Vector2 = POSITIONS[Layout.BED_SHAFT]
    if _seen(Layout.FLY_LOFT):
        if _seen("05"):
            _shortcut_line([Vector2(187,206),Vector2(187,241),Vector2(294,241),Vector2(294,224),rail],level.progress.get(Layout.LADDER_OPEN)==true)
            draw_line(Vector2(187,206),Vector2(187,188),ink,2)
        if _seen("07"): _route([rail,Vector2(332,206),Vector2(427,206),POSITIONS["07"]],ink)
        if _seen("06"):
            _route([rail,Vector2(275,224),POSITIONS["06"]],ink)
            _arrow(Vector2(275,207),Vector2.UP)
    if _seen(Layout.BED_SHAFT):
        if _seen("08"):
            _shortcut_line([Vector2(465,224),Vector2(465,188),POSITIONS["08"]],level.progress.get(Layout.CAGE_OPEN)==true)
            draw_line(Vector2(465,224),shaft,ink,2)
        if _seen("10_11"): _route([shaft,Vector2(427,242),Vector2(313,242),Vector2(313,260)],ink)
    if active == "10_11" or _respawn_room()=="10_11":
        _lamp(Vector2(313,247),_respawn_room()=="10_11")
    var loop := active == Layout.ABYSS_LOOP_PASSAGE
    if _seen(Layout.ABYSS_LOOP_PASSAGE):
        for end in ["09",Layout.ANATOMY_CELLAR]:
            if _seen(end):
                var room: Vector2 = POSITIONS[end]
                _route([room,Vector2(room.x,282),Vector2(400,282)],Style.SEA if loop else ink)
    var stops := []
    _secret_paths()
    _court_paths()
    _west_paths()
    if _seen(Layout.ABYSS_LOOP_PASSAGE):
        draw_rect(Rect2(365,273,70,18),Style.INK)
        Style.caption(self,"藏货回廊",400,286,12,Style.SEA if loop else Style.STEEL)
    var boxes := _unclaimed_rooms()
    if level.progress.get(Layout.LENS)==true:
        draw_rect(Rect2(456,290,96,20),Style.INK)
        _chest(Vector2(467,300))
        Style.caption(self,"未取武器",505,304,11,Style.GOLD)
    if opened: stops.append("04")
    for id: String in level.journey.book.visited:
        stops.append(_waypoint_room(id))
    var respawn := _respawn_room()
    for key: String in POSITIONS:
        if not _seen(key): continue
        var at: Vector2 = POSITIONS[key]
        var label: String = SHORT.get(key, Layout.NAMES.get(key,""))
        var relic := "12" if key == Layout.ANATOMY_CELLAR else key
        var main := relic.is_valid_int() and key != "12"
        var here := key == active
        var half := maxi(20,label.length()*6+6)+(6 if main else 0)
        if key.begins_with("E"): half = 11
        if key==Layout.BELFRY: half = 32
        var band := 0 if at.y<=112 else (1 if at.y<=224 else 2)
        var tint: Color = COLORS[band]
        if key in Layout.WEST or key==Layout.COURT: tint = Color("#8bdacf")
        if key in Layout.SECRET_ROOMS: tint = Color("#cfafe9")
        if key in ["B2","return","bridge_gate","E1","E2","E3"]: tint = Style.GOLD
        var height := 12 if main or key in ["S1","S2",Layout.WELL,Layout.COURT] else 10
        var box := Rect2(at-Vector2(half,height),Vector2(half*2,height*2))
        _room_shape(box,tint,here)
        if main:
            var pin := at-Vector2(half-7,0)
            Style.gem(self,pin,3.5,Style.GOLD,1.4)
            if relic not in records: Style.gem(self,pin,2.3,Style.INK,1.4)
        Style.caption(self,label,at.x+(5 if main else 0),at.y+5,12,Color.WHITE if here else tint.lightened(0.28))
        if key in stops: _compass(box.position+Vector2(3,0))
        if key in Layout.WEST and level.progress.get("gift_"+key)==true:
            Style.gem(self,at+Vector2(-half,0),4,Style.GOLD,1.5)
        for j in boxes.get(key,0): _chest(at+Vector2(half-4-15*j,height))
        if key in LAMPS.values() or key == respawn:
            _lamp(at+Vector2(half-3,-height),key == respawn)
    _marks()
    if _seen("B2"): Style.caption(self,"化 神 桥",62,78,13,Style.GOLD)
    for i in 3:
        if _known_band(i):
            var pos: Vector2 = [Vector2(136,113),Vector2(425,150),Vector2(463,272)][i]
            Style.caption(self,["天  界","凡  间","冥  域"][i],pos.x,pos.y+4,12,COLORS[i])
    Style.caption(self,"圣器 %02d/12" % records.size(),580,78,11,Style.GOLD)
    if level.section != Layout.BELFRY:
        Style.caption(self,"N  六陆遗闻  %d / 6" % level.journey.book.leaves.size(),89,304,12,Style.SEA)
    if not _known_band(1) and not _known_band(2) and not _seen(Layout.COURT) and not _west_known():
        Style.caption(self,"亲自走过的房间会在雾中显现",365,239,13,Style.STEEL)
    _lamp(Vector2(40,332),false)
    Style.caption(self,"存档",65,336,11,Style.STEEL)
    _lamp(Vector2(102,332),true)
    Style.caption(self,"当前复活",137,336,11,RESPAWN)
    _compass(Vector2(188,332))
    Style.caption(self,"罗盘落点",223,336,11,TRAVEL)
    _arrow(Vector2(272,332),Vector2.RIGHT)
    Style.caption(self,"单向门",301,336,11,Style.GOLD)
    Style.caption(self,"跳 · 冲 · 攀",370,336,12,Style.PAPER)
    Style.caption(self,"待解锁",427,336,11,Style.GOLD)
    Style.caption(self,"可回访",480,336,11,RESPAWN)
    Style.caption(self,"B 行记  Y 罗盘",560,336,11,Style.STEEL)


func _room_shape(box: Rect2, tint: Color, here: bool) -> void:
    var a := box.position
    var b := box.end
    var pts := PackedVector2Array([a+Vector2(4,0),Vector2(b.x-4,a.y),Vector2(b.x,a.y+4),
        b-Vector2(0,3),b-Vector2(3,3),b-Vector2(3,0),Vector2(a.x+3,b.y),Vector2(a.x+3,b.y-3),
        Vector2(a.x,b.y-3),a+Vector2(0,4),a+Vector2(4,0)])
    if here:
        draw_polyline(pts,Color(Style.SEA,0.2),7)
    draw_colored_polygon(pts,Color("#196361") if here else Style.INK.lerp(tint,0.16))
    draw_polyline(pts,Style.SEA if here else tint.darkened(0.28),2 if here else 1)
    draw_rect(Rect2(a.x+4,b.y-3,box.size.x-8,2),Color(tint,0.24))

# Project the actual ledges into three stacked chambers. Align both pairs of well doors.
const TIDE_ORIGINS := {Layout.STARS:Vector2(86,58),Layout.WELL:Vector2(181,126),Layout.PORT:Vector2(126,232)}
const TIDE_SCALE := {Layout.STARS:Vector2(0.46,0.15),Layout.WELL:Vector2(0.387,0.148),Layout.PORT:Vector2(0.46,0.15)}

func _solo_tide() -> bool:
    return not _seen(Layout.WELL) and not (_seen(Layout.STARS) and _seen(Layout.PORT))

func _tide_point(room: String, point: Vector2) -> Vector2:
    if _solo_tide():
        var height := 480 if room == Layout.STARS else 448
        return (Vector2(86,76)+point*Vector2(0.46,206.0/height)).round()
    var pos: Vector2 = TIDE_ORIGINS[room]+point*TIDE_SCALE[room]
    return pos.round()

func _tide_floor(room: String, step: Rect2, tint: Color) -> void:
    var p := _tide_point(room,step.position)
    var q := _tide_point(room,Vector2(step.end.x,step.position.y))
    draw_rect(Rect2(p,Vector2(q.x-p.x,5)),tint.darkened(.55))
    draw_line(p,q,tint,2)

func _tide_map() -> void:
    const Stars = preload("res://scripts/descent/StarTide.gd")
    var active: String = level.section
    var flags: Dictionary = level.progress
    draw_rect(Rect2(18,51,604,263),Color("#080f20ab"))
    draw_string(font,Vector2(34,39),"星潮剖面",0,-1,18,Style.GOLD)
    draw_string(font,Vector2(151,38),"所在  "+Layout.NAMES[active],0,-1,12,Style.SEA)
    draw_string(font,Vector2(406,38),"空格  三界舆图       M / Esc  返回",0,-1,12,Style.STEEL)
    for y in [50,315]: draw_line(Vector2(32,y),Vector2(608,y),Style.BRASS)
    var open := Layout.well_open(flags)
    var solo := _solo_tide()
    # Paint the shaft first so neither door connection disappears underneath it.
    for room: String in [Layout.WELL,Layout.STARS,Layout.PORT]:
        if not _seen(room): continue
        var here := active==room
        var edge := Style.SEA if here else Style.STEEL
        var bounds: Rect2 = {Layout.STARS:Rect2(86,58,442,76),Layout.WELL:Rect2(181,139,248,83),
            Layout.PORT:Rect2(126,231,442,73)}[room]
        var picture: Texture2D = {Layout.STARS:Stars.SKY,Layout.WELL:Stars.SHAFT,Layout.PORT:Stars.QUAY}[room]
        var crop: Rect2 = {Layout.STARS:Rect2(894,92,873,174),Layout.WELL:Rect2(1118,76,408,210),
            Layout.PORT:Rect2(0,0,picture.get_width(),picture.get_height())}[room]
        if solo:
            bounds = Rect2(86,76,442,211)
            if room == Layout.STARS: crop = Rect2(894,4,873,376)
        draw_rect(bounds,Style.INK)
        draw_texture_rect_region(picture,bounds,crop,Color(1,1,1,.36 if here else .2))
        draw_rect(bounds,edge,false,2 if here else 1)
        var title_at: Vector2 = [Vector2(55,84),Vector2(90,286),Vector2(144,168)][Layout.WEST.find(room)]
        if not solo: Style.caption(self,Layout.NAMES[room],title_at.x,title_at.y,13,edge)
        if room == Layout.WELL:
            for step: Rect2 in Layout.WELL_STEPS: _tide_floor(room,step,Style.GOLD)
            _tide_floor(room,Rect2(0,624,640,1),edge)
            if flags.get("gift_"+room)==true:
                draw_dashed_line(_tide_point(room,Vector2(273,176)),_tide_point(room,Vector2(416,624)),Style.SEA,1,4)
            continue
        var sky := room == Layout.STARS
        var floor_y := 480 if sky else 448
        _tide_floor(room,Rect2(0,floor_y,960,1),edge)
        if sky:
            for i in Layout.STAR_STEPS.size():
                if i==0 or flags.get(Layout.STAR_KEYS[i-1])==true:
                    _tide_floor(room,Layout.STAR_STEPS[i],Style.GOLD)
        else:
            for bank: Rect2 in [Rect2(0,208,224,240),Rect2(704,208,256,240)]:
                var corner := _tide_point(room,bank.position)
                draw_rect(Rect2(corner,_tide_point(room,bank.end)-corner),Color("#162536"))
                _tide_floor(room,bank,Style.GOLD)
            if flags.get("sluice_open")!=true:
                var water := _tide_point(room,Vector2(224,300))
                var gate_top := _tide_point(room,Layout.BULKHEAD.position)
                draw_rect(Rect2(water,_tide_point(room,Vector2(704,448))-water),Color("#308fbb8c"))
                draw_rect(Rect2(gate_top,_tide_point(room,Layout.BULKHEAD.end)-gate_top),Style.BRASS)
        if solo:
            var devices := [Vector2(226,368),Vector2(438,256)] if sky else [Vector2(336,448)]
            for i in devices.size():
                if sky and i==1 and flags.get(Layout.STAR_KEYS[0])!=true: continue
                var flag: String = Layout.STAR_KEYS[i] if sky else "sluice_open"
                var hub := _tide_point(room,devices[i])-Vector2(0,15)
                var color := Style.SEA if flags.get(flag)==true else Style.GOLD
                draw_circle(hub,12,Style.INK)
                draw_circle(hub,10,color,false,1.5)
                Style.gem(self,hub,5,color,1.35)
                Style.caption(self,"星盘" if sky else "绞轮",hub.x,hub.y-17,12,color)
        var gate := _tide_point(room,Vector2(490 if sky else 578,floor_y))
        if _seen(Layout.WELL):
            var target := _tide_point(Layout.WELL,Vector2(337,176) if sky else Vector2(546,624))
            _route([gate,target],Style.SEA)
        draw_circle(gate,5,Style.INK)
        draw_circle(gate,4,Style.SEA if open else Style.GOLD,false,2)
        var linked: bool = flags.get("link_"+room)==true
        var west := _tide_point(room,Vector2(86,480 if sky else 208))-Vector2(0,6)
        var east := _tide_point(room,Vector2(884,144 if sky else 208))-Vector2(0,6)
        _route([west,Vector2(bounds.position.x,west.y)],edge)
        Style.caption(self,"长街" if sky else "桥门",bounds.position.x-24,west.y+4,11,edge)
        if linked:
            var lift_a := Vector2(206,480) if sky else Vector2(178,208)
            var lift_b := Vector2(766,144) if sky else Vector2(752,208)
            draw_dashed_line(_tide_point(room,lift_a)-Vector2(0,5),_tide_point(room,lift_b)-Vector2(0,5),Style.SEA,1,4)
            _route([east,Vector2(bounds.end.x,east.y)],Style.SEA)
            Style.caption(self,"白石回廊" if sky else "藏货回廊",bounds.end.x+28,east.y+4,11,Style.SEA)
    var player := _tide_point(active,level.player.position+Vector2(0,level.player.body_half_height()))-Vector2(0,6)
    draw_circle(player,7,Style.INK)
    Style.gem(self,player,5,Style.SEA,1.3)
    Style.caption(self,"◆  当前位置",87,336,12,Style.SEA)
    Style.caption(self,"金线  可落脚平台",230,336,12,Style.GOLD)
    Style.caption(self,"双环已开" if open else "双环尚未开启",392,336,12,Style.SEA if open else Style.GOLD)
    Style.caption(self,"虚线  捷径",544,336,12,Style.SEA)

# Local section view. The galleries and the three rooms use different scales.
const ROSE_ROOMS := {
    "02":Rect2(48,208,138,67), "03":Rect2(218,208,204,67), "04":Rect2(454,208,138,67),
    Layout.GALLERY:Rect2(102,63,436,104)
}
const ROSE_ART := {
    "02":preload("res://assets/descent/parallax/02/overview_rose.png"),
    "03":preload("res://assets/descent/treasury/panorama.png"),
    "04":preload("res://assets/descent/parallax/04/moon_gallery.png"),
    Layout.GALLERY:preload("res://assets/descent/parallax/04/moon_gallery.png")
}

func _rose_point(id: String, at: Vector2) -> Vector2:
    if id == "02_03":
        return Vector2(remap(at.x,Layout.ROOM_STRIDE+Layout.ROOM_WIDTH,Layout.TREASURY_START_X,186,218),262)
    if id == "03_04":
        return Vector2(remap(at.x,Layout.TREASURY_DOOR_X,Layout.INFIRMARY_START,422,454),262)
    var box: Rect2 = ROSE_ROOMS[id]
    if id == Layout.GALLERY:
        return Vector2(box.position.x+at.x*box.size.x/960,158+(at.y-288)*0.162)
    var start: int = {"02":Layout.ROOM_STRIDE,"03":Layout.TREASURY_START_X,"04":Layout.INFIRMARY_START}[id]
    var span := Layout.TREASURY_WIDTH if id=="03" else Layout.ROOM_WIDTH
    return Vector2(box.position.x+(at.x-start)*box.size.x/span,262+(at.y-288)*0.15)

func _rose_map() -> void:
    var here: String = level.current_room()
    var shrine: bool = level.journey.book.gallery_open()
    var lift: bool = level.progress.get(Layout.HOIST_OPEN)==true
    var jump := AbilityManager.has_ability("double_jump")
    var gold := Style.GOLD
    var sea := Style.SEA
    var muted := Style.STEEL
    draw_rect(Rect2(18,51,604,263),Color("#080f20a8"))
    for x in range(32,609,16):
        for y in range(61,300,16):
            draw_rect(Rect2(x,y,1,1),Color("#b4cae325"))
    draw_string(font,Vector2(34,39),"玫瑰回廊",0,-1,18,gold)
    draw_string(font,Vector2(136,38),"天界   /   "+Layout.NAMES[here],0,-1,13,sea)
    draw_string(font,Vector2(405,38),"空格  三界舆图       M / Esc  返回",0,-1,12,muted)
    for y in [50,315]: draw_line(Vector2(32,y),Vector2(608,y),Style.BRASS)
    for i in 2:
        var a: String = ["02","03"][i]
        var b: String = ["03","04"][i]
        if not _seen(a) and not _seen(b) and here!=a+"_"+b: continue
        var p := Vector2(186+236*i,262)
        if _seen(a) and _seen(b) or here==a+"_"+b:
            draw_line(p,p+Vector2(32,0),sea,3)
        else:
            draw_dashed_line(p,p+Vector2(32,0),Style.BRASS,2,4)
    for room: String in ROSE_ROOMS:
        if not _seen(room): continue
        var rect: Rect2 = ROSE_ROOMS[room]
        var tint := sea if room==here else muted
        draw_rect(rect,Color("#0c1528"))
        var opacity := Color(1,1,1,.52 if room==here else .36)
        if room=="04":
            draw_texture_rect_region(ROSE_ART[room],rect,Rect2(449,0,1450,720),opacity)
            draw_texture_rect(preload("res://assets/descent/cutouts/04_middle.png"),Rect2(461,242,122,18),false,Color("#a3bcc8a0"))
        else:
            draw_texture_rect(ROSE_ART[room],rect,false,opacity)
        draw_rect(rect,tint,false,2 if room==here else 1)
        var floor_y := 158 if room==Layout.GALLERY else 262
        draw_line(Vector2(rect.position.x+4,floor_y),Vector2(rect.end.x-4,floor_y),tint,2)
        var tx := 464.0 if room==Layout.GALLERY else rect.get_center().x
        var hw := 35 if room==Layout.GALLERY else 26
        draw_rect(Rect2(tx-hw,rect.position.y+4,hw*2,21),Color("#08101ee0"))
        Style.caption(self,Layout.NAMES[room],tx,rect.position.y+21,14,tint)
    if _seen(Layout.GALLERY):
        for deck: Rect2 in [Layout.ROSE_FORK,Layout.ROSE_WINCH,Layout.ROSE_BEAM,Layout.ROSE_CROWN,Rect2(384,176,192,12)]:
            var p := _rose_point(Layout.GALLERY,deck.position)
            draw_line(p,p+Vector2(deck.size.x*436/960,0),gold,3)
        Style.caption(self,"行龛",320,131,11,sea if shrine else gold)
        Style.caption(self,"绞盘",155,95,11,sea if lift else gold)
        if _unclaimed_rooms().has(Layout.GALLERY): _chest(Vector2(391,81))
    for i in 3:
        var room: String = ["02","03","04"][i]
        if not _seen(room): continue
        var x: int = [144,373,516][i]
        var ready: bool = [shrine,lift,jump or shrine][i]
        var known: bool = _seen(Layout.GALLERY) or level.atlas.marks.get([Layout.GALLERY_CHURCH,Layout.ROSE_HOIST,Layout.GALLERY][i])==true
        if known:
            if i==1 and _seen(Layout.GALLERY):
                _shortcut_line([Vector2(x,207),Vector2(x,183),Vector2(202,183),Vector2(202,168)],ready)
            else:
                _shortcut_line([Vector2(x,207),Vector2(x,168)],ready)
            var caption: String = ["垂链" if shrine else "内闩","吊篮","垂链" if shrine else "二段跳"][i]
            Style.caption(self,caption,x+29,192,11,sea if ready else gold)
        var deck: Rect2 = [Layout.CHURCH_SILL,Layout.FEATHER_DECK,Layout.WARD_SILL][i]
        var p := _rose_point(room,deck.position)
        draw_line(p,_rose_point(room,Vector2(deck.end.x,deck.position.y)),gold,3)
    if _seen("03") and not jump: Style.caption(self,"羽",278,245,11,gold)
    if _seen("04"):
        _arrow(Vector2(511,283),Vector2.DOWN)
        Style.caption(self,"下行竖井",552,293,12,muted)
    var pos := _rose_point(here,level.player.position+Vector2(0,level.player.body_half_height()))-Vector2(0,6)
    draw_circle(pos,7,Style.INK)
    Style.gem(self,pos,4.5,sea,1.4)
    var hint := "从断拱廊往东，寻找通往高廊的路"
    if shrine: hint = "高廊西侧的吊篮已接通" if lift else "沿行龛左上方的断梁寻找绞盘"
    elif _seen(Layout.GALLERY): hint = "在中央悬台按 N 祭拜，放下两端垂链"
    elif jump: hint = "在医室二段跳登上窗台"
    elif _seen("03"): hint = "跳上赐器室左侧的蓝台拾取羽片"
    Style.caption(self,hint,320,302,12,gold)
    Style.gem(self,Vector2(63,332),4,sea,1.4)
    Style.caption(self,"所在位置",101,336,11,muted)
    draw_line(Vector2(170,332),Vector2(193,332),gold,3)
    Style.caption(self,"悬台",221,336,11,muted)
    draw_line(Vector2(282,332),Vector2(305,332),sea,2)
    Style.caption(self,"可通行",340,336,11,muted)
    draw_dashed_line(Vector2(404,332),Vector2(431,332),Style.BRASS,2,4)
    Style.caption(self,"尚未打通",473,336,11,muted)
    Style.caption(self,"M  返回",564,336,11,sea)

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
