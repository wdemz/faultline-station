class_name WeaponData
extends Resource
## 只保存武器数据。外观记录部件编号，不依赖场景树或贴图的加载时机。

const Affix = preload("res://scripts/weapon/AffixData.gd")
enum WeaponType { SWORD, AXE, BOW, STAFF, DAGGER }
enum Element { FIRE, FROST, LIGHTNING, POISON, BLOOD }
const ELEMENT_NAMES := ["火焰", "冰霜", "雷电", "毒素", "鲜血"]
const EFFECT_NAMES := ["灼烧", "减速", "连锁", "中毒", "吸血"]
const COLORS := [Color("#ff9952"), Color("#7ae6ff"), Color("#ffdf69"), Color("#a3ec70"), Color("#ff7191")]
const FIRE_INTERVAL := 0.8
const POISON_INTERVAL := 1.2
const SLOW_SECONDS := 2.5
const CHAIN_RANGE := 160.0
const CHAIN_HOPS := 2

const TYPE_NAMES := ["单手剑", "战斧", "弓", "法杖", "匕首"]
const RARITY_NAMES := ["普通", "优秀", "稀有", "史诗", "传说"]
# 每级对应主角一个基础伤害单位，低攻击武器也能在整数伤害中体现提升。
const ATTACK_PER_LEVEL := 12.0
const UPGRADE_COSTS := [2, 3, 4, 5, 6]

@export var id: String = ""
@export var base_type: WeaponType = WeaponType.SWORD
@export_range(1, 5, 1) var rarity: int = 1
## 攻击速度按次/秒计，暴击率 0.05 表示 5%。
@export var base_stats: Dictionary = {"attack": 0.0, "attack_speed": 0.0, "crit_rate": 0.0}
@export var affixes: Array[Affix] = []
@export var sprite_parts: Dictionary = {"blade": 0, "guard": 0, "grip": 0}
@export var enhancement := 0
@export var rerolls := 0
## 元素特效独立于普通数值词条，不占用稀有度对应的槽位。
@export var element: Element = Element.FIRE
@export var element_rerolls := 0


func element_power() -> int:
    # 火、毒按跳数，冰、血按百分比，雷按每次伤害。界面和命中使用同一个值。
    match element:
        Element.FIRE: return 2 + enhancement
        Element.FROST: return 30 + 5 * enhancement
        Element.LIGHTNING: return 1 + enhancement
        Element.POISON: return 4 + enhancement
        Element.BLOOD: return 10 + 2 * enhancement
    return 0


func effect_text() -> String:
    var power := element_power()
    match element:
        Element.FIRE: return "灼烧 %d 次" % power
        Element.FROST: return "减速 %d%%" % power
        Element.LIGHTNING: return "连锁 %d 伤害" % power
        Element.POISON: return "中毒 %d 次" % power
        Element.BLOOD: return "吸血 %d%%" % power
    return ""


func effect_detail() -> String:
    match element:
        Element.FIRE: return "每 %.1f 秒灼烧 1 点，命中刷新" % FIRE_INTERVAL
        Element.FROST: return "移动与出招减速，持续 %.1f 秒" % SLOW_SECONDS
        Element.LIGHTNING: return "连跳 %d 次，单体追加落雷" % CHAIN_HOPS
        Element.POISON: return "每 %.1f 秒毒伤 1 点，命中刷新" % POISON_INTERVAL
        Element.BLOOD: return "按实际伤害回复，每击至多 1 点"
    return ""


func get_final_stats() -> Dictionary:
    # 只在副本上累加，反复读取不会改变基础属性。
    var stats := base_stats.duplicate()
    for affix: Affix in affixes:
        if affix != null and stats.has(affix.stat_key):
            stats[affix.stat_key] = float(stats[affix.stat_key]) + affix.value
    stats.attack += enhancement * ATTACK_PER_LEVEL
    stats["crit_rate"] = clampf(stats["crit_rate"], 0.0, 1.0)
    return stats


func get_type_name() -> String:
    return TYPE_NAMES[base_type]


func display_name() -> String:
    return get_type_name() + (" +%d" % enhancement if enhancement else "")


func get_rarity_name() -> String:
    return RARITY_NAMES[rarity - 1]
