extends Node2D

const Layout = preload("res://scripts/descent/DescentLayout.gd")
# Resting pivots use room-local x, height relative to the cellar floor, and rotation in degrees.
const LANDINGS := {
    &"InstrumentCart": Vector3(218, -21, -84),
    &"AnatomyTable": Vector3(310, -54, 34),
    &"Flask": Vector3(255, 3, 74),
    &"Skeleton": Vector3(415, -14, -12),
    &"SurgicalLamp": Vector3(538, -26, 205),
}
const CELLAR_TINT := Color("#a69ab2")

var _collapsed := false


func collapse(animate: bool) -> void:
    if _collapsed:
        return
    _collapsed = true
    $TableShadow.hide()
    $FallingProps/AnatomyTable.z_index = -5
    $CartShadow.hide()
    $SurgicalLightCone.hide()
    $SurgicalLightSpill.hide()
    $FloorMist.hide()
    $CellarShadows.position.y = Layout.CELLAR_FLOOR

    var shaft_x := float(Layout.ANATOMY_SLAB.get_center().x - Layout.ANATOMY_X)
    for prop: Node2D in $FallingProps.get_children():
        var pose: Vector3 = LANDINGS[prop.name]
        var landing := Vector2(pose.x, Layout.CELLAR_FLOOR + pose.y)
        var angle := deg_to_rad(pose.z)
        var shadow := $CellarShadows.get_node(NodePath(prop.name)) as Sprite2D
        if animate:
            _drop(prop, shaft_x, landing, angle, shadow)
        else:
            prop.position = landing
            prop.rotation = angle
            prop.modulate = CELLAR_TINT
            shadow.show()


func _drop(prop: Node2D, shaft_x: float, landing: Vector2, angle: float, shadow: Sprite2D) -> void:
    var origin := prop.position
    var mouth_x := clampf(origin.x, shaft_x - 18.0, shaft_x + 18.0)
    var distance := landing.y - origin.y
    var mouth_time := sqrt((Layout.FLOOR + 22.0 - origin.y) / distance)
    var tween := create_tween()
    tween.tween_method(_fall_pose.bind(prop, origin, mouth_x, mouth_time, landing, angle),
        0.0, 1.0, sqrt(distance / 590.0))
    tween.tween_callback(shadow.show)
    tween.tween_property(prop, "position:y", landing.y - 8.0, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
    tween.tween_property(prop, "position:y", landing.y, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _fall_pose(progress: float, prop: Node2D, origin: Vector2, mouth_x: float, mouth_time: float,
        landing: Vector2, angle: float) -> void:
    var toward_mouth := smoothstep(0.0, mouth_time, progress)
    var scatter := smoothstep(mouth_time, 1.0, progress)
    prop.position = Vector2(lerpf(origin.x, mouth_x, toward_mouth) + (landing.x - mouth_x) * scatter,
        lerpf(origin.y, landing.y, progress * progress))
    prop.rotation = angle * smoothstep(0.0, 1.0, progress) + sin(progress * PI) * deg_to_rad(64.0) * signf(angle)
    prop.modulate = Color.WHITE.lerp(CELLAR_TINT, scatter)
