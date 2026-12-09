extends RefCounted
## Origins and collision dimensions are in the 640 × 360 logical game space.
const ID := "descent"
const SCENE := "res://scenes/levels/Descent.tscn"
const WORKSHOP := "workshop"
const CLINIC := "clinic"
const SCENE_PATHS := {
    WORKSHOP: "res://scenes/levels/ClockWorkshop.tscn",
    CLINIC: "res://scenes/levels/Clinic.tscn",
}
const TILE := 16
const FLOOR := 288
const FOUNDATION_DEPTH := 80
const CHECKPOINT_HEIGHT := 17
const GATE_REACH := 52.0
const ROOM_WIDTH := 640
const PASSAGE_WIDTH := 448
const ROOM_STRIDE := ROOM_WIDTH + PASSAGE_WIDTH
const ANATOMY_X := 3 * ROOM_STRIDE
const ANATOMY_WIDTH := 832
const ANATOMY_SLAB := Rect2i(ANATOMY_X + 608, FLOOR, 128, FOUNDATION_DEPTH)
const ANATOMY_PLATFORMS := [Rect2i(ANATOMY_X + 464, 224, 96, 16), Rect2i(ANATOMY_X + 528, 160, 80, 16)]
const ANATOMY_CELLAR := "anatomy_cellar"
const CELLAR_TOP := 352
const CELLAR_FLOOR := CELLAR_TOP + FLOOR
const CELLAR_BOTTOM := CELLAR_TOP + 360
const CELLAR_STAIRS_X := ANATOMY_X + 136
const TREASURY_DOOR_X := 2 * ROOM_STRIDE + ROOM_WIDTH
const THEATRE_THRESHOLD_X := ROOM_STRIDE
const THEATRE_HALL_RIGHT_X := THEATRE_THRESHOLD_X + ROOM_WIDTH
const THEATRE_EXTERIOR_X := ROOM_WIDTH - 88
const THEATRE_EXTERIOR_CAMERA_RIGHT := THEATRE_EXTERIOR_X + 720
const THEATRE_ENTRY_X := THEATRE_EXTERIOR_X + 514
const THEATRE_RETURN_X := THEATRE_THRESHOLD_X + 52
const THEATRE_STAGE := Rect2i(THEATRE_THRESHOLD_X + 80, 246, 446, 8)
const THEATRE_STAGE_ARRIVAL := Vector2i(THEATRE_THRESHOLD_X + 212, THEATRE_STAGE.position.y)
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
const SHAFT_ENTRY := Rect2(0, 96, 160, 16)
const SHAFT_ENTRY_X := 72
const SHAFT_FLOOR := Rect2(0, 688, ROOM_WIDTH, 32)
const SHAFT_RADIUS := 170.0
const SHAFT_TURNS := 3
const SHAFT_SHRINE_DOOR := Vector2(ROOM_WIDTH * 0.5 + SHAFT_RADIUS,
    (SHAFT_ENTRY.position.y + SHAFT_FLOOR.position.y) * 0.5)
const NAMES := {
    "01": "走廊", "02": "教堂", "03": "赐器室", "04": "医室",
    "05": "长街", "06": "剧院", "07": "钟表工坊", "08": "诊所",
    "09": "赌坊", "10": "斗兽场", "11": "祭坛", "12": "解剖剧场",
    "B1": "化神桥外", "bridge_gate": "桥门", "B2": "王座 · 镜 · 剑",
    "S1": "螺旋竖井 · 上段", "S2": "螺旋竖井 · 下段",
    "S3": "短梯", "S4": "半圈平台",
    "E1": "成神", "E2": "入魔", "E3": "逐神终焉",
    "01_02": "白石回廊", "02_03": "断拱廊", "03_04": "侧窗廊",
    "05_06": "避雨门廊", "06_07": "剧院后台",
    "09_10": "铁栅廊", "10_11": "裂石栈道", "11_12": "地窖前廊",
    WORKSHOP: "钟表工坊", CLINIC: "诊所", ANATOMY_CELLAR: "解剖剧场地窖",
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
    "heaven": ["01", "02", "03", "04"],
    "mortal": ["05", "06"],
    "abyss": ["09", "10", "11", "12"],
}
const BROKEN_PASSAGES := {
    "10_11": {"gap": Vector2(96, 368), "steps": [Rect2i(144, 256, 64, 16), Rect2i(256, 272, 64, 16)]},
}
const FAR := {"heaven": "F1", "mortal": "F2", "abyss": "F3", "bridge": "F_bridge"}
const ROOMS := ["B1", "S3", "heaven", "S1", "S4", "mortal", THEATRE_BACKSTAGE, "S2", "abyss",
    WORKSHOP, CLINIC, "return", "bridge_gate"]


static func build(key: String, entry: String) -> Dictionary:
    var row: Array = CHAPTER.get(key, [])
    var art: Array = row if not row.is_empty() else [key if key != "return" else "S3"]
    var realm := key if not row.is_empty() else "bridge"
    var material := realm
    var width := ROOM_WIDTH + ROOM_STRIDE * maxi(row.size() - 1, 0)
    var height := 360
    var spawn := Vector2(72, FLOOR - 18)
    var ground: Array = []
    var walls: Array = []
    var routes: Array = []
    var enemies: Array = []
    var checkpoints: Array = []
    var items: Array = []
    var chests: Array = []
    var signs: Array = []
    var hidden: Array = []
    var spiral := false
    var passages: Array = []
    var floor_gap := Vector2.ZERO
    var ending := ""
    var ending_message := ""
    var passage_barrier_x := 0
    match key:
        "B1":
            width = WIDE_WIDTH
            spawn.x = 420
            ground = [_rect(0, FLOOR, 848, 32)]
            routes = [_gate(796, FLOOR, "S3", "", "W  走上短梯", 44.0)]
            signs = [_label(422, 222, "A / D 移动   空格跳跃   J 攻击"), _label(600, 214, "短梯  →")]
        "bridge_gate":
            width = WIDE_WIDTH
            art = ["B1"]
            # The sealed gate is solid ground so the wall-climb ability cannot scale it.
            ground = [_rect(0, FLOOR, 848, 32), _rect(608, 0, 48, FLOOR)]
            checkpoints = [_checkpoint("桥外石阶", 164, FLOOR)]
            routes = [_gate(558, FLOOR, "", "", "W  查看桥门", 86.0)]
            ending = "序章完"
            ending_message = "门缝里透出天光。你停在化神桥外。"
        "S3", "return":
            width = ROOM_WIDTH
            realm = "mortal"
            material = "mortal"
            ground = [_rect(0, FLOOR, 160, 32), _rect(480, 128, 160, 32)]
            for step in range(10):
                ground.append(_rect(160 + step * 32, 272 - step * 16, 32, 48))
            routes = [_gate(567, 128, "heaven", "", "W  进入天界", 113.0)] if key == "S3" else [
                _gate(567, 128, "bridge_gate", "", "W  返回化神桥", 113.0)]
            signs = [_label(116, 233, "空格  跳上石阶")]
        "heaven":
            spawn.x = 2472
            ground = [_rect(1296, 224, 96, 16), _rect(1712, 224, 96, 16)]
            items = [_item("double_jump", 1655, 259)]
            chests = [_chest(2109, 250)]
            checkpoints = [_checkpoint("白石医室", 2382, FLOOR), _checkpoint("玫瑰窗", 814, FLOOR)]
            enemies = [_enemy(1850, 1720, 1889), _enemy(646, 555, 727), _enemy(363, 275, 459)]
            routes = [_gate(119, FLOOR, "S1", "", "W  下行竖井", 46.0)]
            signs = [_label(2290, 166, "←  从左侧下行"), _label(211, 234, "←  下行竖井")]
        "mortal":
            ground = [_rect(224, 224, 96, 16), _rect(608, 224, 96, 16),
                _rect(1424, 224, 128, 16)]
            checkpoints = [_checkpoint("雨巷", 140, FLOOR)]
            enemies = [_enemy(410, 315, 548), _enemy(927, 815, 1000)]
        THEATRE_BACKSTAGE:
            width = BACKSTAGE_WIDTH
            art = []
            realm = "mortal"
            material = realm
            ground = [_rect(0, FLOOR, width, FOUNDATION_DEPTH)]
            spawn.x = (BACKSTAGE_RIGHT_X - CURTAIN_ARRIVAL_OFFSET if entry == "right"
                else BACKSTAGE_LEFT_X + CURTAIN_ARRIVAL_OFFSET)
            routes = [
                _curtain(BACKSTAGE_LEFT_X, -1, "mortal", "backstage_left", "W  返回剧院"),
                _curtain(BACKSTAGE_RIGHT_X, 1, WORKSHOP, "", "W  前往钟表工坊"),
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
            routes = [_gate(40, FLOOR, THEATRE_BACKSTAGE, "right", "W  返回后台"), exit]
        CLINIC:
            art = ["08"]
            realm = "mortal"
            material = realm
            ground = [_rect(0, FLOOR, ROOM_WIDTH, FOUNDATION_DEPTH)]
            enemies = [_enemy(365, 294, 480)]
            routes = [_gate(154, FLOOR, "S2", "", "W  下行竖井", 58.0),
                _gate(40, FLOOR, WORKSHOP, "clinic", "W  返回钟表工坊")]
        "abyss":
            spawn.x = 2320
            width = ANATOMY_X + ANATOMY_WIDTH
            ground = [_rect(1968, 224, 96, 16),
                _rect(896, 224, 96, 16), _rect(432, 224, 112, 16), _rect(336, 176, 96, 16)]
            walls.append(_rect(1248, 128, 32, 160))
            checkpoints = [_checkpoint("冷光", 2367, FLOOR), _checkpoint("黑石祭坛", 1425, FLOOR)]
            items = [_item("wall_climb", 1975, 263)]
            enemies = [_enemy(2220, 2140, 2280), _enemy(1664, 1540, 1725),
                _enemy(890, 780, 1050), _enemy(240, 167, 328)]
            hidden = [{"id": "green_seal", "position": [366, 155], "size": [48, 32], "title": "余烬印记"}]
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
            routes = [_gate(226, FLOOR, "E1", "", "W 王座"),
                _gate(420, FLOOR, "E2", "", "W 镜"),
                _gate(614, FLOOR, "E3", "", "W 剑")]
            signs = [_label(226, 69, "王座"), _label(420, 69, "镜"), _label(614, 69, "剑")]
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
            ending_message = "你已作出选择。"
            routes = [_gate(420, FLOOR, "", "", "W 确认结局"),
                _gate(249 if key == "E3" else 75, FLOOR, "B2", "return", "W 返回三扇门")]
    if not row.is_empty():
        var chapter_floor := CELLAR_FLOOR if key == "abyss" else FLOOR
        spawn.x = chapter_x(spawn.x)
        for tiles: Array in ground + walls:
            tiles[0] = int(chapter_x(tiles[0] * TILE)) / TILE
            if key == "abyss" and tiles[0] * TILE < ANATOMY_X:
                tiles[1] += CELLAR_TOP / TILE
        for point: Dictionary in checkpoints + items + enemies + signs + hidden + chests:
            point["position"][0] = chapter_x(point["position"][0])
            if key == "abyss" and point["position"][0] < ANATOMY_X:
                point["position"][1] += CELLAR_TOP
        for enemy: Dictionary in enemies:
            for limit in 2:
                enemy["patrol"][limit] = chapter_x(enemy["patrol"][limit])
        for route: Dictionary in routes:
            route["x"] = chapter_x(route["x"])
            if key == "abyss" and route["x"] < ANATOMY_X:
                route["floor"] += CELLAR_TOP
        _build_chapter_floors(row, floor_gap, width, chapter_floor, ground, passages)
        for passage: Dictionary in passages:
            var gap: Vector2 = passage["gap"]
            if gap != Vector2.ZERO:
                var x := gap.x - 34.0 if key == "mortal" else gap.y + 34.0
                signs.append(_label(int(x), chapter_floor - 55, "空格  跳过石台"))
        if key == "abyss":
            signs.append(_label(int(chapter_x(1248)) + 80, CELLAR_TOP + 166, "按住 A + W 攀墙"))
            ground.append_array([
                _rect(ANATOMY_X - TILE, -CELLAR_TOP, TILE, CELLAR_TOP * 2),
                _rect(ANATOMY_X, CELLAR_FLOOR, ANATOMY_WIDTH, FOUNDATION_DEPTH),
            ])
            checkpoints.append(_checkpoint("地窖灯火", ANATOMY_X + 390, CELLAR_FLOOR))
            var stairs := _passage_door(CELLAR_STAIRS_X, Vector2i(ANATOMY_X + 448, FLOOR),
                key, "W  返回解剖剧场", 96.0)
            stairs["floor"] = CELLAR_FLOOR
            routes.append(stairs)
    if key == "heaven":
        passage_barrier_x = TREASURY_DOOR_X
        var left := TREASURY_DOOR_X - PASSAGE_DOOR_OFFSET
        var right := TREASURY_DOOR_X + PASSAGE_DOOR_OFFSET
        routes.append(_passage_door(left, Vector2i(right, FLOOR), key, "W  前往侧窗廊", 96.0))
        routes.append(_passage_door(right, Vector2i(left, FLOOR), key, "W  返回赐器室", 96.0))
    elif key == "mortal":
        passage_barrier_x = THEATRE_THRESHOLD_X
        routes.append(_passage_door(THEATRE_ENTRY_X, THEATRE_STAGE_ARRIVAL, key, "W  进入大剧院", 171.0))
        routes.append(_passage_door(THEATRE_RETURN_X, Vector2i(THEATRE_ENTRY_X, FLOOR), key, "W  返回长街", 76.0))
        var main_curtain := _gate(THEATRE_MAIN_CURTAIN_X, THEATRE_STAGE.position.y, key, "", "W  拉开戏幕")
        main_curtain["theatre_curtain"] = true
        main_curtain["reach"] = 46.0
        routes.append(main_curtain)
        var stage_route := _curtain(THEATRE_STAGE_CURTAIN_X, 1, THEATRE_BACKSTAGE, "left", "W  从幕侧进入后台")
        stage_route["floor"] = THEATRE_STAGE.position.y
        stage_route["reach"] = 28.0
        routes.append(stage_route)
        if entry == "backstage_left":
            spawn = Vector2(THEATRE_STAGE_CURTAIN_X - CURTAIN_ARRIVAL_OFFSET,
                THEATRE_STAGE.position.y - CHECKPOINT_HEIGHT)
    return {
        "id": ID, "tilemap": SCENE_PATHS.get(key, SCENE), "section": key, "entry": entry, "realm": realm,
        "material": material, "art": art, "width": width, "height": height, "tile_size": TILE,
        "camera_bounds": [0, 0, width, CELLAR_BOTTOM if key == "abyss" else height], "spawn": [spawn.x, spawn.y],
        "side_bounds": Vector2(0, width),
        "passage_barrier_x": passage_barrier_x,
        "spiral": spiral,
        "fall_y": (CELLAR_BOTTOM if key == "abyss" else height) + 18,
        "ground": ground, "walls": walls, "checkpoints": checkpoints,
        "floor_gap": floor_gap, "passages": passages,
        "enemies": enemies, "items": items, "chests": chests, "signs": signs, "hidden_regions": hidden,
        "routes": routes, "ending": ending, "ending_message": ending_message,
    }


static func chapter_x(x: float) -> float:
    var room := clampi(floori(x / ROOM_WIDTH), 0, 3)
    return x + room * PASSAGE_WIDTH


static func _build_chapter_floors(row: Array, floor_gap: Vector2, width: int, floor_y: int,
        ground: Array, passages: Array) -> void:
    for index in row.size():
        var start := index * ROOM_STRIDE
        var end := start + ROOM_WIDTH
        if row[index] == "12":
            _banks(ground, start, width, Vector2(ANATOMY_SLAB.position.x, ANATOMY_SLAB.end.x), FLOOR)
        elif start < floor_gap.x and floor_gap.y < end:
            _banks(ground, start, end, floor_gap, floor_y)
        else:
            ground.append(_rect(start, floor_y, ROOM_WIDTH, FOUNDATION_DEPTH))
        if index == row.size() - 1:
            break
        var id := "%s_%s" % [row[index], row[index + 1]]
        var passage := {"id": id, "x": end, "floor": floor_y, "gap": Vector2.ZERO, "steps": []}
        var breach: Dictionary = BROKEN_PASSAGES.get(id, {})
        if breach.is_empty():
            ground.append(_rect(end, floor_y, PASSAGE_WIDTH, FOUNDATION_DEPTH))
        else:
            var gap: Vector2 = breach["gap"] + Vector2.ONE * end
            passage["gap"] = gap
            _banks(ground, end, end + PASSAGE_WIDTH, gap, floor_y)
            for step: Rect2i in breach["steps"]:
                var at := step.position + Vector2i(end, floor_y - FLOOR)
                var tiles := _rect(at.x, at.y, step.size.x, step.size.y)
                ground.append(tiles)
                passage["steps"].append(Rect2i(at, step.size))
        passages.append(passage)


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


static func _curtain(x: int, direction: int, target: String, entry: String, hint: String) -> Dictionary:
    var route := _gate(x, FLOOR, target, entry, hint, 68.0)
    route["walk_direction"] = direction
    return route


static func _label(x: int, y: int, title: String) -> Dictionary:
    return {"position": [x, y], "text": title}


static func _checkpoint(id: String, x: int, floor_y: int) -> Dictionary:
    return {"id": id, "position": [x, floor_y - CHECKPOINT_HEIGHT]}


static func _item(id: String, x: int, y: int) -> Dictionary:
    return {"ability": id, "id": id + "_unlock", "position": [x, y]}


static func _chest(x: int, y: int) -> Dictionary:
    return {"position": [x, y]}


static func _enemy(x: int, left: int, right: int) -> Dictionary:
    return {"type": "BasicEnemy", "position": [x, FLOOR - 20], "patrol": [left, right]}
