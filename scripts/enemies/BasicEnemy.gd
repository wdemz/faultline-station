extends CharacterBody2D
## Patrol between level-defined limits and damage any overlapping player.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
var tuning: Dictionary
var patrol: Vector2
var enemy_type := "BasicEnemy"
## 章节倍率：由 Level 按所在章节写入，0 表示回落到 gameplay.json 的 enemy.scale。
var scale_override := 0.0
var health: int
var direction := 1.0
var flash_left := 0.0

func _ready() -> void:
    tuning = Config.read(Constants.GAMEPLAY)["enemy"]
    health = tuning["max_health"]
    _apply_scale(scale_override if scale_override > 0.0 else float(tuning.get("scale", 1.0)))

## 敌人整体倍率：立绘与两个碰撞形状一起缩放，1.0 = 原始大小。
## 想改大小只改 DescentLayout.gd 的 ENEMY_SCALE（按章节）或 gameplay.json 的
## enemy.scale（全局兜底），不要单独动 sprite 或 shape，否则剑会砍空、
## 玩家会被隔空扣血。
func _apply_scale(k: float) -> void:
    if is_equal_approx(k, 1.0):
        return
    for child: Node2D in $Visual.get_children():
        child.scale *= k
        child.position *= k
    var body := $CollisionShape2D.shape as RectangleShape2D
    var half := body.size.y * 0.5 if body else 12.5
    for node: CollisionShape2D in [$CollisionShape2D, $Contact/Shape]:
        # 同一场景的多个实例共用 .tscn 里的形状资源，先复制再改，
        # 否则倍率会在各个敌人之间累乘，越刷越大。
        var shape := node.shape.duplicate()
        if shape is RectangleShape2D:
            shape.size *= k
        elif shape is CircleShape2D:
            shape.radius *= k
        node.shape = shape
    # 以脚底为锚点向上长：布局给的 y 是按原始体型算的，抬高半个身体的差值，
    # 敌人变高后脚仍踩在原来的地面上，不会陷进地板。
    position.y -= half * (k - 1.0)

func _physics_process(delta: float) -> void:
    if health <= 0:
        return
    if global_position.x >= patrol.y or is_on_wall() and direction > 0.0:
        direction = -1.0
    elif global_position.x <= patrol.x or is_on_wall() and direction < 0.0:
        direction = 1.0
    velocity.x = direction * float(tuning["speed"])
    velocity.y = minf(velocity.y + float(tuning["gravity"]) * delta, tuning["max_fall_speed"])
    move_and_slide()
    flash_left = maxf(flash_left - delta, 0.0)
    $Visual.modulate = Color("#ffe1bc") if flash_left > 0.0 else Color.WHITE
    $Visual.scale.x = direction
    for player in $Contact.get_overlapping_bodies():
        player.take_damage(int(tuning["contact_damage"]), global_position.x)

## Apply a hit once and broadcast defeat before freeing the entity.
func take_damage(amount: int) -> void:
    if health <= 0:
        return
    health -= amount
    flash_left = tuning["hit_flash"]
    if health <= 0:
        EventBus.enemy_defeated.emit(enemy_type)
        queue_free()

