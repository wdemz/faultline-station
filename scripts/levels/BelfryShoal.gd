extends Node2D
## The three fish can be found in any order, before or after ringing the bell.
const Style := preload("res://scripts/ui/BelfryStyle.gd")
const SITES := [Vector2(838,809), Vector2(278,538), Vector2(365,405)]
const KEYS := ["tide_bridge","tide_wind","tide_tower"]
const LINES := ["铜像边那条，怕黑。它跟了我一路。","风把它吹得好高，还好你也会飞。","它在这儿等了好久。等一声钟响。"]
const GOLD := Color("#ffe89c")
const EMBER := Color("#ff8751")
const INK := Color("#311e38")
var guide
var clock := 0.0
var turn := 0
var opening := false
var gleam := 0.0
var caught := Vector2.ZERO

func setup(host) -> void:
    guide = host
    z_index = 3
    opening = guide.level.progress.is_empty()

func found(index: int) -> bool:
    return guide.level.progress.get(KEYS[index]) == true

func count_found() -> int:
    return int(found(0)) + int(found(1)) + int(found(2))

func speak() -> void:
    opening = false
    var line := ""
    if guide.level.progress.get(guide.level.BELL_RUNG) == true and (turn%2 == 0 or count_found() == 3):
        line = "听见了吗？云鲸也在唱。穿过蓝色的门，我们就到岸了。"
    elif count_found() == 3:
        line = "三条都在。敲一下钟吧，我想让它们听听家的声音。"
    elif turn == 0:
        line = "海退到天上去了。敲响塔顶的钟，它就会回来。"
    else:
        var i := 0
        while found(i): i += 1
        line = ["旧影身后的桥尽头，有条小鱼在等你。","西台灯上方有条小鱼，连跳两下试试。","钟楼长廊的左端，还有条小鱼。"][i]
    turn += 1
    guide.level.journey.tell("小满  「"+line+"」")
    guide.level.journey.message_left = 4.2
    Soundscape.cue("accept",-18,1.35)

func _physics_process(delta: float) -> void:
    clock += delta
    gleam = maxf(0,gleam-delta)
    queue_redraw()
    if guide.level.transferring or guide.player.health <= 0 or guide.level.journey.rite >= 0:
        return
    var chest: Vector2 = guide.player.position - Vector2(0,32)
    if opening and clock > 1.55:
        opening = false
        if absf(chest.x-331)<8 and guide.level._standing_on_floor(870) and guide.level.journey.message_left <= 0:
            speak()
    for i in SITES.size():
        if found(i): continue
        var d: Vector2 = (SITES[i]-chest).abs()
        if d.x <= 31 and d.y <= 43:
            _rescue(i)

func _rescue(i: int) -> void:
    var scene = guide.level
    scene.progress[KEYS[i]] = true
    var n := count_found()
    var text := "归潮  %d / 3    ·    %s" % [n,LINES[i]]
    if n == 3:
        scene.journey.book.coins += 12
        text = "三尾归潮    ·    银币 +12    ·    抬头，看云鲸身后" if scene.progress.get(scene.BELL_RUNG) == true else "三尾归潮    ·    银币 +12    ·    去敲钟，送它们回家"
    caught = SITES[i]
    gleam = 1.0
    Soundscape.cue("relic",-12,[.88,1.12,1.32][n-1])
    scene.journey.tell(text if scene.save_progress() == OK else "已救起小鱼，存档失败，请按 F5 重试。")

static func fish(c: CanvasItem, p: Vector2, tail: float) -> void:
    c.draw_rect(Rect2(p-Vector2(7,3),Vector2(13,7)),INK)
    c.draw_rect(Rect2(p-Vector2(5,4),Vector2(8,9)),INK)
    c.draw_rect(Rect2(p-Vector2(6,2),Vector2(11,5)),EMBER)
    c.draw_rect(Rect2(p-Vector2(4,3),Vector2(7,3)),GOLD)
    c.draw_rect(Rect2(p-Vector2(4,0),Vector2(2,2)),INK)
    c.draw_rect(Rect2(p+Vector2(-1,2),Vector2(4,2)),GOLD)
    for i in 6:
        for s in [-1,1]:
            c.draw_rect(Rect2(p+Vector2(5+i,roundf(i*(tail*.38+s*.59))),Vector2(1,2)),GOLD if i>3 else EMBER)

func _draw() -> void:
    for i in SITES.size():
        if found(i): continue
        var p: Vector2 = (SITES[i]+Vector2(sin(clock*1.6+i)*4,sin(clock*3+i)*5)).round()
        for r in [23,16,12]:
            draw_circle(p,r,Color("#ffae60",.14))
        for s in [0,PI]:
            draw_arc(p,15,s+clock,s+clock+1.97,15,GOLD,1)
            Style.gem(self,(p+Vector2.from_angle(s+clock)*15).round(),2,GOLD,1.5)
        fish(self,p,sin(clock*7))
    if gleam > 0:
        for k in 13:
            var pos := caught + Vector2.from_angle(k*2.4)*(1-gleam*gleam)*(32+k*2)
            Style.gem(self,pos.round(),2,Color(GOLD,gleam),2)
    if guide.level.progress.get(guide.level.BELL_RUNG) == true: return
    for k in count_found():
        var p: Vector2 = guide.lights.fish + Vector2(guide.lights.direction*(34+17*k),14*sin(clock*3-k*.82)+9)
        draw_set_transform(p.round(),0,Vector2(guide.lights.direction,1)*.72)
        fish(self,Vector2.ZERO,sin(clock*7-k))
    draw_set_transform(Vector2.ZERO)
