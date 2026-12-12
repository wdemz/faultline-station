extends "res://scripts/descent/Descent.gd"

const Rope := preload("res://scripts/levels/BelfryRope.gd")
const Vine := preload("res://scripts/levels/BelfryVine.gd")
const Crow := preload("res://scripts/levels/BelfryCrow.gd")
const GRIP_OFFSET := Vector2(0, 13)
const CLIMB_SPEED := 142.0
const LANDINGS := [Layout.BELFRY_CP_WEST, Layout.BELFRY_CP_EAST, Layout.BELFRY_CP_TOWER]
const ROPE_PROMPT_HOME := Vector2(306, 617) - SIGN_SIZE / 2.0
const ROPE_GUIDE_AREA := Rect2(245, 625, 105, 72)
const TOWER_FLOOR := 465.0
const BELL_REACH := 86.0
const BELL_RESTRIKE_DELAY := 0.72

@onready var rope: Rope = $SwingRope
@onready var vines: Array[Node] = $ClimbingVines.get_children()
@onready var backdrop: Sprite2D = $Backdrop/Sky
@onready var bell: Sprite2D = $Architecture/Bell
@onready var bell_chime: AudioStreamPlayer2D = $Architecture/Bell/Chime
@onready var crows: Array[Node] = $Crows.get_children()

var _vine: Vine
var _on_rope := false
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
    player.traversal_motion = _traverse
    player.died.connect(_release_traversal)
    _rope_prompt = _sign("向右跳，按住 W 抓绳",
        Vector2(306, 617), Color("#e2e9e9"))
    _rope_prompt.hide()
    _bell_prompt = _sign("J  敲钟", Vector2(bell.position.x, TOWER_FLOOR - 38.0),
        Color("#fff0c9"))
    _bell_prompt.hide()
    player.attack_started.connect(_ring_bell)
    get_viewport().size_changed.connect(_fit_backdrop)


func _build_scenery() -> void:
    _fit_backdrop()


func _process(delta: float) -> void:
    super._process(delta)
    _position_backdrop()
    _bell_prompt.visible = _at_bell()
    var at: Vector2 = player.position
    var show_guide := _on_rope or ROPE_GUIDE_AREA.has_point(at)
    if _rope_prompt_held != _on_rope:
        _rope_prompt_held = _on_rope
        _rope_prompt.text = "D  向右荡   ·   空格  松手" if _on_rope else "向右跳，按住 W 抓绳"
        if not _on_rope:
            _rope_prompt.position = ROPE_PROMPT_HOME
    if rope.guide_visible != show_guide:
        _rope_prompt.visible = show_guide
        rope.guide_visible = show_guide
        rope.queue_redraw()
    if _on_rope:
        _move_prompt(_rope_prompt, at + Vector2(0, -37))


func _at_bell() -> bool:
    return (not transferring and player.health > 0 and _standing_on_floor(TOWER_FLOOR)
        and absf(player.global_position.x - bell.global_position.x) <= BELL_REACH)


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


func _release_traversal() -> void:
    _vine = null
    _on_rope = false
    _rope_cooldown = 0.0
    _last_landing = ""
    rope.release()


func _traverse(delta: float) -> bool:
    var horizontal := Input.get_axis("move_left", "move_right")
    var vertical := Input.get_axis("move_up", "move_down")
    var jump := Input.is_action_just_pressed("jump")
    if _on_rope:
        if jump:
            _on_rope = false
            _rope_cooldown = 0.36
            var momentum := rope.release_speed()
            rope.release()
            player.velocity = Vector2(
                clampf(momentum.x + horizontal * 72.0, -270.0, 270.0),
                clampf(momentum.y - 265.0, -380.0, -225.0))
            player.move_and_slide()
        else:
            rope.swing(delta, horizontal)
            player.global_position = rope.handle() + GRIP_OFFSET
            player.velocity = rope.release_speed()
        return true

    _rope_cooldown = maxf(0.0, _rope_cooldown - delta)
    if _rope_cooldown > 0.14 and not player.is_on_floor():
        if horizontal != 0.0:
            player.velocity.x = move_toward(player.velocity.x, horizontal * 244.0, delta * 720.0)
        if jump:
            player.velocity.y = player.tuning["jump_force"]
        else:
            player.velocity.y += float(player.tuning["gravity"]) * delta
        player.move_and_slide()
        return true
    if (_rope_cooldown == 0.0 and _vine == null and not jump and not player.is_grounded()
            and Input.is_action_pressed("move_up")
            and rope.try_grab(player.global_position - GRIP_OFFSET, player.velocity)):
        _on_rope = true
        player.global_position = rope.handle() + GRIP_OFFSET
        player.velocity = rope.release_speed()
        return true

    if _vine == null and vertical != 0.0:
        _vine = _find_vine(vertical)
    if _vine == null:
        return false
    if jump:
        _vine = null
        player.velocity = Vector2(horizontal * 205.0, -310.0)
        player.move_and_slide()
        return true
    var upper := _vine.global_position.y - float(player.body_half_height()) - 1.0
    var lower := upper + _vine.height
    var next_y: float = player.global_position.y + vertical * CLIMB_SPEED * delta
    player.global_position = Vector2(_vine.global_position.x, clampf(next_y, upper, lower))
    player.velocity = Vector2(0, vertical * CLIMB_SPEED)
    if (vertical < 0.0 and next_y <= upper) or (vertical > 0.0 and next_y >= lower):
        _vine = null
        player.velocity = Vector2.ZERO
    return true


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
