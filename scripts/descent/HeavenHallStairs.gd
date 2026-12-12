extends Node2D
## The hall sits on three depth levels, each with its own horizontal walking surface.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const PROFILE := preload("res://config/heaven_hall_stairs.json")
const FIRST_TREAD_LAYER := 6
const STEP_SPEED := 94.0
const TREAD_PAUSE := 0.12

var tier := 0
var _target := -1
var _pause := 0.0
var _player: Player
var _surfaces: Array[Rect2] = []


func build(player: Player, saved_tier: int) -> void:
    _player = player
    _surfaces.append(Rect2(0, Layout.HEAVEN_HALL_FLOOR, Layout.ROOM_WIDTH, 0))
    for tread: Dictionary in PROFILE.data["treads"]:
        var surface := Rect2(tread["left"], tread["walk_y"], tread["right"] - tread["left"], 0)
        _surfaces.append(surface)
        var platform := StaticBody2D.new()
        platform.name = "Tread%d" % (_surfaces.size() - 1)
        platform.collision_layer = 0
        platform.set_collision_layer_value(FIRST_TREAD_LAYER + _surfaces.size() - 2, true)
        platform.collision_mask = 0
        var collision := CollisionShape2D.new()
        var shape := SegmentShape2D.new()
        shape.a = surface.position
        shape.b = surface.end
        collision.shape = shape
        collision.one_way_collision = true
        platform.add_child(collision)
        add_child(platform)
    _player.ground_motion = _walk
    _player.died.connect(_reset)
    if saved_tier > 0 and saved_tier < _surfaces.size() and _has_footing(saved_tier, _player.position.x):
        _set_tier(saved_tier)
        _player.position.y = _body_y(saved_tier)


func _reset() -> void:
    _pause = 0.0
    _target = -1
    _set_tier(0)


func _set_tier(next_tier: int) -> void:
    if tier > 0:
        _player.set_collision_mask_value(FIRST_TREAD_LAYER + tier - 1, false)
    tier = next_tier
    if tier > 0:
        _player.set_collision_mask_value(FIRST_TREAD_LAYER + tier - 1, true)


func _has_footing(at_tier: int, x: float) -> bool:
    var surface := _surfaces[at_tier]
    var margin := _player.body_half_width()
    return x >= surface.position.x + margin and x <= surface.end.x - margin


func _body_y(at_tier: int) -> float:
    return _surfaces[at_tier].position.y - _player.body_half_height()


func _walk(_direction: float, delta: float, grounded: bool, may_step: bool) -> bool:
    _pause = maxf(0.0, _pause - delta)
    while tier > 0 and not _has_footing(tier, _player.position.x):
        _set_tier(tier - 1)
    if not may_step:
        _target = -1
        return false
    if _target >= 0:
        return _advance(delta)
    if not grounded or _pause > 0.0 or absf(_player.position.y - _body_y(tier)) > 1.0:
        return false

    var depth := int(signf(Input.get_axis("move_down", "move_up")))
    var next := tier + depth
    if depth == 0 or next < 0 or next >= _surfaces.size() or not _has_footing(next, _player.position.x):
        return false
    _target = next
    if next < tier:
        _set_tier(next)
    return _advance(delta)


func _advance(delta: float) -> bool:
    var surface := _surfaces[_target]
    var margin := _player.body_half_width()
    var at := _player.position
    var next_x := clampf(at.x + _player.velocity.x * delta, surface.position.x + margin, surface.end.x - margin)
    var next_y := move_toward(at.y, _body_y(_target), STEP_SPEED * delta)
    var collision := _player.move_and_collide(Vector2(next_x, next_y) - at)
    var travel := _player.position - at
    if not is_zero_approx(travel.x):
        _player.facing = signf(travel.x)
    if absf(_player.position.y - _body_y(_target)) < 0.1:
        _set_tier(_target)
        _target = -1
        _pause = TREAD_PAUSE
        _player.velocity = Vector2.ZERO
    elif collision:
        _target = -1
        return false
    else:
        _player.velocity = travel / delta
    return true
