extends Sprite2D
## 弹体只保存出手时的伤害和方向。切换武器、后续连击都不会改变在途的弹体。
const Layers = preload("res://scripts/utils/Constants.gd")
const Arrow := preload("res://assets/weapons/arrow.svg")
const Bolt := preload("res://assets/weapons/arcane_bolt.svg")
const TARGETS := &"weapon_projectile_targets"
const Strike = preload("res://scripts/weapon/ElementStrike.gd")
const FX = preload("res://scripts/weapon/ElementFX.gd")
var strike: Strike
var trail_wait := 0.0
var shooter: CharacterBody2D
var damage: int
var magic: bool
var airborne: bool
var velocity: Vector2
var remaining: float
var _radius: float
var _fall := 0.0
var _age := 0.0


func launch(actor: CharacterBody2D, origin: Vector2, direction: float, down: float,
        distance: float, power: int, spell: bool, in_air: bool, effect: Strike = null) -> void:
    shooter = actor
    strike = effect
    damage = power
    magic = spell
    airborne = in_air
    name = "ArcaneBolt" if magic else "Arrow"
    texture = Bolt if magic else Arrow
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if strike:
        self_modulate = Color.WHITE.lerp(Strike.Weapon.COLORS[strike.kind],0.5)
        FX.spawn(actor,origin,strike.kind)
    offset = Vector2(-8, 0) if magic else Vector2(-18, 0)
    z_index = 6
    _radius = 7.0 if magic else 2.0
    _fall = 0.0 if magic else 108.0 * down
    remaining = distance
    # 起点到杖头或箭尖也需要检测，避免贴脸漏判或穿过薄墙。
    global_position = Vector2(actor.global_position.x, origin.y)
    var speed := 360.0 if magic else 640.0
    velocity = Vector2(direction * speed, 0)
    _aim(origin, direction, speed)
    rotation = velocity.angle()
    _sweep(origin)


func _aim(origin: Vector2, direction: float, speed: float) -> void:
    # 只在出手时对前方最近的同层目标校正高度，飞行中不会追踪或掉头。
    var nearest := remaining
    var aim_y := origin.y
    for target in get_tree().get_nodes_in_group(TARGETS):
        var box: Rect2 = target.projectile_bounds(shooter, airborne)
        if not box.has_area():
            continue
        var delta := box.get_center() - origin
        var along := delta.x * direction
        if along > 0 and along < nearest and absf(delta.y) <= 75.0:
            nearest = along
            aim_y = box.get_center().y
    var query := PhysicsShapeQueryParameters2D.new()
    var area := RectangleShape2D.new()
    area.size = Vector2(nearest, 128)
    query.shape = area
    query.transform = Transform2D(0.0, origin + Vector2(direction * nearest * 0.5, 0))
    query.collision_mask = Layers.ENEMY
    for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
        var point: Vector2 = hit.collider.global_position
        if hit.collider is CollisionObject2D:
            var body: CollisionObject2D = hit.collider
            var shape_owner := body.shape_find_owner(hit.shape)
            point = body.to_global(body.shape_owner_get_transform(shape_owner).origin)
        var along := (point.x - origin.x) * direction
        if along > 0 and along < nearest:
            nearest = along
            aim_y = point.y
    if nearest < remaining:
        var time := nearest / speed
        velocity.y = clampf((aim_y - origin.y) / time - 0.5 * _fall * time, -speed * 0.65, speed * 0.65)


func _physics_process(delta: float) -> void:
    if not is_instance_valid(shooter) or shooter.health <= 0 or is_queued_for_deletion():
        queue_free()
        return
    _age += delta
    trail_wait -= delta
    if strike and trail_wait <= 0:
        FX.spawn(shooter,global_position-velocity.normalized()*12,strike.kind,FX.Mode.TRAIL)
        trail_wait = 0.032
    if magic:
        scale = Vector2.ONE * (1.0 + 0.09 * sin(_age * 32.0))
    var step := velocity * delta + Vector2(0, _fall * delta * delta * 0.5)
    velocity.y += _fall * delta
    rotation = velocity.angle()
    _sweep(global_position + step.limit_length(remaining))


# 线段与矩形在两轴上的重合区间，返回最早进入的比例。起点已在目标内部时返回 0。
static func _entry(start: Vector2, step: Vector2, box: Rect2) -> float:
    var first := 0.0
    var last := 1.0
    for axis in 2:
        if is_zero_approx(step[axis]):
            if start[axis] < box.position[axis] or start[axis] > box.end[axis]:
                return INF
            continue
        var a := (box.position[axis] - start[axis]) / step[axis]
        var b := (box.end[axis] - start[axis]) / step[axis]
        first = maxf(first, minf(a, b))
        last = minf(last, maxf(a, b))
        if first > last:
            return INF
    return first


func _sweep(end: Vector2) -> void:
    var start := global_position
    var step := end - start
    var length := step.length()
    if length <= 0.0001:
        return
    var nearest := INF
    var victim: Node
    var scripted := false
    var space := get_world_2d().direct_space_state
    var ray := PhysicsRayQueryParameters2D.create(start, end, Layers.TERRAIN | Layers.ENEMY)
    ray.hit_from_inside = true
    var normal := step.normalized().orthogonal() * _radius
    for shift: Vector2 in [Vector2.ZERO, normal, -normal]:
        ray.from = start + shift
        ray.to = end + shift
        var result := space.intersect_ray(ray)
        if not result.is_empty():
            var t := ray.from.distance_to(result.position) / length
            if t < nearest:
                nearest = t
                victim = result.collider
    # 见证者、看守、机械舞者使用脚本判定，和物理碰撞一起比较距离，只结算最近目标。
    for target in get_tree().get_nodes_in_group(TARGETS):
        var box: Rect2 = target.projectile_bounds(shooter, airborne)
        if not box.has_area():
            continue
        var t := _entry(start, step, box.grow(_radius))
        if t < nearest:
            nearest = t
            victim = target
            scripted = true
    if victim != null:
        global_position = start + step * nearest
        queue_free()
        if strike and victim.has_method("receive_weapon_hit"):
            victim.receive_weapon_hit(damage,strike)
            strike.finish()
        elif scripted:
            victim.receive_projectile(damage)
        elif victim is CollisionObject2D and victim.collision_layer & Layers.ENEMY and victim.has_method("take_damage"):
            victim.take_damage(damage)
        return
    global_position = end
    remaining -= length
    if remaining <= 0.001:
        queue_free()
