extends RefCounted
## Persistent, single-player adaptation of the original class and inventory economy.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Pool = preload("res://scripts/journey/Resources.gd")
const Weapons = preload("res://scripts/weapon/WeaponGenerator.gd")
const WeaponInventory = preload("res://scripts/weapon/WeaponInventory.gd")
const CRAFT_PATH := "res://config/craft_bench.json"
const TONIC := 2
var recipes: Array[Dictionary] = []
const RITES := [preload("res://progression/data/learn_mage.tres"),
    preload("res://progression/data/learn_ranger.tres"), preload("res://progression/data/sun_ascension.tres")]
const CLASSES := ["灵魂骑士", "法师", "游侠", "太阳神"]
const PHASES := ["清晨", "正午", "夜晚"]
const ARTIFACTS := {"03": "弦歌之冠", "08": "归人灯", "11": "裂日轮"}
const BOONS := {"03": "法力回复加快", "08": "生命上限 +1", "11": "职业攻击伤害 +1"}
# Room, witness, gaze, echo, resource. Order is the order of the route.
const RECORDS := {
    "01": ["静水铃", "三圣子", "我走过了本应溶解我的水。倒影还留在岸边。", "ore"],
    "02": ["缺窗之钥", "神之母的碎片", "三位圣子的名字念完了，第四扇窗依然透着风。", "herb"],
    "03": ["空座铭", "神器的意志", "十三座基座上，最干净的那一座刚刚失去了主人。", "wood"],
    "04": ["羽化剪", "被治愈者", "茧里的人喊着我的名字。那张空床也写着我的名字。", "herb"],
    "05": ["誓师钟舌", "留守的人", "冥神历一七三年，城邦第一次宣誓。领喊的人是我。", "wood"],
    "06": ["替身面具", "台下的观众", "戏班早已收好行囊。只有替身留在台上，等下一阵掌声。", "ore"],
    "07": ["第 37 号铭牌", "无人", "炉火熄了。第三十七号的图纸上，签的是我的名字。", "ore"],
    "08": ["稀释圣水", "你救过的人", "他们让我感谢神明。神明没有来，来的是你。", "herb"],
    "12": ["空罐标签", "玻璃后的你", "魔王找了三百年的王牌，隔着玻璃和我一同眨眼。", "wood"],
    "11": ["无名之铭", "裂缝另一侧", "他献出一半魔力。我献出了第三十七号的名字。", "ore"],
    "10": ["闸门钥", "看台上的人", "笼门的编号，和诊所的床号一模一样。", "herb"],
    "09": ["牙筹", "庄家", "庄家从不催促。只要我留在桌边，他就一直在赢。", "wood"],
}
const WAYPOINTS := {"sky_belfry":"云上钟楼", "01":"天界走廊", "heaven":"白石回廊",
    "mortal":"长街", "workshop":"钟表工坊", "clinic":"诊所", "abyss":"解剖剧场", "bridge_gate":"化神桥"}
var items := {}
var bag := {}
var records: Array = []
var visited: Array = []
var leaves: Array[int] = []
var concord := false
var prayer_wait := 0.0
var roles := [0]
var role := 0
var divine := false
var unbound := false
var period := 0
var coins := 15
var pool := Pool.new()
var cooldown := [0.0, 0.0, 0.0, 0.0, 0.0]
var guard := 0.0
var haste := 0.0
var weapon_seed: int
var armory := WeaponInventory.new()
var run_weapon: Weapons.Weapon:
    get:
        var index := armory.sources.find(WeaponInventory.START)
        return armory.weapons[index] if index >= 0 else null
# 战斗和生成各自使用独立的随机流，换房和读档都接着上次的暴击序列。
var combat_rng := RandomNumberGenerator.new()

# 快照优先。新局可用 -- --weapon-seed=123456 固定调试，0 也是有效种子。
func _resolve_weapon_seed(saved: Variant) -> int:
    if saved is String and saved.is_valid_int():
        return saved.to_int()
    if saved is int:
        return saved
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--weapon-seed="):
            var value := argument.trim_prefix("--weapon-seed=")
            if value.is_valid_int():
                return value.to_int()
    # 只在新局或首次迁移旧档时取系统分配的初始种子，生成过程不使用全局随机流。
    return RandomNumberGenerator.new().seed

func weapon_for_chest(chest_id: String) -> Weapons.Weapon:
    return Weapons.generate_for_chest(weapon_seed, chest_id)

func gallery_open() -> bool:
    return 0 in leaves

func destinations() -> Array:
    var ids := WAYPOINTS.keys()
    if gallery_open(): ids.append("ward")
    return ids

func _init() -> void:
    for row: Dictionary in Config.read("res://config/progression_items.json").items:
        items[row.id] = row
    for entry: Dictionary in Config.read(CRAFT_PATH).recipes:
        var recipe := entry.duplicate(true)
        if entry.has("source"):
            var resource = load(entry.source)
            if resource:
                recipe.product = resource.output_mark_id
                recipe.materials = resource.materials.duplicate()
        if not _valid_recipe(recipe):
            push_error("Invalid crafting recipe: " + str(entry))
            # Preserve journal indices even when a designer is mid-edit.
            if recipes.size() > TONIC:
                continue
            recipe = {"product":["mage_mark","ranger_mark","tonic"][recipes.size()],
                "materials":{}, "tag":"待校对", "description":"请检查配方配置。"}
        for key in recipe.materials:
            recipe.materials[key] = int(recipe.materials[key])
        recipes.append(recipe)
    pool.movement_stamina_drain = 9.0
    pool.stamina_regen = 14.0

func _valid_recipe(recipe: Dictionary) -> bool:
    if not items.has(recipe.get("product")) or not recipe.get("materials") is Dictionary:
        return false
    if recipe.materials.size() < 1 or recipe.materials.size() > 3 or recipe.product in recipe.materials:
        return false
    for id in recipe.materials:
        var count: Variant = recipe.materials[id]
        if not items.has(id) or not (count is int or count is float) or count < 1 or count > 99 or int(count) != count:
            return false
    return recipe.get("tag") is String and recipe.get("description") is String

func _number(raw: Variant, fallback: float, cap: float) -> float:
    if (raw is int or raw is float) and is_finite(float(raw)):
        return clampf(float(raw), 0.0, cap)
    return fallback

func restore(raw: Variant, section: String) -> void:
    var s: Dictionary = raw if raw is Dictionary else {}
    weapon_seed = _resolve_weapon_seed(s.get("weapon_seed"))
    armory.restore(s.get("armory"), Weapons.generate(weapon_seed), weapon_seed)
    combat_rng.seed = weapon_seed ^ 0x41B723F5
    var saved_rng: Variant = s.get("combat_rng")
    if saved_rng is String and saved_rng.is_valid_int():
        combat_rng.state = saved_rng.to_int()
    for key in items:
        var count: Variant = s.bag.get(key) if s.get("bag") is Dictionary else null
        bag[key] = int(_number(count, 1 if key == "tonic" else 0, 99))
    for key in RECORDS:
        if s.get("records") is Array and key in s.records:
            records.append(key)
    # Pre-journal saves had one-way exits and no list of visited areas.
    if s.get("leaves") is Array:
        for i in 6:
            if s.leaves.has(i) or s.leaves.has(float(i)): leaves.append(i)
    concord = leaves.size()==6 and s.get("concord")==true
    prayer_wait = _number(s.get("prayer_wait"),0,30)
    var legacy_route := ["sky_belfry","S3","01","heaven","church_attic","ward_loft","rose_gallery","S1","S4","mortal","06_07",
        "organ_vault","workshop","fly_loft","clinic","S2","abyss","bed_shaft","sunken_hold","return","bridge_gate","B2","E1","E2","E3"]
    for key in WAYPOINTS:
        var old_stop := not s.has("visited") and legacy_route.find(key) <= legacy_route.find(section)
        if old_stop or key == section or key == "sky_belfry" or (s.get("visited") is Array and key in s.visited):
            visited.append(key)
    # JSON numbers come back as floats. Normalize before using typed array lookups.
    if s.get("roles") is Array:
        for value in s.roles:
            if (value is float or value is int) and (value == 1 or value == 2) and int(value) not in roles:
                roles.append(int(value))
    role = int(_number(s.get("role"), 0, 2))
    if role not in roles:
        role = 0
    divine = s.get("divine") == true and roles.size() == 3
    unbound = s.get("unbound") == true and records.size() == RECORDS.size()
    period = int(_number(s.get("period"), 0, 41))
    coins = int(_number(s.get("coins"), 15, 99999))
    pool.stamina = _number(s.get("stamina"), 100, 100)
    pool.mana = _number(s.get("mana"), 100, 100)
    if s.get("cooldown") is Array:
        for i in mini(cooldown.size(), s.cooldown.size()):
            cooldown[i] = _number(s.cooldown[i], 0, 15)
    guard = _number(s.get("guard"), 0, 4)
    haste = _number(s.get("haste"), 0, 3)

func snapshot() -> Dictionary:
    # JSON 数字会转为浮点数，用十进制字符串保留完整的 64 位种子。
    return {"weapon_seed":str(weapon_seed), "combat_rng":str(combat_rng.state),
        "armory":armory.snapshot(),
        "bag":bag, "records":records, "visited":visited, "roles":roles, "role":role,
        "leaves":leaves, "concord":concord, "prayer_wait":prayer_wait,
        "divine":divine, "unbound":unbound, "period":period, "coins":coins, "stamina":pool.stamina, "mana":pool.mana,
        "cooldown":cooldown, "guard":guard, "haste":haste}.duplicate(true)

func day() -> int:
    return 1 + period / 3

func time_text() -> String:
    return "第 %d 日 · %s" % [day(), PHASES[period % 3]]

func bonus_health() -> int:
    return roles.size() - 1 + int("08" in records) + (2 if divine else 0)

func claim(id: String) -> bool:
    if id not in RECORDS or id in records:
        return false
    records.append(id)
    var material: String = RECORDS[id][3]
    bag[material] = mini(99, bag[material] + 6)
    coins += 10
    period = mini(41, period + 3)
    if id == "11":
        bag.sun_mark = 1
    return true

func craft_info(index: int) -> Dictionary:
    # Legacy callers indexed the two marks directly and fell back to tonic above them.
    if index < 0:
        return recipes[TONIC + index]
    return recipes[index if index < recipes.size() else TONIC]

func match_materials(amounts: Dictionary) -> int:
    if not amounts.is_empty():
        for i in recipes.size():
            if recipes[i].materials == amounts:
                return i
    return -1

func craft_error(index: int) -> String:
    var recipe := craft_info(index)
    var product: String = recipe.product
    if recipe.materials.is_empty():
        return "配方配置有误。"
    var role_id := index + 1 if index < 0 else int(recipe.get("role",-1))
    if recipe.has("role") and (role_id in roles or bag[product] > 0):
        return "已持有该印记或已完成仪式。"
    if bag[product] >= 99:
        return "背包已满。"
    var materials: Dictionary = recipe.materials
    for key in materials:
        if bag[key] < materials[key]:
            return "缺少%s × %d" % [items[key].name, materials[key] - bag[key]]
    return ""

# Direct callers deliver to the bag. The paused bench can hold one result until pickup.
func craft(index: int, destination: Dictionary = bag) -> String:
    var error := craft_error(index)
    if not error.is_empty():
        return error
    var recipe := craft_info(index)
    var product: String = recipe.product
    for key in recipe.materials:
        bag[key] -= recipe.materials[key]
    destination[product] = destination.get(product,0) + 1
    return "制成了%s" % items[product].name

func trade(id: String, buy: bool) -> String:
    if not items.has(id) or not items[id].is_tradeable:
        return "印记无法交易。"
    var price := int(items[id].base_value)
    if buy:
        if coins < price or bag[id] >= 99:
            return "银币不足或背包已满。"
        coins -= price
        bag[id] += 1
    else:
        if bag[id] < 1:
            return "没有可出售的物品。"
        coins += price / 2
        bag[id] -= 1
    return "购入%s" % items[id].name if buy else "售出%s" % items[id].name

func ritual_error(index: int) -> String:
    var rite = RITES[index]
    if index + 1 in roles or (index == 2 and divine):
        return "这场仪式已经完成。"
    if index == 2 and roles.size() < 3:
        return "先掌握骑士、法师、游侠三个职业。"
    if bag[rite.required_mark_id] < 1:
        return "需%s" % items[rite.required_mark_id].name
    if day() < rite.start_day or day() > rite.end_day:
        return "第 12 至 14 日夜晚可成神。"
    if period % 3 != 2:
        return "先在此处休息至夜晚。"
    return ""

func complete_rite(index: int) -> bool:
    if not ritual_error(index).is_empty():
        return false
    bag[RITES[index].required_mark_id] -= 1
    if index == 2:
        divine = true
    else:
        role = index + 1
        roles.append(role)
    return true
