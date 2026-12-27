extends CharacterBody2D

var movementVector : Vector2 = Vector2.ZERO

@onready var entityAvatar: Sprite2D = $Hero
@onready var damage_audio: AudioStreamPlayer2D = $DamageAS
@onready var die_audio: AudioStreamPlayer2D = $DieAS
@onready var weaponDrops: Node = $WeaponDrops
@onready var gem_pickup: RemoteTransform2D = $GemPickup

@export var stats_resource: Resource = preload("res://resources/player_stats.tres")
var stats: Resource

var weapons = []
var weaponNames: Array[String] = []

@onready var inWater = false
var updateTimer: Timer

@export var path_finder_path: NodePath
@export var mod_manager_path: NodePath
@export var level_label_path: NodePath
@export var upgrade_icons_path: NodePath
@export var level_up_panel_path: NodePath
@export var hp_bar_path: NodePath
@export var exp_bar_path: NodePath
@export var map_source_path: NodePath
@export var weapons_bar_path: NodePath
@export var starting_weapon := "garlic"
var pathFinder: Node
var modManager: Node
var mapSource: Node
var levelLabel: Node
var upgradeIcons: Node
var levelUpPanel: Node
var hpBar: TextureProgressBar
var expBar: ProgressBar
var levelling := false
signal death

#var mainScene = load("res://default.tscn")

func get_input():
	movementVector = Vector2.ZERO
	
	# Detect up/down/left/right keystate and only move when pressed.
	if Input.is_action_pressed('ui_right'):
		movementVector.x += 1
		entityAvatar.flip_h = false
	if Input.is_action_pressed('ui_left'):
		movementVector.x -= 1
		entityAvatar.flip_h = true
	if Input.is_action_pressed('ui_down'):
		movementVector.y += 1
	if Input.is_action_pressed('ui_up'):
		movementVector.y -= 1
		
	movementVector = movementVector.normalized() * stats.movementSpeed
	if inWater:
		movementVector *= 0.5

func _update_hp():
	hpBar.value = max(stats.health, 0.0) * 100.0 / stats.maxHealth

func _ready():
	stats = stats_resource.runtime_copy()
	pathFinder = get_node(path_finder_path)
	levelLabel = get_node(level_label_path)
	upgradeIcons = get_node(upgrade_icons_path)
	levelUpPanel = get_node(level_up_panel_path)
	hpBar = get_node(hp_bar_path) as TextureProgressBar
	expBar = get_node(exp_bar_path) as ProgressBar
	modManager = get_node(mod_manager_path)
	mapSource = get_node(map_source_path)
	
	updateTimer = Timer.new()
	updateTimer.autostart = true
	updateTimer.wait_time = 0.2
	updateTimer.connect("timeout", Callable(self, "_updateTick"))
	add_child(updateTimer)
	
	_update_hp()
	_update_level()
	
	addWeapon(starting_weapon)

func hasWeapon(weapon_name: String) -> bool:
	return weaponNames.has(weapon_name)

func raiseMaxLevel(upgrade: String, amount: int):
	modManager.raise_max_level(upgrade, amount)
	_update_upgrade_icons()
	get_tree().call_group("run_recorder", "max_level_raised", upgrade, amount)

func addWeapon(weapon_name: String):
	if hasWeapon(weapon_name):
		return
	var weapon = AssetLoader.spawnWeapon(weapon_name, self)
	weaponNames.append(weapon_name)
	get_tree().call_group("run_recorder", "weapon_added", weapon_name)
	weapons.append(weapon)
	add_child(weapon)
	weapon.applyMods(modManager.mods)
	if weapon.weapon.uses_projectiles:
		modManager.hasProjectileWeapon = true
	if weapon.weapon.uses_range:
		modManager.hasRangedWeapon = true
	# The bar gets ready after the player when the level starts
	_update_weapons_bar.call_deferred()

func _update_weapons_bar():
	get_node(weapons_bar_path).showIcons(weapons.map(func(w): return w.weapon.get_icon()))

func _updateTick():
	# This is to fix the occasional bug where running into
	# water stops the health decrease after not moving
	set_velocity(Vector2(randf()-0.5, randf()-0.5))
	move_and_slide()

func _process(delta):
	inWater = mapSource.is_water_at_global_position(global_position)
	if inWater:
		takeDamage(5.0 * delta, Vector2(0, 0), false, "water")
	get_input()

func _physics_process(_delta):
	if movementVector != Vector2.ZERO:
		set_velocity(120.0 * movementVector)
		move_and_slide()

func _death():
	# Death
	get_tree().call_group("run_recorder", "player_died")
	stats.movementSpeed = 0.0
	die_audio.play()
	stats.health = 0.0
	hpBar.visible = false
	await die_audio.finished
	emit_signal("death")
	queue_free()
	
func takeDamage(amount, _direction, playsound=true, by := ""):
	if stats.health > 0:
		get_tree().call_group("run_recorder", "player_hit", by, minf(amount, stats.health))
		stats.health -= amount
		if stats.health <= 0:
			_death()
		else:
			if playsound:
				damage_audio.play()
			_update_hp()

func _update_level():
	levelLabel.text = "%s: %d" % [tr("Level"), stats.level]

func _update_upgrade_icons():
	for i in modManager.getActivatedMods():
		upgradeIcons.set_upgrade(i[1])

func _levelup():
	stats.level += 1
	get_tree().call_group("run_recorder", "level_reached", stats.level)
	stats.levelCap += 10
	_update_level()
	levelUpPanel.activate()
	# Stays closed when there are not at least two upgrades to choose from
	if levelUpPanel.visible:
		await levelUpPanel.panelFinished
	
	# After pause return here
	_update_upgrade_icons()
		
	var mods = modManager.mods
		
	# Levelup weapons
	for w in weapons:
		w.applyMods(mods)

	# Levelup self
	if mods.health.level > 0:
		stats.health += mods.health.value
		if stats.health > stats.maxHealth:
			stats.health = stats.maxHealth
		_update_hp()
	
	if mods.speed.level > 0:
		stats.movementSpeed = 0.5 * mods.speed.value

	if mods.pickup.level > 0:
		gem_pickup.scale.x = mods.pickup.value
		gem_pickup.scale.y = mods.pickup.value


# Many gems can arrive at once, so the level ups wait for each other
func addExperience(amount):
	stats.experience += amount * modManager.mods.experience.value
	_update_exp()
	if levelling:
		return
	levelling = true
	while stats.experience > stats.levelCap:
		stats.experience -= stats.levelCap
		await _levelup()
		_update_exp()
		# The buttons of the last menu are gone after this
		await get_tree().process_frame
	levelling = false

func _update_exp():
	expBar.value = stats.experience * 100.0 / stats.levelCap
