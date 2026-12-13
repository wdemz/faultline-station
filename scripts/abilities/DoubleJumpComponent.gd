extends "res://scripts/abilities/AbilityComponent.gd"
## Reset aerial charges on landing and consume one on an airborne jump press.
var remaining := -1

func tick(player, _delta: float) -> void:
    # A pickup can unlock this ability while the player is already airborne.
    if remaining < 0 or player.is_grounded():
        remaining = int(params["air_jumps"])

func apply_motion(player, input: Dictionary) -> bool:
    if input["jump"] and not player.is_grounded() and remaining > 0:
        remaining -= 1
        player.velocity.y = float(params["jump_force"]) * player.gravity_sign()
        player.cue_action(&"double_jump", 0.24)
        return true
    return false

