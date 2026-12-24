class_name Connector
extends Resource
## 单条整边接口。横版地图向右为正 X，向下为正 Y，北为上方。

enum Direction { N, E, S, W }
enum Type { FLOOR, DOOR, WALL, STAIRS }

const STEPS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

@export var direction: Direction = Direction.N
@export var type: Type = Type.FLOOR


## 将方向 side 顺时针旋转 degrees 度，返回新方向。角度必须是 90 的整数倍。
static func rotate_side(side: int, degrees: int) -> int:
	assert(degrees % 90 == 0)
	@warning_ignore("integer_division")
	return posmod(side + degrees / 90, 4)


## 接收方向 side，返回与它相对的方向。
static func opposite(side: int) -> int:
	return (side + 2) % 4
