extends RefCounted
## 持续状态属于目标，各自按物理时间推进。刷新跳数不会推迟下一跳。
const Weapon = preload("res://scripts/weapon/WeaponData.gd")
const E = Weapon.Element
const FX = preload("res://scripts/weapon/ElementFX.gd")
var burns := 0
var poisons := 0
var burn_wait := 0.0
var poison_wait := 0.0
var chill := 0.0
var speed := 1.0
var shock := 0
var shock_wait := 0.0


func apply(kind: int, power: int) -> void:
    match kind:
        E.FIRE:
            if not burns: burn_wait = Weapon.FIRE_INTERVAL
            burns = maxi(burns,power)
        E.POISON:
            if not poisons: poison_wait = Weapon.POISON_INTERVAL
            poisons = maxi(poisons,power)
        E.FROST:
            chill = Weapon.SLOW_SECONDS
            speed = 1.0 - power/100.0
        E.LIGHTNING:
            if not shock: shock_wait = 0.8
            shock = maxi(shock,power)


func advance(target: Node2D, delta: float) -> void:
    if chill > 0:
        chill = maxf(0.0, chill-delta)
        if chill <= 0:
            speed = 1.0
        elif floori(chill*5) != floori((chill+delta)*5):
            FX.spawn(target,target.element_center()+Vector2(12*cos(chill*12),20),E.FROST,FX.Mode.TRAIL)
    if burns > 0:
        burn_wait -= delta
        if burn_wait <= 0.00001:
            burn_wait += Weapon.FIRE_INTERVAL
            burns -= 1
            _tick(target,E.FIRE,1)
    if poisons > 0 and target.element_alive():
        poison_wait -= delta
        if poison_wait <= 0.00001:
            poison_wait += Weapon.POISON_INTERVAL
            poisons -= 1
            _tick(target,E.POISON,1)
    if shock > 0 and target.element_alive():
        shock_wait -= delta
        if shock_wait <= 0.00001:
            FX.spawn(target,target.element_center()-Vector2(0,92),E.LIGHTNING,FX.Mode.LINK,Vector2(0,92))
            _tick(target,E.LIGHTNING,shock)
            shock = 0


func _tick(target: Node2D, kind: int, damage: int) -> void:
    FX.spawn(target,target.element_center(),kind)
    target.element_damage(damage)
