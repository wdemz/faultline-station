@tool
extends Node2D

const LENGTH := 214.0
const GRIP_START := 156.0
const GUIDE_GRIP := 180.0
const GRAB_RADIUS := 29.0
const SWING_LIMIT := 0.94
const SEGMENT_COUNT := 22
const CONSTRAINT_PASSES := 40
const GRAVITY := Vector2(0, 540)
const GRIP_SLACK := 0.02

@export var rope_length := LENGTH

var minimum_grip_ratio := GRIP_START / LENGTH
var angle := 0.0
var angular_velocity := 0.0
var guide_visible := false
var _grip_index := -1
var _grip_radius := 0.0
var _points := PackedVector2Array()
var _previous_points := PackedVector2Array()
var _draw_points := PackedVector2Array()
var _moving := false


func _ready() -> void:
    _points.resize(SEGMENT_COUNT + 1)
    _previous_points.resize(SEGMENT_COUNT + 1)
    _draw_points.resize(SEGMENT_COUNT + 1)
    _straighten()


func _process(_delta: float) -> void:
    if _moving:
        queue_redraw()


func handle() -> Vector2:
    return to_global(_points[_grip_index])


func can_grab(hand: Vector2) -> bool:
    return _closest_grip(hand) != -1


func try_grab(hand: Vector2, velocity: Vector2) -> bool:
    var closest_index := _closest_grip(hand)
    if closest_index == -1:
        return false

    _grip_index = closest_index
    var grip := _points[_grip_index]
    _grip_radius = grip.length()
    angle = atan2(grip.x, grip.y)
    var tangent := Vector2(cos(angle), -sin(angle))
    angular_velocity = clampf(velocity.dot(tangent) / maxf(_grip_radius, 1.0), -2.45, 2.45)
    _moving = true
    queue_redraw()
    return true


func _closest_grip(hand: Vector2) -> int:
    var local_hand := to_local(hand)
    var closest_distance := GRAB_RADIUS * GRAB_RADIUS
    var closest_index := -1
    var grip_start := minimum_grip_ratio * SEGMENT_COUNT
    var first_segment := floori(grip_start)
    for index in range(first_segment, SEGMENT_COUNT):
        var start := _points[index]
        var segment := _points[index + 1] - start
        var minimum := maxf(0.0, grip_start - index)
        var projection := (local_hand - start).dot(segment) / maxf(segment.length_squared(), 0.0001)
        var fraction := clampf(projection, minimum, 1.0)
        var distance := local_hand.distance_squared_to(start + segment * fraction)
        if distance <= closest_distance:
            closest_distance = distance
            closest_index = index + roundi(fraction)
    return closest_index


func swing(delta: float, direction: float) -> void:
    angular_velocity += (-5.2 * sin(angle) + direction * 5.8 - 0.36 * angular_velocity) * delta
    angle += angular_velocity * delta
    if absf(angle) > SWING_LIMIT:
        angle = clampf(angle, -SWING_LIMIT, SWING_LIMIT)
        angular_velocity *= -0.24
    # A little slack lets the loaded span bend while the grip follows the swing arc.
    var target_radius := _grip_index * rope_length / SEGMENT_COUNT * (1.0 - GRIP_SLACK)
    _grip_radius = lerpf(_grip_radius, target_radius, 1.0 - exp(-10.0 * delta))
    _simulate(delta)


func settle(delta: float) -> void:
    if not _moving:
        return
    _simulate(delta)
    for index in range(1, SEGMENT_COUNT + 1):
        var rest := Vector2(0, index * rope_length / SEGMENT_COUNT)
        if _points[index].distance_squared_to(rest) > 9.0 or absf(_points[index].x) > 0.35:
            return
        if _points[index].distance_squared_to(_previous_points[index]) > 0.004:
            return
    _straighten()


func release() -> void:
    _grip_index = -1
    queue_redraw()


func _simulate(delta: float) -> void:
    var damping := exp(-2.6 * delta)
    var fall := GRAVITY * delta * delta
    for index in range(1, SEGMENT_COUNT + 1):
        var current := _points[index]
        if index == _grip_index:
            _points[index] = _offset(angle, _grip_radius)
        else:
            _points[index] += (current - _previous_points[index]) * damping + fall
        _previous_points[index] = current

    # Keep the anchor and the active grip pinned as the free points share length corrections.
    var segment_length := rope_length / SEGMENT_COUNT
    for pass_index in range(CONSTRAINT_PASSES):
        var step := 1 if pass_index % 2 == 0 else -1
        var start := 0 if step == 1 else SEGMENT_COUNT - 1
        for index in range(start, start + SEGMENT_COUNT * step, step):
            var next := index + 1
            var segment := _points[next] - _points[index]
            var distance := segment.length()
            if is_zero_approx(distance):
                continue
            var left_weight := 0.0 if index == 0 or index == _grip_index else 1.0
            var right_weight := 0.0 if next == _grip_index else 1.0
            var error := (distance - segment_length) / distance
            var correction := segment * (1.35 * error / (left_weight + right_weight))
            _points[index] += correction * left_weight
            _points[next] -= correction * right_weight


func _straighten() -> void:
    for index in range(SEGMENT_COUNT + 1):
        _points[index] = Vector2(0, index * rope_length / SEGMENT_COUNT)
        _previous_points[index] = _points[index]
    _moving = false
    queue_redraw()


func release_speed() -> Vector2:
    return Vector2(cos(angle), -sin(angle)) * angular_velocity * _grip_radius


func _offset(at_angle: float, length: float) -> Vector2:
    return Vector2(sin(at_angle), cos(at_angle)) * length


func _draw() -> void:
    if guide_visible:
        var guide_length := _grip_radius if _grip_index >= 0 else GUIDE_GRIP / LENGTH * rope_length
        for tick in range(10):
            var from := _offset(tick * 0.1, guide_length).round()
            var to := _offset(tick * 0.1 + 0.035, guide_length).round()
            draw_line(from, to, Color("#fdf1c4aa"), 2)
    _draw_rope()
    draw_rect(Rect2(-8, -6, 16, 12), Color("#354750"))
    draw_rect(Rect2(-7, -5, 14, 4), Color("#e4bd75"))
    draw_rect(Rect2(-3, -1, 6, 5), Color("#6ca9a8"))


func _draw_rope() -> void:
    var fraction := Engine.get_physics_interpolation_fraction() if get_tree().physics_interpolation else 1.0
    for index in range(SEGMENT_COUNT + 1):
        _draw_points[index] = _previous_points[index].lerp(_points[index], fraction)
    draw_set_transform(Vector2.ONE)
    draw_polyline(_draw_points, Color("#473528"), 5)
    draw_set_transform(Vector2.ZERO)
    draw_polyline(_draw_points, Color("#bd854a"), 3)
    var knots := roundi(rope_length * 31.0 / LENGTH)
    for index in range(4, knots):
        var knot := _draw_point(float(index) / knots).round()
        draw_rect(Rect2(knot - Vector2.ONE, Vector2(2, 2)), Color("#f8d994"))
    var wrap := _draw_point(GUIDE_GRIP / LENGTH).round()
    var wrap_direction := _draw_point((GUIDE_GRIP + 4.0) / LENGTH) - _draw_point((GUIDE_GRIP - 4.0) / LENGTH)
    draw_set_transform(wrap, Vector2.DOWN.angle_to(wrap_direction))
    draw_rect(Rect2(-3, -4, 6, 8), Color("#62422d"))
    draw_rect(Rect2(-2, -3, 3, 2), Color("#f9d587"))
    draw_rect(Rect2(-2, 1, 3, 2), Color("#dfb87b"))
    var tip := _draw_points[SEGMENT_COUNT]
    var tip_direction := tip - _draw_points[SEGMENT_COUNT - 1]
    draw_set_transform(tip.round(), Vector2.DOWN.angle_to(tip_direction))
    draw_rect(Rect2(-5, -3, 10, 7), Color("#5b3b2d"))
    draw_rect(Rect2(-3, -2, 6, 2), Color("#f9d587"))
    draw_set_transform(Vector2.ZERO)


func _draw_point(fraction: float) -> Vector2:
    var segment := fraction * SEGMENT_COUNT
    var index := floori(segment)
    return _draw_points[index].lerp(_draw_points[index + 1], segment - index)
