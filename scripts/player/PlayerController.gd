extends CharacterBody2D
## Input → base velocity → unlocked abilities → movement → presentation state.
const State = preload("res://scripts/player/PlayerState.gd").Value
const Component = preload("res://scripts/abilities/AbilityComponent.gd")
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")

signal health_changed(current: float, maximum: int)
signal died
signal attack_started
signal attack_hit_frame(bounds: Rect2)
signal floor_impact(collider: Object, speed: float)
signal action_cued(action: StringName, duration: float)
var tuning: Dictionary
var health: float
var facing := 1.0
var state := State.IDLE
var components: Array[Component] = []
var attack_left := 0.0
var attack_in_sprite := false
var hurt_left := 0.0
var immunity_left := 0.0
var ground_motion: Callable
var following_ground_path := false
var motion_action: StringName = &""
var motion_progress := 0.0
var _hit_due := false

@onready var visual: Node2D = $Visual
@onready var slash: Polygon2D = $Slash
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
    tuning = Config.read(Constants.GAMEPLAY)["player"]
    health = int(tuning["max_health"])
    camera.position_smoothing_speed = tuning["camera_speed"]
    camera.position_smoothing_enabled = true
    AbilityManager.ability_unlocked.connect(_install)
    for id: String in AbilityManager.unlocked_abilities:
        _install(id)
    var reach: float = tuning["attack_reach"]
    var half_height: float = float(tuning["attack_height"]) / 2.0
    slash.polygon = PackedVector2Array([
        Vector2(0, -half_height), Vector2(reach * 0.72, -half_height),
        Vector2(reach, 0), Vector2(reach * 0.72, half_height), Vector2(0, half_height)
    ])

## Scripted traversal shares the regular ability, hurt and immunity clocks.
func _tick_timers(delta: float) -> void:
    motion_action = &""
    for component in components:
        component.tick(self, delta)
    immunity_left = maxf(0.0, immunity_left - delta)
    hurt_left = maxf(0.0, hurt_left - delta)
    if attack_left > 0.0:
        var previous := attack_left
        attack_left = maxf(0.0, attack_left - delta)
        if is_zero_approx(attack_left):
            attack_left = 0.0
        # Crossing the contact frame resolves once, including on a long frame.
        var contact := float(tuning["attack_time"]) * (1.0 - float(tuning.get("attack_hit_at", 0.0)))
        _hit_due = previous > contact and attack_left <= contact

## Handle the same input snapshot for all installed abilities.
func _physics_process(delta: float) -> void:
    if state == State.DEATH:
        return
    var was_grounded := is_grounded()
    _tick_timers(delta)
    var down := gravity_sign()
    velocity.y = minf(velocity.y * down + float(tuning["gravity"]) * delta,
        tuning["max_fall_speed"]) * down
    var input := {
        "x": Input.get_axis("move_left", "move_right"),
        "y": Input.get_axis("move_up", "move_down"),
        "jump": Input.is_action_just_pressed("jump"),
        "dash": Input.is_action_just_pressed("dash")
    }
    var ability_motion := false
    if hurt_left == 0.0:
        velocity.x = input["x"] * float(tuning["speed"])
        # Backstepping should not move an in-progress swing to the other side.
        if input["x"] != 0.0 and not following_ground_path and attack_left == 0.0:
            facing = signf(input["x"])
        if input["jump"]:
            _apply_jump()
        for component in components:
            if component.apply_motion(self, input):
                ability_motion = true
                break
        if attack_left == 0.0 and Input.is_action_just_pressed("attack"):
            _attack()
            # An interaction can take over the player synchronously on attack_started.
            if state == State.DEATH or not is_physics_processing():
                return
    var use_ground_motion: bool = hurt_left == 0.0 and not ability_motion and not input["jump"]
    var swing_facing := facing
    following_ground_path = ground_motion.is_valid() and ground_motion.call(input["x"], delta,
        was_grounded, use_ground_motion)
    # Projected stair paths can reverse the walking direction mid-swing.
    if following_ground_path and attack_left > 0.0:
        facing = swing_facing
    if not following_ground_path:
        var fall_speed := velocity.y * down
        move_and_slide()
        if not was_grounded and is_on_floor() and fall_speed > 0.0 and floor_impact.has_connections():
            for index in get_slide_collision_count():
                var contact := get_slide_collision(index)
                if contact.get_normal().dot(up_direction) >= cos(floor_max_angle):
                    floor_impact.emit(contact.get_collider(), fall_speed)
    _update_state()
    # The contact pose uses this tick's position, including jumps and dashes.
    if _hit_due:
        _hit_due = false
        _resolve_hit()

func _apply_jump() -> void:
    if is_grounded():
        velocity.y = float(tuning["jump_force"]) * gravity_sign()

func gravity_sign() -> float:
    return -up_direction.y

func set_gravity_inverted(inverted: bool) -> void:
    if inverted != (gravity_sign() < 0.0):
        following_ground_path = false
    up_direction = Vector2.DOWN if inverted else Vector2.UP
    visual.scale.y = gravity_sign()
    slash.scale.y = gravity_sign()

func cue_action(action: StringName, duration: float) -> void:
    action_cued.emit(action, duration)

## Stop attacks and movement when a scene takes control, keeping earned abilities.
func cancel_actions() -> void:
    attack_left = 0.0
    _hit_due = false
    motion_action = &""
    cue_action(&"", 0.0)
    _sync_facing()
    slash.hide()
    for component in components:
        component.cancel_motion()
    if state == State.ATTACK:
        state = State.IDLE if is_grounded() else State.JUMP

## Add an ability and resolve motion arbitration in descending priority.
func _install(id: String) -> void:
    var component := AbilityManager.create_component(id)
    if component != null:
        components.append(component)
        components.sort_custom(func(a: Component, b: Component) -> bool:
            return a.priority() > b.priority()
        )

func _attack() -> void:
    attack_left = tuning["attack_time"]
    attack_started.emit()
    if attack_left > 0.0 and tuning.get("attack_hit_at", 0.0) == 0.0:
        _hit_due = true

## The sprite and the gameplay hit use the same physics clock.
func attack_progress() -> float:
    return 1.0 - attack_left / float(tuning["attack_time"])

func _resolve_hit() -> void:
    var bounds := attack_bounds()
    attack_hit_frame.emit(bounds)
    var shape := RectangleShape2D.new()
    shape.size = bounds.size
    var query := PhysicsShapeQueryParameters2D.new()
    query.shape = shape
    query.transform = Transform2D(0.0, bounds.get_center())
    query.collision_mask = Constants.ENEMY
    var damaged := {}
    for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
        # A body may expose several hurt shapes in the same query.
        var enemy: Object = hit["collider"]
        if not damaged.has(enemy) and enemy.has_method("take_damage"):
            damaged[enemy] = true
            enemy.take_damage(int(tuning["attack_damage"]))

func attack_bounds() -> Rect2:
    var size := Vector2(tuning["attack_reach"], tuning["attack_height"])
    var origin := global_position - Vector2(size.x if facing < 0.0 else 0.0, size.y * 0.5)
    origin.y += float(tuning.get("attack_offset_y", 0.0)) * gravity_sign()
    return Rect2(origin, size)

## Contact damage starts knockback and a timed immunity window.
func take_damage(amount: int, source_x: float) -> void:
    if amount <= 0 or health <= 0 or immunity_left > 0.0:
        return
    immunity_left = tuning["invulnerable_time"]
    hurt_left = tuning["hurt_time"]
    cancel_actions()
    var away := signf(global_position.x - source_x)
    velocity = Vector2((away if away != 0.0 else -facing) * float(tuning["knockback"]),
        float(tuning["hurt_lift"]) * gravity_sign())
    set_health(health - amount)
    EventBus.player_damaged.emit(amount)
    if health == 0:
        die()
    else:
        _update_state()

## These cues only affect health, and leave a minimum of one percent to keep the encounter nonlethal.
func take_reminder_damage(fraction: float) -> void:
    var maximum := float(tuning["max_health"])
    var before := health
    set_health(maxf(minf(before, maximum * 0.01), before - maximum * clampf(fraction, 0.0, 0.05)))
    if health < before:
        EventBus.player_damaged.emit(before - health)

## Set health when restoring progress, respawning or taking a hit.
func set_health(value: float) -> void:
    var maximum := int(tuning["max_health"])
    health = clampf(value, 0.0, maximum)
    health_changed.emit(health, maximum)

func die() -> void:
    if state == State.DEATH:
        return
    cancel_actions()
    following_ground_path = false
    hurt_left = 0.0
    velocity = Vector2.ZERO
    state = State.DEATH
    if health > 0.0:
        set_health(0)
    visual.modulate = Color("#8794a5")
    died.emit()

## Place the player at a safe point and clear transient motion and ability state.
func respawn(at: Vector2) -> void:
    global_position = at
    following_ground_path = false
    cancel_actions()
    velocity = Vector2.ZERO
    state = State.IDLE
    hurt_left = 0.0
    immunity_left = tuning["invulnerable_time"]
    visual.modulate = Color.WHITE
    visual.rotation = 0.0
    visual.scale = Vector2(facing, gravity_sign())
    slash.scale = visual.scale
    set_health(int(tuning["max_health"]))
    components.clear()
    for id: String in AbilityManager.unlocked_abilities:
        _install(id)
    reset_physics_interpolation()
    camera.reset_smoothing()

func body_half_width() -> float:
    return ($CollisionShape2D.shape as RectangleShape2D).size.x / 2.0

func body_half_height() -> float:
    return ($CollisionShape2D.shape as RectangleShape2D).size.y / 2.0


func is_grounded() -> bool:
    # Godot keeps the last slide contact until the first move after a gravity flip.
    return following_ground_path or (is_on_floor() and get_floor_normal().dot(up_direction) > 0.0)

## Damage interrupts attacks. Ground contact chooses idle or run once actions clear.
func _update_state() -> void:
    if state == State.DEATH:
        return
    if hurt_left > 0.0:
        state = State.HURT
    elif attack_left > 0.0:
        state = State.ATTACK
    elif not is_grounded():
        state = State.JUMP
    elif not is_zero_approx(velocity.x) or (following_ground_path and not is_zero_approx(velocity.y)):
        state = State.RUN
    else:
        state = State.IDLE
    _sync_facing()
    visual.modulate = Color("#ff9795") if state == State.HURT else Color.WHITE
    slash.visible = state == State.ATTACK and not attack_in_sprite

func _sync_facing() -> void:
    visual.scale.x = facing
    slash.scale.x = facing

