extends Node2D

const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Player = preload("res://scripts/player/PlayerController.gd")
const Pilgrim = preload("res://scripts/descent/Pilgrim.gd")
const Curtain = preload("res://scripts/descent/HeavenHallWaterCurtain.gd")
const LIP_SHADER := preload("res://scripts/descent/HeavenLiftLip.gdshader")
const ART := "res://assets/descent/heaven_lift/"
const FLOOR_HOME := Vector2(Layout.ROOM_WIDTH * 0.5, Layout.HEAVEN_HALL_FLOOR)
const REAR_HOME := Vector2(FLOOR_HOME.x, Curtain.REFLECTION_SOLE_Y)
const CRYSTAL_OFFSET := Vector2(34.0, -24.0)
const BOARDING_RADIUS := 43.0
const DEPARTURE_TIME := 0.24
const REAR_TRAVEL := 0.93
const FLOOR_TRAVEL := 1.36
const FADE_START := DEPARTURE_TIME + REAR_TRAVEL
const FADE_TIME := FLOOR_TRAVEL - REAR_TRAVEL
const SHARD_TIME := 0.56
const LIP_Y := FLOOR_HOME.y + 14.0

var riding := false
var _player: Player
var _pilgrim: Pilgrim
var _curtain: Curtain
var _rear: Node2D
var _floor: Sprite2D
var _crystal: Sprite2D
var _glow: Sprite2D
var _effects: Node2D
var _lip := ShaderMaterial.new()
var _time := 0.0
var _shatter := SHARD_TIME


func build(pilgrim: Pilgrim, curtain: Curtain) -> void:
    _pilgrim = pilgrim
    _player = pilgrim.actor
    _curtain = curtain
    # Both carriages sit inside the water shader's backdrop capture.
    z_index = 2
    _sprite(self, preload(ART + "rear_guides.png"), Vector2(REAR_HOME.x - 55, 7))
    _rear = Node2D.new()
    _rear.name = "MirrorCarriage"
    _rear.position = REAR_HOME
    add_child(_rear)
    _sprite(_rear, preload(ART + "rear_deck.png"), Vector2(-58, -9))
    _sprite(_rear, preload(ART + "crystal_pedestal.png"), Vector2(CRYSTAL_OFFSET.x - 9, -17))
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
    gradient.colors = PackedColorArray([Color("#adfaff8c"), Color("#71d4ed3d"), Color("#71d4ed00")])
    var glow := GradientTexture2D.new()
    glow.width = 49
    glow.height = 49
    glow.fill = GradientTexture2D.FILL_RADIAL
    glow.fill_from = Vector2(0.5, 0.5)
    glow.fill_to = Vector2(1.0, 0.5)
    glow.gradient = gradient
    _glow = _sprite(_rear, glow, CRYSTAL_OFFSET - Vector2(24, 24))
    _crystal = _sprite(_rear, preload(ART + "crystal.png"), CRYSTAL_OFFSET - Vector2(11, 11))
    _crystal.name = "CrystalButton"

    _sprite(self, preload(ART + "floor_socket.png"), FLOOR_HOME - Vector2(62, 16))
    _floor = _sprite(self, preload(ART + "floor_disc.png"), FLOOR_HOME - Vector2(62, 16))
    _floor.name = "FloorCarriage"
    _lip.shader = LIP_SHADER
    _lip.set_shader_parameter("lip_y", LIP_Y)
    _floor.material = _lip
    _effects = Node2D.new()
    _effects.name = "CrystalGlints"
    _effects.z_index = 1
    _effects.draw.connect(_draw_crystal_glints)
    add_child(_effects)


func is_boarded() -> bool:
    var feet_y := _player.position.y + _player.body_half_height()
    return (_player.is_on_floor() and not _player.following_ground_path and _player.velocity.y >= 0.0
        and absf(feet_y - FLOOR_HOME.y) < 1.0 and absf(_player.position.x - FLOOR_HOME.x) <= BOARDING_RADIUS)


func can_strike() -> bool:
    return (not riding and _player.health > 0 and is_boarded()
        and _curtain.reflection_sword_hits(REAR_HOME + CRYSTAL_OFFSET, 7.0))


func ride() -> void:
    riding = true
    _player.set_physics_process(false)
    _player.velocity = Vector2.ZERO
    var player_start := _player.position
    var reflection_start := _curtain.reflection_sole()
    _curtain.lift_sole = reflection_start
    _pilgrim.material = _lip

    # ride() starts on the actual hit. Only the follow-through remains.
    _shatter_crystal()
    var swing := create_tween()
    swing.tween_property(_player, "attack_left", 0.0, DEPARTURE_TIME)
    swing.tween_callback(_player.cancel_actions)
    swing.tween_callback(_player.cue_action.bind(&"interact", 0.48))

    var travel := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    travel.tween_method(_move_rear.bind(reflection_start), 0.0, -164.0, REAR_TRAVEL).set_delay(DEPARTURE_TIME)
    travel.tween_method(_move_floor.bind(player_start), 0.0, 60.0, FLOOR_TRAVEL).set_delay(DEPARTURE_TIME)


func reset_ride() -> void:
    _move_floor(0.0, Vector2(_player.position.x, FLOOR_HOME.y - _player.body_half_height()))
    _rear.position = REAR_HOME
    _shatter = SHARD_TIME
    _crystal.show()
    _glow.show()
    _pilgrim.material = null
    _curtain.lift_sole = Vector2.INF
    _player.set_physics_process(true)
    riding = false


func _move_rear(travel: float, reflection_start: Vector2) -> void:
    _rear.position.y = REAR_HOME.y + roundf(travel)
    _curtain.lift_sole = reflection_start + Vector2(0.0, roundf(travel))


func _move_floor(travel: float, player_start: Vector2) -> void:
    _floor.position.y = FLOOR_HOME.y - 16 + roundf(travel)
    _player.position = player_start + Vector2(0.0, roundf(travel))


func _shatter_crystal() -> void:
    _crystal.hide()
    Soundscape.action("shatter", -12, 1.32)
    _glow.hide()
    _shatter = 0.0


func _process(delta: float) -> void:
    _time += delta
    var has_fragments := _shatter < SHARD_TIME
    _shatter = minf(_shatter + delta, SHARD_TIME)
    _glow.modulate.a = (0.82 if can_strike() else 0.51) + 0.12 * sin(_time * 3.2)
    if _crystal.visible or has_fragments:
        _effects.queue_redraw()


func _draw_crystal_glints() -> void:
    var origin := REAR_HOME + CRYSTAL_OFFSET
    if _crystal.visible:
        var progress := fposmod(_time, 1.8)
        if progress < 0.34:
            var star := origin + Vector2(-9, -8)
            var light := Color("#dbfffa")
            light.a = sin(progress / 0.34 * PI) * 0.66
            _effects.draw_rect(Rect2(star - Vector2(0, 3), Vector2(1, 7)), light)
            _effects.draw_rect(Rect2(star - Vector2(2, 0), Vector2(5, 1)), light)
        return

    var fade := 1.0 - _shatter / SHARD_TIME
    var flash := Color(0.79, 1.0, 0.99, maxf(0.0, 0.82 - _shatter * 6.0))
    _effects.draw_rect(Rect2(origin - Vector2(11, 1), Vector2(23, 2)), flash)
    _effects.draw_rect(Rect2(origin - Vector2(1, 8), Vector2(2, 17)), flash)
    for index in 14:
        var angle := index * TAU / 14.0
        var speed := 39.0 + float(index % 3) * 13.0
        var direction := Vector2.from_angle(angle)
        var velocity := direction * speed - Vector2(0.0, 23.0)
        var point := (origin + direction * 7.0 + velocity * _shatter + Vector2(0, 88.0 * _shatter * _shatter)).round()
        var tint := Color("#ccfff7") if index % 3 == 0 else Color("#72bacf")
        tint.a = fade * 0.84
        _effects.draw_colored_polygon(PackedVector2Array([point, point + Vector2(3, -2), point + Vector2(2, 3)]), tint)


static func _sprite(parent: Node2D, texture: Texture2D, at: Vector2) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = texture
    sprite.centered = false
    sprite.position = at
    parent.add_child(sprite)
    return sprite
