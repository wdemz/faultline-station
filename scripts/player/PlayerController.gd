extends CharacterBody2D
## Input → base velocity → unlocked abilities → movement → presentation state.
const State = preload("res://scripts/player/PlayerState.gd").Value
const Component = preload("res://scripts/abilities/AbilityComponent.gd")
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const Moves = preload("res://scripts/weapon/WeaponMoves.gd")
const Projectile = preload("res://scripts/weapon/WeaponProjectile.gd")
const Strike = preload("res://scripts/weapon/ElementStrike.gd")
const FX = preload("res://scripts/weapon/ElementFX.gd")
var active_strike: Strike
const Type = Weapon.WeaponType
# 关卡原本以 1 点伤害、普通剑的挥击节奏为基准，保留职业和连段的相对倍率。
const REFERENCE_ATTACK := 12.0
const REFERENCE_SPEED := 1.2
const COMBO_WINDOW := 0.30
const ATTACK_BUFFER := 0.16
const GROUND_COMBO := [&"attack", &"rising_cut", &"thrust", &"cleave", &"finisher"]
const CHAIN := [&"chain_1", &"chain_2", &"chain_3", &"chain_4", &"chain_5"]
# Beat lengths in 60 Hz ticks. Accelerate through the third cut, then
# leave room for the last two heavier strokes to turn and follow through.
const CHAIN_BEATS := [21, 18, 16, 23, 40]
const CHARGE_TIME := 1.35
const PARRY_WINDOW := 0.15
const PARRY_COOLDOWN := 0.35
const GUARD_FLASH_TIME := 0.20
const RIPOSTE_WINDOW := 0.50
# The wind peaks 80 ms into each blade sample, just before contact.
const SWING_LEAD := 0.10

signal health_changed(current: float, maximum: int)
signal died
signal attack_started
signal attack_hit_frame(bounds: Rect2)
signal shot_released(bounds: Rect2)
signal weapon_changed(weapon: Weapon)
signal floor_impact(collider: Object, speed: float)
signal action_cued(action: StringName, duration: float)
var tuning: Dictionary
var health: float
var warded := false
var facing := 1.0
var state := State.IDLE
var components: Array[Component] = []
var attack_left := 0.0
var attack_in_sprite := false
var ground_combo_size := 1
var attack_step := 0
var attack_clip: StringName = &""
var equipped_weapon: Weapon
var shot_socket: Callable
var attack_kind: int = Type.SWORD
var contact_tick := -1
var last_hit_critical := false
var _combat_rng := RandomNumberGenerator.new()
var _swing_power := 1.0
var _swing_crit := 0.0
var charging := false
var charge_progress := 0.0
var charge_level := 0
var guarding := false
var guard_time := 0.0
var guard_flash := 0.0
var perfect_guard := false
var riposte_left := 0.0
var hurt_left := 0.0
var hurt_direction := 0.0
var immunity_left := 0.0
var ground_motion: Callable
var following_ground_path := false
var motion_action: StringName = &""
var motion_progress := 0.0
var wall_approach := false
var _hit_due := false
var _combo_left := 0.0
var _queued_action: StringName = &""
var _chain_next := -1
var _attack_length := 0.0
var _parry_cooldown := 0.0
var _parry_ready := false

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
    wall_approach = false
    for component in components:
        component.tick(self, delta)
    immunity_left = maxf(0.0, immunity_left - delta)
    hurt_left = maxf(0.0, hurt_left - delta)
    guard_flash = maxf(0.0, guard_flash - delta)
    riposte_left = maxf(0.0, riposte_left - delta)
    _parry_cooldown = maxf(0.0, _parry_cooldown - delta)
    if guard_flash == 0.0:
        perfect_guard = false
    if attack_left > 0.0:
        var previous := attack_left
        attack_left = maxf(0.0, attack_left - delta)
        if is_zero_approx(attack_left):
            attack_left = 0.0
        # Crossing the contact frame resolves once, including on a long frame.
        var contact := _attack_length * (1.0 - attack_contact())
        if previous > contact + SWING_LEAD and attack_left <= contact + SWING_LEAD:
            _swing_sound()
        _hit_due = previous > contact and attack_left <= contact
        if attack_left == 0.0 and not _hit_due:
            charge_progress = 0.0
            charge_level = 0
            attack_clip = &""
    else:
        _combo_left = maxf(0.0, _combo_left - delta)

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
        if input["x"] != 0.0 and not following_ground_path and attack_left == 0.0 and not charging:
            facing = signf(input["x"])
        if input["jump"]:
            reset_ground_combo()
            if was_grounded:
                Soundscape.action("jump", -17)
            _apply_jump()
        for component in components:
            if component.apply_motion(self, input):
                ability_motion = true
                break
        var on_foot: bool = was_grounded and not input["jump"] and not ability_motion
        _combat_input(delta, on_foot)
        # An interaction can take over the player synchronously on attack_started.
        if state == State.DEATH or not is_physics_processing():
            return
        if on_foot and attack_in_sprite and (guarding or charging or attack_left > 0.0):
            # Apply the same constraint to straight floors and projected stairs.
            var stride: float = 0.0 if guarding or charging else Moves.PROFILES[attack_kind].stride
            velocity.x *= stride
            input["x"] *= stride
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
    if was_grounded and not is_grounded():
        _leave_ground()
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

func cue_action(action: StringName, duration: float, source_x := INF) -> void:
    if action == &"hurt":
        hurt_direction = signf(global_position.x - source_x) if is_finite(source_x) else -facing
    if action == &"bell" and attack_in_sprite and attack_left > 0.0:
        # Even a skill input near the bell resolves as a single upward strike.
        reset_ground_combo()
        attack_clip = &"bell"
        _attack_length = duration
        attack_left = duration
    action_cued.emit(action, duration)

## Stop attacks and movement when a scene takes control, keeping earned abilities.
func cancel_actions() -> void:
    _cancel_combat()
    motion_action = &""
    wall_approach = false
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

func reset_ground_combo() -> void:
    attack_step = 0
    _combo_left = 0.0
    _queued_action = &""
    _chain_next = -1

func _cancel_combat() -> void:
    reset_ground_combo()
    attack_left = 0.0
    attack_clip = &""
    _hit_due = false
    guarding = false
    guard_time = 0.0
    guard_flash = 0.0
    perfect_guard = false
    riposte_left = 0.0
    _parry_cooldown = 0.0
    charging = false
    charge_level = 0
    charge_progress = 0.0

func _leave_ground() -> void:
    if charging or guarding or guard_flash > 0.0 or attack_clip in CHAIN or attack_clip == &"charged":
        _cancel_combat()
    else:
        reset_ground_combo()
        if attack_left > 0.0 and attack_in_sprite:
            attack_clip = &"air_attack"

func _combat_input(delta: float, on_foot: bool) -> void:
    var pressed := Input.is_action_just_pressed("attack")
    if not attack_in_sprite:
        # The original station character has one immediate attack.
        if pressed and attack_left == 0.0:
            _start_attack(&"attack")
        return
    if not on_foot:
        if motion_action == &"wall" or (motion_action == &"dash" and is_grounded()):
            _cancel_combat()
            return
        _leave_ground()
        if pressed and attack_left == 0.0:
            _start_attack(&"air_attack")
        return

    var link := Input.is_action_just_pressed("chain")
    var block := Input.is_action_pressed("guard")
    var wind_up := Input.is_action_pressed("charge")
    if attack_left > 0.0 or _hit_due:
        # Let the active pose and its single damage event finish before a
        # stance can cancel recovery. A scripted bell strike accepts no links.
        var can_link := _combo_left > 0.0 or attack_clip in CHAIN or attack_clip == &"charged"
        if can_link and (block or wind_up) and not _hit_due and attack_progress() >= attack_contact():
            _cancel_combat()
        else:
            if link and _combo_left > 0.0:
                _queued_action = &"chain"
            elif pressed and can_link and _chain_next < 0 and attack_left <= ATTACK_BUFFER:
                _queued_action = &"attack"
            return

    if pressed and riposte_left > 0.0:
        _cancel_combat()
        Soundscape.action("draw", -13, 1.45)
        attack_step = ground_combo_size - 1
        _combo_left = COMBO_WINDOW
        _start_attack(&"finisher")
        return
    if block:
        _hold_guard(delta)
        return
    guarding = false
    guard_time = 0.0
    if wind_up:
        _hold_charge(delta)
        return
    if charging:
        charging = false
        _start_attack(&"charged", 0.60)
        return
    if _chain_next >= 0 or link or _queued_action == &"chain":
        var index := maxi(0, _chain_next)
        reset_ground_combo()
        if index + 1 < CHAIN.size():
            _chain_next = index + 1
        _start_attack(CHAIN[index], CHAIN_BEATS[index] / 60.0)
    elif pressed or _queued_action == &"attack":
        attack_step = (attack_step + 1) % ground_combo_size if _combo_left > 0.0 else 0
        _combo_left = COMBO_WINDOW
        _start_attack(GROUND_COMBO[attack_step])

func _hold_guard(delta: float) -> void:
    if guarding:
        guard_time += delta
        return
    reset_ground_combo()
    charging = false
    charge_level = 0
    charge_progress = 0.0
    guarding = true
    Soundscape.action("draw", -19, .85)
    _parry_ready = _parry_cooldown <= 0.0
    _parry_cooldown = PARRY_COOLDOWN

func _hold_charge(delta: float) -> void:
    if not charging:
        reset_ground_combo()
        charging = true
        Soundscape.action("draw", -17)
        riposte_left = 0.0
        guard_flash = 0.0
        perfect_guard = false
    charge_progress = minf(1.0, charge_progress + delta / CHARGE_TIME)
    var previous := charge_level
    charge_level = mini(3, floori(charge_progress * 3.0 + 0.00001))
    if charge_level > previous:
        Soundscape.action("tier_%d" % charge_level, -16 + charge_level, 1.0, false)

# 背包预览与战斗共用同一套职业、武器倍率。连段和蓄力只在实际出招时叠加。
func _weapon_power(stats: Dictionary) -> float:
    return maxf(1.0, float(stats.attack) / REFERENCE_ATTACK)

func _weapon_tempo(kind: int, stats: Dictionary) -> float:
    return REFERENCE_SPEED / maxf(0.1, stats.attack_speed) * Moves.PROFILES[kind].tempo

func _damage(power: float) -> int:
    return maxi(1, roundi(float(tuning.attack_damage) * power))

func normal_attack(weapon: Weapon) -> Dictionary:
    var stats := weapon.get_final_stats()
    var damage := _damage(_weapon_power(stats))
    return {"damage":damage, "critical":damage * 2,
        "duration":tuning.attack_time * _weapon_tempo(weapon.base_type, stats)}

func weapon_reach(kind: int, charged := false) -> float:
    var base: float = tuning.attack_reach
    if kind == Type.SWORD:
        return base
    var reach: float = Moves.PROFILES[kind].reach + maxf(0, base - 120)
    if not Moves.ranged(kind):
        if charged:
            reach += 10
        if not attack_in_sprite:
            reach *= 0.52
    return reach

func equip_weapon(weapon: Weapon, rolls: RandomNumberGenerator = null) -> void:
    if equipped_weapon != weapon:
        # 换装清除旧武器连段、蓄力及暴击缓存，已发射的箭与魔法弹保留原伤害。
        _cancel_combat()
        last_hit_critical = false
        _swing_power = _weapon_power(weapon.get_final_stats()) if weapon else 1.0
    equipped_weapon = weapon
    attack_kind = weapon.base_type if weapon else Type.SWORD
    if rolls != null:
        _combat_rng = rolls
    weapon_changed.emit(weapon)


func weapon_motion() -> StringName:
    if attack_clip == &"bell" or (not charging and attack_left <= 0.0):
        return &""
    return Moves.motion(attack_kind, attack_clip)


func _swing_sound() -> void:
    if attack_clip == &"bell" or attack_kind == Type.SWORD:
        Soundscape.swing(attack_clip, charge_level, attack_in_sprite)
    elif attack_kind == Type.AXE:
        Soundscape.action("cleave", -10, 0.83)
    elif attack_kind == Type.DAGGER:
        Soundscape.action("thrust", -14, 1.28)


func _start_attack(clip: StringName, duration := 0.0) -> void:
    _queued_action = &""
    riposte_left = 0.0
    attack_clip = clip
    _attack_length = duration if duration > 0.0 else float(tuning["attack_time"])
    # 每次起手只读一次最终属性。普通、空中、连段和蓄力释放共用同一物理时钟。
    _swing_power = 1.0
    _swing_crit = 0.0
    last_hit_critical = false
    if equipped_weapon:
        var stats := equipped_weapon.get_final_stats()
        _swing_power = _weapon_power(stats)
        _swing_crit = stats.crit_rate
        _attack_length *= _weapon_tempo(attack_kind, stats)
    attack_left = _attack_length
    attack_started.emit()
    # Bell and hammer interactions can replace or cancel the clip synchronously.
    if attack_left > 0.0:
        if _attack_length * attack_contact() <= SWING_LEAD:
            _swing_sound()
        elif not Moves.ranged(attack_kind) and attack_clip in [&"attack", &"chain_1", &"air_attack"]:
            Soundscape.action("draw", -20)
    if attack_left > 0.0 and attack_contact() == 0.0:
        _hit_due = true

## The sprite and the gameplay hit use the same physics clock.
func attack_progress() -> float:
    return 1.0 - attack_left / _attack_length if _attack_length > 0.0 else 1.0

func attack_contact() -> float:
    if attack_kind != Type.SWORD and attack_clip != &"bell":
        return Moves.PROFILES[attack_kind].contact
    if attack_clip in CHAIN:
        return 0.49
    if attack_clip == &"charged":
        return 0.44
    return float(tuning.get("attack_hit_at", 0.0))

func attack_damage() -> int:
    var multiplier := 1 + charge_level if attack_clip == &"charged" else 1
    var damage := _damage(multiplier * _swing_power)
    return damage * (2 if last_hit_critical else 1)

func _resolve_hit() -> void:
    contact_tick = Engine.get_physics_frames()
    # 仅在到达接触帧时掷一次。信号订阅者与多碰撞体查询共享结果，读取伤害不再消耗随机数。
    last_hit_critical = _swing_crit > 0.0 and (_swing_crit >= 1.0 or _combat_rng.randf() < _swing_crit)
    var bounds := attack_bounds()
    var damage := attack_damage()
    var strike := Strike.new(self,equipped_weapon) if equipped_weapon and attack_clip != &"bell" else null
    if Moves.ranged(attack_kind) and attack_clip != &"bell":
        var magic := attack_kind == Type.STAFF
        var origin := global_position + Vector2(20.0 * facing, -8.0 * gravity_sign())
        if shot_socket.is_valid():
            origin = shot_socket.call(magic)
        Soundscape.action("arcane" if magic else "arrow", -13)
        var shot := Projectile.new()
        get_parent().add_child(shot)
        shot.launch(self, origin, facing, gravity_sign(), bounds.size.x, damage, magic, not is_grounded(), strike)
        # 环境机关仍然响应放手动作，但不触发近战伤害。
        shot_released.emit(Rect2(origin - Vector2(8, 8), Vector2(16, 16)))
        return
    if strike:
        FX.spawn(self,Vector2(global_position.x,bounds.get_center().y),strike.kind,FX.Mode.SWING,
            Vector2(bounds.size.x*facing,bounds.size.y))
    active_strike = strike
    attack_hit_frame.emit(bounds)
    active_strike = null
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
            if strike and enemy.has_method("receive_weapon_hit"):
                enemy.receive_weapon_hit(damage,strike)
            else:
                enemy.take_damage(damage)
    if strike:
        strike.finish()

func attack_bounds() -> Rect2:
    var size := Vector2(tuning["attack_reach"], tuning["attack_height"])
    if attack_kind != Type.SWORD and attack_clip != &"bell":
        var style: Dictionary = Moves.PROFILES[attack_kind]
        # 保留彼岸职业原有的额外触及距离。
        var reach := weapon_reach(attack_kind, attack_clip == &"charged")
        var height: float = style.height
        if not attack_in_sprite and not Moves.ranged(attack_kind):
            height *= 0.6
        var center_y := global_position.y + float(tuning.get("attack_offset_y", 0.0)) * gravity_sign()
        return Rect2(global_position.x - (reach if facing < 0 else 0.0), center_y - height * 0.5, reach, height)
    # Extra coverage follows the forward extension of the blade in each pose.
    match attack_clip:
        &"thrust": size.x += 17.0
        &"finisher": size.x += 4.0
        &"chain_5": size.x += 7.0
        &"charged": size.x += 10.0
    var origin := global_position - Vector2(size.x if facing < 0.0 else 0.0, size.y * 0.5)
    origin.y += float(tuning.get("attack_offset_y", 0.0)) * gravity_sign()
    return Rect2(origin, size)

## Source positions are in world space. A held guard stops frontal hits,
## with one timed counter per lift, even on repeated body overlaps.
func try_guard(source_x: float) -> bool:
    if not guarding or not is_grounded() or (source_x - global_position.x) * facing < 0.0:
        return false
    if guard_flash <= 0.0:
        perfect_guard = _parry_ready and guard_time < PARRY_WINDOW
        _parry_ready = false
        guard_flash = GUARD_FLASH_TIME
        Soundscape.action("parry" if perfect_guard else "block", -9)
        if perfect_guard:
            riposte_left = RIPOSTE_WINDOW
    return true

## Contact damage starts knockback and a timed immunity window.
func take_damage(amount: int, source_x: float, pierces_guard := false) -> void:
    if amount <= 0 or health <= 0 or immunity_left > 0.0 or (not pierces_guard and try_guard(source_x)):
        return
    immunity_left = tuning["invulnerable_time"]
    hurt_left = tuning["hurt_time"]
    cancel_actions()
    var away := signf(global_position.x - source_x)
    velocity = Vector2((away if away != 0.0 else -facing) * float(tuning["knockback"]),
        float(tuning["hurt_lift"]) * gravity_sign())
    hurt_direction = signf(velocity.x)
    var damage := amount * (0.6 if warded and not pierces_guard else 1.0)
    set_health(health - damage)
    EventBus.player_damaged.emit(damage)
    if health == 0:
        die()
    else:
        _update_state()

## These cues only affect health, and leave a minimum of one percent to keep the encounter nonlethal.
func take_reminder_damage(fraction: float) -> void:
    var maximum := float(tuning["max_health"])
    var before := health
    set_health(maxf(minf(before, maximum * 0.01), before - maximum * clampf(fraction, 0.0, 0.06)))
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
    Soundscape.action("death", -13, 1.0, false)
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
    slash.visible = state == State.ATTACK and not attack_in_sprite and equipped_weapon == null

func _sync_facing() -> void:
    visual.scale.x = facing
    slash.scale.x = facing

