extends Node2D
## The knight's previous life answers a real hit with a harmless, blockable echo.
const Knight := preload("res://scripts/player/Knight.gd")
const REWARD := "belfry_guard_lesson"
const WINDUP := 1.35
const RANGE := 141.0
const RED := Color("#ff7667")
const SEA := Color("#92f6ef")

var level
var player
var echo := Sprite2D.new()
var windup := 0.0
var recovery := 0.0
var blocked := false
var side := -1.0
var clock := 0.0


func setup(scene) -> void:
    level = scene
    player = scene.player
    position = Vector2(565, 870)
    add_child(echo)
    Knight.configure_sprite(echo)
    player.attack_hit_frame.connect(_answer)
    add_to_group(&"weapon_projectile_targets")


func projectile_bounds(shooter: Node, _airborne: bool) -> Rect2:
    if shooter != player or not nearby() or windup > 0 or recovery > 0:
        return Rect2()
    return Rect2(global_position - Vector2(18, 76), Vector2(36, 76))


func receive_projectile(_damage: int) -> void:
    _answer(Rect2(position - Vector2(18, 76), Vector2(36, 76)))


func nearby() -> bool:
    return (level._standing_on_floor(position.y) and absf(player.position.x - position.x) <= RANGE
        and player.health > 0 and not level.transferring)


func _answer(bounds: Rect2) -> void:
    if not nearby() or windup > 0 or recovery > 0:
        return
    if not bounds.intersects(Rect2(position - Vector2(18, 76), Vector2(36, 76))):
        return
    Soundscape.action("spar", -11)
    blocked = false
    recovery = 0.0
    windup = WINDUP
    side = -player.facing
    Knight.configure_sprite(echo, Knight.STRIKE_SHEET)


func _physics_process(delta: float) -> void:
    clock += delta
    recovery = maxf(0, recovery - delta)
    if not nearby():
        windup = 0.0
        recovery = 0.0
    if windup > 0:
        windup = maxf(0, windup - delta)
        echo.frame_coords = Vector2i(0, int(15 * (1 - windup / WINDUP)))
        if windup <= 0:
            recovery = 0.8
            blocked = (player.position.x - position.x) * side >= 0 and player.try_guard(position.x)
            if blocked and level.progress.get(REWARD) != true:
                level.progress[REWARD] = true
                level.journey.book.coins += 5
                var result: Error = level.save_progress()
                var praise := "精准弹反" if player.perfect_guard else "格挡成功"
                level.journey.tell(praise + "   ·   银币 +5" if result == OK else "银币 +5，保存失败，请按 F5 重试")
    elif recovery > 0.58:
        echo.frame_coords = Vector2i(0, clampi(15 + int((0.8 - recovery) * 50), 15, 26))
    else:
        if echo.texture != Knight.IDLE_SHEET:
            Knight.configure_sprite(echo)
        side = -1.0 if player.position.x < position.x else 1.0
        echo.frame_coords = Vector2i(int(clock * 10) % 24, 0)
    echo.scale = Vector2(side, 1) * 0.88
    echo.modulate = Color(1.8, 2.5, 2.5) if windup > WINDUP - 0.11 else Color(0.55, 1.6, 2.0, 0.77)
    queue_redraw()


func _draw() -> void:
    draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.16))
    draw_circle(Vector2.ZERO, 36, Color("#121b32ad"))
    draw_arc(Vector2.ZERO, 34, 0, TAU, 36, SEA, 2)
    draw_set_transform(Vector2.ZERO)
    if windup <= 0 and recovery < 0.58:
        var label := "旧影  ·  陪练" if level.progress.get(REWARD) != true else "旧影  ·  再练"
        if player.position.y > 753:
            draw_string_outline(ThemeDB.fallback_font,Vector2(-46,-93),label,HORIZONTAL_ALIGNMENT_CENTER,92,11,4,Color("#0c192c"))
            draw_string(ThemeDB.fallback_font,Vector2(-46,-93),label,HORIZONTAL_ALIGNMENT_CENTER,92,11,SEA)
        return
    var tint := SEA if blocked else RED
    var center := side * RANGE * 0.5
    var height := 7.0 if windup > 0 else 48 * (recovery - 0.58) / 0.22
    draw_rect(Rect2(center - RANGE/2, -height, RANGE, height), Color(tint, 0.58))
    draw_line(Vector2.ZERO, Vector2(side * RANGE, 0), tint, 2)
    for d in [-1, 1]:
        var x: float = center + d * RANGE * 0.5 * windup / WINDUP
        draw_line(Vector2(x,-18), Vector2(x,0), Color.WHITE, 2)
