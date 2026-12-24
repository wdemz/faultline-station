extends CharacterBody2D
## Patrol between level-defined limits and damage any overlapping player.
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const Strike = preload("res://scripts/weapon/ElementStrike.gd")
var elements := preload("res://scripts/weapon/ElementStatus.gd").new()
var tuning: Dictionary
var patrol: Vector2
var enemy_type := "BasicEnemy"
var health: int
var direction := 1.0
var flash_left := 0.0

func _ready() -> void:
    tuning = Config.read(Constants.GAMEPLAY)["enemy"]
    health = tuning["max_health"]
    add_to_group(Strike.GROUP)

func _physics_process(delta: float) -> void:
    if health > 0:
        elements.advance(self,delta)
    if health <= 0:
        return
    if global_position.x >= patrol.y or is_on_wall() and direction > 0.0:
        direction = -1.0
    elif global_position.x <= patrol.x or is_on_wall() and direction < 0.0:
        direction = 1.0
    velocity.x = direction * float(tuning["speed"]) * elements.speed
    velocity.y = minf(velocity.y + float(tuning["gravity"]) * delta, tuning["max_fall_speed"])
    move_and_slide()
    flash_left = maxf(flash_left - delta, 0.0)
    $Visual.modulate = Color("#ffe1bc") if flash_left > 0.0 else Color.WHITE
    $Visual.scale.x = direction
    for player in $Contact.get_overlapping_bodies():
        if player.try_guard(global_position.x):
            # Turn away instead of passing through a held guard and
            # delivering an unavoidable hit from the other side.
            direction = player.facing
            continue
        player.take_damage(int(tuning["contact_damage"]), global_position.x)

func element_center() -> Vector2:
    return global_position

func element_alive() -> bool:
    return health > 0 and not is_queued_for_deletion()

func element_damage(damage: int) -> void:
    take_damage(damage)

func take_damage(amount: int) -> void:
    receive_weapon_hit(amount,null)

func receive_weapon_hit(amount: int, strike: Strike) -> void:
    if health <= 0:
        return
    var lost := mini(health,amount)
    health -= lost
    if strike:
        strike.landed(self,lost)
    Soundscape.action("sentinel", -10, .87 if amount > 1 else 1.0)
    flash_left = tuning["hit_flash"]
    if health <= 0:
        EventBus.enemy_defeated.emit(enemy_type)
        queue_free()

