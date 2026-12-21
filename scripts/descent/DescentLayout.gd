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
const GALLERY_EAST_X := INFIRMARY_START + 310
const THEATRE_THRESHOLD_X := ROOM_STRIDE
const THEATRE_HALL_RIGHT_X := THEATRE_THRESHOLD_X + ROOM_WIDTH
const THEATRE_EXTERIOR_X := ROOM_WIDTH - 88
const THEATRE_PORCH_DRY_X := THEATRE_EXTERIOR_X + 400
const THEATRE_PORCH_DRY_BLEND := 72
const THEATRE_EXTERIOR_CAMERA_RIGHT := THEATRE_EXTERIOR_X + 720
const THEATRE_ENTRY_X := THEATRE_EXTERIOR_X + 514
const THEATRE_RETURN_X := THEATRE_THRESHOLD_X + 52
const THEATRE_STAGE_ARRIVAL := Vector2i(THEATRE_THRESHOLD_X + 212, FLOOR)
const THEATRE_MAIN_CURTAIN_X := THEATRE_THRESHOLD_X + 273
const THEATRE_STAGE_CURTAIN_X := THEATRE_THRESHOLD_X + 458
const THEATRE_BACKSTAGE := "06_07"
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
    WORKSHOP, CLINIC, "return", "bridge_gate", "B2", "E1", "E2", "E3", GALLERY]


static func build(key: String, entry: String, _profession_id := "knight") -> Dictionary:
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
        GALLERY:
            realm = "heaven"
            material = realm
            width = 960
            spawn.x = 128 if entry == GALLERY_CHURCH else 832
            ground = [_rect(0,FLOOR,width,80)]
            var west := _gate(76,FLOOR,"heaven",GALLERY_CHURCH,"W  回到教堂",98)
            west["rose_latch"] = true
            routes = [west, _gate(884,FLOOR,"heaven",GALLERY_WARD,"W  回到医室",98)]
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
            items = [_item("double_jump", 1655, 259)]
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
        checkpoints.append(_checkpoint("白石医室", INFIRMARY_START - 92, FLOOR))
        spawn.x = HEAVEN_CLOISTER_DOOR_X + 64
        if entry == CHURCH_LIFT_ENTRY:
            spawn = CHURCH_LIFT_FEET - Vector2(0, CHECKPOINT_HEIGHT)
        elif entry == CHURCH_TREASURY_ENTRY:
            spawn = Vector2(CHURCH_TREASURY_X, FLOOR - CHECKPOINT_HEIGHT)
        elif entry == GALLERY_CHURCH:
            spawn.x = GALLERY_WEST_X - 60
        elif entry == GALLERY_WARD:
            spawn.x = GALLERY_EAST_X + 60
        var west := _gate(GALLERY_WEST_X,FLOOR,GALLERY,GALLERY_CHURCH,"W  登上玫瑰高廊",108)
        west["rose_latch"] = true
        routes.append(west)
        routes.append(_gate(GALLERY_EAST_X,FLOOR,GALLERY,GALLERY_WARD,"W  登上玫瑰高廊",112))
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
    return {
        "id": ID, "tilemap": SCENE_PATHS.get(key, SCENE), "section": key, "entry": entry, "realm": realm,
        "material": material, "art": art, "width": width, "height": height, "tile_size": TILE,
        "camera_bounds": ([-ABYSS_LOOP_PASSAGE_WIDTH, 0, ABYSS_LOOP_LENGTH, CELLAR_BOTTOM]
            if key == "abyss" else [left_bound, 0, width, height]),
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
