extends Sprite2D
## 玩家角色的骑士立绘：脚下投影、落地扬尘、受击/冲刺的挤压拉伸。
##
## 贴图为水平序列帧，每格 CELL_W × CELL_H，脚底基线与重心在归一化阶段
## 已经对齐，这里用固定锚点，不再逐帧读贴图找脚。
##
## 待机与攻击是两张不同尺寸的序列帧，切换时连同 hframes 与 offset 一起换。

const Player = preload("res://scripts/player/PlayerController.gd")
const State = preload("res://scripts/player/PlayerState.gd").Value
const SHADOW_REACH := 36.0

## 立绘在游戏里的显示倍率。像素画只该用 1.0 —— 贴图本身就是按目标
## 尺寸出的，放大只会让像素格变糊。想改大小请重新导出贴图。
## 这是行走/攻击共用的基础倍率。
const SPRITE_SCALE := 1.0

## 待机立绘单独的显示倍率，只作用于待机（跳跃、受击、死亡回落到待机帧时也算）。
## 想让待机比行走大就往大调，1.0 = 和行走同样大小。
## 脚底锚点会跟着倍率自动补偿，放大后不会离地或陷进地板。
const IDLE_SCALE := 1.05

## 待机序列帧（21 帧，每格 68×104，脚底基线 y=99，脚底重心 x=34）
## 取自 idle2_cutout 的 720×960 高清素材：从 97 帧里挑了 54..94 隔帧，
## 正好覆盖一个完整呼吸周期（胸腔起伏 + 披风微摆），首尾相接可无缝循环。
## 源素材是朝左的，生成图集时已整体镜像成朝右，和行走/攻击图集的朝向一致。
const IDLE_SHEET := preload("res://assets/descent/player/knight_idle2_sheet.png")
const FRAME_COUNT := 21
## 21 帧 / 12fps ≈ 1.75 秒一个呼吸循环，和源素材 40 帧（54..94 隔帧）的实际时长一致。
const IDLE_FPS := 12.0
const CELL_W := 68
const CELL_H := 104
const BASELINE_Y := 99
const FOOT_CX := 34.0

## 攻击序列帧（4 帧，每格 300×110，脚底基线 y=105，脚底重心 x=104）
## 按动作指导的四张关键姿势逐张绘制，比待机宽是因为挥剑时剑会伸出画格。
const ATTACK_SHEET := preload("res://assets/descent/player/knight_attack_sheet.png")
const ATTACK_FRAMES := 4
const ATTACK_CELL_W := 300
const ATTACK_CELL_H := 110
const ATTACK_BASELINE_Y := 105
const ATTACK_FOOT_CX := 104.0

## 行走序列帧（27 帧，每格 96×104，脚底基线 y=99，脚底重心 x=48）
## 从 walk_norm 里挑的稳定步态周期，首尾相接可无缝循环。
const WALK_SHEET := preload("res://assets/descent/player/knight_walk_sheet.png")
const WALK_FRAMES := 27
const WALK_CELL_W := 96
const WALK_CELL_H := 104
const WALK_BASELINE_Y := 99
const WALK_FOOT_CX := 48.0

## 跳跃序列帧（8 帧，每格 96×104，脚底基线 y=99，脚底重心 x=48）
## 顺序：蓄力 / 离地 / 上升 / 最高点 / 下落 / 落地压身 / 回弹 / 待机。
const JUMP_SHEET := preload("res://assets/descent/player/knight_jump_sheet.png")
const JUMP_FRAMES := 8
const JUMP_CELL_W := 96
const JUMP_CELL_H := 104
const JUMP_BASELINE_Y := 99
const JUMP_FOOT_CX := 48.0
## 整套跳跃动作在空中走完的时长（秒），越小帧切得越快。
const JUMP_SPAN := 0.6

## 步幅校准：一个循环约 2 步，每步跨 WALK_STEP_PX 像素。
## 播放速率由角色实际速度反推，让脚频跟着位移走，避免"缩地成寸/滑步"。
## 若觉得步子迈得太大/太小，只调 WALK_STEP_PX（越小脚迈得越快）。
const WALK_STEP_PX := 70.0
const WALK_STEPS_PER_LOOP := 2.0

## 每帧占整段攻击时长的比例，和为 1。蓄力(0)和收势(3)留得久，挥出(1、2)过得快——
## 4 帧匀速播放时，剑扫过的那两帧只有一瞬，动作看起来像闪一下，没有分量。
const ATTACK_FRAME_WEIGHTS: Array[float] = [0.30, 0.22, 0.20, 0.28]

## 攻击四帧各自的显示倍率（1.0 = 原大小）。单独放大/缩小某一帧就改对应数字，
## 顺序对应攻击帧 1..4：49 蓄力 / 53 压剑 / 57 平斩 / 61 收势。脚底锚点会随倍率自动补偿。
const ATTACK_FRAME_SCALE: Array[float] = [0.9, 0.9, 1.0,1.2]

var actor: Player
var dust_tint: Color
var _shadow: Sprite2D
var _dust: CPUParticles2D
var _feet_y: float
var _elapsed := 0.0
var _walk_phase := 0.0  # 行走循环相位，0..1；起步归零
var _was_running := false
var _fall_speed := 0.0
var _jump_clock := 0.0  # 跳跃动作进度 0..1；进入 JUMP 状态时归零
var _was_jump := false  # 上一帧是否处于 JUMP，用于起步归零
var _compression := 0.0
## 攻击动画的播放进度（0..1）。只在进入攻击状态时归零。
var _attack_clock := 0.0
var _attacking := false


func _ready() -> void:
	_feet_y = actor.body_half_height()
	texture = IDLE_SHEET
	_apply_layout(CELL_W, CELL_H, BASELINE_Y, FOOT_CX, FRAME_COUNT)
	scale = Vector2(_scale_k(), _scale_k())
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.36, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.58), Color(1, 1, 1, 0)])
	var shadow_texture := GradientTexture2D.new()
	shadow_texture.width = 48
	shadow_texture.height = 48
	shadow_texture.fill = GradientTexture2D.FILL_RADIAL
	shadow_texture.fill_from = Vector2(0.5, 0.5)
	shadow_texture.fill_to = Vector2(1.0, 0.5)
	shadow_texture.gradient = falloff
	_shadow = Sprite2D.new()
	_shadow.name = "FootShadow"
	_shadow.texture = shadow_texture
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow.z_index = -2
	_shadow.hide()
	actor.add_child(_shadow)
	_dust = _make_landing_dust()
	actor.add_child(_dust)


func _physics_process(delta: float) -> void:
	if actor.state == State.DEATH:
		_fall_speed = 0.0
		_shadow.hide()
		return

	var down := actor.gravity_sign()
	var feet := actor.global_position + Vector2(0.0, _feet_y * down)
	var grounded := actor.is_grounded()
	_place_shadow(feet, grounded)
	_compression = move_toward(_compression, 0.0, delta * 0.9)
	if grounded:
		if _fall_speed > 135.0:
			var impact := smoothstep(135.0, 390.0, _fall_speed)
			_compression = lerpf(0.045, 0.115, impact)
			_dust.global_position = (feet + Vector2(2.0 * actor.facing, -down)).round()
			_dust.direction = Vector2(0.0, -down)
			_dust.gravity = Vector2(0.0, 42.0 * down)
			_dust.amount = roundi(lerpf(3.0, 7.0, impact))
			_dust.restart()
		_fall_speed = 0.0
	else:
		_fall_speed = maxf(actor.velocity.y * down, 0.0)


func _place_shadow(feet: Vector2, grounded: bool) -> void:
	var x := feet.x + 2.0 * actor.facing
	var projected_stair := grounded and actor.ground_motion.is_valid()
	var floor_y := feet.y if projected_stair else _floor_below(Vector2(x, feet.y), SHADOW_REACH)
	if grounded and absf(floor_y - feet.y) > 3.0:
		# The facing offset can put the shadow past the edge while a boot is on it.
		x = feet.x
		floor_y = _floor_below(feet, 3.0)
	_shadow.visible = floor_y != INF
	if not _shadow.visible:
		return

	var distance := clampf((floor_y - feet.y) * actor.gravity_sign() / SHADOW_REACH, 0.0, 1.0)
	var radius := lerpf(13.0, 18.0, distance)
	var left := radius if projected_stair else _shadow_radius(Vector2(x, floor_y), -radius)
	var right := radius if projected_stair else _shadow_radius(Vector2(x, floor_y), radius)
	_shadow.global_position = Vector2(x + (right - left) * 0.5, floor_y + 0.75 * actor.gravity_sign())
	_shadow.global_scale = Vector2((left + right) / 48.0, lerpf(6.0, 10.0, distance) / 48.0)
	_shadow.self_modulate = Color(0.036, 0.043, 0.064, 0.74 * pow(1.0 - distance, 1.6))


func _shadow_radius(center: Vector2, radius: float) -> float:
	# Keep the shadow on this tread when the adjacent floor is at another height.
	for fraction: float in [1.0, 0.72, 0.46, 0.23]:
		var floor_y := _floor_below(center + Vector2(radius * fraction, 0), 4.0)
		if absf(floor_y - center.y) < 3.0:
			return absf(radius) * fraction
	return 0.0


func _floor_below(at: Vector2, reach: float) -> float:
	var down := Vector2(0.0, actor.gravity_sign())
	var query := PhysicsRayQueryParameters2D.create(at - down * 5.0,
		at + down * reach, actor.collision_mask)
	var hit := actor.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit["normal"].dot(down) > -0.65:
		return INF
	return hit["position"].y


func _make_landing_dust() -> CPUParticles2D:
	var dust := CPUParticles2D.new()
	dust.name = "LandingDust"
	dust.z_index = -1
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.lifetime = 0.28
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(6.0, 0.5)
	dust.direction = Vector2.UP
	dust.spread = 76.0
	dust.gravity = Vector2(0.0, 42.0)
	dust.initial_velocity_min = 13.0
	dust.initial_velocity_max = 33.0
	dust.scale_amount_min = 4.0
	dust.scale_amount_max = 1.7
	var fade := Gradient.new()
	fade.colors = PackedColorArray([dust_tint, Color(dust_tint, 0.0)])
	dust.color_ramp = fade
	return dust


## 当前状态该用哪个基础倍率：行走和攻击用 SPRITE_SCALE，其余（待机/跳跃/
## 受击/死亡，这几个都回落到待机帧）用 IDLE_SCALE。
func _scale_k() -> float:
	if actor.state == State.RUN or actor.state == State.ATTACK:
		return SPRITE_SCALE
	return IDLE_SCALE


## 切换到一套序列帧：贴图、格数、锚点三者必须一起换，否则 offset 会错位。
func _apply_layout(w: int, h: int, baseline_y: int, foot_cx: float, frames: int) -> void:
	hframes = frames
	frame = 0
	# Sprite2D 的 offset 以纹理像素为单位，会被 scale 一起放大，
	# 按「目标位置 / 倍率」反推；锚点用单格贴图的固定基线。
	offset.y = _feet_y / _scale_k() + h * 0.5 - baseline_y
	offset.x = w * 0.5 - foot_cx


func _process(delta: float) -> void:
	_elapsed += delta
	_play_animation(delta)
	# 挤压是叠在基础倍率之上的形变，不能覆盖它
	var base := _scale_k()
	var squash := 1.0 - _compression
	var atk_k := 1.0
	if actor.state == State.ATTACK:
		atk_k = ATTACK_FRAME_SCALE[mini(frame, ATTACK_FRAMES - 1)]
	scale = Vector2(base * atk_k * (1.0 + _compression * 0.35), base * atk_k * squash)
	# 贴图底边在局部坐标里是 (_feet_y / S)，乘以 S*squash 后要仍等于 _feet_y，
	# 于是 position.y 需补上 _feet_y * _compression。
	position.y = _feet_y * _compression
	# 攻击帧单独缩放时，脚底锚点按倍率反推，避免放大后脚上下偏移
	if actor.state == State.ATTACK:
		offset.y = _feet_y / (base * atk_k) + ATTACK_CELL_H * 0.5 - ATTACK_BASELINE_Y


## 待机循环播放；行走（RUN）循环播放 27 帧步态；
## 攻击按 attack_time 匀一遍 4 帧，播完停在收势帧。
## 其余状态（跳、受击、死亡）暂时回落到待机第 0 帧。
func _play_animation(delta: float) -> void:
	var attacking := actor.state == State.ATTACK
	if attacking and not _attacking:
		_attack_clock = 0.0
	_attacking = attacking
	if not attacking:
		var jumping := actor.state == State.JUMP
		if jumping and not _was_jump:
			_jump_clock = 0.0  # 每次起跳从第 0 帧开始，避免切回时相位跳变
		_was_jump = jumping
		if jumping:
			if texture != JUMP_SHEET:
				texture = JUMP_SHEET
				_apply_layout(JUMP_CELL_W, JUMP_CELL_H, JUMP_BASELINE_Y, JUMP_FOOT_CX, JUMP_FRAMES)
			_jump_clock = minf(_jump_clock + delta / JUMP_SPAN, 1.0)
			frame = int(_jump_clock * float(JUMP_FRAMES)) % JUMP_FRAMES
			return
		var running := actor.state == State.RUN
		if running and not _was_running:
			_walk_phase = 0.0  # 每次起步从第 0 帧开始，避免切回时相位跳变
		_was_running = running
		if running:
			if texture != WALK_SHEET:
				texture = WALK_SHEET
				_apply_layout(WALK_CELL_W, WALK_CELL_H, WALK_BASELINE_Y, WALK_FOOT_CX, WALK_FRAMES)
			# 相位按实际位移推进：每跨 WALK_STEP_PX 前进一步，一个循环 WALK_STEPS_PER_LOOP 步。
			# 脚频始终踩在位移上，速度变化也平滑，不会有"人飘出去腿还在踏"的滑步感。
			var travel := absf(actor.velocity.x) * delta
			_walk_phase = fposmod(_walk_phase + travel / (WALK_STEP_PX * WALK_STEPS_PER_LOOP), 1.0)
			frame = int(_walk_phase * float(WALK_FRAMES)) % hframes
		else:
			if texture != IDLE_SHEET:
				texture = IDLE_SHEET
				_apply_layout(CELL_W, CELL_H, BASELINE_Y, FOOT_CX, FRAME_COUNT)
			frame = int(_elapsed * IDLE_FPS) % hframes if actor.state == State.IDLE else 0
		return

	if texture != ATTACK_SHEET:
		texture = ATTACK_SHEET
		_apply_layout(ATTACK_CELL_W, ATTACK_CELL_H, ATTACK_BASELINE_Y, ATTACK_FOOT_CX, ATTACK_FRAMES)
	# 整段攻击 = attack_time，按权重分配到 4 帧；最后一帧保持到攻击结束。
	var span := maxf(float(actor.tuning.get("attack_time", 0.25)), 0.01)
	_attack_clock = minf(_attack_clock + delta / span, 1.0)
	frame = mini(_attack_frame_at(_attack_clock), ATTACK_FRAMES - 1)


## 把 0..1 的播放进度映射到帧号，按 ATTACK_FRAME_WEIGHTS 分段。
func _attack_frame_at(progress: float) -> int:
	var acc := 0.0
	for i in range(ATTACK_FRAME_WEIGHTS.size()):
		acc += ATTACK_FRAME_WEIGHTS[i]
		if progress < acc:
			return i
	return ATTACK_FRAME_WEIGHTS.size() - 1
