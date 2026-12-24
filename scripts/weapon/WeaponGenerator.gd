class_name WeaponGenerator
extends RefCounted
## 一把武器只使用一个局部 RNG。保持模板顺序和抽取顺序稳定，避免其他系统干扰复现。

const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const Affix = preload("res://scripts/weapon/AffixData.gd")
const Type = Weapon.WeaponType

# 下标 0～4 对应普通、优秀、稀有、史诗、传说。权重不要求总和为 100。
const RARITY_WEIGHTS: Array[int] = [50, 28, 15, 6, 1]
const ATTACK_SCALE := [1.0, 1.10, 1.25, 1.45, 1.70]
const AFFIX_SCALE := [1.0, 1.10, 1.25, 1.50, 2.00]
const BASE_STATS := {
    Type.SWORD:  {"attack": 12.0, "attack_speed": 1.20, "crit_rate": 0.05},
    Type.AXE:    {"attack": 20.0, "attack_speed": 0.75, "crit_rate": 0.05},
    Type.BOW:    {"attack": 10.0, "attack_speed": 1.30, "crit_rate": 0.10},
    Type.STAFF:  {"attack": 16.0, "attack_speed": 0.90, "crit_rate": 0.08},
    Type.DAGGER: {"attack":  7.0, "attack_speed": 1.80, "crit_rate": 0.15},
}

# 每行依次为唯一 ID、中文名、属性、基础区间、抽取权重、最低稀有度。
const AFFIX_POOL := [
    ["sharp",   "锋利", "attack",       Vector2(3, 8),       100, 2],
    ["heavy",   "厚重", "attack",       Vector2(5, 12),       60, 2],
    ["swift",   "迅捷", "attack_speed", Vector2(0.05, 0.15),  90, 2],
    ["frenzy",  "狂热", "attack_speed", Vector2(0.10, 0.25),  40, 3],
    ["precise", "精准", "crit_rate",    Vector2(0.02, 0.05),  80, 2],
    ["deadly",  "致命", "crit_rate",    Vector2(0.05, 0.10),  30, 3],
    ["brutal",  "残暴", "attack",       Vector2(10, 20),      20, 4],
    ["fatal",   "绝杀", "crit_rate",    Vector2(0.08, 0.15),  10, 5],
]

# 每张预制透明图集每格 32×32。行序为刃、护手、柄，列号就是部件编号。
# 每一列的最低稀有度可独立调整。弓的三个槽位分别对应弓臂、弦饰和握把。
const PART_SHEETS := {
    Type.SWORD: "res://assets/weapons/sword.svg",
    Type.AXE: "res://assets/weapons/axe.svg",
    Type.BOW: "res://assets/weapons/bow.svg",
    Type.STAFF: "res://assets/weapons/staff.svg",
    Type.DAGGER: "res://assets/weapons/dagger.svg",
}
const CELL := 32
const SLOTS := ["blade", "guard", "grip"]
const PART_MIN_RARITY := {
    "blade": [1, 2, 3, 4, 5],
    "guard": [1, 2, 3, 4, 5],
    "grip":  [1, 2, 3, 4, 5],
}


static func generate(seed_value: int) -> Weapon:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var weapon := Weapon.new()
    weapon.id = "WEAPON_" + str(seed_value)
    weapon.base_type = rng.randi_range(0, Type.size() - 1) as Weapon.WeaponType
    weapon.rarity = _weighted_pick(RARITY_WEIGHTS, rng) + 1
    if weapon.rarity == 0:
        push_error("武器稀有度至少需要一个正权重。")
        return null
    weapon.base_stats = _generate_base_stats(weapon.base_type, weapon.rarity, rng)
    weapon.affixes = _generate_affixes(weapon.rarity, rng, weapon.rarity - 1)
    if weapon.affixes.size() != weapon.rarity - 1:
        return null
    weapon.sprite_parts = _generate_sprite_parts(weapon.rarity, rng)
    if weapon.sprite_parts.is_empty():
        return null
    # 最后再抽元素，旧种子生成的武器、部件和数值词条保持不变。
    weapon.element = rng.randi_range(0, Weapon.Element.size() - 1) as Weapon.Element
    return weapon


static func generate_for_chest(run_seed: int, chest_id: String) -> Weapon:
    # 宝箱使用跨地图稳定的 ID。开箱顺序不会改变对应武器，也不消耗其他随机流。
    if chest_id.is_empty():
        push_error("宝箱 ID 不能为空。")
        return null
    var key := str(run_seed) + "/chest/" + chest_id
    var chest_seed := (key.hash() << 32) | key.reverse().hash()
    return generate(chest_seed)


static func _weighted_pick(weights: Array[int], rng: RandomNumberGenerator) -> int:
    var total := 0
    for weight: int in weights:
        total += maxi(0, weight)
    if total == 0:
        return -1
    var ticket := rng.randi_range(0, total - 1)
    for index: int in weights.size():
        ticket -= maxi(0, weights[index])
        if ticket < 0:
            return index
    return -1


static func _generate_base_stats(kind: Weapon.WeaponType, rarity: int,
        rng: RandomNumberGenerator) -> Dictionary:
    var stats: Dictionary = BASE_STATS[kind].duplicate()
    var power: float = stats["attack"] * ATTACK_SCALE[rarity - 1]
    stats["attack"] = snappedf(power * rng.randf_range(0.9, 1.1), 0.01)
    return stats


static func reroll_element(weapon: Weapon) -> Weapon.Element:
    var key := "%s/element/%d" % [weapon.id, weapon.element_rerolls]
    var rng := RandomNumberGenerator.new()
    rng.seed = (key.hash() << 32) | key.reverse().hash()
    # 跳过当前元素，且不消耗普通重铸或战斗的随机序列。
    var roll := rng.randi_range(0, Weapon.Element.size() - 2)
    return (roll + int(roll >= weapon.element)) as Weapon.Element


static func reroll_affix(weapon: Weapon, slot: int) -> Affix:
    # 同一把武器、相同重铸次数与槽位可复现。预览和取消不推进随机序列。
    if slot < 0 or slot >= weapon.affixes.size():
        return null
    var key := "%s/forge/%d/%d" % [weapon.id, weapon.rerolls, slot]
    var rng := RandomNumberGenerator.new()
    rng.seed = (key.hash() << 32) | key.reverse().hash()
    var excluded := {}
    for a in weapon.affixes:
        excluded[a.id] = true
    var result := _generate_affixes(weapon.rarity, rng, 1, excluded)
    return null if result.is_empty() else result[0]


static func _generate_affixes(rarity: int, rng: RandomNumberGenerator, count: int,
        excluded: Dictionary = {}) -> Array[Affix]:
    var result: Array[Affix] = []
    if rarity == 1:
        return result
    var candidates: Array[Array] = []
    var weights: Array[int] = []
    var ids: Dictionary = excluded.duplicate()
    for row: Array in AFFIX_POOL:
        if row[5] <= rarity and row[4] > 0 and not ids.has(row[0]):
            candidates.append(row)
            weights.append(row[4])
            ids[row[0]] = true
    if candidates.size() < count:
        push_error("稀有度 %d 的可选词条数量不足。" % rarity)
        return result
    for i: int in range(count):
        var index := _weighted_pick(weights, rng)
        var row := candidates[index]
        # 无放回抽取，只修改本次候选数组。
        candidates.remove_at(index)
        weights.remove_at(index)
        var affix := Affix.new()
        affix.id = row[0]
        affix.name_cn = row[1]
        affix.stat_key = row[2]
        affix.value_range = row[3]
        affix.rarity_weight = row[4]
        var scale: float = AFFIX_SCALE[rarity - 1]
        var low := affix.value_range.x * scale
        var high := affix.value_range.y * scale
        affix.value = clampf(snappedf(rng.randf_range(low, high), 0.0001), low, high)
        result.append(affix)
    return result


static func _generate_sprite_parts(rarity: int, rng: RandomNumberGenerator) -> Dictionary:
    var parts: Dictionary = {}
    for slot: String in SLOTS:
        var limits: Array = PART_MIN_RARITY[slot]
        var unlocked: Array[int] = []
        for index: int in limits.size():
            if limits[index] <= rarity:
                unlocked.append(index)
        if unlocked.is_empty():
            push_error("武器槽位 %s 没有已解锁的部件。" % slot)
            return {}
        parts[slot] = unlocked[rng.randi_range(0, unlocked.size() - 1)]
    return parts


static func build_sprite(weapon: Weapon) -> Node2D:
    # 按需读取导入后的 Texture2D，三个精灵共用原图，不绘制或改色。
    if weapon == null or not PART_SHEETS.has(weapon.base_type):
        return null
    var path: String = PART_SHEETS[weapon.base_type]
    var sheet := load(path) as Texture2D
    if sheet == null or sheet.get_height() < CELL * SLOTS.size():
        push_error("武器图集缺失或尺寸不正确：" + path)
        return null
    var visual := Node2D.new()
    visual.name = "WeaponVisual"
    # 弓臂贯穿握把，握把应盖在弓臂前方；其余武器由刃部覆盖柄的接缝。
    var layers: Array = ["blade", "grip", "guard"] if weapon.base_type == Type.BOW else ["grip", "blade", "guard"]
    for slot: String in layers:
        var column: int = weapon.sprite_parts.get(slot, -1)
        if column < 0 or (column + 1) * CELL > sheet.get_width():
            visual.free()
            push_error("武器部件编号越界：" + slot)
            return null
        var part := AtlasTexture.new()
        part.atlas = sheet
        part.region = Rect2(column * CELL, SLOTS.find(slot) * CELL, CELL, CELL)
        part.filter_clip = true
        var sprite := Sprite2D.new()
        sprite.name = slot.capitalize()
        sprite.texture = part
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        sprite.z_index = visual.get_child_count()
        visual.add_child(sprite)
    return visual
