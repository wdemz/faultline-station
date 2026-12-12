extends CharacterBody2D
## Input → base velocity → unlocked abilities → movement → presentation state.
const State = preload("res://scripts/player/PlayerState.gd").Value
const Component = preload("res://scripts/abilities/AbilityComponent.gd")
const Config = preload("res://scripts/utils/ConfigLoader.gd")
const Constants = preload("res://scripts/utils/Constants.gd")

signal health_changed(current: int, maximum: int)
signal died
var tuning: Dictionary
var health: int
var facing := 1.0
var state := State.IDLE
var components: Array[Component] = []
var attack_left := 0.0
## 本次攻击是否已经结算过伤害。伤害不在按下按键的瞬间结算，而是等挥剑动画
## 走到 attack_hit_at 那一刻才判定，见 _physics_process 里的注释。
var _hit_done := true
var hurt_left := 0.0
var immunity_left := 0.0
var ground_motion: Callable
var _on_ground_path := false

@onready var visual: Node2D = $Visual
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	tuning = Config.read(Constants.GAMEPLAY)["player"]
	health = int(tuning["max_health"])
	camera.position_smoothing_speed = tuning["camera_speed"]
	camera.position_smoothing_enabled = true
	AbilityManager.ability_unlocked.connect(_install)
	for id: String in AbilityManager.unlocked_abilities:
		_install(id)

## Handle the same input snapshot for all installed abilities.
func _physics_process(delta: float) -> void:
	if state == State.DEATH:
		return
	immunity_left = maxf(0.0, immunity_left - delta)
	hurt_left = maxf(0.0, hurt_left - delta)
	attack_left = maxf(0.0, attack_left - delta)
	# 挥剑动画走到 attack_hit_at 那一刻才结算伤害。原来在按下按键的瞬间就结算，
	# 那时画面还停在蓄力帧，剑根本没伸出去，手感上就是「还没砍就掉血」。
	# attack_left 已经归零说明这一帧就是最后机会，即使卡顿跳过了阈值也要结算。
	if not _hit_done:
		var span := maxf(float(tuning["attack_time"]), 0.01)
		if attack_left <= 0.0 or 1.0 - attack_left / span >= float(tuning.get("attack_hit_at", 0.0)):
			_hit_done = true
			_resolve_hit()
	velocity.y = minf(velocity.y + float(tuning["gravity"]) * delta, tuning["max_fall_speed"])
	var input := {
		"x": Input.get_axis("move_left", "move_right"),
		"y": Input.get_axis("move_up", "move_down"),
		"jump": Input.is_action_just_pressed("jump"),
		"dash": Input.is_action_just_pressed("dash")
	}
	for component in components:
		component.tick(self, delta)
	var ability_motion := false
	if hurt_left == 0.0:
		velocity.x = input["x"] * float(tuning["speed"])
		if input["x"] != 0.0 and not _on_ground_path:
			facing = signf(input["x"])
		if is_grounded() and input["jump"]:
			velocity.y = tuning["jump_force"]
		for component in components:
			if component.apply_motion(self, input):
				ability_motion = true
				break
		if attack_left == 0.0 and Input.is_action_just_pressed("attack"):
			_attack()
	var use_ground_motion: bool = hurt_left == 0.0 and not ability_motion and not input["jump"]
	_on_ground_path = ground_motion.is_valid() and ground_motion.call(input["x"], delta,
		is_grounded(), use_ground_motion)
	if not _on_ground_path:
		move_and_slide()
	_update_state()

## Add an ability and resolve motion arbitration in descending priority.
func _install(id: String) -> void:
	var component := AbilityManager.create_component(id)
	if component != null:
		components.append(component)
		components.sort_custom(func(a: Component, b: Component) -> bool:
			return a.priority() > b.priority()
		)

## 起手：只启动计时与动画，伤害留到 _resolve_hit 结算。
## 判定框的尺寸与位置全部来自 gameplay.json 的 attack_reach / attack_height /
## attack_offset_y，改手感只改那几个数，不要在这里写死。
func _attack() -> void:
	attack_left = tuning["attack_time"]
	_hit_done = false

## 挥剑动画走到位时，查询身前矩形内的敌人并结算伤害。
func _resolve_hit() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tuning["attack_reach"], tuning["attack_height"])
	var center := global_position + Vector2(facing * shape.size.x / 2.0,
		float(tuning.get("attack_offset_y", 0)))
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, center)
	query.collision_mask = Constants.ENEMY
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
		hit["collider"].take_damage(int(tuning["attack_damage"]))

## Contact damage starts knockback and a timed immunity window.
func take_damage(amount: int, source_x: float) -> void:
	if health <= 0 or immunity_left > 0.0:
		return
	immunity_left = tuning["invulnerable_time"]
	hurt_left = tuning["hurt_time"]
	attack_left = 0.0
	_hit_done = true
	var away := signf(global_position.x - source_x)
	velocity = Vector2((away if away != 0.0 else -facing) * float(tuning["knockback"]), tuning["hurt_lift"])
	set_health(health - amount)
	EventBus.player_damaged.emit(amount)
	if health == 0:
		die()
	else:
		_update_state()

## Set health when restoring progress, respawning or taking a hit.
func set_health(value: int) -> void:
	var maximum := int(tuning["max_health"])
	health = clampi(value, 0, maximum)
	health_changed.emit(health, maximum)

func die() -> void:
	if state == State.DEATH:
		return
	set_health(0)
	state = State.DEATH
	visual.modulate = Color("#8794a5")
	died.emit()

## Place the player at a safe point and clear transient motion and ability state.
func respawn(at: Vector2) -> void:
	global_position = at
	_on_ground_path = false
	set_health(int(tuning["max_health"]))
	velocity = Vector2.ZERO
	state = State.IDLE
	attack_left = 0.0
	_hit_done = true
	hurt_left = 0.0
	immunity_left = tuning["invulnerable_time"]
	components.clear()
	for id: String in AbilityManager.unlocked_abilities:
		_install(id)
	camera.reset_smoothing()

func body_half_width() -> float:
	return ($CollisionShape2D.shape as RectangleShape2D).size.x / 2.0

func body_half_height() -> float:
	return ($CollisionShape2D.shape as RectangleShape2D).size.y / 2.0


func is_grounded() -> bool:
	return _on_ground_path or is_on_floor()

## Damage interrupts attacks. Ground contact chooses idle or run once actions clear.
func _update_state() -> void:
	if hurt_left > 0.0:
		state = State.HURT
	elif attack_left > 0.0:
		state = State.ATTACK
	elif not is_grounded():
		state = State.JUMP
	elif not is_zero_approx(velocity.x):
		state = State.RUN
	else:
		state = State.IDLE
	visual.scale.x = facing
	visual.modulate = Color("#ff9795") if state == State.HURT else Color.WHITE
