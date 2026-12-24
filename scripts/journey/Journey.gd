extends Node2D
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Chronicle = preload("res://scripts/journey/Chronicle.gd")
const Witness = preload("res://scripts/journey/Witness.gd")
const Warden = preload("res://scripts/journey/Warden.gd")
const Journal = preload("res://scripts/journey/Journal.gd")
const Inventory = preload("res://scripts/weapon/WeaponInventory.gd")
const CraftingBench = preload("res://scripts/journey/CraftingBench.gd")
const RelicArt = preload("res://scripts/journey/RelicArt.gd")
var awakened := ""
var awakened_at := -2.0
var sparks: Array[Dictionary] = []
var signs := {}
const GOLD := Color("#ffda92")
const MINT := Color("#91ece2")
const RELIC_REACH := 66
const STONES := {
    "01":{"01":Vector2(178,304)},
    "heaven":{"02":Vector2(1232,288), "03":Vector2(Layout.TREASURY_ARCH_X,288),
        "04":Vector2(Layout.INFIRMARY_START + 129,288)},
    "mortal":{"05":Vector2(300,288), "06":Vector2(Layout.THEATRE_MAIN_CURTAIN_X,288)},
    "workshop":{"07":Vector2(250,288)}, "clinic":{"08":Vector2(290,288)},
    "abyss":{"12":Vector2(Layout.ANATOMY_X + 310,640), "11":Vector2(2460,640),
        "10":Vector2(1370,640), "09":Vector2(254,640)},
}
const SKILLS := [
    ["重斩", "铁壁", "疾步", "战斗复苏"],
    ["奥术弹", "奥术护体", "疾行", "冰封裁决"],
    ["穿云箭", "风障", "踏风", "缚影箭"],
]
const COSTS := [
    [Vector2(0,25), Vector2(0,20), Vector2(0,20), Vector2(25,0)],
    [Vector2(20,5), Vector2(25,0), Vector2(0,20), Vector2(70,0)],
    [Vector2(5,12), Vector2(12,8), Vector2(0,12), Vector2(30,20)],
]
const KEYS := [KEY_Q, KEY_R, KEY_T, KEY_G, KEY_H]
const COOLDOWNS := [2.0, 10.0, 3.0, 15.0, 5.0]
var level
var actor
var book := Chronicle.new()
var chests := preload("res://scripts/weapon/WeaponChests.gd").new()
var continents := preload("res://scripts/journey/Continents.gd").new()
var menu: Journal
var bench: CraftingBench
var stones: Dictionary
var foe: Witness
var _arena_side := 0
var prayer_glow := 0.0
var rite := -1
var remaining := 0.0
var origin: Vector2
var clock := 0.0
var trail := 0.0
var target: Vector2
var tired := false
var last_position: Vector2

var message := ""
var message_left := 0.0
var meters: Control
var companion

func setup(scene) -> void:
    level = scene
    actor = scene.player
    last_position = actor.position
    name = "Journey"
    # Keep the relic signs above the infirmary's full-room colour pass (z=7).
    z_index = 8
    add_child(book.pool)
    stones = STONES.get(scene.section, {})
    book.restore(scene.progress.get("journey"), scene.section)
    actor.equip_weapon(book.armory.current(), book.combat_rng)
    add_child(chests)
    chests.setup(self)
    add_child(continents)
    continents.setup(self)
    if scene.progress.get("treasury_canon_crown") == true:
        book.claim("03")
    if scene.section == "B2" and book.records.size() == book.RECORDS.size() and not book.unbound:
        stones = {"13":Vector2(420,288)}
    for id in stones:
        var pivot := Node2D.new()
        var sign_art := Node2D.new()
        add_child(pivot)
        pivot.add_child(sign_art)
        signs[id] = sign_art
        sign_art.draw.connect(_draw_sign.bind(id))
        preload("res://scripts/pcg/PropIndex.gd").mark(sign_art,"sign/"+id,"圣器标记 · "+id,Rect2(-19,-19,38,38))
    _update_signs()
    update_stats()
    var hp: Variant = scene.progress.get("health")
    if (hp is float or hp is int) and hp > actor.health:
        actor.set_health(hp)
    actor.died.connect(_death)
    EventBus.player_damaged.connect(_interrupt.unbind(1))
    menu = Journal.new()
    menu.journey = self
    var layer := CanvasLayer.new()
    layer.layer = 8
    add_child(layer)
    layer.add_child(menu)
    bench = CraftingBench.new()
    bench.book = book
    bench.location = book.WAYPOINTS.get(scene.section, Layout.NAMES.get(scene.section, "旅人行记"))
    layer.add_child(bench)
    bench.closed.connect(menu.queue_redraw)
    var display := preload("res://scripts/ui/JourneyHUD.gd").new()
    scene.hud.get_node("Layout").add_child(display)
    display.setup(self)
    meters = Control.new()
    meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
    scene.hud.get_node("Layout").add_child(meters)
    meters.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    meters.draw.connect(_draw_meters)
    if level.section != Layout.BELFRY:
        companion = preload("res://scripts/journey/Carp.gd").new()
        level.add_child(companion)
        companion.setup(level)

func update_stats() -> void:
    actor.tuning.max_health = int(level._base_player_tuning.max_health) + book.bonus_health()
    if level.progress.get("gift_"+Layout.WELL)==true: actor.tuning.max_health += 1
    book.pool.mana_regen = 7.0 if level.progress.get("gift_"+Layout.STARS)==true else 5.0
    book.pool.movement_stamina_drain = 6.0 if level.progress.get("gift_"+Layout.PORT)==true else 9.0
    actor.set_health(actor.health)
    level._refresh_pause_abilities()

func _death() -> void:
    _interrupt()
    if book.divine:
        book.divine = false
        book.bag.sun_mark = 1
        update_stats()
    book.pool.stamina = 100
    book.pool.mana = 100
    book.guard = 0
    book.haste = 0

func _interrupt() -> void:
    if rite >= 0:
        rite = -1
        tell("仪式中断，印记仍在。")

func nearby() -> String:
    for id: String in stones:
        var offset: Vector2 = actor.position - stones[id]
        if absf(offset.x) <= (104 if id == "03" else RELIC_REACH) and absf(offset.y) <= 88:
            return id
    return ""

func resting() -> bool:
    if foe or level.transferring or not actor.is_on_floor() or actor.health <= 0:
        return false
    var id := nearby()
    if id in book.records and id != "03":
        return true
    for point: Dictionary in level.data.checkpoints:
        if actor.position.distance_to(Vector2(point.position[0], point.position[1])) < 64:
            return true
    return false

func tell(copy: String) -> void:
    message = copy
    message_left = 2.6

func spark(at: Vector2, armor: bool, damage: int) -> void:
    sparks.append({"at":at,"start":clock,"side":signf(at.x-actor.position.x),
        "tint":GOLD if armor else MINT,"heavy":damage>1})

func _draw_sparks() -> void:
    for burst in sparks:
        var t: float = (clock-burst.start)/.32
        var distance := (1-pow(1-t,3))*(54 if burst.heavy else 37)
        var tint := Color(burst.tint,1-t)
        for i in (15 if burst.heavy else 9):
            var ray := Vector2.from_angle(i*2.4)+Vector2(burst.side*.52,-.35)
            var p: Vector2 = burst.at+ray*distance*(.4+.6*absf(cos(i*3.72)))+Vector2(0,t*t*24)
            draw_line(p.round(),(p-ray*(1-t)*11).round(),tint,2)
            draw_rect(Rect2(p.round(),Vector2(2,2)),Color(Color.WHITE,1-t))

func fighting_warden() -> bool:
    return foe is Warden

func warden_retry_position() -> Vector2:
    var x := Layout.ROOM_STRIDE + (52 if _arena_side < 0 else Layout.ROOM_WIDTH - 68)
    return Vector2(x, Layout.CELLAR_FLOOR - actor.body_half_height())

func interact() -> void:
    var chest := chests.nearby()
    if not chest.is_empty():
        _open_chest(chest)
        return
    var id := nearby()
    if id.is_empty() or foe or rite >= 0 or not actor.is_on_floor():
        return
    if id in book.records:
        if id != "03":
            menu.open(1)
    elif id in Witness.FOES:
        if id == "10" and _arena_side == 0:
            # Direct loads at the key have no approach history.
            _arena_side = -1 if actor.position.x <= stones[id].x else 1
        var aided := id == "10" and "08" in book.records
        foe = Warden.new() if id == "10" else Witness.new()
        add_child(foe)
        foe.begin(level, id, stones[id], aided)
        foe.cleared.connect(_victory.bind(id))
        foe.escaped.connect(_abandon)
        if id == "10":
            tell("看守  「那盏灯……他们都回家了？」" if aided else "看守  「报上床号。我替你开门。」")
        elif id == "11":
            for order in [1,2]:
                var echo := preload("res://scripts/journey/FacelessEcho.gd").new()
                add_child(echo)
                echo.bind(foe,order)
            tell("击碎残影可伤及无面者，雷电能在三者间跳跃")
        else:
            tell(Witness.HINTS.get(id, "红线合拢时格挡或跳跃，紫光只能跳开"))
    else:
        collect(id)

func _open_chest(key: String) -> void:
    if key in book.armory.salvaged:
        return
    var index := book.armory.sources.find(key)
    var feedback := ""
    if index == -1:
        var weapon := book.weapon_for_chest(key)
        if not book.armory.add(key, weapon):
            tell("武器未能生成，宝箱仍可开启")
            return
        index = book.armory.weapons.size() - 1
        chests.refresh(key)
        Soundscape.cue("relic")
        feedback = "已收入背包  ·  已保存" if level.save_progress() == OK else "已收下，保存失败，关闭后按 F5 重试"
    menu.open(Journal.WEAPONS, index, feedback)


func equip_from_bag(index: int) -> String:
    if level.transferring or level.finished or actor.health <= 0:
        return "当前无法换装"
    if not book.armory.select(index):
        return "当前已装备"
    actor.equip_weapon(book.armory.current())
    Soundscape.cue("accept", -16)
    if level.save_progress() != OK:
        return "换装成功，保存失败，关闭后按 F5 重试"
    return "已装备%s  ·  已保存" % book.armory.current().display_name()


func forge_weapon(index: int, work: Inventory.Work, slot: int) -> String:
    if level.transferring or level.finished or actor.health <= 0:
        return "当前无法锻造"
    var bag := book.armory
    var reason := bag.blocked(index, work, slot)
    if not reason.is_empty():
        return reason
    # 快照包含来源、完整词条和材料。存档写入失败就撤回整个操作。
    var before := bag.snapshot()
    var old := bag.weapons[index]
    if not bag.forge(index, work, slot):
        return "锻造失败，材料未消耗"
    if level.save_progress() != OK:
        bag.restore(before, Chronicle.Weapons.generate(book.weapon_seed), book.weapon_seed)
        actor.equip_weapon(bag.current())
        return "保存失败，操作已撤回"
    if actor.equipped_weapon != bag.current():
        actor.equip_weapon(bag.current())
    Soundscape.cue("accept", -16)
    var message := ""
    match work:
        Inventory.Work.UPGRADE:
            message = "强化成功   " + bag.weapons[index].display_name()
        Inventory.Work.REROLL:
            if slot == Inventory.ELEMENT_SLOT:
                message = "元素重铸   %s → %s" % [old.effect_text(), bag.weapons[index].effect_text()]
            else:
                message = "重铸成功   %s → %s" % [old.affixes[slot].name_cn, bag.weapons[index].affixes[slot].name_cn]
        Inventory.Work.SALVAGE:
            message = "已分解%s   锻晶 +%d" % [old.display_name(), Inventory.salvage_yield(old)]
    return message + "   ·   已保存"


func _victory(id: String) -> void:
    foe = null
    _arena_side = 0
    if id == "13":
        Soundscape.cue("relic")
        stones.clear()
        signs[id].get_parent().queue_free()
        signs.clear()
        book.unbound = true
        level.hud.show_notice("第十三席  ·  空座", "观众都走了。桥上只剩你的脚步声。")
        tell("带着十二道回响走向剑" if level.save_progress() == OK else "请在暂停菜单重试保存")
        return
    collect(id)

func _abandon() -> void:
    foe = null
    _arena_side = 0
    if actor.health > 0:
        tell("离开了回响范围，可返回重试。")
    else:
        message_left = 0.0

func collect(id: String) -> void:
    if not book.claim(id):
        return
    awakened = id
    awakened_at = clock
    Soundscape.cue("relic")
    if companion: companion.celebrate()
    update_stats()
    var row: Array = book.RECORDS[id]
    var title := "%s  ·  %s ×6  银币 +10" % [row[0], book.items[row[3]].name]
    level.hud.show_notice(title, row[2])
    tell("神器  %s  ·  %s" % [book.ARTIFACTS[id], book.BOONS[id]] if id in book.ARTIFACTS else "F  休息与仪式    ·    B  背包合成")
    if level.save_progress() != OK:
        tell("自动保存失败，请在暂停菜单重试。")

func start_rite(index: int) -> String:
    if rite >= 0 or not resting():
        return "请站在存档点或已唤醒的圣器旁。"
    var reason := book.ritual_error(index)
    if not reason.is_empty():
        return reason
    origin = actor.position
    remaining = book.RITES[index].duration_seconds
    rite = index
    menu.close()
    return ""

func use_tonic() -> String:
    if actor.health >= actor.tuning.max_health or actor.health <= 0:
        return "现在无需用药。"
    if book.bag.tonic < 1:
        return "药剂已耗尽，可用两株药草合成。"
    book.bag.tonic -= 1
    actor.set_health(actor.health + 2)
    return "使用露水药剂，恢复两格生命。"

func travel(destination: String) -> String:
    var to_ward := destination == "ward" and book.gallery_open()
    if not to_ward and (destination not in book.visited or destination not in book.WAYPOINTS):
        return "先亲自抵达这里，罗盘才能记住路。"
    if foe or rite >= 0 or level.transferring or not actor.is_on_floor() or level._treasury_view \
            or not actor.is_physics_processing() or actor.health <= 0:
        return "请先结束试炼、离开琴厅并站稳。"
    var state: Dictionary = level._snapshot()
    for key in ["position","checkpoint","church_aisle","heaven_hall_tier","treasury_gravity_inverted"]:
        state.erase(key)
    state.section = "heaven" if to_ward else destination
    state.entry = Layout.GALLERY_WARD if to_ward else ""
    if destination == "abyss" and level.cellar_waypoint_active():
        state.position = [Layout.CELLAR_LAMP_X + 88, Layout.CELLAR_FLOOR - Layout.CHECKPOINT_HEIGHT]
        state.checkpoint = Layout.CELLAR_CHECKPOINT
    state.room_arrival = true
    var result := LevelManager.load_progress(state)
    return "" if result == OK else "传送失败，请重试。"

func pray() -> String:
    if not book.gallery_open(): return "先在玫瑰高廊的行龛祭拜。"
    if level._treasury_view or rite >= 0 or actor.hurt_left > 0: return "此时无法祈愿。"
    if actor.health >= actor.tuning.max_health: return "生命已满，灯火仍在。"
    if book.prayer_wait > 0: return "留灯  ·  还要等 %d 秒" % ceili(book.prayer_wait)
    if not book.pool.spend(30,0): return "留灯需要 30 点法力。"
    actor.set_health(actor.health + 1)
    book.prayer_wait = 30
    prayer_glow = 1.0
    if companion: companion.celebrate()
    Soundscape.cue("relic")
    return "索马瑞  ·  留灯    恢复一格生命"

func _unhandled_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo or level.transferring \
            or level.finished or actor.health <= 0 or not actor.is_physics_processing():
        return
    var key: Key = event.physical_keycode
    if key == KEY_N:
        continents.inspect_site()
    elif key == KEY_P:
        tell(pray())
    elif key == KEY_F:
        interact()
    elif key == KEY_V:
        tell(use_tonic())
    elif key in KEYS:
        cast(KEYS.find(key))
    elif key == KEY_F5:
        tell("旅程已保存" if level.save_progress() == OK else "保存失败，请重试。")
    else:
        return
    get_viewport().set_input_as_handled()

func cast(slot: int) -> void:
    if rite >= 0 or level._treasury_view or actor.hurt_left > 0:
        tell("当前无法施术")
        return
    if slot == 4 and not book.divine:
        tell("完成太阳神仪式后可用")
        return
    if book.cooldown[slot] > 0:
        tell("冷却中  %.1f 秒" % book.cooldown[slot])
        return
    var role := book.role
    var label: String = "太阳爆发" if slot == 4 else SKILLS[role][slot]
    var cost: Vector2 = Vector2.ZERO if slot == 4 else COSTS[role][slot]
    var attack := slot == 0 or slot == 4 or (slot == 3 and role != 0)
    if attack:
        var reach := 145 if role == 0 and slot == 0 else 400
        if not foe or absf(actor.position.x - foe.position.x) > reach:
            tell("射程内没有回响敌人")
            return
    elif slot == 3 and actor.health >= actor.tuning.max_health:
        tell("生命已满")
        return
    if not book.pool.spend(cost.x, cost.y):
        tell("法力或耐力不足")
        return
    book.cooldown[slot] = COOLDOWNS[slot]
    Soundscape.skill(role, slot)
    tell(label)
    if attack:
        target = foe.position - Vector2(0, 53)
        trail = 0.28
        if slot == 3:
            foe.frozen = 2.0
        var damage := 5 if slot == 4 else (4 if slot == 3 else 2)
        foe.hit(damage + int("11" in book.records))
    elif slot == 1:
        book.guard = 4
    elif slot == 2:
        book.haste = 2.4 if role != 0 else 1.2
        actor.immunity_left = maxf(actor.immunity_left, 0.4)
    else:
        actor.set_health(actor.health + 2)

func _physics_process(delta: float) -> void:
    if level.transferring or actor.health <= 0 or level.finished:
        _interrupt()
        return
    # Remember which side entered the interaction zone, even after crossing the key.
    # Never update it while dodging inside a live encounter.
    if not foe and "10" in stones and actor.position.y > Layout.CELLAR_TOP:
        var offset: float = actor.position.x - stones["10"].x
        if absf(offset) > RELIC_REACH:
            _arena_side = signi(int(offset))
    clock += delta
    book.prayer_wait = maxf(0, book.prayer_wait-delta)
    prayer_glow = maxf(0, prayer_glow-delta)
    while not sparks.is_empty() and clock-sparks.front().start >= .32:
        sparks.pop_front()
    trail = maxf(0, trail - delta)
    message_left = maxf(0, message_left - delta)
    if rite >= 0:
        remaining -= delta
        if not resting() or actor.position.distance_to(origin) > 5 or actor.attack_left > 0:
            _interrupt()
        elif remaining <= 0 and book.complete_rite(rite):
            tell("仪式完成  ·  " + book.CLASSES[rite+1])
            rite = -1
            update_stats()
            if level.save_progress() != OK:
                tell("仪式完成，存档写入失败。")
    var running: bool = actor.is_on_floor() and absf(actor.position.x - last_position.x) > 0.1 \
        and absf(actor.velocity.x) > 100 and not actor.following_ground_path
    last_position = actor.position
    book.pool.tick(delta, 1.3 if book.role == 0 else 1.0,
        (4 if book.role == 1 else 0) + (2 if "03" in book.records else 0), running)
    if book.pool.stamina > 5:
        tired = false
    elif book.pool.stamina <= 0:
        tired = true
    for i in book.cooldown.size():
        book.cooldown[i] = maxf(0.0, book.cooldown[i] - delta)
    book.guard = maxf(0, book.guard - delta)
    book.haste = maxf(0, book.haste - delta)
    actor.warded = book.guard > 0
    var pace := 1.45 if book.haste > 0 else (0.74 if tired else 1.0)
    actor.tuning.speed = float(level._base_player_tuning.speed) * pace
    _update_signs()
    queue_redraw()
    meters.queue_redraw()

func _update_signs() -> void:
    for id in signs:
        var sign_art: Node2D = signs[id]
        var pivot := sign_art.get_parent() as Node2D
        var foot: Vector2 = stones[id]
        pivot.visible = absf(foot.x - actor.position.x) <= 720 and not (foe and foe.room == id)
        if not pivot.visible: continue
        var lift := 1.0-smoothstep(15.0,72.0,absf(foot.x-actor.position.x))
        pivot.position = foot - Vector2(0, 57 + 57*lift + sin(clock * 2) * 4)
        if id == "13":
            pivot.position = foot - Vector2(0, 222 + sin(clock*2)*3)
        elif id == "03":
            pivot.position = foot - Vector2(62, 94 + sin(clock*2)*3)
        pivot.position = pivot.position.round()
        sign_art.queue_redraw()

func _draw_sign(id: String) -> void:
    var flash := maxf(0,1-(clock-awakened_at)/.9) if id==awakened else 0.0
    RelicArt.beacon(signs[id],id,Vector2.ZERO,MINT if id in book.records else GOLD,clock,flash)

func _draw() -> void:
    if prayer_glow > 0:
        var at: Vector2 = actor.position - Vector2(0,18)
        for i in 12:
            var d := Vector2.from_angle(i*TAU/12+prayer_glow*.65)
            var start := at + d*(65-26*prayer_glow)
            draw_line(start,start+d*10,Color(GOLD,prayer_glow),2)
        draw_arc(at,75-32*prayer_glow,0,TAU,48,Color(MINT,prayer_glow),1.5,true)
    _draw_sparks()
    for id: String in stones:
        if absf(stones[id].x - actor.position.x) > 720 or (foe and foe.room == id):
            continue
        var foot: Vector2 = stones[id]
        var lift := 1.0-smoothstep(15.0,72.0,absf(foot.x-actor.position.x))
        var at := to_local(signs[id].global_position)
        var tint := MINT if id in book.records else GOLD
        if id not in ["03","13"]:
            draw_line(at, foot, Color(tint, 0.44*(1.0-lift)))
        for j in 4:
            var mote := fposmod(clock * 0.45 + j * 0.25, 1.0)
            draw_circle(foot + Vector2(12 * sin(j * 4 + clock), -80 * mote), 1.2, Color(tint,1 - mote))
    var center: Vector2 = actor.position - Vector2(0, 29)
    if book.guard > 0:
        draw_circle(center, 48, Color(MINT,0.14))
        draw_arc(center, 48, 0, TAU, 64, MINT, 1.2, true)
    if book.divine or rite >= 0:
        draw_arc(center - Vector2(0, 17), 44, 0, TAU, 60, GOLD, 1.4)
        for i in 12:
            var ray := Vector2.from_angle(i * TAU / 12 + clock)
            draw_line(center - Vector2(0, 17) + ray*46, center - Vector2(0, 17) + ray*51, GOLD)
    if trail > 0:
        draw_line(center, target, Color(MINT, trail / 0.28), trail * 17, true)
        draw_arc(target, 46 - trail * 140, 0, TAU, 32, GOLD, trail * 10, true)

func _draw_meters() -> void:
    var size := meters.size
    var font := meters.get_theme_default_font()
    var id := nearby()
    var field_hint := continents.prompt()
    var copy := ""
    if rite >= 0:
        copy = "保持静止  ·  %s仪式   %.1f 秒" % [book.CLASSES[rite+1], remaining]
    elif foe and foe.room == "01" and foe.windup > 0:
        copy = "面向旧影，按住 L 格挡   ·   白线合拢时按 L 可弹反"
    elif foe and foe.room == "01" and foe.frozen > 0:
        copy = "弹反成功   ·   靠近按 J 追击"
    elif foe is Warden and (foe.windup > 0 or foe.stagger > 0 or message_left <= 0):
        copy = foe.phase_hint()
    elif message_left > 0:
        copy = message
    elif level.section != Layout.BELFRY and not chests.nearby().is_empty():
        copy = chests.hint()
    elif not field_hint.is_empty():
        copy = field_hint
    elif level.section in Layout.WEST:
        copy = level._west.hint()
    elif level.section == Layout.COURT:
        copy = level._court.hint()
    elif level.section in Layout.SECRET_ROOMS and level.nearby_route.is_empty():
        copy = level._secret.movement_hint()
    elif level.section == Layout.ATTIC and actor.position.y > Layout.ATTIC_DECK.position.y:
        copy = "贴近右侧金色石壁，按住 D + W 攀上横梁"
    elif level.section == Layout.WARD_LOFT and actor.position.y > Layout.WARD_DECK.position.y:
        copy = "在月光下起跳，升到最高处再按一次空格"
    elif level.section == "S4" and level.nearby_route.is_empty() and level.progress.get("cache_"+Layout.HIDDEN_LEDGE) != true:
        if actor.position.y > Layout.SHAFT_STEP.position.y and actor.position.x > 375:
            copy = "右侧有浮尘向上飘  ·  试试二段跳" if AbilityManager.has_ability("double_jump") else "断阶太高  ·  需要二段跳"
        elif actor.position.y < Layout.SHAFT_STEP.position.y and actor.position.x > 355:
            copy = "左上方有光  ·  向左二段跳"
    elif level.section == Layout.FLY_LOFT and actor.position.x > Layout.GAP_RIGHT and actor.position.x < 970 and level.progress.get(Layout.LADDER_OPEN) != true:
        copy = "踩到铜色踏板时，面向左按 K 冲过断轨"
    elif level.section == Layout.BED_SHAFT and actor.position.y > Layout.CAGE_TOP and level.progress.get(Layout.CAGE_OPEN) != true and actor.position.x > 200:
        copy = "贴住右侧铆钉墙，按住 D + W 攀至井顶"
    elif level.section == "S3" and level.nearby_route.is_empty() and not level.transferring:
        if actor.position.x > 567:
            copy = "按 A 回到蓝色门前"
        elif AbilityManager.has_ability("double_jump"):
            copy = "按住 D 走上短梯   ·   离开钟楼后，空中只能再跳一次"
        else:
            copy = "按住 D 走上短梯   ·   离开钟楼后，需解锁二段跳才能续跳"
    elif foe and foe.room == "06":
        copy = "观众热度 %d   ·   W 合幕压制紫光" % foe.mood if level.progress.get("theatre_curtain_open") == true else "幕已合上  ·  观众沉寂"
    elif foe and foe.room == "13":
        copy = "第十三席   ·   " + foe.phase_hint()
    elif foe:
        copy = "J  斩击    L  格挡    空格  跳开紫光    V  用药"
    elif not id.is_empty() and actor.is_on_floor():
        if id == "13":
            copy = "F  挑战第十三席    ·    W  进入选中的门"
        elif id == "10" and id not in book.records:
            copy = "F  挑战裂隙看守    ·    闸门钥" + ("   /   归人灯已削弱看守" if "08" in book.records else "")
        elif id == "01" and id not in book.records:
            copy = "F  挑战水中旧影   ·   也可向右前往教堂"
        elif id not in book.records:
            copy = "F  %s%s   ·   %s" % ["挑战" if id in Witness.FOES else "触碰", book.RECORDS[id][0], book.RECORDS[id][1]]
        elif id != "03":
            copy = "F  休息与仪式   ·   " + book.RECORDS[id][0]
    elif level.section == Layout.HEAVEN_HALL and level.nearby_route.is_empty() and not level.transferring:
        copy = "W / S  上下台阶   ·   向右前往教堂  →"
    if not copy.is_empty():
        var width := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x + 28
        var y := 47.0 if level.section == Layout.BELFRY and rite < 0 else size.y - 53
        if level.section == Layout.BELFRY and rite < 0:
            # Keep the message clear of the helmet during a high launch.
            var foot: Vector2 = actor.get_global_transform_with_canvas().origin
            if foot.y < 161:
                y = size.y - 96
        var pos := Vector2(floorf((size.x - width)*0.5), y)
        var tint := MINT if copy.begins_with("小满") else GOLD
        meters.draw_rect(Rect2(pos,Vector2(width,23)), Color("#0d1422f3"))
        for side in 2:
            var dot := pos+Vector2(6+side*(width-12),11)
            meters.draw_rect(Rect2(dot-Vector2(1,2),Vector2(2,5)),tint)
            meters.draw_rect(Rect2(dot-Vector2(2,1),Vector2(4,3)),tint)
        meters.draw_line(pos, pos+Vector2(width,0), Color(tint,0.68))
        meters.draw_string(font, pos+Vector2(0,16),copy,HORIZONTAL_ALIGNMENT_CENTER,width,12,tint)
