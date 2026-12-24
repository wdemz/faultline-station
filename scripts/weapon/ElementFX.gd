extends Node2D
## 预制像素贴图在世界坐标中运动，随场景暂停和销毁，不占用生成或战斗随机数。
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const E = Weapon.Element
const ICONS := preload("res://assets/weapons/elements.svg")
const MOTES := preload("res://assets/weapons/element_motes.svg")
const ARC := preload("res://assets/weapons/arc.svg")
enum Mode { BURST, SWING, TRAIL, RETURN, LINK }
var mode: Mode
var element: int
var age := 0.0
var duration := 0.38
var span := Vector2.ZERO
var receiver: Node2D


static func spawn(source: Node2D, at: Vector2, kind: int, style := Mode.BURST,
        offset := Vector2.ZERO, follow: Node2D = null) -> void:
    var fx := new()
    fx.name = "ElementFX"
    fx.mode = style
    fx.element = kind
    fx.span = offset
    fx.receiver = follow
    fx.z_as_relative = false
    fx.z_index = 18
    fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    source.get_parent().add_child(fx)
    fx.global_position = at.round()
    fx._build()
    fx._physics_process(0.0)


func _build() -> void:
    if mode == Mode.LINK:
        var bolt := Sprite2D.new()
        bolt.texture = ARC
        bolt.position = (span * 0.5).round()
        bolt.rotation = span.angle()
        bolt.scale.x = span.length() / 80.0
        add_child(bolt)
        duration = 0.25
        return
    duration = [0.44,0.21,0.18,0.38][mode]
    var count: int = [10,8,1,5][mode]
    for i in count:
        var pixel := Sprite2D.new()
        pixel.texture = MOTES
        pixel.hframes = 5
        pixel.frame = element
        add_child(pixel)


func _physics_process(delta: float) -> void:
    age += delta
    var t := age / duration
    if t >= 1.0 or (mode == Mode.RETURN and not is_instance_valid(receiver)):
        queue_free()
        return
    if mode == Mode.LINK:
        get_child(0).flip_v = int(t*5) % 2 == 1
        modulate.a = 1.0-t*t
        return
    if mode == Mode.RETURN:
        span = receiver.global_position - global_position - Vector2(0,22)
    for i in get_child_count():
        var p := get_child(i) as Sprite2D
        var a := i * TAU / get_child_count()
        var v := Vector2.from_angle(a)
        var point := Vector2.ZERO
        match mode:
            Mode.BURST:
                point = v * (7 + (24 + 9*(i%3)) * (1.0-pow(1-t,3)))
                if element in [E.FIRE,E.POISON]:
                    point.y = point.y*0.65-32*t
                elif element == E.FROST:
                    p.rotation = a + PI/2
                else:
                    point.y += 18*t*t
            Mode.SWING:
                var u := i/7.0
                point = Vector2(span.x*(0.42 + 0.5*sin(PI*u) + 0.08*t),span.y*(u-0.5))
            Mode.TRAIL:
                point = Vector2(0, -8*t)
            Mode.RETURN:
                point = span*t + v * sin(PI*t)*29
        p.position = point.round()
        p.modulate.a = minf(1.0, (1.0-t)*2.2)
        p.scale = Vector2.ONE * (2 if i%3 == 0 and t < 0.55 and mode != Mode.TRAIL else 1)
