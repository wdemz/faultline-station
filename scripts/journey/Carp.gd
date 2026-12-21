extends Node2D
## Xiaoman swims just behind the knight, circling claimed echoes.
const Lights = preload("res://scripts/levels/BelfryLights.gd")
const WORDS := {
    "S3":["我叫小满。刚才那声钟，我的鳞片还在响呢。","慢点走。我会游，可你不会飞了。"],
    "01":["水里的你慢了一拍。瞧，我的倒影就很听话。","蓝球碎了，水面就能载我们上去了。"],
    "01_02":["我数过了，回廊里的脚步声比咱们多一双。","你走慢点。我想听听它什么时候停。"],
    "02":["窗边的门从里面锁上了。去医室找另一头吧。","上面那根绳子在晃，去看看？"],
    "rose_gallery":["先跳到最高处，等我追上你，再跳一次！","神龛上的灯只亮了一半。另一半，留给谁呢？"],
    "02_03":["嘘，有人在弹琴。别踩错了拍子。"],
    "04":["病床左边有扇通往高廊的门，门后有钟声。","那只蝴蝶也迷路了吗？"],
    "S1":["这一圈走完，我就能咬到自己的尾巴了。","半路有扇小门，进去歇会儿吧。"],
    "S4":["你闭会儿眼，我替你守着灯。"],
    "05":["每一滴雨都想回家。我能听见。","等雨停了，咱们再来走一遍吧。"],
    "06":["帷幕不合上，他们就会一直鼓掌。","谢幕时，你替我也鞠个躬吧。"],
    "06_07":["台上那么多人，后台却只剩下衣服。"],
    "07":["钟好多。可我还是认得咱们敲的那一口。","找找钟表台上的锤子。蓝窗看着不太结实。"],
    "08":["病床上的人醒了。你看，他在朝我们招手。","身后那扇门，通往下面的竖井。"],
    "S2":["太黑了？那我游近一点。"],
    "12":["石板底下有风。你踩过去，我接着你。","好吧，我尽量。"],
    "anatomy_cellar":["我就说我能接住你。","左边能去祭坛，右边也能绕去赌坊。"],
    "11":["太阳沉下来的时候，原来是这个颜色。"],
    "10":["他把钥匙挂在胸口。你瞧，钥匙后面也有一扇牢门。","那道闸认得脚印。两个人站在一起，它分得清吗？"],
    "09":["你可别拿我下注！","左边那扇门能回桥。我们走吧。"],
    "return":["这一段我认得。上次你走得比现在快。"],
    "bridge_gate":["把罗盘举高点。我要看看天亮了没有。"],
    "B2":["三扇门。你挑，我跟着。","如果门里没有水，就把我装在口袋里。"],
    "E1":["他们都在喊你的名字。你还听得见我吗？"],
    "E2":["镜子里有两条鱼，可只有我记得你的钟声。"],
    "E3":["桥断了也没关系。你还有我。"],
}
var lights := Lights.new()
var player
var level
var target := Vector2.ZERO
var shelves: Array[Vector2] = []
var turns := {}
var joy := 0.0
var time := 0.0

func setup(scene) -> void:
    level = scene
    player = scene.player
    lights.guide = self
    lights.fish = player.position+Vector2(-54,-62)
    add_child(lights)
    EventBus.checkpoint_reached.connect(func(_id): celebrate())

func celebrate() -> void:
    joy = 1.2
    if visible: lights.burst(lights.fish,Lights.MINT)

func _physics_process(delta: float) -> void:
    var j = level.journey
    visible = Soundscape.companion and not level._treasury_view and not level.transferring and player.health>0 and not j.foe
    time += delta
    joy = maxf(joy-delta,0)
    var sway := Vector2(7*cos(time*1.8),8*sin(time*2.2))
    target = player.position + Vector2(-player.facing*53,-57) + sway
    if joy>0:
        target = player.position + Vector2(58*cos(joy*5.24),-64+36*sin(joy*5.24))
    elif player.health <= 1:
        target = player.position + Vector2(-player.facing*37,-46) + sway*0.55
    var half: Vector2 = get_viewport_rect().size*0.5/player.camera.zoom - Vector2(25,55)
    var center: Vector2 = player.camera.get_screen_center_position()
    target = target.clamp(center-half,center+half)
    if target.distance_to(lights.fish)>370:
        lights.fish = target
        lights.trail.clear()

func _unhandled_input(event: InputEvent) -> void:
    if not visible or not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_C:
        return
    var j = level.journey
    if j.rite>=0 or j.foe or level.finished or level.transferring: return
    var room: String = level.current_room()
    var lines: Array = WORDS.get(room,["往前走吧，我会跟上。","有空的话，再陪我听一次钟吧。"])
    if room in ["02","04","rose_gallery"] and j.book.gallery_open():
        lines = ["我从医室追着你的灯火游回来，居然又到了教堂。"]
    if room == "10" and "10" in j.book.records:
        lines = ["刚才飞出去的最后一盏灯，比别的都大。你说，会是他吗？"]
    if room == "S3" and level.progress.get("tide_bridge") == true and level.progress.get("tide_wind") == true and level.progress.get("tide_tower") == true:
        lines = ["三条，一条也没少。它们都跟着云鲸回家啦。","我？我还有件事。得把你也送回家。"]
    if player.health<=1:
        lines = ["你在流血。按 V 喝一口药吧。" if j.book.bag.tonic>0 else "药喝完了。两株药草能调一瓶，打开行记看看。"]
    var turn: int = turns.get(room,0)
    j.tell("小满    「"+lines[turn%lines.size()]+"」")
    j.message_left = 4.0
    turns[room] = turn+1
    joy = 1.2
    Soundscape.cue("accept",-17,1.5)
    get_viewport().set_input_as_handled()
