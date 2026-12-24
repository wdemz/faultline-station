extends "res://tests/journey_test.gd"
## --fixed-fps 60 --script res://tests/weapon_inventory_test.gd [-- --capture]
## 使用内存存档，所有读档都经过与正式存档相同的 JSON 转换。
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Chests = preload("res://scripts/weapon/WeaponChests.gd")
var shots := 0


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
    for down: bool in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = at
        event.button_index = button
        event.pressed = down
        root.push_input(event, true)


func picture(label: String) -> void:
    if not capture:
        return
    await process_frame
    await RenderingServer.frame_post_draw
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://output/weapon-pcg"))
    root.get_texture().get_image().save_png("res://output/weapon-pcg/" + label + ".png")


func run() -> void:
    capture = "--capture" in OS.get_cmdline_user_args()
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("sky_belfry", {"journey":{"weapon_seed":"1922"}})
    await frames(12)
    var bag = j.book.armory
    var actor = j.actor
    var old_damage: int = actor.attack_damage()
    check(bag.weapons.size() == 1 and bag.current().base_type == 1, "旧档开局武器")
    check(j.chests.nearby() == "belfry_bridge", "出生点宝箱")
    await picture("weapon-chest")
    await tap(KEY_F)
    check(paused and j.menu.row == 1 and bag.equipped == 0, "入包并比较，不自动替换")
    if bag.weapons.size() != 2:
        push_error("开箱失败 " + str(actor.position))
        quit(1)
        return
    check(bag.weapons[1].affixes.size() == 4 and saves.latest.journey.armory.items.size() == 2, "开箱存档")
    await picture("weapon-bag")
    await tap(KEY_E)
    var hand = actor.visual.get_node("Knight").weapon_hand
    check(bag.current() == actor.equipped_weapon and actor.attack_kind == 3, "换装")
    check(hand._parts.get_child(0).texture.atlas.resource_path == Generator.PART_SHEETS[3], "手持武器")
    var damage: int = actor.attack_damage()
    print("attack ", old_damage, " -> ", damage)
    check(damage != old_damage and damage == roundi(bag.current().get_final_stats().attack / 12.0), "伤害同步")
    check(actor.normal_attack(bag.current()).damage == damage, "背包伤害预览")
    await picture("weapon-equipped")
    var saved: Dictionary = saves.latest.duplicate(true)
    check(saved.journey.armory.equipped == "belfry_bridge", "换装存档")
    await tap(KEY_ESCAPE)
    actor.shot_released.connect(func(_bounds: Rect2) -> void: shots += 1)
    Input.action_press("attack")
    await frames(2)
    Input.action_release("attack")
    check(actor.weapon_motion() == &"staff_cast", "换装后动作")
    await frames(45)
    check(shots == 1, "法杖发射")
    await enter("sky_belfry", saved.duplicate(true))
    bag = j.book.armory
    check(j.actor.attack_kind == 3 and j.actor.attack_damage() == damage, "读档后装备和伤害")
    check(JSON.parse_string(JSON.stringify(bag.snapshot())) == saved.journey.armory, "保留完整词条和部件")
    check(j.chests.boxes.belfry_bridge.frame == 1, "已打开的外观")
    await tap(KEY_F)
    check(paused and j.menu.row == 1 and bag.weapons.size() == 2, "重复查看不复制")
    await tap(KEY_O)
    await tap(KEY_O)
    await tap(KEY_W)
    await tap(KEY_ENTER)
    check(j.actor.attack_kind == 1 and j.actor.attack_damage() == old_damage, "重新装备战斧")
    await tap(KEY_ESCAPE)
    var progress: Dictionary = saves.latest.journey
    for key: String in Chests.SITES:
        if key == "belfry_bridge":
            continue
        var site: Array = Chests.SITES[key]
        await enter(site[0], {"journey":progress, "anatomy_floor_broken":site[0] == "abyss"})
        j.actor.respawn(site[1] - Vector2(0, j.actor.body_half_height()+1))
        await frames(12)
        print(key, " ", j.actor.position, " nearby=", j.chests.nearby(), " relic=", j.nearby())
        check(j.chests.nearby() == key, "宝箱位置 " + key)
        await tap(KEY_F)
        check(paused and key in j.book.armory.sources, "宝箱交互 " + key)
        if key == "bridge":
            await picture("weapon-list")
        if paused:
            await tap(KEY_ESCAPE)
        progress = saves.latest.journey
    check(j.book.armory.weapons.size() == 1 + Chests.SITES.size(), "跨区域收集")
    await tap(KEY_O)
    await tap(KEY_W)
    check(j.menu.weapon_panel.first == Chests.SITES.size() - 4, "滚动到底")
    click(Vector2(90, 125), MOUSE_BUTTON_WHEEL_UP)
    check(j.menu.row == Chests.SITES.size()-1, "滚轮选择")
    click(Vector2(90, 125))
    check(j.menu.row == j.menu.weapon_panel.first, "点击列表")
    click(j.menu.weapon_panel.BUTTON.get_center())
    check(j.book.armory.equipped == j.menu.row and j.actor.equipped_weapon == j.book.armory.current(), "点击换装")
    click(Vector2(76, 60))
    check(j.menu.page == 0, "返回行囊")
    click(Vector2(554, 60))
    check(j.menu.page == j.menu.WEAPONS and j.menu.row == j.book.armory.equipped, "行记切换到装备")
    await tap(KEY_ESCAPE)
    # 个别条目缺失部件时，按来源修复，其他武器继续使用存档中的实际数值。
    var raw: Dictionary = saves.latest.journey.armory.duplicate(true)
    raw.items[1].erase("parts")
    raw.items.append(raw.items[1])
    raw.items[0].stats.attack = 42.5
    var restored := preload("res://scripts/weapon/WeaponInventory.gd").new()
    restored.restore(raw, Generator.generate(1922), 1922)
    check(restored.weapons.size() == 1 + Chests.SITES.size() and restored.weapons[0].base_stats.attack == 42.5, "重复来源与保留旧值")
    check(restored.weapons[1].sprite_parts == Generator.generate_for_chest(1922, "belfry_bridge").sprite_parts, "部件修复")
    print("Weapon inventory failed = ", failed)
    quit(int(failed))
