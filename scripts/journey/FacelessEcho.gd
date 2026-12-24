extends "res://scripts/journey/Witness.gd"
## 无面者身后的两个残影可单独受击。击碎残影会反噬本体，不会重复发放胜利奖励。
var original
var distance_behind := 0.0


func bind(source, order: int) -> void:
    original = source
    begin(source.level, source.room, source.anchor, false)
    distance_behind = 84.0 * order
    maximum = 2
    hp = maximum
    scale_factor = 0.68
    sprite.scale = Vector2(-1,1) * scale_factor
    position = source.position + Vector2(distance_behind,0)
    source.escaped.connect(_vanish)
    source.cleared.connect(_vanish)
    cleared.connect(_shatter)


func _hurtbox() -> Rect2:
    return Rect2(position-Vector2(15,56),Vector2(30,56))


func _advance(delta: float, _distance: float) -> void:
    elapsed += delta
    position.x = move_toward(position.x, original.position.x + distance_behind, delta*105)
    sprite.frame_coords = Vector2(int(elapsed*12)%24,0)
    sprite.modulate = Color.WHITE if flash > 0 else Color("#e3a1ffc4")


func _draw() -> void:
    for i in maximum:
        draw_rect(Rect2(-9+i*10,-66,8,4), Color("#edb3ff") if hp>i else Color("#594363"))


func _shatter() -> void:
    if original.element_alive():
        original.hit(1)


func _vanish() -> void:
    hp = 0
    queue_free()
