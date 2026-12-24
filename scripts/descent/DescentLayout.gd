extends RefCounted
## Origins and collision dimensions are in the 640 × 360 logical game space.
const ID := "descent"
const SCENE := "res://scenes/levels/Descent.tscn"
const HEAVEN_HALL_LAYOUT_VERSION := 3
const TREASURY_LAYOUT_VERSION := 4
const CHAPTER_LAYOUT_VERSION := TREASURY_LAYOUT_VERSION
const HEAVEN_HALL := "01"
const HEAVEN_CLOISTER := "01_02"
const WORKSHOP := "workshop"
const CLINIC := "clinic"
const BELFRY := "sky_belfry"
const BELFRY_SPAWN := Vector2(331, 853)
const BELFRY_CP_WEST := "西侧平台"
const BELFRY_CP_EAST := "东侧平台"
const BELFRY_CP_TOWER := "云上钟楼"
const SCENE_PATHS := {
    BELFRY: "res://scenes/levels/SkyBelfry.tscn",
    HEAVEN_HALL: "res://scenes/levels/HeavenHall.tscn",
    WORKSHOP: "res://scenes/levels/ClockWorkshop.tscn",
    CLINIC: "res://scenes/levels/Clinic.tscn",
}
const TILE := 16
const FLOOR := 288
const HEAVEN_HALL_FLOOR := FLOOR + TILE
const FOUNDATION_DEPTH := 80
const CHECKPOINT_HEIGHT := 17
const GATE_REACH := 52.0
const ROOM_WIDTH := 640
const PASSAGE_WIDTH := 448
const ROOM_STRIDE := ROOM_WIDTH + PASSAGE_WIDTH
const HEAVEN_HALL_DOOR_X := ROOM_WIDTH - 20
const HEAVEN_CLOISTER_DOOR_X := ROOM_WIDTH + 26
const CHURCH_LIFT_ENTRY := "hall_lift"
const CHURCH_LIFT_FEET := Vector2(ROOM_STRIDE + ROOM_WIDTH * 0.5, FLOOR * 0.25)
const CHURCH_TREASURY_ENTRY := "treasury_circle"
const GALLERY := "rose_gallery"
const GALLERY_CHURCH := "gallery_church"
const GALLERY_WARD := "gallery_ward"
const GALLERY_WEST_X := ROOM_STRIDE + 505
const GALLERY_ALTAR := Vector2(480,176)
const ROSE_WINDOW := "rose_window"
const ROSE_HOIST := "rose_hoist"
const HOIST_OPEN := "rose_hoist_open"
# Keep the old floor and altar coordinates for saves. The roof rises above y=0.
const GALLERY_TOP := -352
const ROSE_FORK := Rect2(224,72,128,12)
const ROSE_WINCH := Rect2(48,-32,136,12)
const ROSE_BEAM := Rect2(396,-32,112,12)
const ROSE_CROWN := Rect2(560,-136,152,12)
const CHURCH_SILL := Rect2(GALLERY_WEST_X-54,176,188,12)
const ATTIC := "church_attic"
const WARD_LOFT := "ward_loft"
const HIDDEN_LEDGE := "shaft_ledge"
const ATTIC_X := ROOM_STRIDE + 66
const ATTIC_FLOOR := 496
const ATTIC_WALL := 432
const ATTIC_DECK := Rect2(144,208,288,12)
const WARD_DECK := Rect2(219,176,274,12)
const SHAFT_STEP := Rect2(375,464,166,12)
const SHAFT_CACHE := Rect2(154,352,188,12)
const CACHE_SPOTS := {ATTIC:Vector2(230,208),WARD_LOFT:Vector2(419,176),HIDDEN_LEDGE:Vector2(216,352),
    ROSE_WINDOW:Vector2(GALLERY_WEST_X+92,176)}
const GATE_ABILITIES := {ATTIC:"wall_climb",WARD_LOFT:"double_jump",HIDDEN_LEDGE:"double_jump",
    GALLERY:"double_jump",FLY_LOFT:"dash",BED_SHAFT:"wall_climb"}
const CHURCH_TREASURY_X := ROOM_STRIDE + ROOM_WIDTH * 0.5
const CHURCH_OVERVIEW_TOP := -180
const ANATOMY_X := 3 * ROOM_STRIDE
const ANATOMY_WIDTH := 832
const ANATOMY_SLAB := Rect2i(ANATOMY_X + 256, FLOOR, 128, FOUNDATION_DEPTH)
const ANATOMY_CELLAR := "anatomy_cellar"
const CELLAR_CHECKPOINT := "地窖灯火"
const CELLAR_LAMP_X := ANATOMY_X + 390
const CELLAR_TOP := 352
const CELLAR_FLOOR := CELLAR_TOP + FLOOR
const CELLAR_BOTTOM := CELLAR_TOP + 360
const CELLAR_STAIRS_X := ANATOMY_X + 136
const ABYSS_ROOM_END := ANATOMY_X + ANATOMY_WIDTH
const ABYSS_LOOP_PASSAGE := "12_09"
const ABYSS_LOOP_PASSAGE_WIDTH := 832
const ABYSS_LOOP_LENGTH := ABYSS_ROOM_END + ABYSS_LOOP_PASSAGE_WIDTH
const ABYSS_LOOP_START := -ABYSS_LOOP_PASSAGE_WIDTH / 2
const ABYSS_LOOP_END := ABYSS_LOOP_START + ABYSS_LOOP_LENGTH
const TREASURY_START_X := 2 * ROOM_STRIDE
const TREASURY_WIDTH := 1248
const TREASURY_EXTRA_WIDTH := TREASURY_WIDTH - ROOM_WIDTH
const TREASURY_ARCH_X := TREASURY_START_X + 555
const ARCADE_ENTRANCE_X := TREASURY_START_X - PASSAGE_WIDTH / 2
const ARCADE_CAMERA_RIGHT := TREASURY_START_X + 128
const TREASURY_DOOR_X := TREASURY_START_X + TREASURY_WIDTH
const INFIRMARY_START := 3 * ROOM_STRIDE + TREASURY_EXTRA_WIDTH
const WARD_LOFT_X := INFIRMARY_START + 431
const GALLERY_EAST_X := INFIRMARY_START + 310
const WARD_SILL := Rect2(GALLERY_EAST_X-68,176,136,12)
const FEATHER_DECK := Rect2(TREASURY_START_X+304,232,128,12)
const HOIST_X := TREASURY_START_X+950
const THEATRE_THRESHOLD_X := ROOM_STRIDE
const THEATRE_HALL_RIGHT_X := THEATRE_THRESHOLD_X + ROOM_WIDTH
const THEATRE_EXTERIOR_X := ROOM_WIDTH - 88
const THEATRE_PORCH_DRY_X := THEATRE_EXTERIOR_X + 400
const THEATRE_PORCH_DRY_BLEND := 72
const THEATRE_EXTERIOR_CAMERA_RIGHT := THEATRE_EXTERIOR_X + 720
const THEATRE_ENTRY_X := THEATRE_EXTERIOR_X + 514
const THEATRE_ARCH_ENTRY_X := THEATRE_EXTERIOR_X + 303
const THEATRE_RETURN_X := THEATRE_THRESHOLD_X + 52
const THEATRE_STAGE_ARRIVAL := Vector2i(THEATRE_THRESHOLD_X + 212, FLOOR)
const THEATRE_MAIN_CURTAIN_X := THEATRE_THRESHOLD_X + 273
const THEATRE_STAGE_CURTAIN_X := THEATRE_THRESHOLD_X + 458
const THEATRE_BACKSTAGE := "06_07"
const FLY_LOFT := "fly_loft"
const BED_SHAFT := "bed_shaft"
const LADDER_OPEN := "street_ladder_open"
const CAGE_OPEN := "bed_cage_open"
const STREET_LADDER := 604
const WORKSHOP_LADDER := 355
const CLINIC_CAGE := 576
const CHASM_DOOR := ROOM_STRIDE + ROOM_WIDTH + PASSAGE_WIDTH / 2
const TRACK_Y := 208
const GAP_LEFT := 576
const GAP_RIGHT := 736
const SHAFT_WALL := 400
const CAGE_TOP := 176
const CAGE_X := 348
const ORGAN := "organ_vault"
const HOLD := "sunken_hold"
const SECRET_ROOMS := [ORGAN,HOLD]
const COURT := "lantern_court"
const STARS := "star_terrace"
const PORT := "tide_harbor"
const WELL := "twin_well"
const WEST := [STARS,PORT,WELL]
const WEST_MOUTHS := {"mortal":STARS,"heaven":STARS,"bridge_gate":PORT,"abyss":PORT}
const WEST_SPOTS := {"mortal":Vector2(406,176),"heaven":Vector2(1032,FLOOR),
    "bridge_gate":Vector2(458,FLOOR),"abyss":Vector2(-224,CELLAR_FLOOR)}
const AWNING := Rect2(346,176,120,12)
const STAR_STEPS := [Rect2(140,368,172,12),Rect2(354,256,166,12),Rect2(562,144,398,12)]
const STAR_KEYS := ["align_west","align_east"]
const BULKHEAD := Rect2(448,0,32,448)
const WELL_STEPS := [Rect2(396,512,180,12),Rect2(216,400,164,12),Rect2(408,288,180,12),
    Rect2(250,176,192,12),Rect2(0,288,152,12)]
const WEST_PRIZES := {STARS:"星砂坠",PORT:"潮汐扣",WELL:"星潮之心"}
const WEST_EFFECTS := {STARS:"每秒额外回复 2 点法力",PORT:"移动时体力消耗减少三分之一",WELL:"生命上限永久增加 1 点"}
const LENS := "court_lens"
const PORTS := [WARD_LOFT,"S4",CLINIC,"abyss"]
const PORT_ROOMS := {WARD_LOFT:WARD_LOFT,"S4":HIDDEN_LEDGE,CLINIC:"08","abyss":ANATOMY_CELLAR}
const PORT_NAMES := {WARD_LOFT:"医室上层","S4":"竖井隐台",CLINIC:"诊所","abyss":"地窖"}
const PORT_OUTSIDE := {WARD_LOFT:Vector2(288,176),"S4":Vector2(305,352),
    CLINIC:Vector2(387,FLOOR),"abyss":Vector2(ANATOMY_X+650,CELLAR_FLOOR)}
const PORT_INSIDE := {WARD_LOFT:Vector2(88,256),"S4":Vector2(552,256),
    CLINIC:Vector2(88,432),"abyss":Vector2(552,432)}
const PORT_CLUES := {WARD_LOFT:"病床上方，月光照着悬台", "S4":"竖井半圈，沿浮尘跳上第二阶",
    CLINIC:"破窗之后，沿病榻找灯", "abyss":"裂板之下，往存档灯右边走"}
const COURT_STEPS := [Rect2(32,256,168,12),Rect2(92,316,96,12),Rect2(144,376,112,12),
    Rect2(440,256,168,12),Rect2(452,316,96,12),Rect2(384,376,112,12)]
const CROWN := Rect2(247,144,146,12)
const HAUL := {FLY_LOFT:Vector2(869,TRACK_Y),BED_SHAFT:Vector2(218,CELLAR_FLOOR)}
const SEALS := {ORGAN:Vector2(854,FLOOR),HOLD:Vector2(751,CELLAR_FLOOR)}
const RETURNS := {ORGAN:Vector2(544,208),HOLD:Vector2(222,FLOOR)}
const SKILLS := {ORGAN:["double_jump","dash","wall_climb"], HOLD:["wall_climb","dash"]}
const SECRET_TOP := 160
const SECRET_MID := 336
const SECRET_WALL := 720
const SECRET_WIDTH := 1024
const SECRET_BASE := {ORGAN:448,HOLD:544}
const SECRET_GAPS := {ORGAN:Rect2i(224,336,304,224), HOLD:Rect2i(400,336,160,128)}
const THEATRE_BACKSTAGE_DIVIDER_X := THEATRE_HALL_RIGHT_X + PASSAGE_WIDTH / 2
const WORKSHOP_WIDTH := 832
const WORKSHOP_HAMMER := Vector2(575, 268)
# The large blue window's sill in the 07 room painting, measured after the bleed.
const WORKSHOP_WINDOW := Vector2(703, 164)
const WORKSHOP_CHECKPOINT := "钟表台"
const BACKSTAGE_WIDTH := 1152
const BACKSTAGE_LEFT_X := 76
const BACKSTAGE_RIGHT_X := BACKSTAGE_WIDTH - 72
const CURTAIN_ARRIVAL_OFFSET := 56
const WALK_GATE_REACH := 14.0
const PASSAGE_DOOR_OFFSET := 64
const PASSAGE_DOOR_THICKNESS := 16
const BROKEN_ARCADE := "02_03"
const PASSAGE_BLEND := 72
const WIDE_WIDTH := 840
const SHORT_STAIR_START := Vector2i(160, FLOOR)
const SHORT_STAIR_END := Vector2i(480, 128)
const SHAFT_ENTRY := Rect2(0, 96, 160, 16)
const SHAFT_ENTRY_X := 72
const SHAFT_FLOOR := Rect2(0, 688, ROOM_WIDTH, 32)
const SHAFT_RADIUS := 170.0
const SHAFT_TURNS := 3
const SHAFT_SHRINE_DOOR := Vector2(ROOM_WIDTH * 0.5 + SHAFT_RADIUS,
    (SHAFT_ENTRY.position.y + SHAFT_FLOOR.position.y) * 0.5)
const NAMES := {
    STARS:"观星台",PORT:"沉潮港",WELL:"星潮井",
    COURT:"四灯水庭",
    ORGAN:"风琴密室", HOLD:"沉箱库",
    ATTIC:"教堂阁楼", WARD_LOFT:"医室上层", HIDDEN_LEDGE:"竖井隐台",
    FLY_LOFT:"剧院运景吊轨", BED_SHAFT:"运床井",
    GALLERY:"玫瑰高廊",
    HEAVEN_HALL: "走廊", "02": "教堂", "03": "赐器室", "04": "医室",
    "05": "长街", "06": "剧院", "07": "钟表工坊", "08": "诊所",
    "09": "赌坊", "10": "斗兽场", "11": "祭坛", "12": "解剖剧场",
    "B1": "化神桥外", "bridge_gate": "桥门", "B2": "王座 · 镜 · 剑",
    "S1": "螺旋竖井 · 上段", "S2": "螺旋竖井 · 下段",
    "S3": "短梯", "S4": "半圈平台",
    "E1": "成神", "E2": "入魔", "E3": "逐神终焉",
    HEAVEN_CLOISTER: "白石回廊", "02_03": "断拱廊", "03_04": "侧窗廊",
    "05_06": "避雨门廊", "06_07": "剧院后台",
    "09_10": "铁栅廊", "10_11": "裂石栈道", "11_12": "地窖前廊",
    ABYSS_LOOP_PASSAGE: "藏货回廊",
    WORKSHOP: "钟表工坊", CLINIC: "诊所", ANATOMY_CELLAR: "解剖剧场地窖", BELFRY: "云上钟楼",
}
const REALMS := {
    "heaven": "天界", "mortal": "凡间", "abyss": "冥域",
    "bridge": "化神桥", "return": "回桥", "shaft": "螺旋竖井",
}
const PALETTE := {
    "heaven": Color("#e2ce99"), "mortal": Color("#f4c16b"),
    "abyss": Color("#ed9d8d"), "bridge": Color("#d7e4df"),
    "shaft": Color("#e4b691"), "return": Color("#e4b691"),
}
const CHAPTER := {
    "heaven": ["02", "03", "04"],
    "mortal": ["05", "06"],
    "abyss": ["09", "10", "11", "12"],
}
const FAR := {"heaven": "F1", "mortal": "F2", "abyss": "F3", "bridge": "F_bridge"}
const ROOMS := [BELFRY, "S3", HEAVEN_HALL, "heaven", "S1", "S4", "mortal", THEATRE_BACKSTAGE, "S2", "abyss",
    WORKSHOP, CLINIC, "return", "bridge_gate", "B2", "E1", "E2", "E3", GALLERY, FLY_LOFT, BED_SHAFT,
    ATTIC, WARD_LOFT, ORGAN, HOLD, COURT, STARS, PORT, WELL]


static func well_open(progress: Dictionary) -> bool:
    return progress.get("gift_"+STARS)==true and progress.get("gift_"+PORT)==true


static func lit_ports(progress: Dictionary) -> Array[String]:
    var lit: Array[String] = []
    for port: String in PORTS:
        if progress.get("lamp_"+port)==true: lit.append(port)
    return lit


static func haul_open(progress: Dictionary) -> bool:
    return progress.get(LADDER_OPEN)==true and progress.get(CAGE_OPEN)==true


static func build(key: String, entry: String, _profession_id := "knight", progress := {}) -> Dictionary:
    var row: Array = CHAPTER.get(key, [])
    var art: Array = row if not row.is_empty() else [key if key != "return" else "S3"]
    var realm := key if not row.is_empty() else "bridge"
    var material := realm
    var width := chapter_room_origin(key, maxi(row.size() - 1, 0)) + ROOM_WIDTH
    var left_bound := 0
    var height := 360
    var spawn := Vector2(72, FLOOR - 18)
    var ground: Array = []
    var walls: Array = []
    var routes: Array = []
    var checkpoints: Array = []
    var items: Array = []
    var signs: Array = []
    var hidden: Array = []
    var spiral := false
    var passages: Array = []
    var ending := ""
    var ending_message := ""
    var passage_barriers: Array[int] = []
    match key:
        STARS, PORT:
            var sky := key==STARS
            realm = "heaven" if sky else "abyss"
            material = realm
            art = []
            width = 960
            var base := 480 if sky else 448
            var start := base if sky else 208
            var top := 144 if sky else 208
            var mouth := "mortal" if sky else "bridge_gate"
            var end := "heaven" if sky else "abyss"
            var well_x := 490 if sky else 578
            height = base+72
            ground = [_rect(0,base,width,80)]
            spawn = Vector2(86,start-CHECKPOINT_HEIGHT)
            if entry=="reverse": spawn = Vector2(884,top-CHECKPOINT_HEIGHT)
            if entry==WELL: spawn = Vector2(well_x,base-CHECKPOINT_HEIGHT)
            var exit := _shortcut(884,top,end,key,"W  前往"+("白石回廊" if sky else "藏货回廊"))
            var latch := "link_"+key
            if progress.get(latch)!=true:
                exit.release = latch
                exit.hint = "W  放下星梯，通往白石回廊" if sky else "W  打开栈门，通往藏货回廊"
            routes = [_shortcut(86,start,mouth,key,"W  回到"+("长街" if sky else "桥外石阶")),exit]
            if sky:
                for i in STAR_KEYS.size():
                    if progress.get(STAR_KEYS[i])!=true:
                        routes.append(_west_action(226 if i==0 else 438,368 if i==0 else 256,STAR_KEYS[i],"W  转动星盘"))
                if progress.get(latch)==true:
                    routes.append(_service_gate(206,480,Vector2i(766,144),key,"W  乘星梯上行"))
                    routes.append(_service_gate(766,144,Vector2i(206,480),key,"W  乘星梯下行"))
            else:
                walls = [_rect(0,208,224,240),_rect(704,208,256,240)]
                if progress.get("sluice_open")!=true:
                    routes.append(_west_action(336,448,"sluice_open","W  转动绞轮，降下水位"))
                if progress.get(latch)==true:
                    routes.append(_service_gate(178,208,Vector2i(752,208),key,"W  搭乘渡索向东"))
                    routes.append(_service_gate(752,208,Vector2i(178,208),key,"W  搭乘渡索向西"))
            if progress.get("gift_"+key)!=true:
                routes.append(_west_action(632 if sky else 800,top,"gift_"+key,"W  拾取"+WEST_PRIZES[key]))
            var well := _shortcut(well_x,base,WELL,key,"W  进入星潮井")
            var missing: Array[String] = []
            for id: String in [STARS,PORT]:
                if progress.get("gift_"+id)!=true: missing.append(WEST_PRIZES[id])
            well.locked_hint = "双环尚缺  ·  " + "、".join(missing)
            well.reach = 39.0
            routes.append(well)
        WELL:
            realm = "shaft"
            material = "heaven"
            art = []
            height = 696
            ground = [_rect(0,624,640,80)]
            spawn = Vector2(546,607) if entry==PORT else Vector2(337,159)
            routes = [_shortcut(337,176,STARS,WELL,"W  前往观星台"),
                _shortcut(546,624,PORT,WELL,"W  前往沉潮港")]
            if progress.get("gift_"+WELL)!=true:
                routes.append(_west_action(72,288,"gift_"+WELL,"W  取下星潮之心"))
            else:
                routes.append(_service_gate(416,624,Vector2i(273,176),key,"W  沿星索上行"))
                routes.append(_service_gate(273,176,Vector2i(416,624),key,"W  沿星索下行"))
        COURT:
            realm = "heaven"
            material = realm
            art = []
            height = 504
            ground = [_rect(0,432,ROOM_WIDTH,80)]
            var lit := lit_ports(progress)
            var arrival: String = entry if entry in lit else (lit.front() if not lit.is_empty() else WARD_LOFT)
            spawn = PORT_INSIDE[arrival] - Vector2(0,CHECKPOINT_HEIGHT)
            for port: String in PORTS:
                var spot: Vector2 = PORT_INSIDE[port]
                var gate := _shortcut(int(spot.x),int(spot.y),port,COURT,"W  前往"+PORT_NAMES[port])
                if port not in lit:
                    gate.lock = "lamp_"+port
                    gate.locked_hint = "灯未亮  ·  "+PORT_CLUES[port]
                routes.append(gate)
            if lit.size()==PORTS.size() and progress.get(LENS)!=true:
                var prize := _shortcut(320,int(CROWN.position.y),"","","W  取下寻宝镜")
                prize.lens = true
                routes.append(prize)
        ORGAN, HOLD:
            var organ := key == ORGAN
            realm = "heaven" if organ else "abyss"
            material = realm
            width = SECRET_WIDTH
            height = 624
            art = []
            var base: int = SECRET_BASE[key]
            var gap: Rect2i = SECRET_GAPS[key]
            spawn = Vector2(906,SECRET_TOP-CHECKPOINT_HEIGHT) if entry == "reverse" else Vector2(137,base-CHECKPOINT_HEIGHT)
            ground = [_rect(0,base,224 if organ else 256,height-base),
                _rect(gap.position.x,gap.end.y,gap.size.x,height-gap.end.y),
                _rect(gap.end.x,SECRET_MID,SECRET_WALL-gap.end.x,height-SECRET_MID)]
            walls = [_rect(SECRET_WALL,SECRET_TOP,width-SECRET_WALL,height-SECRET_TOP)]
            if not organ:
                walls.append(_rect(256,SECRET_MID,144,height-SECRET_MID))
                ground.append(_rect(368,0,224,272))
            var back := _shortcut(62,base,THEATRE_BACKSTAGE if organ else "abyss",key,
                "W  返回剧院后台" if organ else "W  返回铁栅廊")
            var exit := _shortcut(968,SECRET_TOP,ATTIC if organ else "mortal",key,
                "W  前往教堂阁楼" if organ else "W  前往长街")
            var retry := _service_gate(gap.get_center().x,gap.end.y,
                Vector2i(169,base) if organ else Vector2i(324,SECRET_MID),key,"W  拉绳回到起跳处")
            retry.reach = gap.size.x/2.0+3.0
            routes = [back,exit,retry]
            if progress.get("pass_"+key) == true:
                routes.append(_service_gate(164,base,Vector2i(767,SECRET_TOP),key,"W  沿检修道直达上层"))
                routes.append(_service_gate(767,SECRET_TOP,Vector2i(164,base),key,"W  沿检修道回到底层"))
            else:
                exit.release = "pass_"+key
                exit.hint = "W  松开风箱，通往教堂阁楼" if organ else "W  打开货闸，通往长街"
        ATTIC, WARD_LOFT:
            realm = "heaven"
            material = realm
            art = []
            var base := ATTIC_FLOOR if key == ATTIC else FLOOR
            height = base+72
            spawn = Vector2(143,base-CHECKPOINT_HEIGHT)
            ground = [_rect(0,base,ROOM_WIDTH,80)]
            if key == ATTIC:
                walls = [_rect(ATTIC_WALL,int(ATTIC_DECK.position.y),ROOM_WIDTH-ATTIC_WALL,base-int(ATTIC_DECK.position.y))]
            routes = [_shortcut(80,base,"heaven",key,"W  返回教堂" if key == ATTIC else "W  回到医室"),
                _cache_gate(key,progress)]
        FLY_LOFT:
            realm = "mortal"
            material = realm
            art = []
            width = 1152
            spawn = Vector2(155 if entry == "street" else 988, TRACK_Y - CHECKPOINT_HEIGHT)
            ground = [_rect(0, TRACK_Y, GAP_LEFT, 160), _rect(GAP_RIGHT, TRACK_Y, width-GAP_RIGHT, 160),
                _rect(GAP_LEFT, 320, GAP_RIGHT-GAP_LEFT, 48), _rect(GAP_LEFT-32, 0, GAP_RIGHT-GAP_LEFT+64, 144)]
            routes = [
                _shortcut(105, TRACK_Y, "mortal", "roof", "W  沿梯下到长街"),
                _shortcut(361, TRACK_Y, "mortal", "box", "W  从包厢落到舞台  ↓"),
                _shortcut(1044, TRACK_Y, WORKSHOP, "loft", "W  返回钟表工坊")]
            if progress.get(LADDER_OPEN) == true:
                ground.append(_rect(GAP_LEFT, TRACK_Y, GAP_RIGHT-GAP_LEFT, 112))
            else:
                routes[0].release = LADDER_OPEN
                routes[0].hint = "W  放下雨棚梯，回到长街"
                var rope := _passage_door((GAP_LEFT+GAP_RIGHT)/2, Vector2i(806, TRACK_Y), key, "W  拉绳回到断轨右侧", 96)
                rope.floor = 320
                rope.reach = 88.0
                rope.shortcut = true
                routes.append(rope)
        BED_SHAFT:
            realm = "abyss"
            material = realm
            art = []
            height = 704
            spawn = Vector2(498, CAGE_TOP-CHECKPOINT_HEIGHT) if entry == "clinic" else Vector2(163, CELLAR_FLOOR-CHECKPOINT_HEIGHT)
            ground = [_rect(0,CELLAR_FLOOR,ROOM_WIDTH,64)]
            walls = [_rect(SHAFT_WALL,CAGE_TOP,ROOM_WIDTH-SHAFT_WALL,CELLAR_FLOOR-CAGE_TOP)]
            routes = [_shortcut(94,CELLAR_FLOOR,"abyss","shaft","W  返回裂石栈道"),
                _shortcut(554,CAGE_TOP,CLINIC,"shaft","W  进入诊所")]
            if progress.get(CAGE_OPEN) == true:
                var up := _shortcut(CAGE_X,CELLAR_FLOOR,key,"","W  乘笼上行")
                var down := _shortcut(442,CAGE_TOP,key,"","W  乘笼下行")
                up.ride = true
                down.ride = true
                routes.append_array([up,down])
            else:
                routes[1].release = CAGE_OPEN
                routes[1].hint = "W  解开绞盘，进入诊所"
        GALLERY:
            realm = "heaven"
            material = realm
            width = 960
            spawn.x = 128 if entry == GALLERY_CHURCH else 832
            ground = [_rect(0,FLOOR,width,80)]
            var west := _shortcut(76,FLOOR,"heaven",GALLERY_CHURCH,"W  回到教堂窗台",
                "rose_latch","登上中央石台，按 N 祭拜开门")
            routes = [west, _shortcut(884,FLOOR,"heaven",GALLERY_WARD,"W  回到医室")]
            var winch := _shortcut(int(ROSE_WINCH.get_center().x),int(ROSE_WINCH.position.y),
                "heaven",ROSE_HOIST,"W  乘吊篮下到赐器室","rose_latch","先在下方行龛按 N 祭拜")
            if progress.get(HOIST_OPEN)!=true:
                winch.release = HOIST_OPEN
                winch.hint = "W  放下吊篮，直达赐器室"
            routes.append(winch)
            if entry == ROSE_HOIST:
                spawn = Vector2(winch.x,winch.floor-CHECKPOINT_HEIGHT)
        "B1":
            # The original bridge composition is still available in the art preview.
            width = WIDE_WIDTH
            ground = [_rect(0, FLOOR, 848, 32)]
        "bridge_gate":
            width = WIDE_WIDTH
            art = ["B1"]
            # The sealed gate is solid ground so the wall-climb ability cannot scale it.
            ground = [_rect(0, FLOOR, 848, 32), _rect(608, 0, 48, FLOOR)]
            checkpoints = [_checkpoint("桥外石阶", 164, FLOOR)]
            routes = [_gate(558, FLOOR, "B2", "", "W  用黎明罗盘开启桥门", 86.0)]
        "S3", "return":
            width = ROOM_WIDTH
            realm = "mortal"
            material = "mortal"
            ground = [_rect(0, FLOOR, SHORT_STAIR_START.x, 32),
                _rect(SHORT_STAIR_END.x, SHORT_STAIR_END.y, width - SHORT_STAIR_END.x, 32)]
            routes = [_gate(567, SHORT_STAIR_END.y, HEAVEN_HALL, "", "W  进入天界", 113.0)] if key == "S3" else [
                _gate(567, SHORT_STAIR_END.y, "bridge_gate", "", "W  返回化神桥", 113.0)]
        BELFRY:
            width = 1052
            height = 972
            realm = "bridge"
            material = "heaven"
            art = []
            spawn = BELFRY_SPAWN
            checkpoints = [_checkpoint(BELFRY_CP_WEST, 202, 680),
                _checkpoint(BELFRY_CP_EAST, 638, 680), _checkpoint(BELFRY_CP_TOWER, 653, 465)]
            routes = [_gate(586, 465, "S3", "", "W  经钟楼前往短梯", 61.0)]
        HEAVEN_HALL:
            realm = "heaven"
            material = realm
            spawn.x = HEAVEN_HALL_DOOR_X - 54 if entry == "cloister" else 119
            spawn.y = HEAVEN_HALL_FLOOR - 18
            ground = [_rect(0, HEAVEN_HALL_FLOOR, ROOM_WIDTH, FOUNDATION_DEPTH)]
            var exit := _gate(HEAVEN_HALL_DOOR_X, HEAVEN_HALL_FLOOR, "heaven", "", "W  前往教堂")
            exit["reach"] = 20.0
            routes = [exit]
        "heaven":
            left_bound = ROOM_WIDTH
            checkpoints = [_checkpoint("玫瑰窗", 814, FLOOR)]
            routes = [_gate(3 * ROOM_WIDTH + 265, FLOOR, "S1", "", "W  下行竖井", 46.0)]
            ground = [_rect(left_bound, FLOOR, PASSAGE_WIDTH, FOUNDATION_DEPTH)]
            passages = [{"id": HEAVEN_CLOISTER, "x": left_bound, "floor": FLOOR}]
        "mortal":
            checkpoints = [_checkpoint("雨巷", 140, FLOOR)]
        THEATRE_BACKSTAGE:
            width = BACKSTAGE_WIDTH
            art = []
            realm = "mortal"
            material = realm
            ground = [_rect(0, FLOOR, width, FOUNDATION_DEPTH)]
            spawn.x = (BACKSTAGE_RIGHT_X - CURTAIN_ARRIVAL_OFFSET if entry == "right"
                else BACKSTAGE_LEFT_X + CURTAIN_ARRIVAL_OFFSET)
            routes = [
                _walk_exit(BACKSTAGE_LEFT_X, -1, "mortal", "backstage_left", "W  返回剧院"),
                _walk_exit(BACKSTAGE_RIGHT_X, 1, WORKSHOP, "", "W  前往钟表工坊"),
            ]
        WORKSHOP:
            art = ["07"]
            realm = "mortal"
            material = realm
            width = WORKSHOP_WIDTH
            spawn.x = WORKSHOP_WINDOW.x - 20 if entry == "clinic" else 94
            ground = [_rect(0, FLOOR, width, FOUNDATION_DEPTH)]
            checkpoints = [_checkpoint(WORKSHOP_CHECKPOINT, 480, FLOOR)]
            items = [_item("dash", 423, 263)]
            var exit := _gate(int(WORKSHOP_WINDOW.x), FLOOR, CLINIC, "", "W  翻过破窗进入诊所", 88.0)
            exit["requires_glass_broken"] = true
            routes = [_walk_exit(22, -1, THEATRE_BACKSTAGE, "right", "← 沿侧道返回后台"), exit]
        CLINIC:
            art = ["08"]
            realm = "mortal"
            material = realm
            ground = [_rect(0, FLOOR, ROOM_WIDTH, FOUNDATION_DEPTH)]
            routes = [_gate(154, FLOOR, "S2", "", "W  下行竖井", 58.0),
                _walk_exit(22, -1, WORKSHOP, "clinic", "← 沿侧道返回钟表工坊")]
        "abyss":
            spawn.x = 2320
            width = ABYSS_ROOM_END
            checkpoints = [_checkpoint("冷光", 2367, FLOOR), _checkpoint("黑石祭坛", 1425, FLOOR)]
            items = [_item("wall_climb", 1975, 263)]
            hidden = [{"id": "green_seal", "position": [366, FLOOR - CHECKPOINT_HEIGHT],
                "size": [48, 32], "title": "余烬印记"}]
            signs = [_label(176, 229, "←  回桥")]
            routes = [_gate(57, FLOOR, "return", "", "W  沿石阶回桥", 106.0)]
        "S1", "S2":
            width = ROOM_WIDTH
            height = 720
            realm = "shaft"
            material = "heaven" if key == "S1" else "abyss"
            spawn = Vector2(SHAFT_ENTRY_X, 77)
            spiral = true
            if key == "S1":
                if entry == "landing":
                    spawn = SHAFT_SHRINE_DOOR - Vector2(0, CHECKPOINT_HEIGHT)
                routes = [_gate(int(SHAFT_SHRINE_DOOR.x), int(SHAFT_SHRINE_DOOR.y), "S4", "", "W 进入存档平台"),
                    _gate(612, 688, "mortal", "", "W  进入凡间", 122.0)]
            else:
                routes = [_gate(72, 688, "abyss", "", "W  进入冥域", 105.0)]
            signs = [_label(178, 35, "D 沿螺旋下行 · A 返回")]
        "S4":
            width = ROOM_WIDTH
            height = 720
            realm = "shaft"
            spawn = Vector2(146, 558)
            ground = [_rect(80, 576, 480, 32)]
            walls = [_rect(64, 432, 16, 144), _rect(560, 432, 16, 144)]
            checkpoints = [_checkpoint("半圈平台", 306, 576)]
            routes = [_gate(378, 576, "S1", "landing", "W 返回竖井")]
            routes.append(_cache_gate(HIDDEN_LEDGE,progress))
        "B2":
            width = WIDE_WIDTH
            ground = [_rect(0, FLOOR, 848, 48)]
            # The three illuminated panels occupy one arch in the bridge painting.
            for i in 3:
                var x := 334 + 86 * i
                var title: String = ["王座", "镜", "剑"][i]
                var door := _gate(x, FLOOR, "E%d" % (i+1), "", "W  " + title, 116.0)
                door["reach"] = 41.0
                routes.append(door)
                signs.append(_label(x, 103, title))
            if entry == "return":
                spawn.x = 420
        "E1", "E2", "E3":
            width = WIDE_WIDTH
            realm = "heaven" if key == "E1" else "abyss"
            material = realm
            ground = [_rect(0, FLOOR, 848, 32)]
            if key == "E3":
                ground = [_rect(192, FLOOR, 464, 16)]
                spawn.x = 239
            ending = NAMES[key]
            ending_message = {
                "E1":"你坐上王座，听见了每一扇窗后的祈愿。",
                "E2":"镜中的人先走了一步。你随他踏入没有边界的夜。",
                "E3":"你用剑斩断了桥。此后，再无人替众生作答。",
            }[key]
            routes = [_gate(420, FLOOR, "", "", "W 确认结局"),
                _gate(249 if key == "E3" else 75, FLOOR, "B2", "return", "W 返回三扇门")]
    if not row.is_empty():
        var chapter_floor := CELLAR_FLOOR if key == "abyss" else FLOOR
        spawn.x = chapter_x(spawn.x, key)
        for point: Dictionary in checkpoints + items + signs + hidden:
            point["position"][0] = chapter_x(point["position"][0], key)
            if key == "abyss" and point["position"][0] < ANATOMY_X:
                point["position"][1] += CELLAR_TOP
        for route: Dictionary in routes:
            route["x"] = chapter_x(route["x"], key)
            if key == "abyss" and route["x"] < ANATOMY_X:
                route["floor"] += CELLAR_TOP
        _build_chapter_floors(key, row, width, chapter_floor, ground, passages)
        if key == "abyss":
            ground.append_array([
                _rect(ANATOMY_X - TILE, -CELLAR_TOP, TILE, CELLAR_TOP * 2),
                _rect(ABYSS_ROOM_END, -CELLAR_TOP, TILE, CELLAR_TOP * 2),
                _rect(ANATOMY_X, CELLAR_FLOOR, ANATOMY_WIDTH, FOUNDATION_DEPTH),
                _rect(-ABYSS_LOOP_PASSAGE_WIDTH, CELLAR_FLOOR, ABYSS_LOOP_PASSAGE_WIDTH, FOUNDATION_DEPTH),
                _rect(ABYSS_ROOM_END, CELLAR_FLOOR, ABYSS_LOOP_PASSAGE_WIDTH, FOUNDATION_DEPTH),
            ])
            passages.append({"id": ABYSS_LOOP_PASSAGE, "x": ABYSS_ROOM_END, "floor": CELLAR_FLOOR})
            checkpoints.append(_checkpoint(CELLAR_CHECKPOINT, CELLAR_LAMP_X, CELLAR_FLOOR))
            var stairs := _passage_door(CELLAR_STAIRS_X, Vector2i(ANATOMY_X + 448, FLOOR),
                key, "W  返回解剖剧场", 96.0)
            stairs["floor"] = CELLAR_FLOOR
            routes.append(stairs)
    if key == "heaven":
        items.append(_item("double_jump",int(FEATHER_DECK.get_center().x),int(FEATHER_DECK.position.y)-28))
        checkpoints.append(_checkpoint("白石医室", INFIRMARY_START - 92, FLOOR))
        spawn.x = HEAVEN_CLOISTER_DOOR_X + 64
        if entry == CHURCH_LIFT_ENTRY:
            spawn = CHURCH_LIFT_FEET - Vector2(0, CHECKPOINT_HEIGHT)
        elif entry == CHURCH_TREASURY_ENTRY:
            spawn = Vector2(CHURCH_TREASURY_X, FLOOR - CHECKPOINT_HEIGHT)
        elif entry == GALLERY_CHURCH:
            spawn = CACHE_SPOTS[ROSE_WINDOW] - Vector2(0,CHECKPOINT_HEIGHT)
        elif entry == ROSE_HOIST:
            spawn.x = HOIST_X
        elif entry == GALLERY_WARD:
            spawn.x = GALLERY_EAST_X + 60
        elif entry == ATTIC:
            spawn.x = ATTIC_X
        elif entry == WARD_LOFT:
            spawn.x = WARD_LOFT_X
        routes.append(_shortcut(ATTIC_X,FLOOR,ATTIC,"","W  沿西侧壁龛进入阁楼",
            GATE_ABILITIES[ATTIC],"阁楼石壁太高  ·  需要攀墙"))
        routes.append(_shortcut(WARD_LOFT_X,FLOOR,WARD_LOFT,"","W  从侧窗进入医室上层",
            GATE_ABILITIES[WARD_LOFT],"侧窗上方有悬台  ·  需要二段跳"))
        for y: int in [FLOOR,int(CHURCH_SILL.position.y)]:
            var gate := _shortcut(GALLERY_WEST_X,y,GALLERY,GALLERY_CHURCH,"W  登上玫瑰高廊",
                "rose_latch","门闩在高廊内  ·  从医室绕行")
            if y==FLOOR: gate.prompt_height = 124
            routes.append(gate)
        routes.append(_cache_gate(ROSE_WINDOW,progress))
        routes.append(_shortcut(HOIST_X,FLOOR,GALLERY,ROSE_HOIST,"W  乘吊篮上玫瑰高廊",
            HOIST_OPEN,"吊篮悬在上方  ·  从高廊西端放下"))
        routes.append(_shortcut(GALLERY_EAST_X,int(WARD_SILL.position.y),GALLERY,GALLERY_WARD,
            "W  登上玫瑰高廊","double_jump","去赐器室左侧取二段跳"))
        var chain := _shortcut(GALLERY_EAST_X,FLOOR,GALLERY,GALLERY_WARD,"W  沿垂链登上高廊",
            "rose_latch","二段跳登上窗台  ·  在高处按 W")
        chain.prompt_height = 124
        chain.reach = 34.0
        routes.append(chain)
        routes.append(_gate(HEAVEN_CLOISTER_DOOR_X, FLOOR, HEAVEN_HALL, "cloister", "W  返回走廊"))
        passage_barriers = [TREASURY_START_X, TREASURY_DOOR_X]
        routes.append(_passage_door(ARCADE_ENTRANCE_X, Vector2i(TREASURY_ARCH_X, FLOOR),
            key, "W  沿拱廊前往赐器室", 94.0))
        routes.append(_passage_door(TREASURY_ARCH_X, Vector2i(ARCADE_ENTRANCE_X, FLOOR),
            key, "W  返回断拱廊", 84.0))
        var left := TREASURY_START_X + 1137
        var right := TREASURY_DOOR_X + PASSAGE_DOOR_OFFSET
        routes.append(_passage_door(left, Vector2i(right, FLOOR), key, "W  前往医室", 96.0))
        routes.append(_passage_door(right, Vector2i(left, FLOOR), key, "W  返回赐器室", 96.0))
    elif key == "mortal":
        passage_barriers = [THEATRE_THRESHOLD_X]
        routes.append(_passage_door(THEATRE_ENTRY_X, THEATRE_STAGE_ARRIVAL, key, "W  进入大剧院", 171.0))
        # The painted rain-gate is now a second, equally real entrance. It leads
        # to the same arrival point as the gilded double doors to the right.
        var arch_entry := _passage_door(THEATRE_ARCH_ENTRY_X, THEATRE_STAGE_ARRIVAL, key,
            "W  穿过雨幕拱门进入大剧院", 142.0)
        arch_entry["reach"] = 64.0
        routes.append(arch_entry)
        routes.append(_passage_door(THEATRE_RETURN_X, Vector2i(THEATRE_ENTRY_X, FLOOR), key, "W  返回长街", 76.0))
        var main_curtain := _gate(THEATRE_MAIN_CURTAIN_X, FLOOR, key, "", "W  拉开戏幕", 118.0)
        main_curtain["theatre_curtain"] = true
        main_curtain["reach"] = 46.0
        routes.append(main_curtain)
        var stage_route := _walk_exit(THEATRE_STAGE_CURTAIN_X, 1, THEATRE_BACKSTAGE, "left", "W  从幕侧进入后台")
        stage_route["prompt_height"] = 110.0
        stage_route["reach"] = 28.0
        routes.append(stage_route)
        if entry == "backstage_left":
            spawn = Vector2(THEATRE_STAGE_CURTAIN_X - CURTAIN_ARRIVAL_OFFSET, FLOOR - CHECKPOINT_HEIGHT)
    match key:
        "mortal":
            if entry == "roof": spawn.x = STREET_LADDER
            if entry == "box": spawn = Vector2(THEATRE_STAGE_ARRIVAL.x-16, 94)
            routes.append(_shortcut(STREET_LADDER,FLOOR,FLY_LOFT,"street","W  沿雨棚梯登上吊轨",
                LADDER_OPEN,"断梯收在高处  ·  从工坊绕行"))
        WORKSHOP:
            if entry == "loft": spawn.x = WORKSHOP_LADDER
            routes.append(_shortcut(WORKSHOP_LADDER,FLOOR,FLY_LOFT,"workshop","W  攀上运景吊轨",
                "dash","吊轨已断  ·  先拾取右侧的冲刺"))
        CLINIC:
            if entry == "shaft": spawn.x = CLINIC_CAGE
            routes.append(_shortcut(CLINIC_CAGE,FLOOR,BED_SHAFT,"clinic","W  进入运床井",
                CAGE_OPEN,"绞盘卡住了  ·  从冥域一侧开启"))
        "abyss":
            if entry == "shaft": spawn = Vector2(CHASM_DOOR,CELLAR_FLOOR-CHECKPOINT_HEIGHT)
            routes.append(_shortcut(CHASM_DOOR,CELLAR_FLOOR,BED_SHAFT,"chasm","W  进入运床井",
                "wall_climb","攀墙在解剖剧场上层  ·  裂板左侧"))
    if key in WEST_MOUTHS:
        var branch: String = WEST_MOUTHS[key]
        var reverse := key in ["heaven","abyss"]
        if not reverse or progress.get("link_"+branch)==true:
            var pos: Vector2 = WEST_SPOTS[key]
            if entry==branch: spawn = pos-Vector2(0,CHECKPOINT_HEIGHT)
            var gate := _shortcut(int(pos.x),int(pos.y),branch,"reverse" if reverse else "","W  进入"+NAMES[branch])
            gate.reach = 37.0
            if not reverse:
                gate.lock = "double_jump" if branch==STARS else "wall_climb"
                gate.locked_hint = "需要二段跳" if branch==STARS else "港壁陡峭  ·  需要攀墙"
            routes.append(gate)
    if key in PORTS:
        var spot: Vector2 = PORT_OUTSIDE[key]
        if entry == COURT: spawn = spot - Vector2(0,CHECKPOINT_HEIGHT)
        var gate := _shortcut(int(spot.x),int(spot.y),COURT,key,"W  进入四灯水庭")
        gate.reach = 36.0
        if progress.get("lamp_"+key)!=true:
            gate.release = "lamp_"+key
            gate.hint = "W  点亮水灯，进入水庭"
        routes.append(gate)
    if key in HAUL and haul_open(progress):
        var next := BED_SHAFT if key==FLY_LOFT else FLY_LOFT
        var spot: Vector2 = HAUL[key]
        if entry == next: spawn = spot - Vector2(0,CHECKPOINT_HEIGHT)
        routes.append(_shortcut(int(spot.x),int(spot.y),next,key,"W  乘运械索道去"+NAMES[next]))
    # Only the entrance side has a breakable seal. A return door appears on the
    # opposite side after crossing the entire room and releasing the mechanism.
    if key in [THEATRE_BACKSTAGE,"abyss",ATTIC,"mortal"]:
        var secret := ORGAN if key in [THEATRE_BACKSTAGE,ATTIC] else HOLD
        var reverse := key in [ATTIC,"mortal"]
        var at: Vector2 = RETURNS[secret] if reverse else SEALS[secret]
        if entry == secret:
            spawn = at - Vector2(0,CHECKPOINT_HEIGHT)
        if not reverse or progress.get("pass_"+secret) == true:
            var gate := _shortcut(int(at.x),int(at.y),secret,"reverse" if reverse else "","W  进入"+NAMES[secret])
            if not reverse:
                gate.seal = secret
                gate.reach = 42.0
            routes.append(gate)
    return {
        "id": ID, "tilemap": SCENE_PATHS.get(key, SCENE), "section": key, "entry": entry, "realm": realm,
        "material": material, "art": art, "width": width, "height": height, "tile_size": TILE,
        "camera_bounds": ([-ABYSS_LOOP_PASSAGE_WIDTH, 0, ABYSS_LOOP_LENGTH, CELLAR_BOTTOM]
            if key == "abyss" else [left_bound, GALLERY_TOP if key==GALLERY else 0, width, height]),
        "spawn": [spawn.x, spawn.y],
        "side_bounds": Vector2(-ABYSS_LOOP_PASSAGE_WIDTH, ABYSS_LOOP_LENGTH) if key == "abyss" else Vector2(left_bound, width),
        "passage_barriers": passage_barriers,
        "spiral": spiral,
        "fall_y": (CELLAR_BOTTOM if key == "abyss" else height) + 18,
        "ground": ground, "walls": walls, "checkpoints": checkpoints,
        "passages": passages,
        "enemies": [], "items": items, "signs": signs, "hidden_regions": hidden,
        "routes": routes, "ending": ending, "ending_message": ending_message,
    }


static func chapter_x(x: float, section := "") -> float:
    var room := clampi(floori(x / ROOM_WIDTH), 0, 3)
    var offset := TREASURY_EXTRA_WIDTH if section == "heaven" and room == 3 else 0
    return x + room * PASSAGE_WIDTH + offset


static func chapter_room_origin(section: String, index: int) -> int:
    if section == "heaven":
        return (index + 1) * ROOM_STRIDE + (TREASURY_EXTRA_WIDTH if index > 1 else 0)
    return index * ROOM_STRIDE


static func chapter_room_width(section: String, index: int) -> int:
    return TREASURY_WIDTH if section == "heaven" and index == 1 else ROOM_WIDTH


static func abyss_loop_x(x: float) -> float:
    return ABYSS_LOOP_START + fposmod(x - ABYSS_LOOP_START, ABYSS_LOOP_LENGTH)


static func _build_chapter_floors(section: String, row: Array, width: int, floor_y: int,
        ground: Array, passages: Array) -> void:
    for index in row.size():
        var start := chapter_room_origin(section, index)
        var room_width := chapter_room_width(section, index)
        var end := start + room_width
        if row[index] == "12":
            _banks(ground, start, width, Vector2(ANATOMY_SLAB.position.x, ANATOMY_SLAB.end.x), FLOOR)
        else:
            ground.append(_rect(start, floor_y, room_width, FOUNDATION_DEPTH))
        if index == row.size() - 1:
            break
        var id := "%s_%s" % [row[index], row[index + 1]]
        ground.append(_rect(end, floor_y, PASSAGE_WIDTH, FOUNDATION_DEPTH))
        passages.append({"id": id, "x": end, "floor": floor_y})


static func _banks(ground: Array, start: int, end: int, gap: Vector2, floor_y: int) -> void:
    ground.append(_rect(start, floor_y, int(gap.x) - start, FOUNDATION_DEPTH))
    ground.append(_rect(int(gap.y), floor_y, end - int(gap.y), FOUNDATION_DEPTH))


static func _rect(x: int, y: int, w: int, h: int) -> Array:
    var grid := Vector4i(x, y, w, h) / Vector4i(TILE, TILE, TILE, TILE)
    return [grid.x, grid.y, grid.z, grid.w]


static func _gate(x: int, floor_y: int, target: String, entry: String, hint: String,
        prompt_height := 76.0) -> Dictionary:
    return {"x": x, "floor": floor_y, "target": target, "entry": entry, "hint": hint,
        "prompt_height": prompt_height}


static func _service_gate(x: int, y: int, landing: Vector2i, key: String, hint: String) -> Dictionary:
    var gate := _passage_door(x,landing,key,hint,102)
    gate.floor = y
    gate.shortcut = true
    gate.reach = 40.0
    return gate


static func _west_action(x: int, y: int, flag: String, hint: String) -> Dictionary:
    var route := _shortcut(x,y,"","",hint)
    route.reach = 36.0
    route.west_action = flag
    return route


static func _cache_gate(id: String, progress: Dictionary) -> Dictionary:
    var spot: Vector2 = CACHE_SPOTS[id]
    var hint := "W  重读刻字" if progress.get("cache_"+id)==true else "W  查看刻字，取露水药剂"
    var gate := _shortcut(int(spot.x),int(spot.y),"","",hint,
        "rose_latch" if id==ROSE_WINDOW else GATE_ABILITIES[id],
        "刻字藏在锁链后  ·  去高廊祭拜" if id==ROSE_WINDOW else "需要二段跳")
    gate.cache_id = id
    return gate


static func _shortcut(x: int, y: int, target: String, entry: String, hint: String,
        lock := "", locked_hint := "") -> Dictionary:
    var route := _gate(x, y, target, entry, hint, 94)
    route.shortcut = true
    route.lock = lock
    route.locked_hint = locked_hint
    route.reach = 46.0
    return route


static func _passage_door(x: int, arrival: Vector2i, section: String, hint: String, prompt_height: float) -> Dictionary:
    var route := _gate(x, FLOOR, section, "", hint, prompt_height)
    route["arrival"] = arrival
    return route


static func _walk_exit(x: int, direction: int, target: String, entry: String, hint: String) -> Dictionary:
    var route := _gate(x, FLOOR, target, entry, hint, 68.0)
    route["walk_direction"] = direction
    return route


static func _label(x: int, y: int, title: String) -> Dictionary:
    return {"position": [x, y], "text": title}


static func _checkpoint(id: String, x: int, floor_y: int) -> Dictionary:
    return {"id": id, "position": [x, floor_y - CHECKPOINT_HEIGHT]}


static func _item(id: String, x: int, y: int) -> Dictionary:
    return {"ability": id, "id": id + "_unlock", "position": [x, y]}
