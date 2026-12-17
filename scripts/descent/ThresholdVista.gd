extends Node2D
## Recessed, camera-relative windows between the wall (-8) and the helix (-2).
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const VIEW = preload("res://scripts/descent/ThresholdVista.gdshader")
const ART := "res://assets/descent/vistas/"
const SKY := preload(ART+"heaven.png")
const WELL := preload(ART+"wells.png")
const PORT := preload(ART+"rain_quay.png")
const VAULT := preload(ART+"abyss.png")
const TINT := [Color("#96deff"),Color("#43cdd2"),Color("#218ba9"),Color("#b64685")]
var windows: Array[Sprite2D] = []
var host
var section: String
var shafts := false
var lower := false
var gate: Vector2
var pull := 0.0
var hue: Color
var clock := 0.
var flare := 0.
var sound_at := Vector2.ZERO
var release_time := -100.
var release_from := Vector2.ZERO

func setup(light) -> void:
    host = light
    section = light.level.section
    z_as_relative = false
    z_index = -5
    shafts = section in ["S1","S2"]
    lower = section in ["clinic","S2","abyss"]
    hue = Color("#fa7950") if lower else Color("#54e2df")
    if shafts:
        var cols := [85,239,395,549] if lower else [78,239,402,567]
        for row in 3:
            for col in 4:
                if col==0 and row==0: continue
                var x: int = cols[col]
                var y: int = [65,275,492][row] if lower else [54,264,486][row]
                var style: int = [2,1,3][row] if lower else [0,1,2][row]
                var span := Vector2(78,151) if lower else Vector2(82,155)
                _window(Vector2(x,y),span,style,col)
        gate = Vector2(72 if lower else 612,688)
    elif section=="heaven":
        gate = Vector2(Layout.INFIRMARY_START+265,288)
    elif section=="clinic":
        gate = Vector2(154,288)
        _window(Vector2(122,42),Vector2(130,172),1,2)
    elif section=="S4":
        gate = Vector2(378,576)
    elif section=="mortal":
        gate = Vector2(78,288)
    elif section=="abyss":
        gate = Vector2(Layout.ANATOMY_X+400,288)

func _window(at: Vector2, size: Vector2, kind: int, col: int) -> void:
    var window := Sprite2D.new()
    var mat := ShaderMaterial.new()
    mat.shader = VIEW
    var region: Vector4
    match kind:
        0:
            window.texture = SKY
            region = Vector4(.51+col*.075,.53,.166,.45)
        1:
            window.texture = WELL
            region = Vector4(.505+col*.094,.512,.185,.478)
        2:
            window.texture = PORT
            region = Vector4(.01+col*.24,.003,.19,.647)
        3:
            window.texture = VAULT
            region = Vector4([.552,.706,.857,.568][col],.599,.095,.385)
    window.centered = false
    window.position = at-Vector2(size.x*.5,0)
    window.scale = size/window.texture.get_size()
    window.texture_filter = TEXTURE_FILTER_LINEAR
    mat.set_shader_parameter("region",region)
    mat.set_shader_parameter("extent",size)
    mat.set_shader_parameter("seed",at.x*.079+at.y*.33)
    mat.set_shader_parameter("rain",[0.,.22,.67,0.][kind])
    mat.set_shader_parameter("mist",TINT[kind])
    mat.set_shader_parameter("light",[.65,.71,.89,.93][kind])
    window.material = mat
    add_child(window)
    windows.append(window)

func ring(at: Vector2) -> void:
    sound_at = at
    flare = 1.
    if at.y>500.:
        release_time = clock
        release_from = at

func passage() -> void:
    # Keep a ribbon of light behind the actor across the room wipe. This is
    # called only on entry from the shaft, never on respawn or a saved load.
    release_time = clock+.14
    release_from = gate-Vector2(0,28)

func advance(dt: float) -> void:
    clock = host.clock
    flare = maxf(0.,flare-dt*.82)
    var eye: Vector2 = host.focus
    var foot: Vector2 = host.level.player.position+Vector2(0,16)
    visible = shafts or (absf(gate.x-eye.x)<610 and absf(gate.y-eye.y)<298 and not host.level._treasury_view)
    if not visible: return
    pull = move_toward(pull,1.-smoothstep(12.,169.,foot.distance_to(gate)),dt*2.75)
    if floori(clock*30)==floori((clock-dt)*30): return
    for window in windows:
        var mid := window.position+window.texture.get_size()*window.scale*.5
        window.visible = absf(mid.y-eye.y)<280.
        if not window.visible: continue
        var pan := Vector2(clampf((foot.x-320.)/2780.,-.11,.11),clampf((mid.y-eye.y)*.00054,-.136,.136))
        if not shafts: pan.x = clampf((mid.x-eye.x)*.00034,-.129,.129)
        var mat := window.material as ShaderMaterial
        mat.set_shader_parameter("clock",clock)
        mat.set_shader_parameter("pan",pan)
        var lift := smoothstep(0.,.18,1.-flare)*smoothstep(0.,.79,flare)
        mat.set_shader_parameter("call",lift*(1.-smoothstep(130.,440.,mid.distance_to(sound_at))))
    queue_redraw()

func _draw() -> void:
    if shafts:
        for window in windows:
            if not window.visible: continue
            var size := window.texture.get_size()*window.scale
            var ledge := window.position+Vector2(size.x*.5,size.y)
            var tint := Color("#f58b6a") if lower and ledge.y>470 else Color("#75daef")
            if ledge.y<240 and not lower: tint = Color("#ffedba")
            # Scattered daylight on the reveals follows a slower cycle than the rain.
            _halo(ledge-Vector2(0,69),Vector2(95,166),tint,.17+sin(clock*.9+ledge.x)*.027)
            draw_rect(Rect2(ledge-Vector2(size.x*.5+5,2),Vector2(size.x+10,6)),Color("#121627"))
            draw_line(ledge-Vector2(size.x*.5+4,2),ledge+Vector2(size.x*.5+4,-2),Color(tint,.43),2)
        if flare>0:
            _halo(sound_at,Vector2(128,99),hue,.59*flare)
    if pull<.01: return
    var drift := -1. if section in ["heaven","clinic","S4"] else 1.
    var power := pull*(.87+.13*sin(clock*4.))
    _halo(gate-Vector2(0,20),Vector2(80,51),hue,.62*power)
    _halo(gate,Vector2(74,8),hue,.77*power)
    for i in 16:
        var f := fposmod(clock*.49+i*.317,1.)
        var height := f if drift>0 else 1.-f
        var at := gate+Vector2(sin(i*7.+f*2.)*(14.+30.*height),-height*122.)
        var color := Color(hue.lerp(Color("#ffda98"),i%3*.45),sin(PI*f)*power)
        draw_line(at.round(),at.round()+Vector2(0,2+i%4),color)

func _halo(at: Vector2, size: Vector2, tint: Color, alpha: float) -> void:
    draw_texture_rect(host.glow,Rect2(at-size,size*2),false,Color(tint,alpha))

func draw_flight(canvas: Node2D) -> void:
    var age := clock-release_time
    if age<0. or age>3. or not visible: return
    # On the last turn the stairs end on the left. In the upper tower
    # the path doubles back across the entire landing to the right gate.
    var side := -1. if lower else 1.
    var wing := Color("#ffc57d") if lower else Color("#90ffef")
    for i in 5:
        var t := (age-i*.123)/(2.38 if shafts else 1.74)
        if t<0. or t>1.: continue
        var alpha := smoothstep(0.,.1,t)*(1.-smoothstep(.77,1.,t))
        var head := Vector2.ZERO
        for j in 9:
            var u := maxf(0.,t-j*.011)
            var p: Vector2
            if shafts:
                var bend := Vector2(145,654)
                if u<.58:
                    p = release_from.lerp(bend,smoothstep(0.,.58,u))
                    p.y -= 47.*sin(PI*u/.58)
                else:
                    p = bend.lerp(gate-Vector2(0,22),smoothstep(.58,1.,u))
                    p.y -= 27.*sin(PI*(u-.58)/.42)
            else:
                p = release_from+Vector2(side*(248+i*25)*u,-146.*u-89.*sin(PI*u))
            p.y += sin(u*10.+i*.91)*14.
            p.x += cos(u*9.+i)*13.
            if j==0:
                head = p.round()
            else:
                canvas.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(wing,alpha*(1.-j*.11)))
        canvas.draw_texture_rect(host.glow,Rect2(head-Vector2(19,15),Vector2(38,30)),false,Color(wing,.66*alpha))
        var beat := cos(age*15.+i)*4.
        for d in [-1,1]:
            var tip := head+Vector2(d*4,beat)
            canvas.draw_line(head,tip,Color(wing,alpha),2)
            canvas.draw_line(tip,tip+Vector2(d*2,-2),Color(wing,alpha))
        canvas.draw_rect(Rect2(head-Vector2(1,1),Vector2(3,3)),Color(Color.WHITE,alpha))
