extends Node
# Writes what happened during a run to a JSON file when the player dies or
# quits, for balancing. Others report to it through its group, levels without it
# record nothing.

@export var folder := "user://runs"

# Seconds played, pauses like the level up menu don't count
var time := 0.0
var ended := false
# "death" or "quit"
var endedBy := ""
var lastHitBy := ""
var level := 1
# Weapon name -> numbers
var weapons := {}
var upgrades := []
var townItems := []
var magnets := []
var enemyKills := {}
var damageTaken := {}
var startedAt := ""

# Frames that take longer than this many seconds are saved, to find out what is slow
const SLOW_FRAME = 0.1
# Seconds after a saved one before the next can be saved
const SLOW_FRAME_PAUSE = 5.0
var slowFrames := []
var lastFrameAt := 0
var nextSlowFrameAt := 0
var lastAction := ""
var lastActionAt := 0.0

# Before anyone's _ready, the player gets the first weapon there
func _enter_tree():
	add_to_group("run_recorder")
	# Opening a menu can be slow too
	process_mode = PROCESS_MODE_ALWAYS
	startedAt = Time.get_datetime_string_from_system(false, true)

func _process(delta):
	if ended:
		return
	_check_frame_time()
	if not get_tree().paused:
		time += delta

# With the real clock, because Godot limits delta when a frame takes very long
func _check_frame_time() -> void:
	var now := Time.get_ticks_usec()
	var seconds := (now - lastFrameAt) / 1000000.0
	if lastFrameAt > 0 and seconds > SLOW_FRAME and now >= nextSlowFrameAt:
		nextSlowFrameAt = now + int(SLOW_FRAME_PAUSE * 1000000)
		slowFrames.append({
			# When the frame started
			time = snappedf(time, 0.01),
			frame_seconds = snappedf(seconds, 0.001),
			last_action = lastAction,
			last_action_at = snappedf(lastActionAt, 0.01),
			enemies = get_tree().get_nodes_in_group("enemy").filter(
				func(enemy): return enemy is RigidBody2D and enemy.health > 0.0).size(),
			projectiles = get_tree().get_node_count_in_group("missile"),
		})
	lastFrameAt = now

func _set_last_action(action: String) -> void:
	lastAction = action
	lastActionAt = time

# --- Reports from the game ---

func weapon_added(weapon_name: String) -> void:
	weapons[weapon_name] = {picked_up_at = time, damage = 0.0, hits = 0, kills = 0}
	_set_last_action("got weapon " + weapon_name)

func enemy_hit(weapon_name: String, damage: float, enemy_name: String, killed: bool) -> void:
	if ended or not weapons.has(weapon_name):
		return
	var weapon: Dictionary = weapons[weapon_name]
	weapon.damage += damage
	weapon.hits += 1
	if killed:
		weapon.kills += 1
		enemyKills[enemy_name] = enemyKills.get(enemy_name, 0) + 1
		_set_last_action("killed " + enemy_name)

func player_hit(by: String, damage: float) -> void:
	if ended:
		return
	damageTaken[by] = damageTaken.get(by, 0.0) + damage
	lastHitBy = by

# Also after the upgrades have run out
func level_reached(new_level: int) -> void:
	if not ended:
		level = new_level
		_set_last_action("reached level %d" % level)

func upgrade_chosen(offered: Array, chosen: String) -> void:
	upgrades.append({
		time = snappedf(time, 0.1), level = level, offered = offered, chosen = chosen})
	_set_last_action("chose upgrade " + chosen)

func max_level_raised(upgrade: String, amount: int) -> void:
	townItems.append({time = snappedf(time, 0.1), upgrade = upgrade, max_levels = amount})
	_set_last_action("picked up max level for " + upgrade)

func magnet_used(gems: int) -> void:
	magnets.append({time = snappedf(time, 0.1), gems = gems})
	_set_last_action("used magnet")

func player_died() -> void:
	_end("death")

func player_quit() -> void:
	_end("quit")

func _end(reason: String) -> void:
	if ended:
		return
	ended = true
	endedBy = reason
	# Nothing to learn from a run where no enemy died
	if not enemyKills.is_empty():
		_save()

# --- Saving ---

func _get_report() -> Dictionary:
	var total := 0.0
	for weapon in weapons.values():
		total += weapon.damage
	var weapon_report := {}
	for weapon_name in weapons:
		var weapon: Dictionary = weapons[weapon_name]
		var owned: float = time - weapon.picked_up_at
		weapon_report[weapon_name] = {
			picked_up_at = snappedf(weapon.picked_up_at, 0.1),
			seconds_owned = snappedf(owned, 0.1),
			total_damage = snappedf(weapon.damage, 0.1),
			average_dps = snappedf(weapon.damage / owned, 0.01) if owned > 0.0 else 0.0,
			share_of_damage = snappedf(weapon.damage / total, 0.001) if total > 0.0 else 0.0,
			hits = weapon.hits,
			kills = weapon.kills,
		}
	var taken := {}
	for by in damageTaken:
		taken[by] = snappedf(damageTaken[by], 0.1)
	return {
		started_at = startedAt,
		ended_by = endedBy,
		killed_by = lastHitBy if endedBy == "death" else "",
		seconds_played = snappedf(time, 0.1),
		level = level,
		total_damage = snappedf(total, 0.1),
		weapons = weapon_report,
		upgrades = upgrades,
		town_items = townItems,
		magnets = magnets,
		enemies_killed = enemyKills,
		damage_taken = taken,
		slow_frames = slowFrames,
	}

func _save() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("run_%s.json" % startedAt.replace(" ", "_").replace(":", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Can't save the run: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(_get_report(), "\t", false))
	file.close()
	print("Run saved to ", ProjectSettings.globalize_path(path))
