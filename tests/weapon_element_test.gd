extends "res://tests/weapon_inventory_test.gd"
## --fixed-fps 60 --script res://tests/weapon_element_test.gd [-- --capture]
const Strike = preload("res://scripts/weapon/ElementStrike.gd")
const Inventory = preload("res://scripts/weapon/WeaponInventory.gd")
const E = Generator.Weapon.Element
var p
var enemy


func fire(n: int, distance := 65, swap := false) -> int:
    var w := Generator.generate(n)
    p.equip_weapon(w)
    p.facing = 1
    enemy.position.x = p.position.x + distance
    var hp: int = enemy.hp
    var previous: int = p.contact_tick
    Input.action_press("attack")
    await frames(2)
    Input.action_release("attack")
    for i in 90:
        if p.contact_tick != previous: break
        await physics_frame
    if swap:
        check(enemy.hp == hp,"弹体出手不能提前扣血")
        p.equip_weapon(Generator.generate(25))
    for i in 70:
        if enemy.hp < hp: break
        await physics_frame
    check(enemy.hp < hp,"攻击必须命中 %s" % n)
    return hp-enemy.hp


func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await inventory()
    await single_target()
    await chain()
    print("Weapon elements failed = ",failed)
    quit(int(failed))


func inventory() -> void:
    # 普通武器的数值栏为空，但仍然可以单独重铸元素。
    var common := Inventory.new()
    var starter := Generator.generate(45)
    common.restore(null,starter,45)
    check(not common.forge(0,Inventory.Work.REROLL,Inventory.ELEMENT_SLOT) and common.current() == starter,
        "材料不足不扣除也不换元素")
    common.crystals = 2
    check(common.forge(0,Inventory.Work.REROLL,Inventory.ELEMENT_SLOT) and common.current().element != starter.element
        and common.current().affixes.is_empty() and common.crystals == 0,"普通武器只重铸元素")
    await enter("sky_belfry", {"journey":{"weapon_seed":"1922"}})
    await frames(10)
    await tap(KEY_F)
    await picture("elements-compare")
    await tap(KEY_E)
    await tap(KEY_W)
    await tap(KEY_X)
    await tap(KEY_E)
    await tap(KEY_U)
    await picture("elements-upgrade")
    await tap(KEY_E)
    var bag = j.book.armory
    var old = bag.current()
    check(old.element == E.FIRE and old.element_power() == 3,"强化元素和数值")
    await tap(KEY_R)
    await tap(KEY_W)
    var panel = j.menu.weapon_panel
    check(panel.slot == -1,"键盘选择元素")
    await picture("elements-reroll")
    click(panel.CONFIRM.get_center())
    var w = bag.current()
    check(old.element != w.element and w.element_rerolls == 1 and w.rerolls == 0 and bag.crystals == 5, "独立重铸元素")
    check(old.get_final_stats() == w.get_final_stats() and old.sprite_parts == w.sprite_parts, "保留原词条和部件")
    check(j.actor.equipped_weapon == w,"实时装备元素")
    await picture("elements-equipped")
    var saved: Dictionary = saves.latest.duplicate(true)
    await tap(KEY_O)
    await enter("sky_belfry",saved.duplicate(true))
    w = j.book.armory.current()
    check(w.element == E.BLOOD and w.element_rerolls == 1 and w.element_power() == 12,"读档恢复吸血与重铸次数")
    var raw: Dictionary = saved.journey.armory
    raw.items[0].erase("element")
    raw.items[0].erase("element_rerolls")
    await enter("sky_belfry",saved)
    check(j.book.armory.current().element == old.element and j.book.armory.current().enhancement == 1,"补齐旧档元素")
    await tap(KEY_O)
    await tap(KEY_R)
    click(j.menu.weapon_panel.affix_box(-1).get_center())
    check(j.menu.weapon_panel.slot == -1,"点击选择元素")
    await tap(KEY_O)


func single_target() -> void:
    await enter("01",{"journey":{"weapon_seed":"2"}})
    p = j.actor
    p.position.x = 178
    await frames(4)
    j.interact()
    enemy = j.foe
    enemy.recovery = 100
    enemy.hp = 100
    enemy.maximum = 100
    await fire(2)
    var hp: int = enemy.hp
    await frames(4)
    await picture("elements-burn")
    await tap(KEY_O)
    await frames(60)
    check(enemy.hp == hp,"背包暂停持续伤害")
    await tap(KEY_O)
    await frames(98)
    check(hp-enemy.hp == 2,"灼烧两跳")
    enemy.elements.apply(E.FIRE,2)
    enemy.elements.apply(E.POISON,4)
    await frames(32)
    enemy.elements.apply(E.FIRE,2)
    await frames(18)
    check(enemy.hp == hp-3 and enemy.elements.poisons == 4, "刷新不推迟下一跳，火毒独立")
    await frames(244)
    check(enemy.hp == hp-8 and enemy.elements.poisons == 0, "火毒同时完整结算")
    await fire(3)
    hp = enemy.hp
    p.equip_weapon(Generator.generate(25))
    p.set_health(2)
    await frames(290)
    check(hp-enemy.hp == 4 and p.health == 2,"毒伤跨换装持久且不触发吸血")
    await fire(4,215,true)
    check(is_equal_approx(enemy.elements.speed,0.7),"冰箭使用发射时快照")
    var before: float = enemy.recovery
    await frames(60)
    check(absf(before-enemy.recovery-0.7) < 0.02,"冰霜真实减速")
    await frames(94)
    check(enemy.elements.speed == 1,"减速恢复")
    await fire(88,215,true)
    check(enemy.elements.burns == 2 and p.health == 2,"魔法弹保留火属性")
    await frames(100)
    await fire(53)
    hp = enemy.hp
    await frames(50)
    check(hp-enemy.hp == 1,"单体落雷")
    var lost := await fire(25)
    check(is_equal_approx(p.health,2+lost*0.1),"按实际伤害吸血")
    await frames(5)
    await picture("elements-blood")
    var leech := Strike.new(p,Generator.generate(25))
    enemy.armor = true
    var life: float = p.health
    enemy.receive_weapon_hit(1,leech)
    check(p.health == life,"护甲拦截不吸血")
    enemy.armor = false
    enemy.hp = 1
    enemy.receive_weapon_hit(20,leech)
    check(is_equal_approx(p.health,life+0.1),"过量伤害不吸血")
    check(j.foe == null,"击杀后正常结算")


func chain() -> void:
    await enter("abyss",{"journey":{"weapon_seed":"53"},"anatomy_floor_broken":true})
    p = j.actor
    p.respawn(j.stones["11"]-Vector2(0,17))
    await frames(10)
    p.camera.reset_smoothing()
    j.interact()
    enemy = j.foe
    enemy.recovery = 100
    var targets := get_nodes_in_group(Strike.GROUP)
    check(targets.size() == 3,"无面者残影数量")
    await fire(53,78)
    check(targets[1].hp == 1 and targets[2].hp == 1 and not enemy.elements.shock,"两次跳跃，无重复直击")
    await frames(3)
    await picture("elements-chain")
    await frames(48)
    var hp: int = enemy.hp
    await fire(53,78)
    check(hp-enemy.hp == p.attack_damage()+2,"击碎两个残影反噬本体")
    await frames(4)
    check(get_nodes_in_group(Strike.GROUP).size() == 1,"残影解除")
    enemy.hp = 2
    enemy.elements.apply(E.POISON,2)
    await frames(146)
    check(j.foe == null and "11" in j.book.records,"持续伤害击杀触发胜利与奖励")
