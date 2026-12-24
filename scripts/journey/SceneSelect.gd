extends Control
## A preview uses the same scenes and interactions as the campaign, with a separate slot.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const Art = preload("res://scripts/journey/RelicArt.gd")
const PLACES := [
    ["S3","S3",72,270], ["01","01",119,286],
    ["02","heaven",1156,270], ["03","heaven",Layout.TREASURY_ARCH_X,270],
    ["04","heaven",Layout.INFIRMARY_START+107,270], ["05","mortal",215,270],
    ["06","mortal",1310,270], ["07","workshop",178,270],
    ["08","clinic",236,270], ["12","abyss",Layout.ANATOMY_X+172,270],
    ["11","abyss",2395,622], ["10","abyss",1307,622],
    ["09","abyss",199,622], ["bridge_gate","bridge_gate",285,270],
    [Layout.GALLERY,Layout.GALLERY,480,270], ["S4","S4",204,558],
    [Layout.ATTIC,Layout.ATTIC,143,Layout.ATTIC_FLOOR-17],
    [Layout.WARD_LOFT,Layout.WARD_LOFT,143,Layout.FLOOR-17],
    [Layout.FLY_LOFT,Layout.FLY_LOFT,949,Layout.TRACK_Y-17],
    [Layout.BED_SHAFT,Layout.BED_SHAFT,163,Layout.CELLAR_FLOOR-17],
    [Layout.STARS,Layout.STARS,86,463], [Layout.PORT,Layout.PORT,86,191],
    [Layout.HIDDEN_LEDGE,"S4",305,335],
    [Layout.COURT,Layout.COURT,160,239],
    [Layout.ORGAN,Layout.ORGAN,135,Layout.SECRET_BASE[Layout.ORGAN]-17],
    [Layout.HOLD,Layout.HOLD,135,Layout.SECRET_BASE[Layout.HOLD]-17],
    ["S1","S1",Layout.SHAFT_ENTRY_X,77], ["S2","S2",Layout.SHAFT_ENTRY_X,77],
]
var selection := 0
var error := false

func _ready() -> void:
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)

static func state(index: int) -> Dictionary:
    var item: Array = PLACES[index]
    var data := {"level":Layout.ID, "section":item[1], "chapter_layout":Layout.CHAPTER_LAYOUT_VERSION,
        "position":[item[2],item[3]], "scene_preview":true, "belfry_bell_rung":true}
    if item[1] in ["abyss",Layout.BED_SHAFT,Layout.HOLD] and item[3]>400: data.anatomy_floor_broken = true
    if item[0] in Layout.SECRET_ROOMS:
        data.abilities = Layout.SKILLS[item[0]].duplicate()
        data["seal_"+item[0]] = true
    if item[0]=="06": data.theatre_curtain_open = true
    if item[0] in [Layout.STARS,Layout.PORT]:
        data.abilities = ["double_jump","dash","wall_climb"]
        data.anatomy_floor_broken = true
        data.tide_reveal = true
        var other := Layout.PORT if item[0]==Layout.STARS else Layout.STARS
        data["gift_"+other] = true
        data["link_"+other] = true
        data.atlas_rooms = {other:true}
        if other==Layout.PORT: data.sluice_open = true
        else:
            for flag: String in Layout.STAR_KEYS: data[flag] = true
    if item[0] in [Layout.HIDDEN_LEDGE,Layout.COURT]:
        data.abilities = ["double_jump","dash","wall_climb"]
        data.anatomy_floor_broken = true
        for port: String in Layout.PORTS:
            if item[0]==Layout.HIDDEN_LEDGE and port=="S4": continue
            data["lamp_"+port] = true
        if item[0]==Layout.COURT:
            data.entry = Layout.WARD_LOFT
            data[Layout.LADDER_OPEN] = true
            data[Layout.CAGE_OPEN] = true
            data.atlas_rooms = {Layout.FLY_LOFT:true,Layout.BED_SHAFT:true}
    if item[0] in ["04",Layout.GALLERY,Layout.WARD_LOFT,"S4"]: data.abilities = ["double_jump"]
    if item[0]==Layout.ATTIC: data.abilities = ["wall_climb"]
    if item[0]==Layout.FLY_LOFT: data.abilities = ["double_jump","dash"]
    if item[0]==Layout.BED_SHAFT: data.abilities = ["double_jump","dash","wall_climb"]
    if item[0]=="S3":
        for key in preload("res://scripts/levels/BelfryShoal.gd").KEYS:
            data[key] = true
    if item[0]=="bridge_gate":
        data.journey = {"records":preload("res://scripts/journey/Chronicle.gd").RECORDS.keys()}
    return data

func _box(i: int) -> Rect2:
    return Rect2(92+i%2*236,68+floori(i*.5)*17.5,220,17.5)

func _input(event: InputEvent) -> void:
    get_viewport().set_input_as_handled()
    var old := selection
    var confirm := false
    if event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_ESCAPE,KEY_F7:
                queue_free()
                return
            KEY_W,KEY_UP: selection = posmod(selection-2,PLACES.size())
            KEY_S,KEY_DOWN: selection = posmod(selection+2,PLACES.size())
            KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT: selection = selection ^ 1
            KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: confirm = true
    elif event is InputEventMouseMotion or event is InputEventMouseButton:
        for i in PLACES.size():
            if _box(i).has_point(get_local_mouse_position()):
                selection = i
                confirm = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
                break
    if old != selection:
        Soundscape.cue("tick",-19)
        queue_redraw()
    if confirm:
        Soundscape.cue("accept")
        if LevelManager.load_progress(state(selection)) != OK:
            error = true
            queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(0,0,640,360),Color("#050919d6"))
    Style.panel(self,Rect2(65,14,510,332))
    Style.caption(self,"回 响 漫 游",320,43,20,Style.GOLD)
    Style.caption(self,"独立试玩存档  ·  不影响主线旅程" if not error else "暂时无法进入此处",320,64,12,Style.SEA)
    for i in PLACES.size():
        var box := _box(i)
        var active := selection==i
        var id: String = PLACES[i][0]
        var tint := Style.GOLD if active else Style.STEEL
        if active: Style.select(self,box)
        var p := box.position+Vector2(28,11)
        if id in Art.SIGNS:
            Art.icon(self,id,p,tint)
        else:
            Style.dial(self,p,7,tint)
        var title: String = Layout.NAMES[id]
        if id=="02": title = "教堂  ·  玫瑰回廊起点"
        if id=="bridge_gate": title = "桥门  ·  十二圣器齐聚"
        if id==Layout.GALLERY: title = "玫瑰高廊  ·  索马瑞"
        if id=="S4": title = "半圈平台  ·  竖井隐台"
        if id==Layout.HIDDEN_LEDGE: title = "竖井隐台  ·  最后一灯"
        if id==Layout.COURT: title = "四灯水庭  ·  寻宝镜"
        if id=="S1": title = "天界 → 凡间"
        if id=="S2": title = "凡间 → 冥域"
        Style.caption(self,title,box.get_center().x+8,p.y+5,14,tint)
    Style.caption(self,"W A S D  选择      Enter  进入      Esc  返回封面",320,335,12,Style.PAPER)
