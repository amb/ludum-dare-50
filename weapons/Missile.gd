extends Area2D
# A projectile. Follows its target when the weapon tracks, otherwise flies straight.

const TURN_SPEED = 5.0
const SPRITE_HEIGHT = 7.0

var weapon: Resource
var target
var direction := Vector2.RIGHT
var age := 0.0
var start := Vector2.ZERO
var sprite: Sprite2D

func setup(wp: Resource, aim_at: Node2D, start_direction: Vector2):
	add_to_group("missile")
	weapon = wp
	target = aim_at
	direction = start_direction
	collision_layer = 8
	collision_mask = 2 | 1 << 6 # enemies and walls
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = weapon.collision_radius
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.texture = weapon.texture
	sprite.material = weapon.material
	sprite.position.y = -SPRITE_HEIGHT
	add_child(sprite)
	_point_sprite()
	body_entered.connect(_on_body_entered)

func _point_sprite():
	# The missile is drawn pointing up
	sprite.rotation = direction.angle() + PI / 2.0

func _physics_process(delta):
	age += delta
	if weapon.lifetime > 0.0 and age > weapon.lifetime:
		queue_free()
		return
	if position.distance_to(start) >= weapon.attack_range:
		queue_free()
		return
	if weapon.tracking and is_instance_valid(target) and target.health > 0.0:
		var turn := direction.angle_to(global_position.direction_to(target.global_position))
		direction = direction.rotated(clampf(turn, -TURN_SPEED * delta, TURN_SPEED * delta))
		_point_sprite()
	position += direction * weapon.velocity * delta

func _on_body_entered(body):
	if is_queued_for_deletion():
		return
	if body.is_in_group("enemy"):
		if body.health <= 0.0:
			return
		weapon.hit(body, direction)
	queue_free()
