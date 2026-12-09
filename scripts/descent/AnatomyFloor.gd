extends Node2D
## The cracked masonry carries light landings and collapses under a high fall.

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const IMPACT_SPEED := 550.0
const DEBRIS_TIME := 0.72
const CRACKS := [
    [Vector2(8, 1), Vector2(24, -5), Vector2(35, -3), Vector2(51, -9),
        Vector2(64, -5), Vector2(79, -8), Vector2(93, -2), Vector2(109, -3), Vector2(123, 4)],
    [Vector2(51, -9), Vector2(54, 1), Vector2(46, 8), Vector2(51, 17), Vector2(44, 24)],
    [Vector2(64, -5), Vector2(68, 6), Vector2(77, 10), Vector2(72, 18), Vector2(81, 25)],
    [Vector2(79, -8), Vector2(91, -14), Vector2(89, -20), Vector2(102, -23)],
    [Vector2(24, -5), Vector2(18, -12), Vector2(23, -17)],
]

var broken := false
var _body: StaticBody2D
var _shape: CollisionShape2D
var _debris_time := DEBRIS_TIME
var _impact_x := 0.0


func build(restored: bool) -> void:
    name = "AnatomyFloor"
    position = Vector2(Layout.ANATOMY_SLAB.position)
    z_index = -3
    broken = restored
    set_process(false)
    if broken:
        return
    var size := Vector2(Layout.ANATOMY_SLAB.size)
    _body = StaticBody2D.new()
    _body.collision_layer = Constants.GROUND
    _body.collision_mask = 0
    _body.position = size * 0.5
    _shape = CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = size
    _shape.shape = rect
    _body.add_child(_shape)
    add_child(_body)


func break_on_impact(collider: Object, speed: float, local_x: float, clearance: float) -> bool:
    if broken or collider != _body or speed < IMPACT_SPEED:
        return false
    if local_x < clearance or local_x > Layout.ANATOMY_SLAB.size.x - clearance:
        return false
    broken = true
    _shape.set_deferred("disabled", true)
    _impact_x = local_x
    _debris_time = 0.0
    queue_redraw()
    set_process(true)
    return true


func _process(delta: float) -> void:
    _debris_time += delta
    queue_redraw()
    if _debris_time >= DEBRIS_TIME:
        set_process(false)


func _draw() -> void:
    if not broken:
        for crack: Array in CRACKS:
            var points := PackedVector2Array(crack)
            draw_set_transform(Vector2(0, 1))
            draw_polyline(points, Color("#bd8060a8"), 1.0)
            draw_set_transform(Vector2.ZERO)
            draw_polyline(points, Color("#291c2b"), 2.0)
        return
    _draw_opening()
    if _debris_time < DEBRIS_TIME:
        _draw_debris()


func _draw_opening() -> void:
    var width := float(Layout.ANATOMY_SLAB.size.x)
    var lip := PackedVector2Array([Vector2(0, 0), Vector2(10, -8), Vector2(8, -14),
        Vector2(28, -15), Vector2(38, -22), Vector2(61, -19), Vector2(74, -23),
        Vector2(100, -17), Vector2(117, -18), Vector2(120, -10), Vector2(width, 0)])
    var mouth := lip.duplicate()
    mouth.append(Vector2(width, 76))
    mouth.append(Vector2(0, 76))
    draw_colored_polygon(mouth, Color("#130e1c"))
    draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(10, -8), Vector2(13, 4),
        Vector2(8, 11), Vector2(10, 29), Vector2(5, 37), Vector2(5, 68), Vector2(0, 76)]),
        Color("#503543"))
    draw_colored_polygon(PackedVector2Array([Vector2(width, 0), Vector2(120, -10), Vector2(115, 3),
        Vector2(119, 13), Vector2(116, 25), Vector2(122, 38), Vector2(122, 64), Vector2(width, 76)]),
        Color("#3e2939"))
    draw_polyline(lip, Color("#9b6658"), 2.0)
    for y: int in [3, 12, 28, 44, 63]:
        draw_line(Vector2(0, y), Vector2(8, y - 3), Color("#2a1f30"))
        draw_line(Vector2(width - 7, y - 2), Vector2(width, y + 1), Color("#261b2b"))


func _draw_debris() -> void:
    var fade := 1.0 - _debris_time / DEBRIS_TIME
    for index in 24:
        var start := Vector2(clampf(_impact_x + (index * 17) % 87 - 43, 2.0, 126.0), -5)
        var velocity := Vector2((index * 41) % 156 - 78, -32 - (index * 53) % 142)
        var at := (start + velocity * _debris_time + Vector2(0, 375.0 * _debris_time ** 2)).round()
        var size := 2 + index % 5
        var chip := PackedVector2Array([at, at + Vector2(size, -2), at + Vector2(size - 1, 2), at + Vector2(1, 3)])
        draw_colored_polygon(chip, Color(Color("#b37c62").darkened((index % 4) * 0.15), fade))
        if index % 3 == 0:
            var dust := (start + velocity * _debris_time * 0.44 + Vector2(0, 22)).round()
            draw_rect(Rect2(dust, Vector2(2, 2)), Color("#d0a37c", fade * 0.46))
