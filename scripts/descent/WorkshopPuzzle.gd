extends Node2D

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const SHARD_LIFE := 0.64
const STRIKE_TIME := 0.48
const INK := Color("#101923")
const BRASS := Color("#966338")
const GOLD := Color("#e0ab63")
const ICE := Color("#ceffff")
# Lower panes of the blue window, measured relative to its sill.
const WINDOW_HOLE := [
    Vector2(-51, -6), Vector2(-45, -17), Vector2(-50, -28), Vector2(-37, -33),
    Vector2(-44, -46), Vector2(-32, -48), Vector2(-23, -41), Vector2(-28, -66),
    Vector2(-15, -58), Vector2(-6, -61), Vector2(2, -53), Vector2(16, -70),
    Vector2(19, -56), Vector2(29, -43), Vector2(45, -47), Vector2(36, -33),
    Vector2(50, -30), Vector2(43, -17), Vector2(52, -15), Vector2(46, -4),
    Vector2(26, -4), Vector2(20, -12), Vector2(10, -5), Vector2(-13, -6),
    Vector2(-23, -14), Vector2(-29, -6),
]

signal hammer_collected
signal glass_broken

var is_striking := false
var has_hammer: bool:
    get:
        return _progress.get("workshop_hammer") == true or _glass_is_broken()

var _player: Player
var _progress: Dictionary
var _pickup: Area2D
var _hammer: Node2D
var _time := 0.0
var _shatter_time := SHARD_LIFE


func build(player: Player, progress: Dictionary) -> void:
    _player = player
    _progress = progress
    z_index = 3
    if not has_hammer:
        _pickup = Area2D.new()
        _pickup.name = "RepairHammer"
        _pickup.position = Layout.WORKSHOP_HAMMER
        _pickup.collision_layer = Constants.TRIGGER
        _pickup.collision_mask = Constants.PLAYER
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = Vector2(30, 26)
        collider.shape = shape
        _pickup.add_child(collider)
        add_child(_pickup)
        _hammer = Node2D.new()
        _pickup.add_child(_hammer)
        _hammer.draw.connect(_draw_pickup)
        preload("res://scripts/pcg/PropIndex.gd").mark(_hammer,"item/hammer","修理锤",Rect2(-16,-24,32,42))
        _pickup.body_entered.connect(_collect_hammer)
    _player.attack_started.connect(_strike_glass)


func _collect_hammer(body: Node2D) -> void:
    if body != _player or has_hammer or _player.health <= 0:
        return
    _progress["workshop_hammer"] = true
    _player.cue_action(&"pickup", 0.34)
    _pickup.queue_free()
    hammer_collected.emit()


func _glass_is_broken() -> bool:
    return _progress.get("workshop_glass_broken") == true


func _strike_glass() -> void:
    if is_striking or not has_hammer or _glass_is_broken() or not _player.is_on_floor() or _player.velocity.y < 0.0:
        return
    var distance := (Layout.WORKSHOP_WINDOW.x - _player.position.x) * _player.facing
    var reach := float(_player.tuning["attack_reach"])
    if distance < -4.0 or distance > reach:
        return

    is_striking = true
    var floor_position := _player.position
    var table_position := Layout.WORKSHOP_WINDOW - Vector2(25.0 * _player.facing, _player.body_half_height())
    _player.set_physics_process(false)
    _player.velocity = Vector2.ZERO
    _player.cancel_actions()
    _player.cue_action(&"hammer", STRIKE_TIME)
    var climb := create_tween()
    climb.tween_property(_player, "position", table_position, STRIKE_TIME * 0.5).set_trans(Tween.TRANS_SINE)
    await climb.finished
    _progress["workshop_glass_broken"] = true
    _shatter_time = 0.0
    Soundscape.action("shatter", -10)
    glass_broken.emit()
    var descend := create_tween()
    descend.tween_interval(0.12)
    descend.tween_property(_player, "position", floor_position, 0.24).set_trans(Tween.TRANS_SINE)
    # Finish the hammer recovery before the knees take the landing.
    descend.parallel().tween_callback(_player.cue_action.bind(&"land", 0.14)).set_delay(0.21)
    await descend.finished
    _player.set_physics_process(true)
    is_striking = false


func _process(delta: float) -> void:
    _time += delta
    if is_instance_valid(_hammer):
        _hammer.position.y = roundf(2.0 * sin(_time * 4.0))
    _shatter_time += delta
    queue_redraw()


func _draw() -> void:
    if not is_instance_valid(_player):
        return
    if _glass_is_broken():
        _draw_broken_window()
    if has_hammer and is_striking and not _player.attack_in_sprite and _player.health > 0:
        # The knight already carries the hammer in the strike animation.
        var phase := 0.75 if _glass_is_broken() else 0.25
        var hand := _player.position + Vector2(_player.facing * lerpf(8.0, 22.0, phase), -4)
        _draw_hammer(self, hand.round(), _player.facing * lerpf(-1.5, 1.2, phase))
    if _shatter_time < SHARD_LIFE:
        _draw_shards()


func _draw_pickup() -> void:
    _draw_hammer(_hammer,Vector2.ZERO,-0.43)
    _hammer.draw_rect(Rect2(-2,-22,5,2), ICE)
    _hammer.draw_rect(Rect2(-1,-20,3,2), ICE)
    _hammer.draw_rect(Rect2(0,-18,1,1), ICE)


func _draw_hammer(canvas: Node2D, at: Vector2, angle: float) -> void:
    canvas.draw_set_transform(at, angle)
    canvas.draw_rect(Rect2(-3, -6, 6, 21), INK)
    canvas.draw_rect(Rect2(-2, -4, 4, 17), Color("#a86836"))
    canvas.draw_rect(Rect2(-2, -2, 1, 12), GOLD)
    canvas.draw_rect(Rect2(-11, -13, 22, 10), INK)
    canvas.draw_rect(Rect2(-10, -12, 20, 7), Color("#587683"))
    canvas.draw_rect(Rect2(-9, -12, 18, 2), Color("#abc5bd"))
    canvas.draw_rect(Rect2(-3, -12, 5, 8), BRASS)
    canvas.draw_set_transform(Vector2.ZERO)


func _draw_broken_window() -> void:
    draw_set_transform(Layout.WORKSHOP_WINDOW)
    var rim := PackedVector2Array(WINDOW_HOLE)
    var shadow := PackedColorArray()
    for point: Vector2 in rim:
        shadow.append(Color("#0a1a26").lerp(Color("#15394e"), -point.y / 85.0))
    draw_polygon(rim, shadow)
    rim.append(rim[0])
    draw_polyline(rim, Color("#133c53"), 3.0)
    draw_polyline(rim, Color("#3995af"), 1.0)
    for index: int in [1, 4, 7, 10, 14, 17, 20, 24]:
        var start := rim[index]
        draw_line(start, start.lerp(rim[index + 1], 0.7).round(), Color("#a7edf4"), 1.0)
    draw_polyline(PackedVector2Array([Vector2(-28, -66), Vector2(-31, -77), Vector2(-26, -86)]),
        Color("#8ac8d9"), 1.0)
    draw_polyline(PackedVector2Array([Vector2(16, -70), Vector2(23, -77), Vector2(26, -90)]),
        Color("#82c8da"), 1.0)
    draw_polyline(PackedVector2Array([Vector2(45, -47), Vector2(51, -53), Vector2(52, -60)]),
        Color("#9adcea"), 1.0)
    draw_rect(Rect2(-37, -4, 5, 2), Color("#548fa7"))
    draw_rect(Rect2(31, -2, 4, 1), Color("#8bc7d3"))
    draw_set_transform(Vector2.ZERO)


func _draw_shards() -> void:
    var fade := 1.0 - _shatter_time / SHARD_LIFE
    for index in 22:
        var origin := Layout.WORKSHOP_WINDOW + Vector2(-43 + (index * 29) % 87, -9 - (index * 7) % 54)
        var velocity := Vector2((index * 109) % 260 - 102, -32 - (index * 61) % 137)
        var at := origin + velocity * _shatter_time + Vector2(0, 440.0 * _shatter_time * _shatter_time)
        if at.y < Layout.FLOOR:
            at = at.round()
            var chip := PackedVector2Array([at, at + Vector2(2 + index % 4, -2), at + Vector2(1, 3)])
            draw_colored_polygon(chip, Color(ICE, fade))
