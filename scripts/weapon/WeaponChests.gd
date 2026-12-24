extends Node2D
## 箱子编号独立于坐标和出现顺序。调整摆放位置不会影响已经开过的箱子。
const BOX := preload("res://assets/weapons/reliquary.svg")
const MARK := preload("res://assets/weapons/chest_marker.svg")
const SITES := {
    "belfry_bridge": ["sky_belfry", Vector2(265,870), "钟楼石桥"],
    "belfry_top": ["sky_belfry", Vector2(426,465), "钟楼长廊"],
    "sky_passage": ["01", Vector2(496,304), "天界走廊"],
    "cloister": ["heaven", Vector2(939,288), "白石回廊"],
    "rose_crown": ["rose_gallery", Vector2(636,-136), "玫瑰高廊 · 冠梁"],
    "rain_lane": ["mortal", Vector2(105,288), "雨巷"],
    "behind_stage": ["06_07", Vector2(340,288), "剧院后台"],
    "clock": ["workshop", Vector2(110,288), "钟表工坊"],
    "clinic": ["clinic", Vector2(472,288), "诊所"],
    "abyss_gate": ["abyss", Vector2(535,640), "冥域赌坊"],
    "bridge": ["bridge_gate", Vector2(227,288), "桥外石阶"],
    "organ_loot": ["organ_vault", Vector2(861,160), "风琴密室"],
    "cargo_loot": ["sunken_hold", Vector2(861,160), "沉箱库"],
}
var journey
var boxes: Dictionary = {}


static func location(source: String) -> String:
    if source == "start":
        return "初始武器"
    return SITES[source][2] if SITES.has(source) else "旅途中获得"


func setup(owner_journey) -> void:
    journey = owner_journey
    name = "WeaponChests"
    z_as_relative = false
    z_index = 3
    texture_filter = TEXTURE_FILTER_NEAREST
    for key: String in SITES:
        var site: Array = SITES[key]
        if site[0] != journey.level.section:
            continue
        var chest := Sprite2D.new()
        chest.name = key
        chest.texture = BOX
        chest.hframes = 2
        chest.offset = Vector2(0, -20)
        chest.position = site[1]
        add_child(chest)
        var marker := Sprite2D.new()
        marker.name = "Marker"
        marker.texture = MARK
        marker.position.y = -44
        marker.z_index = 3
        chest.add_child(marker)
        boxes[key] = chest
        refresh(key)
    set_process(not boxes.is_empty())


func refresh(key: String) -> void:
    var chest: Sprite2D = boxes[key]
    var opened: bool = journey.book.armory.claimed(key)
    chest.frame = int(opened)
    chest.get_node("Marker").visible = not opened


func nearby() -> String:
    var actor = journey.actor
    if journey.foe or journey.rite >= 0 or journey.level.transferring or journey.level.finished \
            or journey.level._treasury_view or actor.health <= 0 or not actor.is_physics_processing() \
            or not actor.is_grounded():
        return ""
    for key: String in boxes:
        if key in journey.book.armory.salvaged:
            continue
        var offset: Vector2 = actor.position + Vector2(0, actor.body_half_height()) - boxes[key].position
        if absf(offset.x) <= 68 and absf(offset.y) < 12:
            return key
    return ""


func hint() -> String:
    var key := nearby()
    if key.is_empty():
        return ""
    return "F  查看已取武器" if key in journey.book.armory.sources else "F  开启武器宝箱"


func _process(_delta: float) -> void:
    for chest: Sprite2D in boxes.values():
        if chest.frame == 0:
            chest.get_node("Marker").position.y = -43 + roundf(2 * sin(journey.clock * 3.5))
