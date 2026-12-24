extends Control
const Style = preload("res://scripts/ui/BelfryStyle.gd")
const FX = preload("res://scripts/weapon/ElementFX.gd")
const PORTRAIT = preload("res://assets/descent/player/knight_portrait.png")
var journey
var health_lag := 0.0
var hit := 0.0

func setup(j) -> void:
    journey = j
    health_lag = j.actor.health
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    texture_filter = TEXTURE_FILTER_NEAREST
    EventBus.player_damaged.connect(func(_amount): hit = 0.44)

func _process(delta: float) -> void:
    hit = maxf(0,hit-delta)
    if hit <= 0: health_lag = move_toward(health_lag,journey.actor.health,delta*5)
    var combat: bool = journey.foe != null
    journey.level.location_label.self_modulate.a = 0 if combat else 1
    journey.level.route_label.self_modulate.a = 0 if combat else 1
    journey.level.hud.slots.visible = not combat and not journey.level._treasury_view and not _shaft_entry()
    queue_redraw()

func _shaft_entry() -> bool:
    return journey.level.data.spiral and journey.actor.position.y < 153 and journey.actor.position.x < 220

func _draw() -> void:
    var actor = journey.actor
    var book = journey.book
    var foe = journey.foe
    var maximum: int = actor.tuning.max_health
    var hp: float = actor.health
    var life := Color("#fa8067") if hp > 1 else Color("#ff464c").lerp(Style.PAPER,0.3+sin(journey.clock*6)*0.3)
    if hit > 0:
        for side in [0,1]:
            var red := Color("#ff4239",hit*0.8)
            Style.fade(self,Rect2((size.x-72)*side,0,72,size.y),red if side==0 else Color(red,0),red if side==1 else Color(red,0))
    # The shaft entrance sits directly under the usual left-hand meters.
    if _shaft_entry():
        draw_set_transform(Vector2(size.x-162,0))
    Style.fade(self,Rect2(24,8,164,35),Style.INK,Color("#09101e00"))
    var origin := Vector2(26,26)
    draw_circle(origin,21,Style.INK)
    draw_arc(origin,20,0,TAU,48,Style.GOLD,1,true)
    draw_arc(origin,17,0,TAU,48,Style.BRASS,1,true)
    draw_texture_rect_region(PORTRAIT,Rect2(9,9,34,32),Rect2(88,0,76,71))
    for i in maximum:
        var at := Vector2(54+11*i,18)
        Style.gem(self,at,6,Style.INK,1.4)
        Style.gem(self,at,5,Style.GOLD if i < health_lag else Style.BRASS,1.34)
        Style.gem(self,at,4,life if i < hp else Style.INK,1.34)
        if i+1 <= hp: Style.gem(self,at-Vector2(1,2),1.5,Style.PAPER)
    var text := str(roundi(hp)) if is_equal_approx(hp,roundf(hp)) else "%.2f" % hp
    text += "/%d" % maximum
    var baseline := Vector2(54+11*maximum,22)
    draw_string_outline(get_theme_default_font(),baseline,text,0,-1,11,4,Style.INK)
    draw_string(get_theme_default_font(),baseline,text,0,-1,11,Style.PAPER)
    if actor.equipped_weapon:
        _element(actor.equipped_weapon.element, Vector2(157,25))
    for i in 2:
        var amount: float = book.pool.stamina if i == 0 else book.pool.mana
        var color: Color = Style.SEA if i==0 else Color("#9bb5ff")
        draw_rect(Rect2(47,28+i*6,105,5),Style.INK)
        draw_rect(Rect2(49,29+i*6,amount,3),color)
        for tick in 3: draw_rect(Rect2(73+tick*25,29+i*6,1,3),Color(Style.INK,0.49))
    draw_set_transform(Vector2.ZERO)
    if journey.level._treasury_view: return
    draw_set_transform(Vector2(0,size.y),-PI/2)
    Style.fade(self,Rect2(0,0,33,size.x),Color("#050a17ed"),Color("#050a1700"))
    draw_set_transform(Vector2.ZERO)
    var info := "%s   ·   %s" % [book.CLASSES[book.role],book.time_text()]
    var shortcuts := "O  武器    B  行记    Y  罗盘    M  地图    Esc  暂停"
    if foe:
        _enemy(foe)
        info = ""
        for n in (5 if book.divine else 4):
            var skill: String = journey.SKILLS[book.role][n] if n < 4 else "神力"
            info += OS.get_keycode_string(journey.KEYS[n])+" "+(skill if book.cooldown[n] <= 0 else "%.1f" % book.cooldown[n])+"     "
        shortcuts = "O  武器    V  药剂 ×%d    Esc  暂停" % book.bag.tonic
    elif journey.level.section == "sky_belfry":
        info = "C  听小满说"
        shortcuts = "O  武器    B  行记    M  地图    Esc  暂停"
    elif Soundscape.companion:
        shortcuts = "C  听小满说   "+shortcuts
    if book.gallery_open():
        var prayer := "留灯" if book.prayer_wait<=0 else "%d秒" % ceili(book.prayer_wait)
        shortcuts = "P  "+prayer+"    "+shortcuts
    var width := get_theme_default_font().get_string_size(shortcuts,0,-1,11).x
    for i in 2:
        var pos := Vector2(11 if i==0 else size.x-width-11,size.y-8)
        var copy := info if i==0 else shortcuts
        draw_string_outline(get_theme_default_font(),pos,copy,0,-1,11,3,Style.INK)
        draw_string(get_theme_default_font(),pos,copy,0,-1,11,Style.GOLD if i==0 else Style.PAPER)

func _element(kind: int, at: Vector2) -> void:
    draw_texture_rect_region(FX.ICONS,Rect2(at,Vector2(16,16)),Rect2(16*kind,0,16,16))

func _enemy(foe) -> void:
    var x := floorf(size.x/2)
    var tint: Color = foe.ICE if foe.frozen>0 else (Style.GOLD if foe.armor else foe.CRIMSON)
    var state := ""
    if foe.room == "10": state = "   ·   " + foe.subtitle()
    elif foe.armor: state = "   ·   金甲"
    elif foe.frozen>0: state = "   ·   失衡"
    elif foe.windup>0: state = "   ·   跳开" if foe.wave else "   ·   可挡"
    Style.fade(self,Rect2(x-126,5,126,34),Color(Style.INK,0),Style.INK)
    Style.fade(self,Rect2(x,5,126,34),Style.INK,Color(Style.INK,0))
    Style.caption(self,foe.FOES[foe.room][0]+state,x,21,13,Style.PAPER)
    draw_rect(Rect2(x-94,25,188,7),Style.INK)
    draw_rect(Rect2(x-92,27,184.0*foe.hp/foe.maximum,3),tint)
    if foe.room == "06": draw_rect(Rect2(x-92,33,foe.mood*1.84,2),Style.GOLD)
    if foe.room == "10": draw_line(Vector2(x,25),Vector2(x,32),Style.INK,2)
    if foe.room == "13":
        for k in [-1,1]: draw_line(Vector2(x+k*31,25),Vector2(x+k*31,32),Style.INK,2)
    for k in [-1,1]: Style.gem(self,Vector2(x+k*96,28),4,Style.GOLD)
    var effects = foe.elements
    var active := [effects.burns, effects.chill, effects.shock, effects.poisons]
    var edge := x+104
    for i in active.size():
        if active[i] > 0:
            _element(i,Vector2(edge,18))
            edge += 17
