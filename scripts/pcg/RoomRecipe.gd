extends RefCounted
## One recipe per traversable room, even when several share a scene tree.
const Layout = preload("res://scripts/descent/DescentLayout.gd")
const COLORS := [Color("#ffe098"),Color("#9ff8ee"),Color("#ffad85"),Color("#c2b5ff"),Color("#ffaabb")]
const MOTIFS := ["星芒","羽片","齿轮","晶簇","花瓣","提灯","藤枝","座钟"]
const LIMIT := 80
const ROOM_FIELDS := [
    ["seed","种子",0,99999,1], ["count","数量",0,LIMIT,1], ["kind","纹样",0,7,1],
    ["color","光色",0,4,1], ["size","大小 %",20,300,1], ["alpha","浓度 %",0,100,1],
    ["band","分布高度 %",10,100,1], ["light","场景明暗",-70,50,1], ["warm","场景冷暖",-60,60,1],
]
const PROP_FIELDS := [
    ["x","横移",-4096,4096,1], ["y","纵移",-2048,2048,1], ["sx","宽度 %",5,500,1],
    ["sy","高度 %",5,500,1], ["angle","旋转 °",-180,180,1], ["z","图层偏移",-30,30,1],
    ["alpha","不透明 %",0,100,1], ["light","亮度 %",10,200,1], ["warm","冷暖",-100,100,1],
]
const NEUTRAL := {"x":0,"y":0,"sx":100,"sy":100,"angle":0,"z":0,"alpha":100,"light":100,"warm":0}
const DETAIL_FIELDS := [PROP_FIELDS[0],PROP_FIELDS[1],PROP_FIELDS[2],PROP_FIELDS[3],
    PROP_FIELDS[4],PROP_FIELDS[5],PROP_FIELDS[6],ROOM_FIELDS[2],ROOM_FIELDS[3]]
const PATCH_FIELDS := [
    ["x","中心 X",-2048,8192,1], ["y","中心 Y",-1024,3072,1], ["sx","宽度 px",4,640,1],
    ["sy","高度 px",4,640,1], ["angle","旋转 °",-180,180,1], ["edge","羽化 %",1,100,1],
    ["light","明暗",-100,100,1], ["warm","冷暖",-100,100,1], ["sat","饱和度 %",0,250,1],
]
const PATCH := {"x":0,"y":0,"sx":76,"sy":76,"angle":0,"edge":75,"light":28,"warm":0,"sat":100}

static func fields(key: String, is_room: bool) -> Array:
    if key.begins_with("@tween/"): return [["enabled","补帧",0,1,1]]
    if key.begins_with("@avatar/"): return [["percent","角色大小 %",50,200,1]]
    if is_room: return ROOM_FIELDS
    if key.begins_with("#"): return DETAIL_FIELDS
    return PATCH_FIELDS if key.begins_with("~") else PROP_FIELDS

static func regions(data: Dictionary) -> Dictionary:
    var section: String = data.get("section", data.get("id", ""))
    var result := {}
    if section not in Layout.CHAPTER:
        var bounds: Array = data.get("camera_bounds",[0,0,data.get("width",640),data.get("height",360)])
        result[section] = Rect2(bounds[0],bounds[1],bounds[2]-bounds[0],bounds[3]-bounds[1])
        return result
    var lower := section == "abyss"
    for i in data.art.size():
        var room: String = data.art[i]
        var width := Layout.ANATOMY_WIDTH if room == "12" else Layout.chapter_room_width(section,i)
        var top := Layout.CELLAR_TOP if lower and room != "12" else 0
        result[room] = Rect2(Layout.chapter_room_origin(section,i),top,width,360)
    for passage in data.passages:
        var loop: bool = passage.id == Layout.ABYSS_LOOP_PASSAGE
        result[passage.id] = Rect2(passage.x,passage.floor-Layout.FLOOR,
            Layout.ABYSS_LOOP_PASSAGE_WIDTH if loop else Layout.PASSAGE_WIDTH,360)
    if lower:
        result["12"].size.y = Layout.CELLAR_TOP
        result[Layout.ANATOMY_CELLAR] = Rect2(Layout.ANATOMY_X, Layout.CELLAR_TOP, Layout.ANATOMY_WIDTH,360)
        result["12_09_left"] = Rect2(-Layout.ABYSS_LOOP_PASSAGE_WIDTH,Layout.CELLAR_TOP,Layout.ABYSS_LOOP_PASSAGE_WIDTH,360)
    if section == "heaven":
        result["02"] = result["02"].expand(Vector2(Layout.ROOM_STRIDE, Layout.CHURCH_OVERVIEW_TOP))
        var Treasury = load("res://scripts/descent/TreasuryPuzzle.gd")
        result["03"] = Rect2(Vector2(Layout.TREASURY_START_X,0)+Treasury.ART_ORIGIN,Treasury.FRAME_SIZE)
    return result

static func title(id: String) -> String:
    match id:
        "12_09_left": return "藏货回廊 · 西"
        "return": return "回桥短梯"
        "level1": return "废弃站区"
        _: return Layout.NAMES.get(id,id)

static func defaults(id: String, box: Rect2, realm: String) -> Dictionary:
    var motif := 0
    var color := 0
    if realm == "abyss" or id == "E2":
        motif = 3
        color = 3
    elif id in [Layout.GALLERY,"04","E1","06"]:
        motif = 4
        color = 4
    elif realm == "mortal" or id in ["03","level1"]:
        motif = 2
        color = 2
    elif id in [Layout.BELFRY,"S3","return","01","E3"]:
        motif = 1
        color = 1
    elif id in ["S1","S2","S4"]:
        color = 1
    return {"seed":id.hash()%100000,"count":clampi(roundi(box.get_area()/23040),6,60),
        "kind":motif,"color":color,"size":100,"alpha":48,"band":82,"light":0,"warm":0}

static func sanitize(values: Dictionary, fields: Array) -> Dictionary:
    var result := {}
    for row in fields:
        var value: Variant = values.get(row[0])
        if (value is float or value is int) and is_finite(value):
            result[row[0]] = clampi(roundi(value),row[2],row[3])
    return result

## Stable prefixes keep the first N placements unchanged when increasing density.
static func scatter(box: Rect2, recipe: Dictionary) -> Array[Vector2]:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(str(int(recipe.seed)))
    var points: Array[Vector2] = []
    var extent := box.size - Vector2(36,36)
    extent.y *= recipe.band * 0.01
    for i in int(recipe.count):
        var point := Vector2.ZERO
        for attempt in 12:
            point = (box.position + Vector2(18,18) + extent * Vector2(rng.randf(), rng.randf())).round()
            var clear := true
            for other in points:
                if point.distance_squared_to(other) < 32*32:
                    clear = false
                    break
            if clear: break
        points.append(point)
    return points
