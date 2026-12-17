extends "res://scripts/abilities/AbilityComponent.gd"
## Probe beside the player's feet so they can climb past a wall's lip.
const Constants = preload("res://scripts/utils/Constants.gd")

func priority() -> int:
    return 50

func apply_motion(player, input: Dictionary) -> bool:
    if input["x"] == 0.0 or input["y"] == 0.0 or input["jump"]:
        return false
    if input["y"] > 0.0 and player.is_grounded():
        return false
    var down: float = player.gravity_sign()
    var from: Vector2 = player.global_position + Vector2(0, player.body_half_height() * down)
    var reach: float = player.body_half_width() + float(params["wall_probe"])
    var query := PhysicsRayQueryParameters2D.create(
        from, from + Vector2(signf(input["x"]) * reach, 0), Constants.WALL
    )
    var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
    if space.intersect_ray(query).is_empty():
        # Anticipate the next three ticks of travel visually. Only the
        # original short ray above can grant control or change velocity.
        if player.attack_in_sprite and not player.is_grounded() and input["y"] < 0:
            query.to.x += player.velocity.x * 0.05
            player.wall_approach = not space.intersect_ray(query).is_empty()
        return false
    var speed: float = params["climb_speed"] if input["y"] < 0.0 else params["descent_speed"]
    player.motion_action = &"wall"
    player.velocity.y = input["y"] * speed * down
    return true

