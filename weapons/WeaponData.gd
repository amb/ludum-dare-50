class_name WeaponData
extends Resource

# The name in AssetLoader, set when the weapon is spawned
var id := ""

## Script for weapons that work differently from the area attack in Weapon.gd
@export var behavior: Script

## Hits enemies the moment they enter the area
@export var use_instant := true
## Pulses when an enemy is in the area, at most once every timer_delay seconds
@export var use_timer := false
@export var timer_delay := 1.0

@export_enum("circle", "beam") var collision_type := "circle"
@export var collision_radius := 16.0
@export var initial_scale := 1.0

@export var texture: Texture2D
## 16x16 or smaller, for the weapons bar and pickups. Uses the texture when empty.
@export var icon: Texture2D
## Shader for the weapon's sprites
@export var material: ShaderMaterial
@export var opacity := 1.0
@export var ground_sprite := false
## Particles that projectiles leave behind, a scene from effects/
@export var trail: PackedScene
## For projectiles that glow themselves, a scene from lights/. Trails have their own.
@export var light: PackedScene

@export var tracking := false
@export var split_on_strike := 0
@export var velocity := 1.0
@export var lifetime := -1.0
## Gets more projectiles from the "More projectiles" upgrade
@export var uses_projectiles := false
## How far enemies are targeted, and how far projectiles get from where they were fired
@export var attack_range := 200.0
## Gets more range from the "Increase range" upgrade
@export var uses_range := false
## Degrees between projectiles that are fired side by side
@export var fan_angle := 0.0
@export var orbit_radius := 55.0

@export var attached := false
@export var activate_on_detach := false

@export var targeting := "area_all"
@export var spawner := false

@export var damage: Resource

func get_icon() -> Texture2D:
	return icon if icon else texture

func hit(enemy: RigidBody2D, direction: Vector2) -> void:
	enemy.takeDamage(damage.low + randi() % damage.add, id)
	enemy.apply_central_impulse(direction.normalized() * damage.knockback * 100.0)

func runtime_copy():
	var copy = duplicate(true)
	if damage != null:
		copy.damage = damage.duplicate_damage()
	return copy
