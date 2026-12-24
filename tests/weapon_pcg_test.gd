extends SceneTree
## godot --headless --path . --script res://tests/weapon_pcg_test.gd
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        if failures <= 8:
            push_error(label)


func signature(weapon: Weapon) -> Array:
    var data := [weapon.id, weapon.base_type, weapon.rarity, weapon.base_stats, weapon.sprite_parts, weapon.element]
    for affix in weapon.affixes:
        data.append([affix.id, affix.stat_key, affix.value])
    return data


func _initialize() -> void:
    var counts := [0, 0, 0, 0, 0]
    var combinations := {}
    for n: int in range(-5000, 5000):
        var w := Generator.generate(n)
        var copy := Generator.generate(n)
        check(signature(w) == signature(copy), "相同种子复现失败 %d" % n)
        counts[w.rarity - 1] += 1
        combinations[Vector2i(w.base_type,w.element)] = true
        check(Generator.reroll_element(w) != w.element and Generator.reroll_element(w) == Generator.reroll_element(copy), "元素重铸复现")
        check(w.affixes.size() == w.rarity - 1, "词条数量")
        var used := {}
        var original := w.base_stats.duplicate()
        var expected := original.duplicate()
        for i: int in w.affixes.size():
            var affix := w.affixes[i]
            check(affix != copy.affixes[i] and not used.has(affix.id), "重复或共享词条")
            used[affix.id] = true
            var scale: float = Generator.AFFIX_SCALE[w.rarity - 1]
            check(affix.value >= affix.value_range.x * scale and
                affix.value <= affix.value_range.y * scale, "词条范围")
            expected[affix.stat_key] += affix.value
        check(w.get_final_stats() == expected and w.base_stats == original, "最终属性")
        for slot: String in Generator.SLOTS:
            var column: int = w.sprite_parts[slot]
            check(Generator.PART_MIN_RARITY[slot][column] <= w.rarity, "越级部件")
    check(counts.min() > 0, "稀有度覆盖")
    check(combinations.size() == 25, "武器与元素组合")
    print("rarity counts: ", counts, " sample: ", signature(Generator.generate(123456)))
    var first := Generator.generate_for_chest(0, "heaven/01")
    var other := Generator.generate_for_chest(0, "heaven/02")
    check(first.id != other.id and signature(first) == signature(
        Generator.generate_for_chest(0, "heaven/01")), "宝箱独立性")
    for kind: int in Weapon.WeaponType.size():
        var w := Weapon.new()
        w.base_type = kind as Weapon.WeaponType
        w.rarity = 5
        for index: int in 125:
            w.sprite_parts = {"blade": index % 5, "guard": (index / 5) % 5, "grip": index / 25}
            var node := Generator.build_sprite(w)
            if node == null:
                check(false, "缺失图集")
                break
            check(node.get_child_count() == 3, "精灵数量")
            for sprite: Sprite2D in node.get_children():
                var slot := String(sprite.name).to_lower()
                var part := sprite.texture as AtlasTexture
                check(part.get_size() == Vector2(32, 32) and
                    part.region.position == Vector2(w.sprite_parts[slot], Generator.SLOTS.find(slot)) * 32
                    and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "部件区域或过滤模式")
            node.free()
    print("10000 seeds / 625 combinations, failures: ", failures)
    quit(int(failures > 0))
