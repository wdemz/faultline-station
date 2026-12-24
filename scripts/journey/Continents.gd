extends Node2D
## Physical clues are separate from the twelve relics and never advance the calendar.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const NAMES := ["索马瑞","沃恩科","方丈","维洛斯","瓦尔卡斯","艾兰瑟"]
const ITEMS := ["神赐山的行龛","龙骑兵的断缰","旧拳谱","斩魔湖的军牌","封蜡培养瓶","一封种子信"]
const HINTS := ["二段跳登上医室窗台，进高廊祭拜","上段竖井的半圈平台，向左找","剧院后台，两道幕布之间",
    "赌坊与斗兽场之间的铁栅廊","解剖剧场地窖，灯火右边","凡间长街，剧院雨棚前"]
const COLORS := [Color("#ffe4a2"),Color("#8edaff"),Color("#90edcf"),Color("#ff9a87"),Color("#d6a3ff"),Color("#cced8b")]
const SITES := {
    Layout.GALLERY: [0,Layout.GALLERY_ALTAR],
    "S4":[1,Vector2(204,576)],
    Layout.THEATRE_BACKSTAGE:[2,Vector2(566,288)],
    "abyss":[3,Vector2(854,640)],
    "mortal":[5,Vector2(489,288)],
}
const LAB := [4,Vector2(Layout.ANATOMY_X+655,640)]
const LETTERS := [
    ["「山上没有城门。雾浓的时候，认钟声就好。","第一遍是村里的小堂，第二遍是山腰的大堂。","第三遍若从脚下响起，就别再向上走了。","记得把灯芯留一半，下一家人还要借火。」","—— 缝在行龛背面的家书"],
    ["「龙骑兵解下缰绳，叫我把手伸过界碑。","掌心里的蓝火一下就灭了。我缩回手，","它又亮了。他说，城墙修到了河对岸，","可那一位答应守护的土地，一寸也没变。」","—— 随军书记的渡口笔录"],
    ["「我问师父，为什么我们村的孩子挑得起","两桶水。他指着井沿那圈旧符，叫我先把","两桶水挑回去。谱上第一式是收拳，末页","也画着那口井。中间的招式都被撕走了。」","—— 台柱子压在戏箱底的残谱"],
    ["「我刚下船，军需官便在我的牌上凿了一点。","我说，我还没杀过一头魔物。","他说，能踏上这片土地，就有这一点功勋。","湖水涨了。今夜我们得把营地再往后搬。」","—— 军牌反面，血迹已渗进刻痕"],
    ["「上游的血沉在湖底，魔力却顺着地脉来了。","第一年，魔神教我们让空瓶里的心脏跳动。","第九年，城邦收走了所有会走路的样本。","今天我看见它们举着军旗，走向人类的城。」","—— 实验簿的三行摘录"],
    ["「一粒留给春天，一粒留给过路的精灵。","最后一粒别煮。有位客人为了看它抽穗，","年年从天上下来。她总说粮仓里少不了这","一捧，临走时却把每一粒掉在地上的都捡走。」","—— 麦穗包着的信，没有署名"],
]
const NOTES := [
    ["神赐山脉坐落于此。大陆上没有大型城邦，","神赐教派的教堂群与信徒的村落散布山间。","人们说这里离神最近。沿途随处可见神龛，","祭拜者可借用相应神祇的一小部分力量。","这座行龛只回应了你一缕灯火。"],
    ["只有龙是魂界生物，地位不亚于方术。龙分九级，","级差悬殊，八级已能抗衡弱神。九级龙仅三条，","两条在魂界，一条庇护沃恩科的信龙城邦。这里","栖息着大多数龙。城邦盛产龙骑兵，获赐的魂力","极为丰厚，但九级龙的力量不能带出沃恩科。"],
    ["这里以武立身，阴阳教两支主力之一驻扎于此。","当地人普遍体魄强健，是否源自方术的广泛","应用，尚无定论。方术师在整个世界不足百人。","另有妖术能魅惑、兽化或干扰心神，因族而异。","残谱没有把这些术法归入方术。"],
    ["自然魔物多在此现身。这里也是历次大战的","主战场之一，死于刀兵的魔物数量居六陆之首。","魔血积成斩魔湖。将士踏上此地便有功勋，","无数人明知凶险仍向往这里。六陆之中，唯独","维洛斯曾落入魔物的统治，君主正是魔王。"],
    ["维洛斯的大量魔力自然流向瓦尔卡斯。当地","城邦奉魔力为根源，借魔神之助开展禁忌研究，","造出人造魔物和魔人。魔人属于魔物的分支，","并非独立物种。诞生后不到十年，它们就被","投入侵略其他人类城邦的战争。"],
    ["六陆中最富饶、最强大也最神秘的地方。","传说这里一年的收成足以养活三界，至今没有","魔物踏足。有人在这里见过世间不足百人的","方术师，也有人遇见过传说中的精灵。","这里的风景，连天神都愿意下凡来游赏。"],
]

var journey
var sites: Array = []
var time := 0.0

func setup(owner_journey) -> void:
    journey = owner_journey
    var section: String = journey.level.section
    if section in SITES: sites.append(SITES[section])
    if section == "abyss": sites.append(LAB)
    if section == "bridge_gate": sites.append([6,Vector2(351,288)])
    z_index = -1
    set_process(not sites.is_empty() or section=="heaven")

func nearby() -> int:
    if journey.foe or journey.rite >= 0 or journey.level.transferring or journey.level.finished:
        return -1
    var actor = journey.actor
    if not actor.is_on_floor() or not actor.is_physics_processing() or actor.health <= 0: return -1
    for site in sites:
        var offset: Vector2 = actor.position - site[1]
        if absf(offset.x) <= (88 if site[0]==0 else 56) and absf(offset.y) < 38:
            return site[0]
    return -1

func prompt() -> String:
    var index := nearby()
    if index == 6:
        return "N  合读六陆遗闻" if journey.book.leaves.size()==6 else "N  查看六陆线索   ·   %d / 6" % journey.book.leaves.size()
    if index >= 0:
        if index == 0 and not journey.book.gallery_open(): return "N  祭拜行龛  ·  开启教堂侧门"
        if index == 0 and journey.level.progress.get(Layout.HOIST_OPEN)!=true:
            return "左上方有吊链  ·  二段跳登上断梁    N  重读"
        return "N  " + ("重读" if index in journey.book.leaves else "查验") + "  ·  " + ITEMS[index]
    if journey.level.section == Layout.GALLERY and not journey.foe:
        if not journey.book.gallery_open():
            return "登上中央悬台  ·  跳到最高处再按空格" if AbilityManager.has_ability("double_jump") else "悬台需要二段跳  ·  可从右侧回医室，去赐器室寻找"
        if journey.level._standing_on_floor(Layout.ROSE_FORK.position.y):
            return "←  吊篮绞盘      ·      冠梁  →"
        if journey.level._standing_on_floor(Layout.FLOOR) and journey.level.nearby_route.is_empty():
            return "←  教堂窗台      ·      医室  →"
    return ""

func inspect_site() -> void:
    var index := nearby()
    if index < 0: return
    var book = journey.book
    if index == 6:
        if book.leaves.size() < 6:
            for i in 6:
                if i not in book.leaves:
                    index = i
                    break
        else:
            book.concord = true
    elif index not in book.leaves:
        if index == 0 and not AbilityManager.has_ability("double_jump"):
            journey.tell("行龛尚未点亮，先去赐器室寻找二段跳。")
            return
        book.leaves.append(index)
        if index == 0:
            journey.level._update_route_prompt()
        if journey.companion: journey.companion.celebrate()
        Soundscape.cue("relic")
    var saved: bool = journey.level.save_progress() == OK
    journey.menu.open(4)
    journey.menu._select(index)
    if not saved: journey.menu.feedback = "自动保存失败，请关闭行记后按 F5 重试。"

func _process(delta: float) -> void:
    time += delta
    queue_redraw()

func _draw() -> void:
    if not journey or journey.foe: return
    if journey.level.section=="heaven" and not journey.level._treasury_view:
        for x in [Layout.GALLERY_WEST_X,Layout.GALLERY_EAST_X]:
            var lit: bool = journey.book.gallery_open()
            var tint := Style.SEA if lit else Style.GOLD
            var p := Vector2(x,Layout.FLOOR-14)
            draw_arc(p,13,0,TAU,32,Style.INK,4,true)
            draw_arc(p,13,0,TAU,32,tint,1.5,true)
            emblem(self,0,p,tint)
    for site in sites:
        var i: int = site[0]
        if i == 0: continue
        var base: Vector2 = site[1]
        var found: bool = journey.book.concord if i==6 else i in journey.book.leaves
        var col: Color = Style.SEA if found else (Style.GOLD if i==6 else COLORS[i])
        for k in 4:
            var w := 16-k*3
            draw_rect(Rect2(base.x-w,base.y-5-k*5,w*2,5),Color("#15162a"))
            draw_line(base+Vector2(-w,-5-k*5),base+Vector2(w,-5-k*5),Color(col,.8))
        var offset: Vector2 = journey.actor.position - base
        var close := (1.0-smoothstep(30.0,85.0,absf(offset.x))) if absf(offset.y)<80 else 0.0
        var at := base + Vector2(0,-52+sin(time*2)*2-65*close)
        draw_line(base-Vector2(0,20),at+Vector2(0,20),Color(col,.24))
        if i==6:
            for k in 6:
                var flame := base + Vector2((k-2.5)*44,-146-12*cos(time+k*.7))
                var light: Color = COLORS[k] if k in journey.book.leaves else Style.STEEL
                draw_circle(flame,11,Style.INK)
                emblem(self,k,flame,light)
                if k in journey.book.leaves:
                    Style.gem(self,flame+Vector2(0,-18),3,light,1.7)
        for r in [30,24,19]: draw_circle(at,r,Color(col,.06))
        draw_circle(at,16,Style.INK)
        draw_arc(at,15,0,TAU,28,col,1.2,true)
        emblem(self,i,at,col)
        for k in 4:
            Style.gem(self,at+Vector2.from_angle(k*PI/2+time*.45)*20,1.7,col)

static func emblem(c:CanvasItem, id:int, p:Vector2, col:Color) -> void:
    match id:
        0:
            for i in 8:
                var v := Vector2.from_angle(i*PI/4)
                c.draw_line(p+v*6,p+v*10,col,1.6)
            Style.gem(c,p,4,col,1.6)
        1:
            for d in [-1,1]:
                c.draw_polyline(PackedVector2Array([p+Vector2(0,10),p+Vector2(5*d,1),p+Vector2(9*d,-9),p+Vector2(2*d,-3),p]),col,1.6)
                Style.gem(c,p+Vector2(d*3,2),1.5,col)
        2:
            c.draw_arc(p,9,0,TAU,32,col,1.3,true)
            for d in [-1,1]:
                var q := p+Vector2(0,d*4.5)
                var start := PI/2 if d==1 else -PI/2
                c.draw_arc(q,4.5,start,start+PI,16,col,1.4,true)
                c.draw_circle(q,1.6,col)
        3:
            for d in [-1,1]:
                c.draw_line(p+Vector2(-7*d,8),p+Vector2(8*d,-8),col,2)
                c.draw_line(p+Vector2(-8*d,2),p+Vector2(-2*d,8),col,1.4)
            Style.gem(c,p+Vector2(0,-6),2,col,1.7)
        4:
            c.draw_polyline(PackedVector2Array([p+Vector2(-5,-9),p+Vector2(5,-9),p+Vector2(2,-9),p+Vector2(2,-2),p+Vector2(8,7),p+Vector2(-8,7),p+Vector2(-2,-2),p+Vector2(-2,-9)]),col,1.6)
            c.draw_line(p+Vector2(-4,3),p+Vector2(4,3),col,2)
        5:
            c.draw_line(p+Vector2(0,10),p+Vector2(0,-8),col,1.4)
            for y in [-4,0,4]:
                for d in [-1,1]:
                    c.draw_line(p+Vector2(0,y+3),p+Vector2(6*d,y-2),col,2.4)
            Style.gem(c,p+Vector2(0,-8),2,col,1.6)
        6:
            for i in 6: Style.gem(c,p+Vector2.from_angle(i*PI/3)*8,2,col)
            Style.gem(c,p,3,col,1.5)
