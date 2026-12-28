extends Node2D
# Small bits that fly around: sparks from hits, enemies falling to pieces and embers
# from missiles. One node draws all of them, a pixel or two each. Enemies find it by
# its group, levels without it don't show any.

const GRAVITY = 220.0
const SPARKS = [Color.WHITE, Color("fff3a0")]
# An ember goes through these as it burns out
const FIRE = [Color("fff3a0"), Color("fbb236"), Color("df7126"), Color("ac3232"), Color("45283c")]

@export var max_bits := 1200
## The share of an enemy's pixels that fly off when it dies
@export_range(0.0, 1.0) var burst_amount := 0.6
@export var embers_per_second := 45.0

class Bit:
	var spot: Vector2 # on the ground
	var velocity: Vector2
	var height: float
	var rise: float
	var age := 0.0
	var life: float
	var color: Color
	var ember := false
	var size := 1

var bits: Array[Bit] = []
var images := {}

func _ready():
	add_to_group("pixel_bits")

func show_hit(enemy: Node2D) -> void:
	for i in 6:
		_add(enemy.global_position, Vector2.from_angle(randf() * TAU) * randf_range(20, 70),
			7.0, randf_range(10, 50), randf_range(0.15, 0.35), SPARKS[i % 2])

func show_death(enemy: Node2D) -> void:
	var sprite: Sprite2D = enemy.get_node("Sprite2D")
	var image := _get_image(sprite.texture)
	var size := image.get_size()
	for x in size.x:
		for y in size.y:
			var color := image.get_pixel(size.x - 1 - x if sprite.flip_h else x, y)
			if color.a < 0.5 or randf() > burst_amount:
				continue
			var side := x - size.x / 2.0
			_add(enemy.global_position + Vector2(side, 0), Vector2(side * randf_range(2, 7), randf_range(-26, 26)),
				size.y - y, randf_range(10, 75), randf_range(0.5, 1.1), color)

func _get_image(texture: Texture2D) -> Image:
	if not images.has(texture):
		images[texture] = texture.get_image()
	return images[texture]

func _add(spot: Vector2, velocity: Vector2, height: float, rise: float, life: float, color: Color) -> Bit:
	var bit := Bit.new()
	bit.spot = spot
	bit.velocity = velocity
	bit.height = height
	bit.rise = rise
	bit.life = life
	bit.color = color
	if bits.size() < max_bits:
		bits.append(bit)
	return bit

func _process(delta):
	for missile in get_tree().get_nodes_in_group("missile"):
		if randf() < embers_per_second * delta:
			var spot: Vector2 = missile.global_position - missile.direction * 5.0
			spot += Vector2(randf_range(-2, 2), randf_range(-2, 2))
			var ember := _add(spot, missile.direction * -15.0, 7.0, randf_range(0, 14), randf_range(0.25, 0.55), FIRE[0])
			ember.ember = true
			ember.size = 2 if randf() < 0.3 else 1

	if bits.is_empty():
		return
	var alive: Array[Bit] = []
	for bit in bits:
		bit.age += delta
		if bit.age >= bit.life:
			continue
		alive.append(bit)
		bit.spot += bit.velocity * delta
		bit.height += bit.rise * delta
		if not bit.ember:
			bit.rise -= GRAVITY * delta
		if bit.height < 0.0:
			bit.height = 0.0
			bit.rise *= -0.35
			bit.velocity *= 0.5
	bits = alive
	queue_redraw()

func _draw():
	for bit in bits:
		var color := bit.color
		if bit.ember:
			color = FIRE[mini(int(bit.age / bit.life * FIRE.size()), FIRE.size() - 1)]
		draw_rect(Rect2((bit.spot - Vector2(0, bit.height)).floor(), Vector2.ONE * bit.size), color)
