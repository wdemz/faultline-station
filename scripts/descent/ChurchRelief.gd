extends Sprite2D

const ART := "res://assets/descent/church_puzzle/"
const FRONT := {
    "far": preload(ART + "relief_far.png"),
    "overview": preload(ART + "relief_overview.png"),
}
const RECESS := {
    "far": preload(ART + "recess_far.png"),
    "overview": preload(ART + "recess_overview.png"),
}
const REVERSE := {
    "far": preload(ART + "keyhole_far.png"),
    "overview": preload(ART + "keyhole_overview.png"),
}

var _stone: Sprite2D
var _projection: String


func build(backdrop: Sprite2D, projection: String, image_origin: Vector2) -> void:
    _projection = projection
    texture = RECESS[projection]
    position = image_origin + texture.get_size() * 0.5
    material = backdrop.material
    backdrop.add_child(self)

    _stone = Sprite2D.new()
    _stone.material = material
    add_child(_stone)
    set_turn(0.0)


func set_turn(amount: float) -> void:
    # The recess covers the relief baked into the backdrop only while the slab turns.
    visible = amount > 0.0
    var side := cos(amount * PI)
    _stone.texture = FRONT[_projection] if side >= 0.0 else REVERSE[_projection]
    _stone.scale.x = maxf(absf(side), 0.035)
    var edge_light := lerpf(0.6, 1.0, absf(side))
    _stone.self_modulate = Color(edge_light, edge_light, edge_light)
