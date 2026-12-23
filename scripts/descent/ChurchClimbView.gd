extends Node2D

const WALL := preload("res://assets/descent/church_puzzle/wall_cathedral.png")
const WALL_FRAME := Vector2(640, 360)
const CLIMBER := preload("res://assets/descent/church_puzzle/climber.png")
const Knight = preload("res://scripts/player/Knight.gd")
const GRIPS := [
    Vector2(100, 182), Vector2(150, 166), Vector2(202, 170), Vector2(248, 154),
    Vector2(295, 162), Vector2(342, 152), Vector2(394, 164), Vector2(437, 150),
    Vector2(480, 158), Vector2(535, 151),
]
const LEVER := Vector2(552, 155)
const SPEED := 119.0
const LEVER_REACH := 24.0
const INK := Color("#172630")
const JADE := Color("#85c8ba")
const BRASS := Color("#d6a567")

var _climber: Sprite2D
var _knight := false
var _mechanism: Node2D
var _hand_x := GRIPS[0].x
var _pulled := 0.0
var _clock := 0.0


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var backdrop := Sprite2D.new()
    backdrop.texture = WALL
    backdrop.centered = false
    backdrop.scale = WALL_FRAME / WALL.get_size()
    add_child(backdrop)
    _mechanism = Node2D.new()
    _mechanism.draw.connect(_draw_route)
    add_child(_mechanism)
    _climber = Sprite2D.new()
    _climber.texture = CLIMBER
    _climber.hframes = 3
    add_child(_climber)
    move_climber(0.0, 0.0)


func start(solved: bool, knight := false, room_scale := 1.0) -> void:
    _knight = knight
    if _knight:
        Knight.configure_sprite(_climber)
    else:
        _climber.texture = CLIMBER
        _climber.hframes = 3
        _climber.vframes = 1
        _climber.offset = Vector2.ZERO
    _hand_x = GRIPS[0].x
    _pulled = 1.0 if solved else 0.0
    _climber.flip_h = false
    _climber.scale = Vector2.ONE * room_scale
    move_climber(0.0, 0.0)


func move_climber(direction: float, delta: float) -> void:
    var target := clampf(_hand_x + direction * SPEED * delta, GRIPS[0].x, GRIPS[-1].x)
    var moved := not is_equal_approx(target, _hand_x)
    _hand_x = target
    var hand := _course_position()
    if _knight:
        # One lead-and-follow step per actual interval. Mirror around the
        # sole origin (Sprite2D.flip_h would also mirror the offset).
        var step := 0.0
        if moved:
            _climber.scale.x = signf(direction) * _climber.scale.y
            for i in range(1, GRIPS.size()):
                if _hand_x <= GRIPS[i].x:
                    var u := inverse_lerp(GRIPS[i - 1].x, GRIPS[i].x, _hand_x)
                    step = u if direction > 0.0 else 1.0 - u
                    # Keep the old hand on its stone until the new one lands.
                    hand.y = lerpf(GRIPS[i - 1].y, GRIPS[i].y, smoothstep(0.34, 0.66, u))
                    break
        _climber.frame_coords = Vector2i(roundi(step * (Knight.FRAMES - 1)), Knight.ROWS.find(&"traverse"))
        _climber.position = hand + Vector2(0, Knight.GRIP_HEIGHT * _climber.scale.y)
        return
    var frame := 1 + floori(_hand_x / 11.0) % 2 if moved else 0
    _climber.frame = frame
    _climber.flip_h = direction < 0.0 if moved else _climber.flip_h
    var bob := 2.0 * sin(_hand_x * 0.23) if moved else 0.0
    _climber.position = (hand + Vector2(0, 14.0 + bob)).round()


func _course_position() -> Vector2:
    for index in range(1, GRIPS.size()):
        var right: Vector2 = GRIPS[index]
        if _hand_x <= right.x:
            var left: Vector2 = GRIPS[index - 1]
            var weight := inverse_lerp(left.x, right.x, _hand_x)
            return left.lerp(right, smoothstep(0.0, 1.0, weight)).round()
    return GRIPS[-1]


func can_pull() -> bool:
    return is_at_lever() and _pulled == 0.0


func is_at_lever() -> bool:
    return LEVER.x - _hand_x <= LEVER_REACH


func pull(amount: float) -> void:
    _pulled = amount
    if _knight:
        # The free hand traces the knob's arc relative to the last handhold.
        _climber.scale.x = _climber.scale.y
        _climber.position = GRIPS[-1] + Vector2(0, Knight.GRIP_HEIGHT * _climber.scale.y)
        _climber.frame_coords = Vector2i(roundi(amount * (Knight.FRAMES - 1)), Knight.ROWS.find(&"lever"))
    else:
        _climber.frame = 2
    _climber.flip_h = false
    _mechanism.queue_redraw()


func _process(delta: float) -> void:
    if visible:
        _clock += delta
        _mechanism.queue_redraw()


func _draw_route() -> void:
    for grip: Vector2 in GRIPS:
        var sun := 1.0 - smoothstep(0.0, 239.0, absf(grip.x - 315.0))
        var stone := Color("#7f9e94").lerp(Color("#c4b28a"), sun * 0.65)
        _mechanism.draw_colored_polygon(PackedVector2Array([
            grip + Vector2(-13, -3), grip + Vector2(-8, -7), grip + Vector2(8, -7),
            grip + Vector2(14, -3), grip + Vector2(12, 2), grip + Vector2(7, 5),
            grip + Vector2(-10, 5), grip + Vector2(-13, 2),
        ]), INK)
        _mechanism.draw_rect(Rect2(grip + Vector2(-11, -2), Vector2(22, 4)), Color("#496660"))
        _mechanism.draw_colored_polygon(PackedVector2Array([
            grip + Vector2(-11, -3), grip + Vector2(-7, -6), grip + Vector2(7, -6),
            grip + Vector2(11, -3), grip + Vector2(8, 0), grip + Vector2(-11, 0),
        ]), stone)
        _mechanism.draw_rect(Rect2(grip + Vector2(-7, -6), Vector2(11, 1)), JADE.lerp(Color("#e6d5a3"), sun * 0.44))
        _mechanism.draw_rect(Rect2(grip + Vector2(-8, -1), Vector2(5, 2)), Color("#617c71"))
        _mechanism.draw_rect(Rect2(grip + Vector2(5, -3), Vector2(4, 1)), stone.lightened(0.24))
        _mechanism.draw_rect(Rect2(grip + Vector2(8, 0), Vector2(2, 2)), Color("#668276"))
    _mechanism.draw_rect(Rect2(LEVER - Vector2(11, 10), Vector2(22, 21)), INK)
    _mechanism.draw_rect(Rect2(LEVER - Vector2(9, 8), Vector2(18, 17)), Color("#846746"))
    _mechanism.draw_rect(Rect2(LEVER - Vector2(6, 6), Vector2(12, 13)), Color("#413e3c"))
    _mechanism.draw_rect(Rect2(LEVER - Vector2(8, 8), Vector2(15, 1)), Color("#d7b37a"))
    _mechanism.draw_rect(Rect2(LEVER + Vector2(-8, 7), Vector2(16, 2)), Color("#5c483a"))
    for bolt: Vector2 in [Vector2(-8, -6), Vector2(7, -6), Vector2(-8, 5), Vector2(7, 5)]:
        _mechanism.draw_rect(Rect2(LEVER + bolt, Vector2(2, 2)), Color("#b89965"))
    var knob := (LEVER + Vector2(0, -20).rotated(lerpf(-0.52, -2.26, _pulled))).round()
    _mechanism.draw_line(LEVER, knob, INK, 7)
    _mechanism.draw_line(LEVER, knob, Color("#99704a"), 4)
    _mechanism.draw_line(LEVER - Vector2(1, 0), knob - Vector2(1, 0), BRASS, 1)
    _mechanism.draw_rect(Rect2(knob - Vector2(5, 4), Vector2(10, 8)), INK)
    _mechanism.draw_rect(Rect2(knob - Vector2(3, 3), Vector2(6, 5)), Color("#cd7358").lerp(JADE, _pulled))
    _mechanism.draw_rect(Rect2(knob - Vector2(2, 3), Vector2(4, 1)), Color("#ffe4a8"))
    var lamp := Vector2(552, 120)
    var signal_color := Color("#f2ce88").lerp(JADE, _pulled)
    var pulse := (0.66 + sin(_clock * 5.0) * 0.25) if can_pull() else 0.51
    _mechanism.draw_rect(Rect2(lamp - Vector2(4, 4), Vector2(8, 8)), INK)
    _mechanism.draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), Color(signal_color, pulse))
