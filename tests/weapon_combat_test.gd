extends "res://tests/journey_test.gd"
## --headless --fixed-fps 60 --script res://tests/weapon_combat_test.gd
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Layers = preload("res://scripts/utils/Constants.gd")
var hits: Array[int] = []
var shots := 0
var player
var knight

class Dummy extends StaticBody2D:
    var hits: Array[int] = []

    func take_damage(amount: int) -> void:
        hits.append(amount)


func run() -> void:
    manager = root.get_node("LevelManager")
    saves = root.get_node("SaveSystem")
    saves.set_script(MemorySave)
    await enter("01", {"journey":{"weapon_seed":"45"}})
    player = j.actor
    knight = player.visual.get_node("Knight")
    check(player.equipped_weapon == j.book.run_weapon, "玩家未装备本局武器")
    player.position.x = 178
    player.facing = 1
    await frames(3)
    j.interact()
    j.foe.frozen = 30
    j.foe.hp = 100
    j.foe.position.x = 243
    # 同时打到信号驱动的主线敌人和拥有两个碰撞体的普通目标。
    var dummy := Dummy.new()
    dummy.collision_layer = Layers.ENEMY
    for dy: int in [-8, -22]:
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = Vector2(8, 8)
        collider.shape = shape
        collider.position = player.global_position + Vector2(50, dy)
        dummy.add_child(collider)
    root.add_child(dummy)
    player.attack_hit_frame.connect(func(_bounds: Rect2) -> void: hits.append(player.attack_damage()))
    player.shot_released.connect(func(_bounds: Rect2) -> void: shots += 1)
    await frames(2)
    var tempos := [1.0, 1.08, 1.18, 1.05, 0.78]
    var grips := [Vector2(36,-39), Vector2(38,-40), Vector2(31,-65), Vector2(31,-51), Vector2(41,-44)]
    var ranges := [120,102,480,340,72]
    for weapon_seed: int in [45, 14, 3, 4, 196]:
        # 各武器独立验证直击数值，避免上一轮的中毒跳伤计入本轮。
        j.foe.elements = preload("res://scripts/weapon/ElementStatus.gd").new()
        var w := Generator.generate(weapon_seed)
        var ranged := w.base_type in [2,3]
        j.foe.position.x = player.position.x + (224 if ranged else 65)
        dummy.collision_layer = 0 if ranged else Layers.ENEMY
        player.equip_weapon(w)
        var stats := w.get_final_stats()
        var hp: int = j.foe.hp
        var count := hits.size()
        var previous := shots
        Input.action_press("attack")
        await physics_frame
        Input.action_release("attack")
        # physics_frame 在控制器本帧处理输入之前发出。
        await physics_frame
        var duration: float = player._attack_length
        check(is_equal_approx(duration, 0.45 * tempos[w.base_type] * 1.2 / stats.attack_speed), "攻速未生效")
        check(player.attack_bounds().size.x == ranges[w.base_type], "武器范围")
        check(knight.weapon_hand._parts.get_child(0).texture.atlas.resource_path ==
            Generator.PART_SHEETS[w.base_type], "错误的武器图集")
        for tick in 60:
            if hits.size() > count or shots > previous:
                break
            await physics_frame
        check(knight.frame_coords.y == 15 and knight.weapon_hand.position == grips[w.base_type],
            "命中姿势或握点偏移")
        var amount := maxi(1, roundi(stats.attack / 12.0)) * (2 if player.last_hit_critical else 1)
        if ranged:
            check(hits.size() == count and shots == previous + 1 and j.foe.hp == hp, "远程提前扣血")
            # 换装不应篡改已经发射的弹体伤害。
            player.equip_weapon(Generator.generate(45))
            await frames(43)
            check(hp - j.foe.hp == amount and hits.size() == count and shots == previous + 1, "弹体结算")
        else:
            check(hits.size() == count + 1 and dummy.hits == hits and hp - j.foe.hp == amount,
                "目标扣血错误或重复命中")
        print(w.get_type_name(), "  duration=", duration, "  damage=", hp - j.foe.hp,
            "  critical=", player.last_hit_critical)
        await frames(65)
    j.foe.position.x = player.position.x + 65
    dummy.collision_layer = Layers.ENEMY
    var strong := Generator.generate(45)
    var bonus := Generator.Affix.new()
    bonus.stat_key = "attack"
    bonus.value = 24.0
    strong.affixes.append(bonus)
    strong.base_stats.crit_rate = 1.0
    player.equip_weapon(strong)
    player.charge_level = 3
    player._start_attack(&"charged", 0.6)
    await frames(20)
    check(hits.back() == 24 and hits == dummy.hits and player.last_hit_critical, "词条、满蓄或双倍暴击")
    var snapshot: Dictionary = JSON.parse_string(JSON.stringify(current_scene._snapshot()))
    var next_roll: int = j.book.combat_rng.randi()
    dummy.queue_free()
    await enter("01", snapshot)
    check(j.actor.equipped_weapon.id == "WEAPON_45" and j.book.combat_rng.randi() == next_roll,
        "读档未恢复本局武器或暴击序列")
    print("Weapon combat checks complete, failed = ", failed)
    quit(int(failed))
