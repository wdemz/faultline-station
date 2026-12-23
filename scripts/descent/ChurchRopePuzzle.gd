extends Node2D

signal lever_pulled
signal returned_after_pull

enum Phase { FLOOR, ROPE, TURN_TO_WALL, WALL, RETURN }

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const Knight = preload("res://scripts/player/Knight.gd")
const Rope = preload("res://scripts/levels/BelfryRope.gd")
const Wall = preload("res://scripts/descent/ChurchClimbView.gd")
const HUD = preload("res://scripts/ui/HUD.gd")
const HANGING := preload("res://assets/descent/church_puzzle/hanging.png")
const CENTER := Layout.CHURCH_LIFT_FEET.x
const ANCHOR := Vector2(CENTER, -144)
const GRAB_POINT := Vector2(CENTER + 139.0, -12.0)
# Include the apex of the shortest permitted swing, even between physics ticks.
const GRAB_AREA := Rect2(GRAB_POINT - Vector2(22, 42), Vector2(53, 58))
const HAND_OFFSET := Vector2(0, -18)
const HIGHLIGHT := Color("#9cd8c4")

var enabled := true
var active: bool:
    get:
        return _phase != Phase.FLOOR

var _phase := Phase.FLOOR
var _solved := false
var _player: Player
var _hand_offset := HAND_OFFSET
var _rope: Rope
var _hanging: Sprite2D
var _wall: Wall
var _hint: Label
var _turn: Tween
var _wall_in_reach := false
var _drop_requested := false
var _reveal_pending := false


func build(player: Player, solved: bool) -> void:
    _player = player
    if _player.attack_in_sprite:
        _hand_offset = Vector2(0, _player.body_half_height() - Knight.GRIP_HEIGHT)
    _solved = solved
    z_index = 3
    _rope = Rope.new()
    _rope.name = "NaveRope"
    _rope.position = ANCHOR
    _rope.rope_length = 181.0
    # A grip too high up on this short rope cannot reach the opposite wall
    # even at the swing limit. Reserve the bottom four knots for this puzzle.
    _rope.minimum_grip_ratio = 0.86
    add_child(_rope)
    _hanging = Sprite2D.new()
    _hanging.texture = HANGING
    _hanging.centered = false
    _hanging.offset = Vector2(-16, 0)
    _hanging.position = HAND_OFFSET
    _hanging.z_index = 1
    _hanging.hide()
    _player.add_child(_hanging)
    _player.died.connect(_recover_from_death)

    var layer := CanvasLayer.new()
    layer.layer = 1
    add_child(layer)
    _wall = Wall.new()
    _wall.name = "ClimbView"
    _wall.hide()
    layer.add_child(_wall)
    _hint = Label.new()
    _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hint.add_theme_stylebox_override("normal", HUD.descent_badge(HIGHLIGHT))
    _hint.add_theme_color_override("font_color", HIGHLIGHT)
    _hint.add_theme_font_size_override("font_size", 12)
    layer.add_child(_hint)
    _hint.hide()


func handle_input(event: InputEvent) -> bool:
    if not enabled or _player.health <= 0:
        return false
    if event.is_action_pressed("jump") and _phase in [Phase.ROPE, Phase.WALL]:
        if _phase == Phase.ROPE:
            _drop_requested = true
        else:
            _return_to_nave(false)
        return true
    if not event.is_action_pressed("move_up"):
        return false
    match _phase:
        Phase.FLOOR:
            return _grab_rope()
        Phase.WALL:
            if _wall.can_pull():
                _pull_lever()
    return true


func _grab_rope() -> bool:
    var hand := _player.global_position + _hand_offset
    if _player.hurt_left > 0.0 or not _rope.try_grab(hand, _player.velocity):
        return false
    _phase = Phase.ROPE
    _player.set_physics_process(false)
    _player.cancel_actions()
    _player.motion_action = &"swing"
    _player.visual.visible = _player.attack_in_sprite
    _hanging.visible = not _player.attack_in_sprite
    _follow_rope()
    return true


func _physics_process(delta: float) -> void:
    var direction := Input.get_axis("move_left", "move_right")
    match _phase:
        Phase.ROPE:
            if _drop_requested:
                _drop_requested = false
                _drop_rope()
                return
            _rope.swing(delta, direction)
            _follow_rope()
            var in_reach := GRAB_AREA.has_point(_rope.handle())
            if _wall_in_reach != in_reach:
                _wall_in_reach = in_reach
                queue_redraw()
            if _wall_in_reach and Input.is_action_pressed("move_up"):
                _turn_to_wall()
        Phase.WALL:
            _wall.move_climber(direction, delta)
        _:
            _rope.settle(delta)


func _follow_rope() -> void:
    _player.global_position = _rope.handle() - _hand_offset
    _player.velocity = _rope.release_speed()
    _hanging.rotation = -_rope.angle * 0.23


func _drop_rope() -> void:
    var motion := _rope.release_speed()
    _release_grip()
    _player.velocity = Vector2(motion.x, clampf(motion.y, -230.0, 190.0))
    _resume_play()


func _release_grip() -> void:
    _rope.release()
    _wall_in_reach = false
    queue_redraw()


func _turn_to_wall() -> void:
    _phase = Phase.TURN_TO_WALL
    _release_grip()
    if _player.attack_in_sprite:
        _player.facing = 1.0
        _player.visual.scale.x = 1.0
        _player.motion_action = &"wall"
        _player.velocity = Vector2.ZERO
    var knight := _player.visual.get_node_or_null("Knight") as Knight
    _wall.start(_solved, _player.attack_in_sprite, knight.room_scale if knight else 1.0)
    _wall.position.x = 34.0
    _wall.modulate.a = 0.0
    _wall.show()
    _turn = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
    var palm := Vector2(_player.body_half_width(), 0) if _player.attack_in_sprite else Vector2.ZERO
    _turn.tween_property(_player, "global_position", GRAB_POINT - _hand_offset - palm, 0.19)
    _turn.tween_property(_hanging, "rotation", 0.0, 0.19)
    _turn.tween_property(_wall, "position:x", 0.0, 0.46)
    _turn.tween_property(_wall, "modulate:a", 1.0, 0.40)
    _turn.chain().tween_callback(func() -> void:
        _phase = Phase.WALL
        _hanging.hide()
        _player.visual.hide()
    )


func _pull_lever() -> void:
    _phase = Phase.RETURN
    _solved = true
    _reveal_pending = true
    lever_pulled.emit()
    queue_redraw()
    _turn = create_tween().set_trans(Tween.TRANS_SINE)
    _turn.tween_method(_wall.pull, 0.0, 1.0, 0.38)
    _turn.tween_interval(0.19)
    _turn.tween_callback(_return_to_nave.bind(true))


func _return_to_nave(reveal: bool) -> void:
    _phase = Phase.RETURN
    _player.position = Vector2(CENTER + (64.0 if reveal else 179.0), Layout.FLOOR - 53.0)
    _player.velocity = Vector2.ZERO
    _player.motion_action = &""
    _player.cue_action(&"vault", 0.44)
    _player.visual.show()
    _player.camera.reset_smoothing()
    _player.reset_physics_interpolation()
    _turn = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
    _turn.tween_property(_wall, "position:x", 34.0, 0.44)
    _turn.tween_property(_wall, "modulate:a", 0.0, 0.42)
    _turn.chain().tween_callback(func() -> void:
        _wall.hide()
        _resume_play()
        _finish_reveal()
    )


func _resume_play() -> void:
    _phase = Phase.FLOOR
    _drop_requested = false
    _player.motion_action = &""
    _hanging.hide()
    _player.visual.show()
    _player.set_physics_process(true)


func _recover_from_death() -> void:
    if not active:
        return
    if _turn and _turn.is_running():
        _turn.kill()
    _release_grip()
    _wall.hide()
    _resume_play()
    _finish_reveal()


func _finish_reveal() -> void:
    if _reveal_pending:
        _reveal_pending = false
        returned_after_pull.emit()


func safe_save_position() -> Vector2:
    return Vector2(_player.position.x, Layout.FLOOR - _player.body_half_height())


func _process(_delta: float) -> void:
    var message := ""
    if enabled and _player.health > 0:
        match _phase:
            Phase.FLOOR:
                var hand := _player.global_position + _hand_offset
                if absf(hand.x - CENTER) < 105.0 and _rope.can_grab(hand):
                    message = "W  抓住软绳"
            Phase.ROPE:
                message = ("W  抓住对面墙沿" if _wall_in_reach else "按住 D 向右荡 · 靠近墙沿时按 W")
            Phase.WALL:
                message = "A / D  横向攀爬 · 空格  松手"
                if _wall.is_at_lever():
                    message = "拉杆已拉下 · 空格  返回教堂" if _solved else "W  拉动拉杆"
    if _hint.text != message:
        _hint.text = message
        _hint.reset_size()
        _hint.position = Vector2((get_viewport_rect().size.x - _hint.size.x) * 0.5, 318).round()
    _hint.visible = not message.is_empty()


func _draw() -> void:
    var at := GRAB_POINT.round()
    draw_rect(Rect2(at - Vector2(16, 4), Vector2(32, 9)), Color("#182b33"))
    draw_rect(Rect2(at - Vector2(14, 3), Vector2(29, 6)), Color("#587375"))
    draw_rect(Rect2(at - Vector2(13, 3), Vector2(25, 2)), HIGHLIGHT if _wall_in_reach else Color("#96ad9b"))
    for offset: float in [-11.0, 9.0]:
        draw_rect(Rect2(at + Vector2(offset, -1), Vector2(3, 5)), Color("#c3975c"))
    if _wall_in_reach:
        draw_rect(Rect2(at - Vector2(1, 15), Vector2(3, 6)), HIGHLIGHT)
        draw_rect(Rect2(at - Vector2(3, 13), Vector2(7, 2)), HIGHLIGHT)
