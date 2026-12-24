extends "res://tests/weapon_inventory_test.gd"
## --fixed-fps 60 --script res://tests/weapon_forge_test.gd [-- --capture]
const Inventory = preload("res://scripts/weapon/WeaponInventory.gd")
const Work = Inventory.Work

class Unwritable extends MemorySave:
    func write(_state: Dictionary) -> Error:
        return ERR_CANT_CREATE


func rules() -> void:
    var bag := Inventory.new()
    var start := Generator.generate(1922)
    bag.restore(null, start, 1922)
    check(not bag.forge(0,Work.SALVAGE) and not bag.forge(0,Work.UPGRADE), "保护装备和余额")
    var chest := Generator.generate_for_chest(1922,"belfry_bridge")
    bag.add("belfry_bridge", chest)
    bag.crystals = 20
    for i in 5:
        check(bag.forge(1,Work.UPGRADE), "可强化未装备武器")
    check(bag.current() == start and bag.crystals == 0 and bag.weapons[1].enhancement == 5, "满级消耗")
    check(is_equal_approx(bag.weapons[1].get_final_stats().attack, chest.get_final_stats().attack + 60.0), "固定强化加成")
    bag.crystals = 12
    check(not bag.forge(1,Work.UPGRADE) and bag.crystals == 12, "不超出上限")
    check(bag.forge(1,Work.SALVAGE) and bag.crystals == 33, "分解返还一半强化投入")
    check(not bag.add("belfry_bridge",chest), "已分解来源不可再次加入")
    var ordinary := Generator.generate(123456)
    bag.add("ordinary",ordinary)
    check(not bag.forge(1,Work.REROLL) and bag.crystals == 33, "普通武器不可重铸")
    # 保存前后的重铸结果可复现，且各稀有度都不与其他槽重复。
    var covered := {}
    for n in 3000:
        var w := Generator.generate(n)
        if w.rarity == 1 or w.rarity in covered:
            continue
        covered[w.rarity] = true
        for i in w.affixes.size():
            var a := Generator.reroll_affix(w,i)
            var b := Generator.reroll_affix(w,i)
            check(a.id == b.id and a.value == b.value,"重铸种子")
            for prev in w.affixes:
                check(prev.id != a.id, "不得重复词条")
        if covered.size() == 4: break
    check(covered.size() == 4, "覆盖全部可重铸稀有度")


func run() -> void:
    rules()
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("sky_belfry", {"journey":{"weapon_seed":"1922"}})
    await frames(10)
    var bag = j.book.armory
    var panel = j.menu.weapon_panel
    await tap(KEY_F)
    var opened: Dictionary = saves.latest.duplicate(true)
    await tap(KEY_X)
    await picture("forge-salvage")
    await tap(KEY_ESCAPE)
    check(paused and bag.crystals == 0 and bag.weapons.size() == 2, "取消分解")
    await tap(KEY_E)
    var original: int = j.actor.attack_damage()
    var initial: Dictionary = saves.latest.duplicate(true)
    await tap(KEY_X)
    await tap(KEY_E)
    check(bag.weapons.size() == 2 and bag.crystals == 0,"禁止分解装备")
    await tap(KEY_ESCAPE)
    await tap(KEY_W)
    click(panel.tool_box(Work.SALVAGE).get_center())
    click(panel.CONFIRM.get_center())
    check(bag.crystals == 9 and bag.equipped == 0 and bag.weapons.size() == 1, "分解初始武器并移动装备索引")
    check(j.book.run_weapon == null and bag.current() == j.actor.equipped_weapon, "装备保持")
    var rng_state: int = j.book.combat_rng.state
    await tap(KEY_U)
    await picture("forge-upgrade")
    await tap(KEY_E)
    check(bag.crystals == 7 and bag.current().enhancement == 1, "强化消耗")
    check(j.actor.attack_damage() == original+1 and j.actor.equipped_weapon == bag.current(), "即时战斗更新")
    var upgraded: Dictionary = saves.latest.duplicate(true)
    var prev = bag.current()
    await tap(KEY_R)
    await tap(KEY_S)
    check(panel.slot == 1, "键盘选择词条")
    click(panel.affix_box(2).get_center())
    check(panel.slot == 2, "点击词条")
    await picture("forge-reroll")
    click(panel.CONFIRM.get_center())
    await picture("forge-result")
    var w = bag.current()
    check(bag.crystals == 5 and w.rerolls == 1 and w.enhancement == 1, "重铸消耗")
    check(w.affixes[2].id != prev.affixes[2].id and w.sprite_parts == prev.sprite_parts, "词条替换与外观")
    for i in [0,1,3]:
        check(w.affixes[i].id == prev.affixes[i].id and w.affixes[i].value == prev.affixes[i].value, "保留其余词条")
    check(j.book.combat_rng.state == rng_state, "锻造不影响战斗随机数")
    var state: Dictionary = saves.latest.duplicate(true)
    var expected := Generator.reroll_affix(w, 0)
    await tap(KEY_O)
    for snapshot: Dictionary in [initial, upgraded, state]:
        await check_hit(snapshot)
    var next := Generator.reroll_affix(j.book.armory.current(),0)
    check(next.value == expected.value and next.id == expected.id, "延续重铸序列")
    # 分解箱内武器、读档、回访。校验旧版第五步存档也能迁移。
    for key in ["salvaged","crystals"]: opened.journey.armory.erase(key)
    for item in opened.journey.armory.items:
        item.erase("enhancement")
        item.erase("rerolls")
    await enter("sky_belfry", opened)
    await tap(KEY_F)
    await tap(KEY_X)
    await tap(KEY_E)
    await tap(KEY_O)
    await enter("sky_belfry", saves.latest.duplicate(true))
    bag = j.book.armory
    check(bag.weapons.size() == 1 and bag.crystals == 11 and j.chests.boxes.belfry_bridge.frame == 1, "分解后宝箱不重开")
    await tap(KEY_F)
    check(not paused and bag.weapons.size() == 1, "禁止重复领取")
    saves.set_script(Unwritable)
    var before: Dictionary = bag.snapshot()
    await tap(KEY_O)
    await tap(KEY_U)
    await tap(KEY_E)
    check(bag.snapshot() == before and j.menu.feedback.contains("失败") and bag.current() == j.actor.equipped_weapon, "写入失败原子回退")
    await tap(KEY_O)
    print("Weapon forge failed = ",failed)
    quit(int(failed))


func check_hit(snapshot: Dictionary) -> void:
    await enter("01", snapshot.duplicate(true))
    var bag = j.book.armory
    check(JSON.parse_string(JSON.stringify(bag.snapshot())) == snapshot.journey.armory, "换区读档保留全部武器数据")
    var actor = j.actor
    actor.position.x = 178
    actor.facing = 1
    await frames(4)
    j.interact()
    j.foe.frozen = 30
    j.foe.hp = 100
    j.foe.position.x = actor.position.x + 224
    var normal: int = actor.normal_attack(bag.current()).damage
    Input.action_press("attack")
    await frames(2)
    Input.action_release("attack")
    await frames(58)
    var hit: int = 100-j.foe.hp
    print("Staff +", bag.current().enhancement, " rerolls ",bag.current().rerolls," preview ",normal," actual hit ",hit)
    check(hit == normal * (2 if actor.last_hit_critical else 1), "魔法弹实际扣血")
