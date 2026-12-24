extends SceneTree
## 固定物理帧进行弹道、墙体遮挡和多碰撞形状测试。所有目标均为临时节点。
const Shot = preload("res://scripts/weapon/WeaponProjectile.gd")
const Layers = preload("res://scripts/utils/Constants.gd")
var failures := 0

class Shooter extends CharacterBody2D:
    var health := 5

class Target extends StaticBody2D:
    var hits: Array[int] = []

    func take_damage(amount: int) -> void:
        hits.append(amount)

var actor := Shooter.new()


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failures += 1


func target(x: float, mask: int, height := 44.0) -> Target:
    var body := Target.new()
    body.collision_layer = mask
    body.position = Vector2(x, 0)
    for offset: int in [-1, 1]:
        var shape := RectangleShape2D.new()
        shape.size = Vector2(2, height)
        var collider := CollisionShape2D.new()
        collider.position.x = offset
        collider.shape = shape
        body.add_child(collider)
    root.add_child(body)
    return body


func fire(magic: bool, direction := 1.0) -> Shot:
    var shot := Shot.new()
    root.add_child(shot)
    shot.launch(actor, Vector2((77 if magic else 48) * direction, 0), direction, -1,
        340 if magic else 480, 7, magic, true)
    return shot


func wait_end(shot: Shot) -> void:
    for i in 95:
        await physics_frame
        if not is_instance_valid(shot):
            return
    check(false, "弹体超时未释放")


func run() -> void:
    root.add_child(actor)
    actor.collision_layer = 0
    for magic: bool in [false, true]:
        var far := target(230, Layers.ENEMY)
        var wall := target(120, Layers.WALL, 120)
        await physics_frame
        await wait_end(fire(magic))
        check(far.hits.is_empty() and wall.hits.is_empty(), "被墙挡下的弹体不得造成伤害")
        wall.free()
        var close := target(24, Layers.ENEMY)
        await physics_frame
        await wait_end(fire(magic))
        check(close.hits == [7] and far.hits.is_empty(), "贴脸发射，首次命中即停止")
        close.free()
        await physics_frame
        var traveling := fire(magic)
        await physics_frame
        check(far.hits.is_empty(), "远处敌人不应提前扣血")
        await wait_end(traveling)
        check(far.hits == [7], "薄目标单次伤害")
        far.free()
        var beyond := target(355 if magic else 495, Layers.ENEMY, 180)
        await physics_frame
        await wait_end(fire(magic))
        check(beyond.hits.is_empty(), "超出射程")
        beyond.free()
        var left := target(-191, Layers.ENEMY)
        left.position.y = 29
        await physics_frame
        await wait_end(fire(magic, -1.0))
        check(left.hits == [7], "反向瞄准和重力翻转")
        left.free()
    print("Projectile checks, failures = ", failures)
    quit(int(failures > 0))
