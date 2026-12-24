extends Node2D
## An echo lives on the room's walking plane. A single strike resolves on the contact frame.
const Knight = preload("res://scripts/player/Knight.gd")
const FOES := {"01":["水中旧影", 4], "05":["守夜人", 5], "06":["导演 · 无人谢幕", 10],
    "07":["第三十七号", 6], "09":["庄家", 7], "10":["裂隙看守", 22],
    "11":["无面者", 12], "12":["隔镜之身", 9], "13":["第十三席", 24]}
const CRIMSON := Color("#ff897d")
const ICE := Color("#94edff")
const COLORS := {
    "01":Color("#75e2ffed"), "05":Color("#ffb258ef"), "06":Color("#ff679ded"),
    "07":Color("#ffd782ee"), "09":Color("#62efd8ed"), "11":Color("#ff755ff2"),
    "12":Color("#c7a1ffeb")
}
const HINTS := {"06":"W 合幕可压制观众，紫光需要跳开",
    "07":"第三十七号有一层护甲，用蓄力或弹反击碎它",
    "09":"庄家每次命中都会偷走法力，试试精准格挡",
    "12":"镜中人会记住你的挥击，第三次后跳开紫光",
    "13":"先用重击破开金甲，留意它换色后的攻势"}
signal cleared
signal escaped
const Strike = preload("res://scripts/weapon/ElementStrike.gd")
var elements := preload("res://scripts/weapon/ElementStatus.gd").new()

var actor
var room: String
var anchor: Vector2
var sprite: Sprite2D
var hp: int
var maximum: int
var side := -1.0
var elapsed := 0.0
var windup := 0.0
var recovery := 0.0
var frozen := 0.0
var flash := 0.0
var impact := 0.0
var aim := 0.0
var beat := 0
var mood := 0
var armor := false
var reflections := 0
var wave := false
var scale_factor := 1.0
var level

func begin(owner_level, id: String, at: Vector2, aided: bool) -> void:
    level = owner_level
    actor = level.player
    room = id
    anchor = at
    maximum = FOES[id][1] - (3 if aided else 0)
    hp = maximum
    armor = room in ["07", "13"]
    position = at + Vector2(112 if id != "06" else 90, 0)
    z_index = 5
    _setup_appearance()
    actor.attack_hit_frame.connect(_blade)
    add_to_group(&"weapon_projectile_targets")
    add_to_group(Strike.GROUP)
    recovery = 0.6

func _setup_appearance() -> void:
    sprite = Sprite2D.new()
    scale_factor = 1.12 if maximum >= 9 else 0.92
    add_child(sprite)
    Knight.configure_sprite(sprite)
    sprite.scale = Vector2(-1, 1) * scale_factor

func _hurtbox() -> Rect2:
    return Rect2(position - Vector2(18, 78), Vector2(36, 78))

func _blade(bounds: Rect2) -> void:
    if hp > 0 and bounds.intersects(_hurtbox()):
        receive_weapon_hit(actor.attack_damage(),actor.active_strike)

func projectile_bounds(shooter: Node, _airborne: bool) -> Rect2:
    if shooter != actor or hp <= 0 or not is_visible_in_tree() or level.transferring:
        return Rect2()
    var box := _hurtbox()
    box.position += global_position - position
    return box

func receive_projectile(damage: int) -> void:
    receive_weapon_hit(damage,null)

func receive_weapon_hit(damage: int, strike: Strike) -> void:
    reflections += 1
    hit(damage,strike)

func element_center() -> Vector2:
    return _hurtbox().get_center() + global_position - position

func element_alive() -> bool:
    return hp > 0 and not is_queued_for_deletion() and not level.transferring and actor.health > 0

func element_damage(damage: int) -> void:
    # 二次伤害仍走原有破甲、转阶段和胜利结算，不增加镜像挥击次数。
    hit(damage)

func phase_hint() -> String:
    if hp > 16:
        return "天界   /   重击破甲，正面可弹反"
    if hp > 8:
        return "凡间   /   每两击引出紫光，跳开"
    return "冥域   /   红紫交替，命中夺取法力"

func hit(damage: int, strike: Strike = null) -> void:
    if hp <= 0:
        return
    flash = 0.15
    Soundscape.enemy_hit(room, armor, damage)
    level.journey.spark(position - Vector2(0,43)*scale_factor, armor, damage)
    if armor:
        if damage < 2:
            level.journey.tell("护甲挡下了轻击，按住 I 蓄力后松开，或按 Q")
            return
        armor = false
    mood = mini(100, mood + 12 * damage)
    var before := hp
    hp = maxi(0, hp - damage)
    if strike:
        strike.landed(self,before-hp)
    if room == "13" and ((before > 16 and hp <= 16) or (before > 8 and hp <= 8)):
        windup = 0
        recovery = 0.65
        reflections = 0
        beat = 0
        level.journey.tell(phase_hint())
    if hp == 0:
        cleared.emit()
        _defeated()

func _defeated() -> void:
    queue_free()

func _physics_process(delta: float) -> void:
    if hp <= 0:
        return
    if level.transferring or actor.health <= 0 or absf(actor.position.x - anchor.x) > 330 \
            or absf(actor.position.y - anchor.y) > 240:
        hp = 0
        escaped.emit()
        queue_free()
        return
    elements.advance(self,delta)
    if hp <= 0:
        return
    flash = maxf(0.0, flash - delta)
    frozen = maxf(0.0, frozen - delta)
    queue_redraw()
    _advance(delta * elements.speed, actor.position.x - position.x)

func _advance(delta: float, distance: float) -> void:
    impact = maxf(0.0, impact - delta)
    var tint: Color = COLORS.get(room,CRIMSON)
    if room == "13":
        tint = Color("#ffdb83") if hp > 16 else (Color("#af8df9") if hp > 8 else CRIMSON)
    sprite.modulate = Color(2.8, 2.8, 2.8) if flash > 0 else (ICE if frozen > 0 else tint)
    if frozen > 0:
        return
    elapsed += delta
    recovery = maxf(0.0, recovery - delta)
    if windup > 0:
        windup = maxf(0.0, windup - delta)
        sprite.frame_coords = Vector2(0, clampi(int(15 * (1 - windup / 0.72)), 0, 15))
        if windup <= 0:
            impact = 0.22
            recovery = 0.72 if hp * 2 > maximum else 0.48
            if room == "13" and hp <= 8:
                recovery = 0.29
            if absf(actor.position.x - aim) < _radius() and actor.position.y > anchor.y - 55:
                if wave or not actor.try_guard(position.x):
                    var health_before: float = actor.health
                    actor.take_damage(1, position.x, wave)
                    if (room == "09" or (room == "13" and hp <= 8)) and actor.health < health_before:
                        var pool = level.journey.book.pool
                        pool.mana = maxf(0.0, pool.mana - 20.0)
                        level.journey.tell("失去 20 法力")
                elif actor.perfect_guard:
                    frozen = 0.85
                    hit(2)
        return
    if impact > 0:
        sprite.frame_coords = Vector2(0, 26 - int(impact * 50))
        return
    if sprite.texture != Knight.IDLE_SHEET:
        Knight.configure_sprite(sprite)
    side = signf(distance) if absf(distance) > 1 else side
    sprite.scale.x = side * scale_factor
    var chase := absf(distance) > 78 and recovery < 0.4
    sprite.frame_coords = Vector2(int(elapsed * (48 if chase else 12)) % 24, 1 if chase else 0)
    if chase:
        position.x = move_toward(position.x, actor.position.x, delta * 114)
    if recovery > 0:
        return
    var theatre: bool = room == "06" and level.progress.get("theatre_curtain_open") == true
    wave = (theatre and mood >= 24) or (room == "11" and beat % 2 == 1) \
        or (room == "12" and reflections >= 3)
    if room == "13":
        wave = (hp > 8 and hp <= 16 and reflections >= 2) or (hp <= 8 and beat % 2 == 1)
    if room in ["12", "13"] and wave:
        reflections = 0
    if not wave and absf(distance) > 100:
        return
    beat += 1
    aim = actor.position.x if wave else position.x + side * 50
    windup = 0.72
    Knight.configure_sprite(sprite, Knight.STRIKE_SHEET)
    sprite.frame_coords = Vector2.ZERO

func _radius() -> float:
    return 48 + mood * 0.35 if wave else 64.0

func _draw() -> void:
    var tint: Color = ICE if frozen > 0 else COLORS.get(room,CRIMSON)
    # A halo broken into twelve segments hangs behind each echo.
    var center := Vector2(0,-53)*scale_factor
    var radius_base := 39*scale_factor
    var charged := 1.0-windup/.72 if windup>0 else 0.0
    for i in 12:
        var a := i*TAU/12+elapsed*.22
        var ray := Vector2.from_angle(a)
        draw_arc(center,radius_base,a+.05,a+.43,8,Color(tint,.37+charged*.42),1)
        var len := 4.0 if i%3==0 else 1.0
        draw_line(center+ray*(radius_base-1),center+ray*(radius_base+len+charged*8),tint,1)
    draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.18))
    draw_circle(Vector2.ZERO, 36, Color("#170d29b0"))
    draw_arc(Vector2.ZERO, 32, 0, TAU, 40, tint, 2)
    draw_set_transform(Vector2.ZERO)
    if armor:
        draw_arc(Vector2(0,-44),48,0,TAU,48,Color("#ffc470"),2)

    if windup <= 0 and impact <= 0:
        return
    var mark := aim - position.x
    var radius := _radius()
    var color := Color("#eca0ff") if wave else CRIMSON
    var height := 46.0 * impact / 0.22 if impact > 0 else 7.0
    draw_rect(Rect2(mark - radius, -height, radius * 2, height), Color(color, 0.38))
    draw_line(Vector2(mark - radius, 0), Vector2(mark + radius, 0), color, 2)
    if impact > 0:
        for i in 19:
            var base := Vector2(mark-radius+roundf(radius*i/9.0),0)
            var tip := base+Vector2(side*6,-roundf(height*(.56+.42*cos(i*5))))
            draw_line(base,tip,Color(color,.88),2)
            draw_rect(Rect2(tip,Vector2(2,2)),Color.WHITE)
    for d in [-1, 1]:
        var x: float = mark + d * radius * windup / 0.72
        var edge: float = mark + d * (radius-9)
        var point := Vector2(edge,-19 if wave else -9)
        var wing := Vector2(5,6) if wave else Vector2(-d*6,4)
        var other := Vector2(-5,6) if wave else Vector2(-d*6,-4)
        draw_polyline(PackedVector2Array([point+wing,point,point+other]),color,2)
        draw_line(Vector2(x, -16), Vector2(x, 1), Color.WHITE, 2)
