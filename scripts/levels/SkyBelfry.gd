extends "res://scripts/descent/Descent.gd"

const Rope := preload("res://scripts/levels/BelfryRope.gd")
const Vine := preload("res://scripts/levels/BelfryVine.gd")
const Crow := preload("res://scripts/levels/BelfryCrow.gd")
const Traversal = preload("res://scripts/levels/BelfryClimbPlayer.gd").Traversal
const GRIP_OFFSET := Vector2(0, 13)
const CLIMB_SPEED := 142.0
const LEDGE_HEIGHT := 40.0
const LANDINGS := [Layout.BELFRY_CP_WEST, Layout.BELFRY_CP_EAST, Layout.BELFRY_CP_TOWER]
const ROPE_PROMPT_HOME := Vector2(306, 590)
const ROPE_GUIDE_AREA := Rect2(245, 625, 105, 72)
const TOWER_FLOOR := 465.0
const BELL_REACH := 86.0
const BELL_RESTRIKE_DELAY := 0.72
const BELL_RUNG := "belfry_bell_rung"

@onready var rope: Rope = $SwingRope
@onready var vines: Array[Node] = $ClimbingVines.get_children()
@onready var backdrop: Sprite2D = $Backdrop/Sky
@onready var bell: Sprite2D = $Architecture/Bell
@onready var bell_chime: AudioStreamPlayer2D = $Architecture/Bell/Chime
@onready var crows: Array[Node] = $Crows.get_children()

var _vine: Vine
var _vine_regrab_blocked := false
var _on_rope := false
var _grip_offset := GRIP_OFFSET
var _rope_cooldown := 0.0
var _last_landing := ""
var _rope_prompt: Label
var _rope_prompt_held := false
var _bell_prompt: Label
var _bell_swing: Tween
var _previous_interpolation := false
var _backdrop_center := Vector2.ZERO
var _backdrop_overflow := Vector2.ZERO


func _enter_tree() -> void:
    super._enter_tree()
    _previous_interpolation = get_tree().physics_interpolation
    get_tree().physics_interpolation = true


func _exit_tree() -> void:
    get_tree().physics_interpolation = _previous_interpolation
    super._exit_tree()


func _ready() -> void:
    super._ready()
    player.camera.position_smoothing_enabled = false
    player.camera.limit_top = -10_000_000
    player.camera.reset_physics_interpolation()
    if not progress.has("position"):
        player.facing = -1.0
        player.visual.scale.x = player.facing
    if profession_id == "knight":
        _grip_offset.y = Knight.GRIP_HEIGHT - player.body_half_height()
        # Taller reach must not shorten the jump window at the edge of the west platform.
        rope.minimum_grip_ratio = (Rope.GRIP_START - (_grip_offset.y - GRIP_OFFSET.y)) / Rope.LENGTH
    player.traversal_motion = _traverse
    player.died.connect(_release_traversal)
    _rope_prompt = _sign("向右跳，按住 W 抓绳", ROPE_PROMPT_HOME, Color("#e2e9e9"))
    _rope_prompt.hide()
    _bell_prompt = _sign("J  敲钟", Vector2(bell.position.x, TOWER_FLOOR - 76.0),
        Color("#fff0c9"))
    _bell_prompt.hide()
    player.attack_started.connect(_face_bell)
    player.attack_hit_frame.connect(_ring_bell.unbind(1))
    get_viewport().size_changed.connect(_fit_backdrop)


func _build_scenery() -> void:
    _fit_backdrop()


func _process(delta: float) -> void:
    super._process(delta)
    _position_backdrop()
    var show_prompt: bool = player.attack_left <= 0.0 and not transferring
    route_label.visible = show_prompt and not nearby_route.is_empty() and _standing_on_floor(TOWER_FLOOR)
    _bell_prompt.visible = show_prompt and _at_bell() and not route_label.visible
    var at: Vector2 = player.position
    var show_guide := _on_rope or ROPE_GUIDE_AREA.has_point(at)
    if _rope_prompt_held != _on_rope:
        _rope_prompt_held = _on_rope
        _rope_prompt.text = "D  向右荡   ·   空格  松手" if _on_rope else "向右跳，按住 W 抓绳"
        if not _on_rope:
            _rope_prompt.position = ROPE_PROMPT_HOME - SIGN_SIZE / 2.0
    if rope.guide_visible != show_guide:
        _rope_prompt.visible = show_guide
        rope.guide_visible = show_guide
        rope.queue_redraw()
    if _on_rope:
        _move_prompt(_rope_prompt, at - _grip_offset - Vector2(0, 19))


func _standing_on_floor(floor_y: float) -> bool:
    return _vine == null and not _on_rope and super._standing_on_floor(floor_y)


func _at_bell() -> bool:
    return (not transferring and player.health > 0 and _standing_on_floor(TOWER_FLOOR)
        and absf(player.global_position.x - bell.global_position.x) <= BELL_REACH)


func _face_bell() -> void:
    if _at_bell():
        player.cue_action(&"bell", player.tuning["attack_time"])
        var direction := signf(bell.global_position.x - player.global_position.x)
        if direction != 0.0:
            player.facing = direction


func _ring_bell() -> void:
    if not _at_bell():
        return
    if _bell_swing and _bell_swing.is_running():
        if _bell_swing.get_total_elapsed_time() < BELL_RESTRIKE_DELAY:
            return
        _bell_swing.kill()

    bell_chime.play()
    for crow: Crow in crows:
        crow.scatter()
    var direction := -1.0 if player.global_position.x <= bell.global_position.x else 1.0
    _bell_swing = create_tween().set_trans(Tween.TRANS_SINE)
    _bell_swing.tween_property(bell, "rotation_degrees", direction * 28.0, 0.14)
    for angle in [-25.0, 19.0, -13.0, 8.0, -4.0, 0.0]:
        _bell_swing.tween_property(bell, "rotation_degrees", direction * angle, 0.34)
    if progress.get(BELL_RUNG) != true:
        progress[BELL_RUNG] = true
        _update_route_prompt()
        var result := save_progress()
        var message := "靠近钟楼中央，按 W 前往短梯。" if result == OK else "存档写入失败，可在暂停菜单重试。"
        hud.show_notice("钟声响起，出口已开启", message)


func _fit_backdrop() -> void:
    var screen_size := get_viewport_rect().size
    var image_size := backdrop.texture.get_size()
    var cover := maxf(screen_size.x / image_size.x, screen_size.y / image_size.y)
    backdrop.scale = Vector2.ONE * cover * 1.22
    _backdrop_center = screen_size / 2.0
    _backdrop_overflow = (image_size * backdrop.scale - screen_size) / 2.0
    _position_backdrop()


func _position_backdrop() -> void:
    var camera_center: Vector2 = player.camera.get_screen_center_position()
    var drift := (Vector2(526, 635) - camera_center) * 0.095
    var pixel := (_backdrop_center + drift.clamp(-_backdrop_overflow, _backdrop_overflow)).round()
    if backdrop.position != pixel:
        backdrop.position = pixel


func _physics_process(delta: float) -> void:
    super._physics_process(delta)
    if not _on_rope:
        rope.settle(delta)
    if transferring or player.health <= 0:
        return
    var at: Vector2 = player.position
    var landing := ""
    if _standing_on_floor(680.0):
        landing = Layout.BELFRY_CP_WEST if at.x < 466.0 else Layout.BELFRY_CP_EAST
    elif _standing_on_floor(TOWER_FLOOR):
        landing = Layout.BELFRY_CP_TOWER
    if landing != _last_landing and not landing.is_empty():
        if LANDINGS.find(landing) >= LANDINGS.find(checkpoint_id):
            _checkpoint_entered(player, landing)
    _last_landing = landing


## Touching down anywhere on a landing activates its checkpoint.
func _add_checkpoint(_entry: Dictionary) -> void:
    pass


func _snapshot() -> Dictionary:
    var state := super._snapshot()
    if not player.is_on_floor() or _on_rope or _vine != null:
        var safe_position := _checkpoint_position()
        state["position"] = [safe_position.x, safe_position.y]
    return state


func _travel(route: Dictionary) -> void:
    if _standing_on_floor(route["floor"]):
        super._travel(route)


func _route_unlocked(route: Dictionary) -> bool:
    return route.is_empty() or progress.get(BELL_RUNG) == true


func _update_route_prompt() -> void:
    if _route_unlocked(nearby_route):
        super._update_route_prompt()
    else:
        route_label.text = "J  先敲响铜钟"
        route_label.reset_size()
        route_label.show()


func _release_traversal() -> void:
    _vine = null
    _vine_regrab_blocked = false
    _on_rope = false
    _rope_cooldown = 0.0
    _last_landing = ""
    rope.release()


func _traverse(delta: float) -> Traversal:
    if player.hurt_left > 0.0:
        if _on_rope or _vine or _rope_cooldown > 0.0:
            _release_traversal()
        return Traversal.FREE
    var horizontal := Input.get_axis("move_left", "move_right")
    var vertical := Input.get_axis("move_up", "move_down")
    var jump := Input.is_action_just_pressed("jump")
    if vertical == 0.0:
        _vine_regrab_blocked = false
    if _on_rope:
        if horizontal != 0.0:
            player.facing = signf(horizontal)
        if jump:
            _on_rope = false
            _rope_cooldown = 0.36
            var momentum := rope.release_speed()
            rope.release()
            player.velocity = Vector2(
                clampf(momentum.x + horizontal * 72.0, -270.0, 270.0),
                clampf(momentum.y - 265.0, -380.0, -225.0))
            player.move_and_slide()
            return Traversal.RELEASE
        rope.swing(delta, horizontal)
        player.global_position = rope.handle() + _grip_offset
        player.velocity = rope.release_speed()
        return Traversal.SWING

    _rope_cooldown = maxf(0.0, _rope_cooldown - delta)
    if _rope_cooldown > 0.14 and not player.is_on_floor():
        if horizontal != 0.0:
            player.facing = signf(horizontal)
            player.velocity.x = move_toward(player.velocity.x, horizontal * float(player.tuning["speed"]), delta * 720.0)
        if jump:
            player.velocity.y = player.tuning["jump_force"]
        else:
            player.velocity.y += float(player.tuning["gravity"]) * delta
        player.move_and_slide()
        return Traversal.RELEASE
    if (_rope_cooldown == 0.0 and _vine == null and not jump and not player.is_grounded()
            and Input.is_action_pressed("move_up")
            and rope.try_grab(player.global_position - _grip_offset, player.velocity)):
        _on_rope = true
        player.global_position = rope.handle() + _grip_offset
        player.velocity = rope.release_speed()
        return Traversal.SWING

    if _vine == null and vertical != 0.0 and not _vine_regrab_blocked:
        _vine = _find_vine(vertical)
    if _vine == null:
        return Traversal.FREE
    if jump:
        _vine = null
        # Let the player controller launch the jump. A held climb key must release before it can grab again.
        _vine_regrab_blocked = vertical != 0.0
        return Traversal.FREE
    var upper := _vine.global_position.y - float(player.body_half_height()) - 1.0
    var lower := upper + _vine.height
    var next_y: float = player.global_position.y + vertical * CLIMB_SPEED * delta
    player.global_position = Vector2(_vine.global_position.x, clampf(next_y, upper, lower))
    player.motion_progress = 1.0 - (player.global_position.y - upper) / LEDGE_HEIGHT
    player.velocity = Vector2(0, vertical * CLIMB_SPEED)
    if (vertical < 0.0 and next_y <= upper) or (vertical > 0.0 and next_y >= lower):
        _vine = null
        player.velocity = Vector2.ZERO
        return Traversal.RELEASE
    return Traversal.CLIMB


func _find_vine(direction: float) -> Vine:
    for node in vines:
        var vine := node as Vine
        var upper := vine.global_position.y - float(player.body_half_height()) - 1.0
        var lower := upper + vine.height
        var at: Vector2 = player.global_position
        if absf(at.x - vine.global_position.x) > 17.0 or at.y < upper - 6.0 or at.y > lower + 6.0:
            continue
        if (direction < 0.0 and at.y > upper + 2.0) or (direction > 0.0 and at.y < lower - 2.0):
            return vine
    return null
