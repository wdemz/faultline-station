extends RefCounted
## 每次攻击仅创建一次。快照与武器资源分离，在途箭矢和魔法弹不读取新装备。
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const E = Weapon.Element
const FX = preload("res://scripts/weapon/ElementFX.gd")
const Layers = preload("res://scripts/utils/Constants.gd")
const GROUP := &"weapon_element_targets"
var actor: Node2D
var kind: int
var power: int
var direct: Array[Node2D] = []
var heal_left := 1.0


func _init(player: Node2D, weapon: Weapon) -> void:
    actor = player
    kind = weapon.element
    power = weapon.element_power()


func landed(target: Node2D, lost: int) -> void:
    if lost <= 0 or target in direct:
        return
    direct.append(target)
    var at: Vector2 = target.element_center()
    FX.spawn(actor, at, kind)
    if kind == E.BLOOD:
        if actor.health > 0 and actor.health < actor.tuning.max_health and heal_left > 0:
            var restored := minf(heal_left, lost * power / 100.0)
            heal_left -= restored
            actor.set_health(actor.health + restored)
            FX.spawn(actor,at,kind,FX.Mode.RETURN,Vector2.ZERO,actor)
    elif kind != E.LIGHTNING and target.element_alive():
        target.elements.apply(kind,power)


func finish() -> void:
    # 横扫收集完全部直击目标再放电，避免一击中同一敌人既吃直击又吃连锁。
    if kind != E.LIGHTNING or direct.is_empty():
        return
    var first := direct[0]
    var at: Vector2 = first.element_center()
    var space := actor.get_world_2d().direct_space_state
    var targets := actor.get_tree().get_nodes_in_group(GROUP)
    for hop in Weapon.CHAIN_HOPS:
        var nearest: Node2D
        var best := Weapon.CHAIN_RANGE
        for target in targets:
            if target in direct or not target.element_alive() or not target.is_visible_in_tree():
                continue
            var to: Vector2 = target.element_center()
            var distance := at.distance_to(to)
            if distance > best or not space.intersect_ray(PhysicsRayQueryParameters2D.create(at,to,Layers.TERRAIN)).is_empty():
                continue
            best = distance
            nearest = target
        if not nearest:
            if hop == 0 and direct.size() == 1 and first.element_alive():
                first.elements.apply(kind,power)
            break
        direct.append(nearest)
        var end: Vector2 = nearest.element_center()
        FX.spawn(actor,at,kind,FX.Mode.LINK,end-at)
        FX.spawn(actor,end,kind)
        nearest.element_damage(power)
        at = end
