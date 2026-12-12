extends Node2D

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Constants = preload("res://scripts/utils/Constants.gd")
const DISC := preload("res://assets/descent/heaven_lift/suspended_disc.png")
const TOP := Layout.CHURCH_LIFT_FEET
const DECK_OFFSET := Vector2(-62, -99)
const MOUNT_Y := -132.0

var _guides: Array[Sprite2D] = []


func _ready() -> void:
    z_index = 2
    position = TOP
    var deck := StaticBody2D.new()
    deck.collision_layer = Constants.GROUND
    deck.collision_mask = 0
    var shape := SegmentShape2D.new()
    shape.a = Vector2(-52, 0)
    shape.b = Vector2(52, 0)
    var collision := CollisionShape2D.new()
    collision.shape = shape
    collision.one_way_collision = true
    deck.add_child(collision)
    add_child(deck)

    var link := ImageTexture.create_from_image(DISC.get_image().get_region(Rect2i(20, 0, 3, 7)))
    for x: float in [20.0, 104.0]:
        var guide := Sprite2D.new()
        guide.centered = false
        guide.texture = link
        guide.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
        guide.region_enabled = true
        guide.position.x = DECK_OFFSET.x + x
        add_child(guide)
        _guides.append(guide)
    var carriage := Sprite2D.new()
    carriage.texture = DISC
    carriage.centered = false
    carriage.position = DECK_OFFSET
    add_child(carriage)
    move_to(TOP.y)


func move_to(sole_y: float) -> void:
    position.y = sole_y
    for guide in _guides:
        guide.position.y = MOUNT_Y - sole_y
        guide.region_rect = Rect2(0.0, 0.0, 3.0, maxf(0.0, DECK_OFFSET.y - guide.position.y))
