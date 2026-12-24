extends RefCounted
## 武器动作参数。长度单位是关卡像素，攻速词条在动作倍率之后生效。
const Type = preload("res://scripts/weapon/WeaponData.gd").WeaponType
const CLIPS := [&"axe_chop", &"axe_sweep", &"bow_shot", &"staff_cast", &"dagger_jab",
    &"dagger_cross", &"axe_air", &"bow_air", &"staff_air", &"dagger_air"]
const PROFILES := {
    Type.SWORD:  {"reach":120, "height":68, "tempo":1.00, "contact":0.52, "stride":0.24},
    Type.AXE:    {"reach":102, "height":94, "tempo":1.08, "contact":0.63, "stride":0.11},
    Type.DAGGER: {"reach":72,  "height":44, "tempo":0.78, "contact":0.35, "stride":0.62},
    Type.BOW:    {"reach":480, "height":4,  "tempo":1.18, "contact":0.62, "stride":0.38},
    Type.STAFF:  {"reach":340, "height":14, "tempo":1.05, "contact":0.56, "stride":0.23},
}


static func ranged(kind: int) -> bool:
    return kind == Type.BOW or kind == Type.STAFF


static func motion(kind: int, clip: StringName) -> StringName:
    var air := clip == &"air_attack"
    var alternate := clip in [&"rising_cut", &"cleave", &"chain_2", &"chain_4"]
    match kind:
        Type.AXE: return &"axe_air" if air else (&"axe_sweep" if alternate else &"axe_chop")
        Type.DAGGER: return &"dagger_air" if air else (&"dagger_cross" if alternate else &"dagger_jab")
        Type.BOW: return &"bow_air" if air else &"bow_shot"
        Type.STAFF: return &"staff_air" if air else &"staff_cast"
    return &""
