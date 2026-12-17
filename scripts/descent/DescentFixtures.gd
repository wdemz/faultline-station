extends Node2D
## Draw stair treads, balcony supports and climbable ironwork.

const Layout = preload("res://scripts/descent/DescentLayout.gd")

var _walls: Array[Rect2] = []
var _stairs: Array[Rect2] = []
var _balcony := Rect2()


func build(data: Dictionary) -> void:
    if data["section"] == "S4":
        _balcony = _world_rect(data["ground"][0])
        var deck := Sprite2D.new()
        deck.texture = preload("res://assets/descent/ground/S4.png")
        deck.centered = false
        deck.position = _balcony.position - Vector2(0, deck.texture.get_height() - _balcony.size.y)
        deck.scale.x = _balcony.size.x / deck.texture.get_width()
        deck.z_as_relative = false
        add_child(deck)
        queue_redraw()
        return
    if data["section"] in ["S3", "return"]:
        _stairs.append(_world_rect(data["ground"][0]))
        var start := Vector2(Layout.SHORT_STAIR_START)
        var end := Vector2(Layout.SHORT_STAIR_END)
        var tread_width := Layout.TILE * 2
        for x in range(int(start.x), int(end.x), tread_width):
            var midpoint := (x + tread_width * 0.5 - start.x) / (end.x - start.x)
            _stairs.append(Rect2(x, lerpf(start.y, end.y, midpoint), tread_width, 48))
        _stairs.append(_world_rect(data["ground"][1]))
        z_index = -3
        queue_redraw()
        return
    if data["section"] == "abyss":
        for tiles: Array in data["walls"]:
            _walls.append(_world_rect(tiles))
    queue_redraw()


func _draw() -> void:
    if _balcony.has_area():
        _draw_balcony_corbels()
        return
    if not _stairs.is_empty():
        _draw_stairs()
        return
    for wall in _walls:
        _draw_ironwork(wall)


func _draw_stairs() -> void:
    var material: Texture2D = preload("res://assets/descent/ground/S3.png")
    const TREAD_DEPTH := 6.0
    # Draw the cast shadows first so adjacent risers cover each other's shadows.
    for step in _stairs:
        var base := Rect2(step.position - Vector2(0, TREAD_DEPTH), step.size)
        draw_rect(Rect2(base.position + Vector2(-4, 8), base.size), Color("#11080b39"))
        draw_rect(Rect2(base.position + Vector2(-2, 4), base.size), Color("#10080b64"))
    for step in _stairs:
        var surface := Rect2(step.position - Vector2(0, TREAD_DEPTH), step.size)
        var index := int(step.position.x / 32.0)
        var offset := posmod(index * 53, material.get_width() - int(step.size.x) + 1)
        var light := smoothstep(0.0, 640.0, step.get_center().x)
        var tint := Color("#8db5b7").lerp(Color("#ffd3a0"), light)
        draw_texture_rect_region(material, surface, Rect2(Vector2(offset, 0), surface.size), tint)
        var edge := surface.position
        var width := surface.size.x
        var rim := Color("#a0eddd68").lerp(Color("#ffba60aa"), light)
        draw_rect(Rect2(edge, Vector2(width, 1)), rim)
        draw_rect(Rect2(edge + Vector2(0, 8), Vector2(width, 2)), Color("#180f1266"))
        for row in range(10, int(surface.size.y)):
            var shade := smoothstep(10.0, surface.size.y, row)
            draw_rect(Rect2(edge + Vector2(0, row), Vector2(width, 1)),
                Color(0.08, 0.035, 0.048, 0.12 + shade * 0.55))
        if step != _stairs.back():
            for column in range(8):
                draw_rect(Rect2(edge + Vector2(width - column - 1, 0), Vector2(1, 10)),
                    Color(0.09, 0.04, 0.03, 0.54 * (1.0 - column / 8.0)))


func _draw_balcony_corbels() -> void:
    for direction in [Vector2.RIGHT, Vector2.LEFT]:
        var x := _balcony.position.x if direction == Vector2.RIGHT else _balcony.end.x
        var at := Vector2(x, _balcony.end.y)
        var corbel := PackedVector2Array([
            at, at + direction * 52, at + direction * 52 + Vector2(0, 6),
            at + direction * 38 + Vector2(0, 9), at + direction * 28 + Vector2(0, 18),
            at + direction * 18 + Vector2(0, 21), at + direction * 18 + Vector2(0, 28),
            at + Vector2(0, 28),
        ])
        draw_colored_polygon(corbel, Color("#576878"))
        draw_line(at + Vector2(0, 1), at + direction * 51 + Vector2(0, 1), Color("#9fa59e"), 2)
        draw_line(at + Vector2(0, 8), at + direction * 38 + Vector2(0, 8), Color("#354452"), 2)


func _draw_ironwork(wall: Rect2) -> void:
    for offset: float in [2.0, wall.size.x - 6.0]:
        draw_rect(Rect2(wall.position + Vector2(offset, 4), Vector2(4, wall.size.y - 4)), Color("#2c2029"))
        draw_rect(Rect2(wall.position + Vector2(offset, 4), Vector2(1, wall.size.y - 4)), Color("#896158"))
    for y in range(int(wall.position.y) + 13, int(wall.end.y), 24):
        draw_rect(Rect2(wall.position.x, y, wall.size.x, 5), Color("#34252a"))
        draw_rect(Rect2(wall.position.x, y, wall.size.x, 1), Color("#9b6b53"))
        for x: float in [wall.position.x + 3, wall.end.x - 5]:
            draw_rect(Rect2(x, y + 2, 2, 2), Color("#c0805c"))
    draw_rect(Rect2(wall.position, Vector2(wall.size.x, 4)), Color("#77544e"))


func _world_rect(tiles: Array) -> Rect2:
    var size := Layout.TILE
    return Rect2(tiles[0] * size, tiles[1] * size, tiles[2] * size, tiles[3] * size)
