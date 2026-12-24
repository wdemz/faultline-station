extends RefCounted
## 武器以来源区分，避免两把同类型、同品质武器相互覆盖。背包顺序即获取顺序。
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const Affix = preload("res://scripts/weapon/AffixData.gd")
const START := "start"
const STATS := ["attack", "attack_speed", "crit_rate"]
enum Work { NONE, UPGRADE, REROLL, SALVAGE }
const REROLL_COST := 2
const ELEMENT_SLOT := -1

var weapons: Array[Weapon] = []
var sources: Array[String] = []
var equipped := 0
var crystals := 0
# 分解后来源仍被占用，包含已分解的初始武器。
var salvaged: Array[String] = []


func current() -> Weapon:
    return weapons[equipped]


func claimed(source: String) -> bool:
    return source in sources or source in salvaged


func add(source: String, weapon: Weapon) -> bool:
    if source.is_empty() or claimed(source) or weapon == null:
        return false
    weapons.append(weapon)
    sources.append(source)
    return true


func select(index: int) -> bool:
    if index < 0 or index >= weapons.size() or index == equipped:
        return false
    equipped = index
    return true


static func salvage_yield(w: Weapon) -> int:
    # 普通至传说返还 3 / 5 / 7 / 9 / 11 枚，另返还一半强化投入，向下取整。
    var spent := 0
    for i in w.enhancement:
        spent += Weapon.UPGRADE_COSTS[i]
    return 1 + 2 * w.rarity + floori(spent * 0.5)


static func upgrade_preview(w: Weapon) -> Weapon:
    if w.enhancement >= Weapon.UPGRADE_COSTS.size():
        return null
    var next := w.duplicate() as Weapon
    next.enhancement += 1
    return next


func blocked(index: int, work: Work, slot := 0) -> String:
    if index < 0 or index >= weapons.size():
        return "武器不存在"
    var w := weapons[index]
    match work:
        Work.UPGRADE:
            if w.enhancement >= Weapon.UPGRADE_COSTS.size():
                return "已强化至满级"
            if crystals < Weapon.UPGRADE_COSTS[w.enhancement]:
                return "锻晶不足，请分解武器"
        Work.REROLL:
            if slot != ELEMENT_SLOT and (slot < 0 or slot >= w.affixes.size()):
                return "请选择词条"
            if crystals < REROLL_COST:
                return "锻晶不足，请分解武器"
        Work.SALVAGE:
            if index == equipped or weapons.size() <= 1:
                return "请先装备其他武器"
        _:
            return "请选择操作"
    return ""


func forge(index: int, work: Work, slot := 0) -> bool:
    if not blocked(index, work, slot).is_empty():
        return false
    var w := weapons[index]
    match work:
        Work.UPGRADE:
            weapons[index] = upgrade_preview(w)
            crystals -= Weapon.UPGRADE_COSTS[w.enhancement]
        Work.REROLL:
            var next := w.duplicate() as Weapon
            if slot == ELEMENT_SLOT:
                next.element = Generator.reroll_element(w)
                next.element_rerolls += 1
            else:
                var affix := Generator.reroll_affix(w, slot)
                if affix == null:
                    return false
                next.affixes = w.affixes.duplicate()
                next.affixes[slot] = affix
                next.rerolls += 1
            weapons[index] = next
            crystals -= REROLL_COST
        Work.SALVAGE:
            crystals += salvage_yield(w)
            salvaged.append(sources[index])
            sources.remove_at(index)
            weapons.remove_at(index)
            if index < equipped:
                equipped -= 1
    return true


func snapshot() -> Dictionary:
    # 保存基础数值和强化等级，避免每次读档重复叠加强化。
    var rows: Array[Dictionary] = []
    for i in weapons.size():
        var w := weapons[i]
        var affixes: Array[Dictionary] = []
        for a: Affix in w.affixes:
            affixes.append({"id":a.id, "name":a.name_cn, "stat":a.stat_key, "value":a.value,
                "min":a.value_range.x, "max":a.value_range.y, "weight":a.rarity_weight})
        rows.append({"source":sources[i], "id":w.id, "type":w.base_type, "rarity":w.rarity,
            "enhancement":w.enhancement, "rerolls":w.rerolls,
            "element":w.element, "element_rerolls":w.element_rerolls,
            "stats":w.base_stats.duplicate(), "parts":w.sprite_parts.duplicate(), "affixes":affixes})
    return {"items":rows, "equipped":sources[equipped], "crystals":crystals, "salvaged":salvaged.duplicate()}


func restore(raw: Variant, starter: Weapon, run_seed: int) -> void:
    weapons.clear()
    sources.clear()
    equipped = 0
    crystals = 0
    salvaged.clear()
    add(START, starter)
    # 旧档仅有 weapon_seed，沿用之前的开局武器。
    if not raw is Dictionary or not raw.get("items") is Array:
        return
    if _integer(raw.get("crystals"), 999999):
        crystals = int(raw.crystals)
    if raw.get("salvaged") is Array:
        for key: Variant in raw.salvaged:
            if key is String and not key.is_empty() and key not in salvaged:
                salvaged.append(key)
    var restored_start := false
    for row: Variant in raw.items:
        if not row is Dictionary or not row.get("source") is String:
            continue
        var source: String = row.source
        if source == START:
            if not restored_start:
                var saved := _read(row)
                if saved != null:
                    weapons[0] = saved
                    restored_start = true
        elif not source.is_empty() and not claimed(source):
            var saved := _read(row)
            # 单条记录残缺时只修复该来源，不重新开放宝箱。
            add(source, saved if saved else Generator.generate_for_chest(run_seed, source))
    if START in salvaged:
        if weapons.size() > 1:
            weapons.remove_at(0)
            sources.remove_at(0)
        else:
            # 异常存档不可让角色空手。
            salvaged.erase(START)
    if raw.get("equipped") is String:
        equipped = maxi(0, sources.find(raw.equipped))


static func _number(value: Variant) -> bool:
    return (value is int or value is float) and is_finite(float(value)) and value >= 0


static func _integer(value: Variant, limit: int) -> bool:
    return _number(value) and value <= limit and int(value) == value


static func _read(row: Dictionary) -> Weapon:
    if not row.get("id") is String or row.id.is_empty() or not _integer(row.get("type"), 4) \
            or not _integer(row.get("rarity"), 5) or row.rarity < 1 or not row.get("stats") is Dictionary \
            or not row.get("parts") is Dictionary or not row.get("affixes") is Array \
            or row.affixes.size() != int(row.rarity) - 1:
        return null
    var w := Weapon.new()
    w.id = row.id
    if _integer(row.get("element"), Weapon.Element.size()-1):
        w.element = int(row.element) as Weapon.Element
    else:
        # 第六步及更早存档仅补齐元素，已保存的重铸结果与强化等级照常读取。
        var seed_text := w.id.trim_prefix("WEAPON_")
        w.element = Generator.generate(seed_text.to_int() if seed_text.is_valid_int() else w.id.hash()).element
    if _integer(row.get("element_rerolls"), 999999):
        w.element_rerolls = int(row.element_rerolls)
    w.base_type = int(row.type) as Weapon.WeaponType
    w.rarity = int(row.rarity)
    if _integer(row.get("enhancement"), Weapon.UPGRADE_COSTS.size()):
        w.enhancement = int(row.enhancement)
    if _integer(row.get("rerolls"), 999999):
        w.rerolls = int(row.rerolls)
    for stat: String in STATS:
        if not _number(row.stats.get(stat)):
            return null
        w.base_stats[stat] = float(row.stats[stat])
    if w.base_stats.attack_speed <= 0 or w.base_stats.crit_rate > 1:
        return null
    for slot: String in Generator.SLOTS:
        var limits: Array = Generator.PART_MIN_RARITY[slot]
        if not _integer(row.parts.get(slot), limits.size() - 1) or limits[int(row.parts[slot])] > w.rarity:
            return null
        w.sprite_parts[slot] = int(row.parts[slot])
    var seen := {}
    for entry: Variant in row.affixes:
        if not entry is Dictionary or not entry.get("id") is String or entry.id in seen \
                or not entry.get("name") is String or entry.get("stat") not in STATS \
                or not _number(entry.get("value")) or not _number(entry.get("min")) \
                or not _number(entry.get("max")) or not _number(entry.get("weight")):
            return null
        var a := Affix.new()
        a.id = entry.id
        a.name_cn = entry.name
        a.stat_key = entry.stat
        a.value = float(entry.value)
        a.value_range = Vector2(entry.min, entry.max)
        a.rarity_weight = int(entry.weight)
        w.affixes.append(a)
        seen[a.id] = true
    return w
