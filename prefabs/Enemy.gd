extends RigidBody2D

var movementVector = Vector2()
var movementForce = 100.0
var health = 12.0

var attackTarget
var pathFinder
# Has smelled or seen the player
var hasScent := false
# The enemies spawned together with this one, and itself. The array is shared.
var swarm := []
# Where it wants to go, before the type's behavior adjusts it
var wantedVector := Vector2.ZERO
# Set by behaviors
var speedFactor := 1.0
var damageFactor := 1.0
# Seconds, for behaviors that need it
var chaseTime := 0.0
# The state that was last shown over its head, and when each was, in ms
var markedState : int = EnemyState.IDLE
var markTimes := {}
const MARK_PAUSE = 3000
# Pixels per second, slower than this doesn't look like walking
const WALK_SPEED = 6.0
@onready var animationPlayer: AnimationPlayer = $AnimationPlayer
@onready var touchingTarget = false

enum EnemyState {IDLE, CHASING, TRACKING}
var _state : int = EnemyState.IDLE
var _tracking_range : int = 5
var _aggro_range : int = 10
var _predict_move : float = 1.0

## Set before adding to the world. The default is the one in the flood level.
@export var type: EnemyType = preload("res://resources/enemies/flood_skeleton.tres")
@export var difficulty_table: EnemyDifficultyTable = preload("res://resources/enemy_difficulty.tres")

var seekTimer
var attackTick
var lastSeen
var attackOnBodyEnter : bool = true

const TERRAIN_ID = 2

# How far ahead to look for trees and such, and how often to steer around them
const LOOK_AHEAD = 6 * 16.0
const SEEK_TIME = 0.497
const SEEK_TIME_AROUND = 0.15

@export var lootDrop: PackedScene
@export var hitEffect: PackedScene = preload("res://effects/hit_sparks.tscn")
@export var deathEffect: PackedScene = preload("res://effects/death_burst.tscn")

var currentMaterial

func setAIDifficulty(val):
	var d := difficulty_table.get_level(val)
	_tracking_range = maxi(roundi(d.tracking * type.smell), type.nose)
	_aggro_range = roundi(d.aggro * type.sight)
	_predict_move = d.predict * type.prediction
	# The table's speeds are forces for a damp of 2. Following the damp keeps
	# the top speed the same for all agilities.
	movementForce = d.speed * type.speed * type.agility / 2.0
	_state = d.start_state

func _apply_type():
	health = type.health
	mass = type.mass
	linear_damp = type.agility
	if type.loot:
		lootDrop = type.loot
	$Sprite2D.texture = type.texture
	# Feet stay at the same height for all sizes
	$Sprite2D.position.y = 1.0 - type.texture.get_height() / 2.0
	# The scene's shape is shared by all enemies
	var shape := CircleShape2D.new()
	shape.radius = type.radius
	$CollisionShape2D.shape = shape

func _death():
	set_deferred("disabled", true)
	$CollisionShape2D.set_deferred("disabled", true)
	
	# Spawn loots
	var ni = null
	if is_instance_valid(attackTarget):
		ni = attackTarget.weaponDrops.roll(attackTarget, global_position)
	if ni == null:
		ni = lootDrop.instantiate()
	ni.position.x = global_position.x
	ni.position.y = global_position.y
	get_parent().call_deferred("add_child", ni)
	
	AudioManager.play("res://audio/enemy_die.sfxr")
	
	# Delay enough to show some hit animation/flashing
	await get_tree().create_timer(0.1).timeout

	_destroy()

func set_tint(color: Color) -> void:
	$Sprite2D.self_modulate = color

func get_head_position() -> Vector2:
	return global_position + Vector2(0, 1.0 - type.texture.get_height())

# Shows a mark when it notices or loses the player
func _update_mark():
	if _state == markedState or health <= 0.0:
		return
	markedState = _state
	# Not over and over when the player keeps slipping in and out of sight
	var now := Time.get_ticks_msec()
	if now - markTimes.get(_state, -MARK_PAUSE) < MARK_PAUSE:
		return
	markTimes[_state] = now
	var mark: String = {
		EnemyState.TRACKING: "show_scent",
		EnemyState.CHASING: "show_sight",
		EnemyState.IDLE: "show_lost",
	}[_state]
	get_tree().call_group("floating_text", mark, self)

func get_type_name() -> String:
	return type.resource_path.get_file().get_basename()

func _show_effect(scene: PackedScene) -> void:
	var effect: CPUParticles2D = scene.instantiate()
	effect.position = $Sprite2D.global_position
	if effect.has_method("use_sprite"):
		effect.use_sprite($Sprite2D)
	effect.finished.connect(effect.queue_free)
	get_parent().add_child(effect)
	effect.emitting = true

func takeDamage(amount, weapon_name := ""):
	# Already dying, another hit would drop the loot again
	if health <= 0.0:
		return
	get_tree().call_group("run_recorder", "enemy_hit", weapon_name,
		minf(amount, health), get_type_name(), amount >= health)
	health -= amount
	get_tree().call_group("floating_text", "show_damage", amount, get_head_position())
	_show_effect(hitEffect if health > 0.0 else deathEffect)
	$Sprite2D.set_material(currentMaterial)
	if health <= 0.0:
		_death()
	else:
#		AudioManager.play("res://audio/enemy_take_damage.sfxr")
		# Got hit animation
		await get_tree().create_timer(0.1).timeout
		$Sprite2D.set_material(null)

func setTarget(target):
	if is_instance_valid(target):
		attackTarget = target
		pathFinder = attackTarget.get_node("PathFinder")

func _ready():
	_apply_type()

	seekTimer = Timer.new()
	seekTimer.autostart = true
	seekTimer.wait_time = SEEK_TIME
	seekTimer.connect("timeout", Callable(self, "_seekTarget"))
	add_child(seekTimer)
	
	attackTick = Timer.new()
	attackTick.autostart = true
	attackTick.wait_time = type.attack_interval
	attackTick.connect("timeout", Callable(self, "_attackTick"))
	add_child(attackTick)

	if type.behavior:
		var behaviorTimer := Timer.new()
		behaviorTimer.autostart = true
		behaviorTimer.wait_time = type.behavior.interval
		behaviorTimer.timeout.connect(_behavior_tick)
		add_child(behaviorTimer)
#
	self.visible = true
		
	# Save flash material
	currentMaterial = $Sprite2D.get_material()
	$Sprite2D.set_material(null)
	
	lastSeen = Time.get_ticks_msec()
	setAIDifficulty(0)
	
func multiplyDifficulty(mm):
	health *= mm
	mass *= mm

func _attackTick():
	if touchingTarget and is_instance_valid(attackTarget):
		var direction = attackTarget.global_position - global_position
		attackTarget.takeDamage(type.damage * damageFactor, direction, true, get_type_name())
		attackTick.start(0)
	
func _exit_tree():
	swarm.erase(self)

# Seeing the player, or following by smell
func is_after_player() -> bool:
	return is_instance_valid(attackTarget) and _state != EnemyState.IDLE

func _behavior_tick():
	type.behavior.tick(self)
	_steer()

func _steer():
	if wantedVector != Vector2.ZERO:
		movementVector = type.behavior.steer(self, wantedVector.normalized()) * wantedVector.length()

func _seekTarget():
	if type.behavior:
		movementVector = wantedVector
	# Terminal speed is movementForce / linear_damp
	var totalForce = movementForce * mass * speedFactor
	
	if not is_instance_valid(attackTarget):
		attackTarget = null
		_state = EnemyState.IDLE
		return
		
	var diff = attackTarget.global_position - global_position
	var dlen = diff.length()
	var space_state = get_world_2d().direct_space_state
	var pos = global_position
	
	# Collide with top tilemap (terrain)
	var query = PhysicsRayQueryParameters2D.create(global_position, attackTarget.global_position, 1 << TERRAIN_ID)
	var result = space_state.intersect_ray(query)
	var player_in_sight = not result
	# TODO: magic numbers
	var tracking_distance = 99 - pathFinder.get_grid_value(pos)
	var going_around := false

	if _state == EnemyState.CHASING or (type.nose > 0 and tracking_distance <= type.nose):
		hasScent = true
	elif _state == EnemyState.IDLE:
		hasScent = false
	var tracking_range := maxi(_tracking_range, type.follow_range) if hasScent else _tracking_range

	match _state:
		EnemyState.IDLE:
			if player_in_sight and _aggro_range * 16.0 > dlen:
				_state = EnemyState.CHASING
			elif type.nose > 0 and tracking_distance <= type.nose:
				_state = EnemyState.TRACKING
			else:
				movementVector = Vector2(randf()*2.0-1.0, randf()*2.0-1.0).normalized() * totalForce
			
			if Time.get_ticks_msec() - lastSeen > 60000 and dlen > 20.0 * 16.0:
				# If idle more than a minute, go away
				_destroy()
				
		EnemyState.TRACKING:
			# Some tiles don't have full 100% filled collisions, which is why the minus
			var nextMove
			if pathFinder.around_obstacles:
				nextMove = pathFinder.find_way_around(pos)
				going_around = true
			else:
				nextMove = pathFinder.find_move(Vector2(pos.x, pos.y-3.0))
			if nextMove != Vector2.ZERO:
				movementVector = nextMove * totalForce
			
			if not player_in_sight and tracking_range < tracking_distance:
				_state = EnemyState.IDLE
				
			if player_in_sight:
				_state = EnemyState.CHASING
				
		EnemyState.CHASING:
			if player_in_sight:
				# Predict where player is in the future
				# Then calculate good intersection trajectory
				var epos = global_position
				var ppos = attackTarget.global_position
				var ldif = attackTarget.movementVector * dlen * _predict_move
				var predictLocation = ppos + ldif
				
				var e_to_p = (ppos - epos).normalized()
				var p_to_l = (predictLocation - ppos).normalized()
#				var e_to_l = (predictLocation - epos).normalized()
				
				# angle < 0.0 -> in front of target
				# angle > 0.0 -> behind of target
				var approach_angle = e_to_p.dot(p_to_l)
				
				var intersectTrajectory = ppos
				if approach_angle < 0.0:
					intersectTrajectory += ldif * (1.0 + approach_angle)
				else:
					intersectTrajectory += ldif
				
				diff = intersectTrajectory - global_position
				var move: Vector2 = diff.normalized()
				if pathFinder.around_obstacles and not pathFinder.is_way_clear(pos, pos + diff.limit_length(LOOK_AHEAD)):
					var way: Vector2 = pathFinder.find_way_around(pos)
					if way != Vector2.ZERO:
						move = way
						going_around = true
				movementVector = move * totalForce
				lastSeen = Time.get_ticks_msec()
				
			elif tracking_distance < tracking_range:
				_state = EnemyState.TRACKING
			
			elif Time.get_ticks_msec() - lastSeen > 3000:
				_state = EnemyState.IDLE
		
	_update_mark()

	var seek_time := SEEK_TIME_AROUND if going_around else SEEK_TIME
	if seekTimer.wait_time != seek_time:
		seekTimer.start(seek_time)

	if type.behavior:
		wantedVector = movementVector
		_steer()

	$Sprite2D.flip_h = movementVector.x < 0

func _destroy():
#	spawner.mobCounterLabel.sub_mob_count()

	queue_free()

func _integrate_forces(_body_state):
	constant_force = movementVector
	_animate_walk()

func _animate_walk():
	var walking := linear_velocity.length() > WALK_SPEED
	if walking == animationPlayer.is_playing():
		return
	if walking:
		animationPlayer.play("walk")
		# So that a swarm doesn't walk in step
		animationPlayer.seek(randf() * animationPlayer.current_animation_length)
	else:
		animationPlayer.stop()

func _on_EnemyMob_body_entered(body):
	if not body.is_in_group("enemy"):
		if body.name == "Player":
			touchingTarget = true
			if attackOnBodyEnter:
				_attackTick()

func _on_EnemyMob_body_exited(body):
	if not body.is_in_group("enemy"):
		if body.name == "Player":
			touchingTarget = false
