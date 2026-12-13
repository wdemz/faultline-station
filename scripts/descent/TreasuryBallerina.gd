extends Node2D

## Articulate the existing brass character sheet at its illustrated joints.
const SHEET := preload("res://mechanical-ballerina-boss-v4.png")
const GOLD := Color("#ffd485")
const ART_SCALE := 0.16
const FEET := Vector2(1268, 943)
const WAIST := Vector2(1286, 621)
const NECK := Vector2(1278, 542)
const LEFT_SHOULDER := Vector2(1261, 555)
const RIGHT_SHOULDER := Vector2(1310, 556)
const LEFT_ELBOW := Vector2(1206, 581)
const RIGHT_ELBOW := Vector2(1343, 599)
const LEFT_WRIST := Vector2(1138, 590)
const RIGHT_WRIST := Vector2(1407, 621)
const KNEE := Vector2(1281, 774)
const CHEST := Vector2(1292, 576) - WAIST

enum Pose {SLEEP, AWAKEN, REST, PREPARE, HOP, TURN, SIDE, BOW, POINT, HIGH, LOW, SPOTLIGHT, INVITE, DUET}

var _rig := Node2D.new()
var _upper: Node2D
var _head: Node2D
var _left: Node2D
var _right: Node2D
var _left_elbow: Node2D
var _right_elbow: Node2D
var _left_wrist: Node2D
var _right_wrist: Node2D
var _skirt: Node2D
var _kick: Node2D
var _core := Marker2D.new()
var _hand := Marker2D.new()
var _crown := Marker2D.new()
var _matte := ShaderMaterial.new()
var _core_open := false
var _gear_angle := 0.0
var _feedback := 0.0
var _wearing_crown := false


func _ready() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;
void fragment() {
    // Follow the projected pixel footprint as the camera and limbs move.
    // Cap the sample radius so foreshortening cannot blur adjacent details.
    vec2 dx = dFdx(UV);
    vec2 dy = dFdy(UV);
    vec2 spacing = min(0.30 * sqrt(dx * dx + dy * dy), 1.45 * TEXTURE_PIXEL_SIZE);
    vec4 ink = vec4(0.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec4 c = texture(TEXTURE, UV + vec2(float(x), float(y)) * spacing);
            float a = c.a * smoothstep(-0.062, -0.015, c.r - c.g);
            // Remove the teal matte before mixing, with more weight on the center.
            float weight = (x == 0 && y == 0) ? 2.0 : 1.0;
            ink += vec4(c.rgb * a, a) * weight;
        }
    }
    COLOR = vec4(ink.rgb / max(ink.a, 0.001), min(1.2 * ink.a / 10.0, 1.0));
}
"""
    _matte.shader = shader
    add_child(_rig)
    _rig.z_index = -2
    _rig.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _rig.scale = Vector2.ONE * ART_SCALE
    _kick = _joint(_rig, KNEE - FEET)
    _piece(_kick, KNEE, PackedVector2Array([Vector2(1274, 724), Vector2(1306, 724),
        Vector2(1298, 795), Vector2(1284, 867), Vector2(1285, 947), Vector2(1266, 947),
        Vector2(1261, 842), Vector2(1267, 768)]))
    _piece(_rig, FEET, PackedVector2Array([Vector2(1232, 725), Vector2(1261, 725),
        Vector2(1270, 783), Vector2(1270, 850), Vector2(1286, 870), Vector2(1284, 947),
        Vector2(1242, 947), Vector2(1240, 780)]))
    _skirt = _joint(_rig, WAIST - FEET)
    _piece(_skirt, WAIST, PackedVector2Array([Vector2(1218, 617), Vector2(1348, 617),
        Vector2(1430, 660), Vector2(1422, 710), Vector2(1370, 738), Vector2(1315, 766),
        Vector2(1230, 766), Vector2(1200, 738), Vector2(1120, 708), Vector2(1117, 669)]))


    _upper = _joint(_rig, WAIST - FEET)
    _left = _joint(_upper, LEFT_SHOULDER - WAIST)
    _piece(_left, LEFT_SHOULDER, PackedVector2Array([Vector2(1267, 540), Vector2(1276, 557),
        Vector2(1268, 575), Vector2(1206, 597), Vector2(1193, 573), Vector2(1238, 545)]))
    _left_elbow = _joint(_left, LEFT_ELBOW - LEFT_SHOULDER)
    _piece(_left_elbow, LEFT_ELBOW, PackedVector2Array([Vector2(1197, 565), Vector2(1220, 570),
        Vector2(1220, 595), Vector2(1135, 606), Vector2(1126, 580)]))
    _left_wrist = _joint(_left_elbow, LEFT_WRIST - LEFT_ELBOW)
    _piece(_left_wrist, LEFT_WRIST, PackedVector2Array([Vector2(1136, 579), Vector2(1146, 600),
        Vector2(1119, 638), Vector2(1079, 638), Vector2(1082, 615)]))
    _right = _joint(_upper, RIGHT_SHOULDER - WAIST)
    _piece(_right, RIGHT_SHOULDER, PackedVector2Array([Vector2(1303, 537), Vector2(1330, 550),
        Vector2(1354, 593), Vector2(1336, 611), Vector2(1313, 596)]))
    _right_elbow = _joint(_right, RIGHT_ELBOW - RIGHT_SHOULDER)
    _piece(_right_elbow, RIGHT_ELBOW, PackedVector2Array([Vector2(1328, 585), Vector2(1354, 585),
        Vector2(1416, 610), Vector2(1408, 637), Vector2(1331, 613)]))
    _right_wrist = _joint(_right_elbow, RIGHT_WRIST - RIGHT_ELBOW)
    _piece(_right_wrist, RIGHT_WRIST, PackedVector2Array([Vector2(1408, 611), Vector2(1457, 654),
        Vector2(1453, 671), Vector2(1428, 669), Vector2(1399, 630)]))
    _hand.position = Vector2(1445, 653) - RIGHT_WRIST
    _right_wrist.add_child(_hand)


    _piece(_upper, WAIST, PackedVector2Array([Vector2(1260, 531), Vector2(1305, 533),
        Vector2(1321, 553), Vector2(1322, 580), Vector2(1314, 607), Vector2(1327, 621),
        Vector2(1323, 630), Vector2(1245, 630), Vector2(1245, 611), Vector2(1265, 604),
        Vector2(1260, 579), Vector2(1259, 550)]))
    _head = _joint(_upper, NECK - WAIST)
    _piece(_head, NECK, PackedVector2Array([Vector2(1206, 461), Vector2(1309, 461),
        Vector2(1309, 529), Vector2(1293, 543), Vector2(1261, 543), Vector2(1259, 523),
        Vector2(1206, 520)]))
    _core.position = CHEST
    _upper.add_child(_core)
    _crown.position = Vector2(1266, 471) - NECK
    _head.add_child(_crown)
    animate(Pose.REST, 1.0, 0.0, false, 0.0)


func _joint(parent: Node2D, offset: Vector2) -> Node2D:
    var joint := Node2D.new()
    joint.position = offset
    parent.add_child(joint)
    return joint


func _piece(parent: Node2D, pivot: Vector2, points: PackedVector2Array) -> void:
    var part := Polygon2D.new()
    part.texture = SHEET
    part.material = _matte
    part.uv = points
    var vertices := PackedVector2Array()
    for point in points:
        vertices.append(point - pivot)
    part.polygon = vertices
    parent.add_child(part)


func animate(pose: Pose, facing: float, progress: float, exposed: bool, feedback: float) -> void:
    var arc := sin(PI * clampf(progress, 0.0, 1.0))
    var width := 1.0
    _rig.position.y = 0.0
    _core.position = CHEST
    _upper.rotation = 0.0
    _left.rotation = -0.44
    _right.rotation = 0.47
    _left_elbow.rotation = 0.0
    _right_elbow.rotation = 0.0
    _left_wrist.rotation = 0.0
    _right_wrist.rotation = 0.0
    _skirt.scale.x = 1.0
    _kick.rotation = 0.0
    _head.rotation = sin(feedback * PI) * 0.17
    match pose:
        Pose.SLEEP, Pose.AWAKEN:
            var unfold := smoothstep(0.0, 1.0, progress) if pose == Pose.AWAKEN else 0.0
            _head.rotation = 0.38 * (1.0 - unfold)
            _skirt.scale.x = lerpf(0.5, 1.0, unfold)
            _left.rotation = lerpf(-1.01, -0.44, unfold) + 0.77 * arc
            _right.rotation = lerpf(0.76, 0.47, unfold) - 1.79 * arc
            _right_elbow.rotation = -0.55 * arc
            _right_wrist.rotation = -1.12 * arc
        Pose.PREPARE:
            _rig.position.y = -3.0 * arc
            _left.rotation = -0.09
            _right.rotation = 0.12
        Pose.HOP:
            _left.rotation = 0.10 + 0.12 * arc
            _right.rotation = -0.20 - 0.20 * arc
            _kick.rotation = -0.28 * arc
            _upper.rotation = 0.07 * arc
        Pose.TURN, Pose.DUET:
            width = cos(progress * PI) if pose == Pose.DUET else cos(progress * TAU)
            _left.rotation = 0.46
            _right.rotation = 0.55 - 1.15 * arc
            _right_elbow.rotation = 0.47 - 1.12 * arc
            _right_wrist.rotation = -0.78
            _kick.rotation = -0.46 * arc
        Pose.SIDE:
            width = cos(deg_to_rad(15.0))
            _upper.rotation = deg_to_rad(15.0)
            _right.rotation = -0.16
        Pose.BOW:
            _upper.rotation = deg_to_rad(15.0) * arc
            _head.rotation += 0.12 * arc
            _left.rotation = -0.10
            _right.rotation = 0.14
        Pose.POINT:
            _kick.rotation = -0.36 * (1.0 - smoothstep(0.0, 0.48, progress))
            _right.rotation = -0.14 - 0.96 * arc
            _left.rotation = 0.65 * arc
            _upper.rotation = -0.17 * smoothstep(0.5, 0.85, progress)
        Pose.HIGH, Pose.LOW:
            _kick.rotation = (-0.19 if pose == Pose.HIGH else 0.15) * arc
            if pose == Pose.HIGH:
                _right.rotation = -1.34 + 0.24 * arc
                _right_elbow.rotation = -0.54
                _right_wrist.rotation = -0.87
                _left.rotation = 0.12
            else:
                _left.rotation = 1.00 - 0.24 * arc
                _left_elbow.rotation = 0.72
                _left_wrist.rotation = 0.92
                _right.rotation = -0.09
        Pose.SPOTLIGHT:
            _left.rotation = 0.91
            _left_elbow.rotation = 0.99
            _left_wrist.rotation = 1.38
            _right.rotation = -1.51
            _right_elbow.rotation = -0.79
            _right_wrist.rotation = -1.48
            _kick.rotation = 0.17
            # Extend the gear to standing attack height during the three-second pose.
            _core.position += Vector2(40, 116)
        Pose.INVITE:
            # Lower the palm so the player can still accept from the floor.
            _right.rotation = 0.28
            _right_elbow.rotation = 0.44
            _right_wrist.rotation = -1.10
            _left.rotation = -0.60
            _upper.rotation = 0.25


    var signed_width := maxf(absf(width), 0.19) * (-1.0 if width < 0.0 else 1.0)
    _rig.scale = Vector2(facing * signed_width, 0.88 if pose == Pose.SPOTLIGHT else 1.0) * ART_SCALE
    _core_open = exposed
    _gear_angle = progress * PI * 0.5
    _feedback = feedback
    queue_redraw()


func core_point() -> Vector2:
    return _core.global_position


func hand_point() -> Vector2:
    return _hand.global_position


func crown_point() -> Vector2:
    return _crown.global_position


func wear_crown(wear: bool) -> void:
    _wearing_crown = wear
    queue_redraw()


func body_intersects(slash: Rect2) -> bool:
    # The extended wrists and the wind-up key can be outside the skirt's bounds.
    var body := global_transform * Rect2(-24, -75, 48, 75)
    if slash.intersects(body):
        return true
    var reach := slash.grow(5.0 * global_scale.x)
    for joint: Node2D in [_left_elbow, _right_elbow, _left_wrist, _right_wrist, _hand, _crown]:
        if reach.has_point(joint.global_position):
            return true
    return false


func _draw() -> void:
    var core := to_local(core_point())
    if _core_open:
        var light := Color(GOLD, 0.36)
        draw_line(to_local(_upper.to_global(CHEST)), core, Color("#a66f39"), 4.0)
        draw_circle(core, 15.0, light)
        draw_circle(core, 8.0, Color("#523522"))
        draw_circle(core, 7.0, GOLD)
        draw_circle(core, 4.0, Color("#9b6033"))
        for tooth in 8:
            var radial := Vector2.from_angle(tooth * TAU / 8.0 + _gear_angle)
            draw_line(core + radial * 6.0, core + radial * 9.0, GOLD, 2.0)
        draw_circle(core, 2.2, Color("#fff5ce"))
    if _wearing_crown:
        draw_crown(self, to_local(crown_point()) + Vector2(0, -3), 0.7)
    else:
        var pivot := to_local(crown_point())
        var stem := Vector2.UP.rotated(sin(_feedback * TAU) * 0.42)
        var tip := pivot + stem * 5.0
        draw_line(pivot, tip, GOLD, 1.4)
        for side in [-1.0, 1.0]:
            draw_arc(tip + stem.orthogonal() * 1.8 * side, 1.8, 0.0, TAU, 8, GOLD, 1.0)


static func draw_crown(canvas: CanvasItem, at: Vector2, size: float = 1.0) -> void:
    canvas.draw_set_transform(at.round(), 0.0, Vector2.ONE * size)
    var rim := PackedVector2Array([Vector2(-12, -7), Vector2(-6, -2), Vector2(0, -9),
        Vector2(6, -2), Vector2(12, -7), Vector2(9, 4), Vector2(-9, 4)])
    canvas.draw_colored_polygon(rim, GOLD)
    canvas.draw_line(Vector2(-9, 4), Vector2(9, 4), Color("#946031"), 3.0)
    canvas.draw_rect(Rect2(-2, -2, 4, 4), Color("#aef1d8"))
    canvas.draw_set_transform(Vector2.ZERO)
