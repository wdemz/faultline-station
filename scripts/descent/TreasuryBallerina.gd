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

enum Pose {
    REST, PREPARE, HOP, TURN, SIDE, BOW, POINT, HIGH, LOW, SPOTLIGHT, INVITE, DUET,
    WINDUP, SWEEP, RECOVER, YIELD, JETE, PIVOT,
}

var return_cut := false
var duet := preload("res://scripts/descent/TreasuryDuet.gd").new()
var _rig := Node2D.new()
var _upper: Node2D
var _shoulders: Node2D
var _socket: Node2D
var _profile: Node2D
var _head: Node2D
var _left: Node2D
var _right: Node2D
var _left_elbow: Node2D
var _right_elbow: Node2D
var _left_wrist: Node2D
var _right_wrist: Node2D
var _skirt: Node2D
var _support: Node2D
var _kick: Node2D
var _core := Marker2D.new()
var _hand := Marker2D.new()
var _crown := Marker2D.new()
var _matte := ShaderMaterial.new()
var _core_open := false
var _gear_angle := 0.0
var _feedback := 0.0
var _wearing_crown := false
var _clock := 0.0
var _last_pose := Pose.REST
var _blend_age := 0.0
var _yaw := 0.0
var _hips := Vector2.ZERO
var _lean := 0.0
var _extension := 0.0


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
    vec3 brass = ink.rgb / max(ink.a, 0.001);
    // Cool reflections on dark bronze pick up the blue-green arches.
    float shade = 1.0 - smoothstep(0.16, 0.66, brass.g);
    brass = mix(brass, vec3(0.045, 0.14, 0.18), 0.34 * shade);
    // Keep engraved bronze dark and lift the polished ridges of the skirt.
    float gleam = smoothstep(0.44, 0.84, brass.r) * (1.0 - smoothstep(0.60, 0.91, brass.g));
    brass += vec3(0.12, 0.105, 0.055) * gleam;
    COLOR = vec4(brass, min(1.32 * ink.a / 10.0, 1.0));
}
"""
    _matte.shader = shader
    add_child(_rig)
    _rig.z_index = -2
    _rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _rig.scale = Vector2.ONE * ART_SCALE
    _kick = _joint(_rig, KNEE - FEET)
    _piece(_kick, KNEE, PackedVector2Array([Vector2(1274, 724), Vector2(1306, 724),
        Vector2(1298, 795), Vector2(1284, 867), Vector2(1285, 947), Vector2(1266, 947),
        Vector2(1261, 842), Vector2(1267, 768)]))
    _support = _joint(_rig, Vector2.ZERO)
    _piece(_support, FEET, PackedVector2Array([Vector2(1232, 725), Vector2(1261, 725),
        Vector2(1270, 783), Vector2(1270, 850), Vector2(1286, 870), Vector2(1284, 947),
        Vector2(1242, 947), Vector2(1240, 780)]))
    _skirt = _joint(_rig, WAIST - FEET)
    _piece(_skirt, WAIST, PackedVector2Array([Vector2(1218, 617), Vector2(1348, 617),
        Vector2(1430, 660), Vector2(1422, 710), Vector2(1370, 738), Vector2(1315, 766),
        Vector2(1230, 766), Vector2(1200, 738), Vector2(1120, 708), Vector2(1117, 669)]))


    _upper = _joint(_rig, WAIST - FEET)
    _shoulders = _joint(_upper, Vector2.ZERO)
    _left = _joint(_shoulders, LEFT_SHOULDER - WAIST)
    _piece(_left, LEFT_SHOULDER, PackedVector2Array([Vector2(1267, 540), Vector2(1276, 557),
        Vector2(1268, 575), Vector2(1206, 597), Vector2(1193, 573), Vector2(1238, 545)]))
    _left_elbow = _joint(_left, LEFT_ELBOW - LEFT_SHOULDER)
    _piece(_left_elbow, LEFT_ELBOW, PackedVector2Array([Vector2(1197, 565), Vector2(1220, 570),
        Vector2(1220, 595), Vector2(1135, 606), Vector2(1126, 580)]))
    _left_wrist = _joint(_left_elbow, LEFT_WRIST - LEFT_ELBOW)
    _piece(_left_wrist, LEFT_WRIST, PackedVector2Array([Vector2(1136, 579), Vector2(1146, 600),
        Vector2(1119, 638), Vector2(1079, 638), Vector2(1082, 615)]))
    _socket = _joint(_upper, Vector2.ZERO)
    _right = _joint(_socket, Vector2.ZERO)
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
    _profile = _joint(_upper, NECK - WAIST)
    _head = _joint(_profile, Vector2.ZERO)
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


func animate(pose: Pose, facing: float, progress: float, exposed: bool, feedback: float,
        delta: float = 0.0) -> void:
    # All joints use the encounter's clock. A zero step seats the rig immediately
    # on first entry / reset, without inheriting a previous phrase's momentum.
    if delta <= 0.0:
        _clock = 0.0
        _blend_age = 1.0
    elif pose != _last_pose:
        _blend_age = 0.0
    _last_pose = pose
    _blend_age += delta
    _clock += delta
    var t := clampf(progress, 0.0, 1.0)
    var arc := sin(PI * t)
    var breath := sin(_clock * TAU / 3.0)
    var sway := sin(_clock * TAU / 3.0 - 0.8)
    var yaw := PI if facing < 0.0 else 0.0
    # The arm vectors are shoulder, elbow and wrist angles relative to the
    # previous joint. Hip offsets are in sheet pixels relative to the toes.
    var rear := Vector3(-0.43, 0.12, 0.14)
    var lead := Vector3(0.36, 0.17, -0.28)
    var hips := Vector2.ZERO
    var lean := 0.0
    var gaze := 0.0
    var knee := 0.0
    var kick := 0.0
    var flare := 0.0

    match pose:
        Pose.PREPARE:
            hips = Vector2(-13.0, 28.0) * arc
            lean = 0.16 * arc
            gaze = -lean
            knee = 0.31 * arc
            rear = Vector3(0.08, -0.2, 0.35)
            lead = Vector3(0.24, 0.34, -0.86)
        Pose.HOP:
            hips.y = 14.0 - 18.0 * arc
            lean = 0.10 * arc
            kick = 0.68 * arc
            rear = Vector3(0.23 + 0.17 * arc, 0.12, -0.18)
            lead = Vector3(-0.4 - 0.65 * arc, -0.28, -0.57)
            flare = arc * 0.10
        Pose.TURN:
            yaw += TAU * smoothstep(0.0, 1.0, t)
            hips.y = 15.0 - 22.0 * arc
            rear = Vector3(0.26 + 0.86 * arc, 0.85 * arc, 1.18 * arc)
            lead = Vector3(-0.4 - 1.27 * arc, -0.78 * arc, -1.29 * arc)
            kick = -0.75 * arc
            flare = 0.27 * arc
        Pose.DUET:
            # The free arm opens on the rise and folds in for the underarm
            # turn. Keep one slipper on the keys throughout the figure.
            var step := duet.weight
            var open := step if duet.clip == &"glide" else 0.0
            var dip := step * step if duet.clip == &"sway" else 0.0
            var spin := step if duet.clip == &"twirl" else 0.0
            var courtesy := 1.0 - duet.hold
            var transfer := duet.sweep if duet.clip in [&"glide", &"twirl"] else 0.0
            yaw += duet.rotation + 0.22 * transfer
            lean = 0.20 * courtesy - 0.49 * dip - 0.06 * open
            gaze = 0.13 * courtesy - 0.18 * dip - 0.08 * duet.lift
            hips = Vector2(dip - 11.0 * transfer, 17.0 * courtesy + 39.0 * dip - 7.0 * duet.lift + 12.0 * open)
            knee = 0.18 * courtesy + 0.38 * dip + 0.15 * open
            kick = 0.45 * open + 0.56 * dip - 0.62 * spin + 0.24 * transfer
            rear = Vector3(0.14 + 0.61 * dip + 0.52 * spin, 0.30 * open + spin, 0.21 + spin)
            lead = Vector3(0.15, -0.45, -0.28)
            flare = 0.07 * open + 0.22 * spin + 0.07 * dip
        Pose.SIDE:
            lean = 0.25
            gaze = -0.18
            rear = Vector3(0.52, 0.35, 0.2)
            lead = Vector3(-0.26, -0.23, -0.35)
            kick = 0.29
        Pose.BOW:
            lean = 0.57 * arc
            gaze = 0.17 * arc
            hips = Vector2(-14.0, 31.0) * arc
            knee = 0.37 * arc
            kick = 0.44 * arc
            rear = Vector3(-0.08, -0.28, 0.1)
            lead = Vector3(0.16, 0.43, -0.58)
        Pose.POINT:
            kick = -0.84 * (1.0 - smoothstep(0.0, 0.65, t))
            lean = -0.17 * arc
            rear = Vector3(0.62 * arc, 0.12, 0.02)
            lead = Vector3(-0.14 - 0.96 * arc, -0.35, -0.5)
        Pose.JETE:
            # Open into a split on the long crossings. Reach forward with
            # one arm while the other hand trails the rising back leg.
            hips.y = 16.0 * (1.0 - arc)
            lean = 0.2 * arc
            gaze = -0.23 * arc
            knee = -1.12 * arc
            kick = 1.23 * arc
            rear = Vector3(0.17 + 0.26 * arc, 0.08, -0.24)
            lead = Vector3(-0.54 - 0.68 * arc, 0.16, -0.24)
            flare = 0.16 * arc
        Pose.PIVOT:
            # Facing already points to the next key. Start facing back down
            # the old line and close the arms over the head on the half-turn.
            yaw += PI * (1.0 - smoothstep(0.0, 1.0, t))
            hips.y = 19.0 - 24.0 * arc
            knee = 0.24 * (1.0 - arc)
            kick = -1.08 * arc
            rear = Vector3(0.34 + 0.85 * arc, 0.79 * arc, 0.97 * arc)
            lead = Vector3(-0.45 - 1.33 * arc, -0.72 * arc, -1.18 * arc)
            flare = 0.28 * arc
        Pose.HIGH, Pose.LOW:
            hips.y = 15.0 * (1.0 - arc)
            flare = 0.1 * arc
            if pose == Pose.HIGH:
                kick = -0.66 * arc
                lean = -0.13 * arc
                lead = Vector3(-1.36 - 0.29 * arc, -0.54, -0.87)
                rear = Vector3(0.18, 0.08, -0.14)
            else:
                kick = 0.74 * arc
                lean = 0.25 * arc
                rear = Vector3(0.86 + 0.25 * arc, 0.72, 0.92)
                lead = Vector3(0.02, -0.2, -0.24)
        Pose.SPOTLIGHT:
            # Plié places the extended gear at standing attack height.
            hips.y = 30.0
            knee = 0.37
            kick = 0.38
            rear = Vector3(1.09 + 0.1 * arc, 0.92, 1.25)
            lead = Vector3(-1.62 - 0.09 * arc, -0.79, -1.28)
            flare = 0.07
        Pose.INVITE:
            hips.y = 17.0
            lean = 0.25
            gaze = -0.09
            knee = 0.23
            kick = 0.25
            rear = Vector3(-0.37, -0.22, 0.2)
            lead = Vector3(0.28, 0.44, -1.10)
        Pose.WINDUP:
            # Distinct silhouettes for the two pitches. Both sink just as
            # the warning lines meet, without changing the parry window.
            var dip := smoothstep(0.76, 1.0, t)
            if return_cut:
                var gather := smoothstep(0.0, 0.6, t)
                hips = Vector2(-18.0 * gather, 18.0 + 38.0 * dip)
                lean = 0.21 * gather + 0.17 * dip
                knee = 0.27 * gather + 0.32 * dip
                kick = 0.76 - 1.32 * gather
                rear = Vector3(0.54 + 0.48 * gather, 0.78, 0.91)
                lead = Vector3(-0.13 - 0.18 * gather, 0.59 - 0.55 * dip, -0.87)
                flare = 0.13 * (1.0 - gather)
            else:
                var lift := smoothstep(0.0, 0.42, t)
                var unfold := smoothstep(0.38, 0.72, t)
                hips = Vector2(-22.0 * lift, 14.0 - 12.0 * lift + 52.0 * dip)
                lean = -0.29 * lift + 0.23 * dip
                knee = 0.54 * dip
                kick = 0.72 * lift - 1.76 * unfold + 0.57 * dip
                rear = Vector3(0.18 + 0.91 * lift - 0.54 * unfold, 0.72 - 0.63 * unfold, 0.33)
                lead = Vector3(-0.49 - 1.24 * lift + 0.45 * unfold, -0.52, -0.95 + 0.43 * dip)
                flare = 0.08 * lift
            gaze = -lean + 0.14
        Pose.SWEEP:
            var cut := smoothstep(0.0, 0.28, t)
            var follow := smoothstep(0.62, 1.0, t)
            hips = Vector2(21.0, 58.0 + 34.0 * cut - 14.0 * follow)
            knee = 0.84
            if return_cut:
                # Skim low with the trailing arm high, rising into the spin.
                lean = 0.38 + 0.51 * cut - 0.56 * follow
                kick = -0.56 + 1.89 * cut - 1.05 * follow
                rear = Vector3(1.02 - 0.42 * cut, 0.74, 0.55)
                lead = Vector3(-0.31 + 0.17 * cut - 0.82 * follow, 0.32, -0.26)
            else:
                lean = 0.87 * cut - 0.12 * follow
                kick = -0.47 + 1.74 * cut
                rear = Vector3(0.13, 0.12, 0.07)
                lead = Vector3(-1.28 + 1.01 * cut, -0.52 + 1.13 * cut, -0.52 + 0.28 * cut)
            gaze = -0.75 * lean
            flare = 0.18
        Pose.RECOVER:
            var lift := smoothstep(0.0, 1.0, t)
            yaw += PI * lift
            hips = Vector2(19.0, 78.0) * (1.0 - lift)
            lean = 0.73 - 0.81 * lift
            gaze = -0.5 * (1.0 - lift)
            knee = 0.84 * (1.0 - lift)
            kick = 1.27 - 1.06 * lift
            rear = Vector3(0.16 + 0.49 * lift, 0.24 + 0.58 * arc, 0.12)
            lead = Vector3(-0.27 - 0.67 * lift, 0.6 - 0.92 * lift - 0.7 * arc, -0.45)
            flare = 0.16 * (1.0 - lift) + 0.19 * arc
        Pose.YIELD:
            var kneel := smoothstep(0.02, 0.74, t)
            var settle := smoothstep(0.69, 1.0, t)
            hips = Vector2(32.0, 137.0) * kneel
            lean = 0.92 * kneel - 0.27 * settle
            gaze = 0.21 * kneel - 0.46 * settle
            knee = 0.94 * kneel
            kick = 1.45 * kneel
            rear = Vector3(-0.94, -0.86, 0.2)
            lead = Vector3(0.02, 0.55, -0.55)
            flare = 0.10 * kneel

    # Frame-rate independent follow-through. The torso leads, hands and the
    # hem trail behind. A fast stroke still reaches full extension on time.
    var rate := 40.0 if pose == Pose.SWEEP else 21.0 * smoothstep(0.0, 0.09, _blend_age)
    var body := 1.0 - exp(-rate * delta) if delta > 0.0 else 1.0
    var elbow := 1.0 - exp(-rate * 0.78 * delta) if delta > 0.0 else 1.0
    var wrist := 1.0 - exp(-rate * 0.57 * delta) if delta > 0.0 else 1.0
    _yaw = rotate_toward(_yaw, yaw, PI * 5.0 * delta) if delta > 0.0 else yaw
    var side := cos(_yaw)
    var depth := sin(_yaw)
    _hips = _hips.lerp(hips + Vector2(sway * 3.0, breath * 4.0), body)
    _lean = lerpf(_lean, lean + 0.026 * sway - 0.10 * sin(feedback * PI), body)
    _upper.position = Vector2((WAIST.x - FEET.x + _hips.x) * side, WAIST.y - FEET.y + _hips.y)
    _upper.rotation = _lean * side
    _support.rotation = lerpf(_support.rotation, knee * side, body)
    # In flight the front leg swings from under the hem, not a planted toe.
    if pose == Pose.JETE:
        var pivot := Vector2(1255, 753) - FEET
        _support.position = pivot - pivot.rotated(_support.rotation)
    else:
        _support.position = Vector2.ZERO
    _kick.rotation = lerpf(_kick.rotation, kick * side, elbow)
    _kick.position = KNEE - FEET + Vector2(_hips.x * side, _hips.y)
    # Keep both corners of the free slipper above the key when the hip sinks.
    var toe := Vector2(1266 if _kick.rotation < 0.0 else 1285, 943) - KNEE
    _kick.position.y = minf(_kick.position.y, -toe.rotated(_kick.rotation).y)

    # Keep the supporting foot and circular skirt solid through a turn. Only
    # the arm span projects edge-on, while the face spots ahead of the body.
    var mirror := 1.0 if side >= 0.0 else -1.0
    _shoulders.transform = Transform2D(Vector2(mirror * maxf(0.02, absf(side)), 0.0),
        Vector2(0.19 * depth, 1.0), Vector2.ZERO)
    _socket.transform = _shoulders.transform.translated_local(RIGHT_SHOULDER - WAIST)
    _profile.scale.x = mirror * (0.47 + 0.53 * absf(side))
    _profile.position.x = (NECK.x - WAIST.x) * side + 10.0 * depth
    _head.rotation = lerpf(_head.rotation, gaze + 0.035 * breath + 0.17 * sin(feedback * PI), elbow)
    _left.rotation = lerpf(_left.rotation, rear.x + 0.04 * breath, body)
    _right.rotation = lerpf(_right.rotation, lead.x - 0.04 * breath, body)
    _left_elbow.rotation = lerpf(_left_elbow.rotation, rear.y, elbow)
    _right_elbow.rotation = lerpf(_right_elbow.rotation, lead.y, elbow)
    _left_wrist.rotation = lerpf(_left_wrist.rotation, rear.z - 0.08 * sway, wrist)
    _right_wrist.rotation = lerpf(_right_wrist.rotation, lead.z + 0.08 * sway, wrist)
    if pose == Pose.DUET and duet.hold > 0.0:
        _hold_glove(facing)
    _skirt.position = _upper.position
    _skirt.scale.x = lerpf(_skirt.scale.x, 1.0 + flare, wrist)
    _skirt.rotation = lerpf(_skirt.rotation, -0.18 * _upper.rotation + 0.10 * depth, wrist)
    _extension = lerpf(_extension, 1.0 if pose == Pose.SPOTLIGHT else 0.0, body)
    _core.position = Vector2((CHEST.x + 40.0 * _extension) * side, CHEST.y + 116.0 * _extension)
    _core_open = exposed
    _gear_angle = _clock * PI
    _feedback = feedback
    queue_redraw()


func _hold_glove(facing: float) -> void:
    # The shoulder travels around the torso but the linked arm stays in the
    # plane of the clasp, including the instant the shoulders turn edge-on.
    _socket.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, _socket.position)
    var target := _socket.to_local(duet.glove)
    var wrist := -0.52 + 0.32 * duet.lift
    var upper := _right_elbow.position
    var lower := _right_wrist.position + _hand.position.rotated(wrist)
    var distance := maxf(0.001, target.length())
    var cosine := (upper.length_squared() + distance * distance - lower.length_squared()) \
        / (2.0 * upper.length() * distance)
    var shoulder := target.angle() + acos(clampf(cosine, -1.0, 1.0)) - upper.angle()
    var elbow := (target - upper.rotated(shoulder)).angle() - shoulder - lower.angle()
    _right.rotation = lerp_angle(_right.rotation, shoulder, duet.hold)
    _right_elbow.rotation = lerp_angle(_right_elbow.rotation, elbow, duet.hold)
    _right_wrist.rotation = lerp_angle(_right_wrist.rotation, wrist, duet.hold)


func tip_point() -> Vector2:
    return _right_wrist.to_global(Vector2(1455, 667) - RIGHT_WRIST)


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
        draw_line(to_local(_upper.to_global(CHEST)), core, Color("#a66f39"), 4.0)
        for radius in range(15, 8, -2):
            draw_circle(core, radius, Color(GOLD, 0.065))
        draw_circle(core, 7.6, Color("#362127"))
        for tooth in 8:
            var radial := Vector2.from_angle(tooth * TAU / 8.0 + _gear_angle)
            draw_line(core + radial * 6.0, core + radial * 9.3, Color("#573324"), 3.1)
            draw_line(core + radial * 6.0, core + radial * 8.9, GOLD, 2.0)
        draw_circle(core, 6.9, Color("#c17a36"))
        draw_circle(core + Vector2(0, -0.5), 6.4, GOLD)
        draw_arc(core, 5.9, PI, TAU, 16, Color("#fff6c7"), 0.8)
        draw_circle(core, 4.6, Color("#573324"))
        draw_circle(core, 3.6, Color("#e69032"))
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
