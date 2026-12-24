extends Node2D
## 与角色共享局部坐标系。左右转向、反重力和房间缩放全部交给父节点。
const Generator = preload("res://scripts/weapon/WeaponGenerator.gd")
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const Type = Weapon.WeaponType
const Projectile = preload("res://scripts/weapon/WeaponProjectile.gd")
const Focus = preload("res://assets/weapons/focus.svg")

# 握点相对 32×32 格心的偏移、握柄宽度方向缩放、沿武器方向缩放。
const FIT := {
    Type.SWORD:  [Vector2(0, 10), 1.7, 2.85],
    Type.AXE:    [Vector2(0, 9), 1.65, 2.55],
    Type.BOW:    [Vector2(5, 0), 1.65, 1.75],
    Type.STAFF:  [Vector2(0, 6), 1.85, 2.85],
    Type.DAGGER: [Vector2(0, 9), 1.5, 1.9],
}
const FREE_HANDS := [&"climb", &"wall", &"swing", &"mantle", &"traverse", &"lever",
    &"vault", &"interact", &"pickup", &"hammer", &"death", &"dance", &"bow",
    &"offer", &"glide", &"lead", &"twirl", &"sway"]
static var _tracks: Dictionary = {}
var _sheets: Dictionary = {}
var _parts: Node2D
var _glove: Sprite2D
var _kind: Weapon.WeaponType
var _ammo: Sprite2D
var _string: Array[Sprite2D] = []


func bind(weapon: Weapon) -> void:
    name = "WeaponHand"
    _kind = weapon.base_type
    _parts = Generator.build_sprite(weapon)
    if _parts == null:
        hide()
        return
    add_child(_parts)
    # 子节点顺序已固定。把局部层级收回角色所在层，避免穿过前景或盖住手套。
    for part: Sprite2D in _parts.get_children():
        part.offset = -FIT[_kind][0]
        # 图集的单刃在柄左侧。手持时沿柄镜像，让刃口在顺时针下劈时先落下。
        part.flip_h = _kind == Type.AXE
        part.z_index = 0
        part.material = get_parent().material
    if _kind in [Type.BOW, Type.STAFF]:
        _ammo = Sprite2D.new()
        _ammo.texture = Projectile.Arrow if _kind == Type.BOW else Focus
        _ammo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        _ammo.hide()
        add_child(_ammo)
    if _kind == Type.BOW:
        # 上下半弦沿用本次抽到的弦饰。固定两端，只把中点拉向辅助手。
        var original := _parts.get_node("Guard") as Sprite2D
        var tex := original.texture as AtlasTexture
        for i in 2:
            var half := Sprite2D.new()
            var cut := AtlasTexture.new()
            cut.atlas = tex.atlas
            cut.region = Rect2(tex.region.position + Vector2(0, 16 * i), Vector2(32, 16))
            cut.filter_clip = true
            half.texture = cut
            half.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
            half.centered = false
            half.material = original.material
            _parts.add_child(half)
            _string.append(half)
        original.hide()
        _pull_string(0.0)
    _glove = Sprite2D.new()
    _glove.name = "Fingers"
    _glove.region_enabled = true
    _glove.centered = false
    _glove.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _glove.material = get_parent().material
    add_child(_glove)


func _pull_string(pull: float) -> void:
    # 单位是弓贴图像素。倾斜两段纹理，使两端保持在弓梢上。
    _string[0].transform = Transform2D(Vector2.RIGHT, Vector2(-pull / 14, 1), Vector2(-21 + pull / 7, -16))
    _string[1].transform = Transform2D(Vector2.RIGHT, Vector2(pull / 14, 1), Vector2(-21 - pull, 0))


func _prepare_ammo(pose: Array, index: int, half: bool) -> void:
    if not _ammo:
        return
    var time := index + (0.5 if half else 0.0)
    var firing := pose.size() >= 6
    _ammo.visible = firing and time >= 4 and time < 15
    if _kind == Type.BOW:
        var pull := 0.0
        if firing and time >= 8 and time < 15:
            pull = maxf(0, (position.x - float(pose[4])) / _parts.scale.x - 12.5)
        _pull_string(pull)
        if _ammo.visible:
            var nock := (12.5 + pull) * _parts.scale.x
            _ammo.rotation = _parts.rotation
            _ammo.position = Vector2((16.0 - nock) * 0.5, 0).rotated(_parts.rotation)
            _ammo.scale.x = (16.0 + nock) / 38.0
    elif _ammo.visible:
        _ammo.position = _parts.transform * Vector2(0, -16)
        _ammo.scale = Vector2.ONE * (0.32 + 0.85 * smoothstep(4.0, 14.0, time))


func _aim(angle: float, projection: float, size: float) -> void:
    var fit: Array = FIT[_kind]
    # 弓口朝右，其余预制贴图的尖端朝上。纵深缩短只作用在挥击轴上。
    if _kind == Type.BOW:
        _parts.rotation = angle
        _parts.scale = Vector2(fit[1] * projection, fit[2]) * size
    else:
        _parts.rotation = angle + PI * 0.5
        _parts.scale = Vector2(fit[1], fit[2] * projection) * size


func follow_knight(sprite: Sprite2D, sheet: Texture2D, clip: StringName, cell: Vector2i,
        half: bool, combat: bool, foot: Vector2) -> void:
    visible = _parts != null and clip not in FREE_HANDS
    if not visible:
        return
    var path := sheet.resource_path.get_basename()
    if not path.ends_with("_held"):
        path += "_held"
    if half:
        path += "_half"
    if not _sheets.has(path):
        _sheets[path] = load(path + ".png")
    if not _tracks.has(path):
        _tracks[path] = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
    # 读取实际显示的图集坐标，覆盖连招衔接、快速蓄力、收招和半帧插值。
    var row := cell.x if combat else cell.y
    var index := cell.y if combat else cell.x
    var pose: Array = _tracks[path][row][index]
    sprite.texture = _sheets[path]
    position = Vector2(pose[0], pose[1])
    var angle: float = pose[2]
    var projection := 1.0
    if combat:
        projection = clampf(float(pose[3]) / 82.0, 0.25, 1.05)
    else:
        # 行走时刃尖向后，稍微抬起以避开地面。手掌仍跟随原动画摆动。
        angle += (2.22 if _kind == Type.BOW else 2.62) + clampf((position.y + 41.0) * 0.012, -0.18, 0.28)
        projection = 0.86
    _aim(angle, projection, 1.0)
    _prepare_ammo(pose, index, half)
    # 从同一帧取手套的前景区域，握柄从手指下方穿过。
    var cell_size := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
    _glove.position = Vector2(-3, -3)
    _glove.region_rect = Rect2(Vector2(cell) * cell_size + foot + position + _glove.position, Vector2(7, 7))
    _glove.texture = sprite.texture


func follow_walker(frame: int, attacking: bool, progress: float, busy: bool) -> void:
    # 灵魂行者只有四帧，手部在各帧中落在相同的局部位置。接触帧朝正前方。
    visible = _parts != null and not busy
    if not visible:
        return
    _glove.hide()
    position = Vector2(4, 4 if frame in [0, 2] else 5)
    var angle := 2.55
    if attacking:
        var style: Dictionary = preload("res://scripts/weapon/WeaponMoves.gd").PROFILES[_kind]
        var wind := clampf(progress / style.contact, 0, 1)
        var recovery := smoothstep(style.contact, 1.0, progress)
        match _kind:
            Type.AXE: angle = lerpf(-2.7, 0.33, wind * wind) + recovery * 2.22
            Type.DAGGER:
                angle = lerpf(0.6, 0.0, wind) + recovery * 2.55
                position.x += roundf(8 * wind * (1.0 - recovery))
            Type.BOW:
                angle = 1.1 * (1.0 - wind) + recovery * 2.55
                _pull_string(8.0 * wind if wind < 1.0 else 0.0)
            Type.STAFF: angle = lerpf(-1.6, 0.0, wind) + recovery * 2.55
            _: angle = lerpf(0.0, 2.55, smoothstep(0.0, 1.0, progress))
    elif _kind == Type.BOW:
        _pull_string(0.0)
    _aim(angle, 1.0, 0.48)
