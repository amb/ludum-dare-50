extends Node2D
# Orbs circling the hero. They pass through walls and hit what they touch.

const REHIT_DELAY = 0.5
const SPRITE_HEIGHT = 7.0

var weapon: Resource
var wp_zero: Resource
var orbs: Array[Area2D] = []
var orbitRadius := 0.0
var angle := 0.0
var clock := 0.0
# Enemy instance id -> time when it can be hit again
var nextHit := {}

func setup(wp: Resource, _attach):
	weapon = wp.runtime_copy()
	wp_zero = weapon.runtime_copy()
	orbitRadius = weapon.orbit_radius
	_set_orb_count(1)

func applyMods(mods):
	orbitRadius = wp_zero.orbit_radius * mods.area.value
	weapon.damage.low = int(wp_zero.damage.low * mods.damage.value)
	weapon.damage.add = int(wp_zero.damage.add * mods.damage.value)
	weapon.damage.knockback = wp_zero.damage.knockback * mods.knockback.value
	# For orbs the timer is the time of one full turn
	weapon.timer_delay = wp_zero.timer_delay / mods.cast.value
	_set_orb_count(1 + mods.projectiles.level)

func _set_orb_count(count: int):
	while orbs.size() < count:
		var orb := _make_orb()
		orbs.append(orb)
		add_child(orb)
	_place_orbs()

func _make_orb() -> Area2D:
	var orb := Area2D.new()
	orb.collision_layer = 8
	orb.collision_mask = 2
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = weapon.collision_radius
	orb.add_child(shape)
	var shadow := Sprite2D.new()
	shadow.texture = preload("res://assets/floor_shadow.png")
	shadow.vframes = 2
	shadow.modulate.a = 0.64
	orb.add_child(shadow)
	var sprite := Sprite2D.new()
	sprite.texture = weapon.texture
	sprite.material = weapon.material
	sprite.position.y = -SPRITE_HEIGHT
	orb.add_child(sprite)
	return orb

func _place_orbs():
	for i in orbs.size():
		orbs[i].position = Vector2.from_angle(angle + TAU * i / orbs.size()) * orbitRadius

func _physics_process(delta):
	clock += delta
	angle = fmod(angle + TAU * delta / weapon.timer_delay, TAU)
	_place_orbs()
	for id in nextHit.keys():
		if nextHit[id] <= clock:
			nextHit.erase(id)
	for orb in orbs:
		for body in orb.get_overlapping_bodies():
			if body.is_in_group("enemy") and body.health > 0.0 and not nextHit.has(body.get_instance_id()):
				nextHit[body.get_instance_id()] = clock + REHIT_DELAY
				weapon.hit(body, body.global_position - global_position)
