class_name AirportNpcProfile
extends Resource
## Reusable appearance/behaviour preset for an Airport Empire NPC.
## The population manager may create profiles at runtime to obtain broad,
## inexpensive variation without duplicating meshes or materials in scenes.

enum Role {
    PASSENGER,
    VISITOR,
    GROUND_CREW,
    SECURITY,
    MAINTENANCE,
    CLEANING,
}

@export var display_name: String = "Passenger"
@export var role: Role = Role.PASSENGER
@export var skin_color: Color = Color(0.76, 0.56, 0.42)
@export var hair_color: Color = Color(0.16, 0.11, 0.08)
@export var shirt_color: Color = Color(0.22, 0.38, 0.62)
@export var pants_color: Color = Color(0.18, 0.20, 0.26)
@export var shoe_color: Color = Color(0.10, 0.10, 0.11)
@export var vest_color: Color = Color(0.85, 0.72, 0.08)
@export var cap_color: Color = Color(0.12, 0.16, 0.30)
@export var luggage_color: Color = Color(0.55, 0.16, 0.14)
@export var height_scale: float = 1.0
@export var walk_speed: float = 0.0 ## Zero means "use the role default".
@export var hair_style: int = 0 ## 0 short, 1 swept, 2 bun, 3 bald/cap-friendly.
@export var cap_enabled: bool = false
@export var hivis_enabled: bool = false
@export var badge_enabled: bool = false
@export var backpack_enabled: bool = false
@export var luggage_enabled: bool = false
@export var seed_value: int = 1


static func make_passenger(seed_value: int = 1) -> AirportNpcProfile:
    var profile := AirportNpcProfile.new()
    profile.display_name = "Passenger"
    profile.role = Role.PASSENGER
    profile.seed_value = seed_value
    return profile
