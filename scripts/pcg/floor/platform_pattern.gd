class_name PlatformPattern
extends Node2D
## 预制件只存网格矩形。实际显示和碰撞统一交给地形图层。

@export var ledges: Array[Rect2i] = []


## 输入原始尺寸 extent 和顺时针角度 degrees，返回按从上到下排列的落脚面。
func rotated_ledges(extent: Vector2i, degrees: int) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	for source in ledges:
		if not Rect2i(Vector2i.ZERO, extent).encloses(source) or not source.has_area():
			return []
		var rect := source
		var size := extent
		@warning_ignore("integer_division")
		for turn in range(degrees / 90):
			rect = Rect2i(size.y - rect.end.y, rect.position.x, rect.size.y, rect.size.x)
			size = Vector2i(size.y, size.x)
		result.append(rect)
	result.sort_custom(_above)
	return result


## 输入两个落脚面 a 和 b，返回前者是否在后者上方。
func _above(a: Rect2i, b: Rect2i) -> bool:
	return a.position.y < b.position.y
