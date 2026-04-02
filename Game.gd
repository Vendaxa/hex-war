extends Node2D

const HEX_SCENE = preload("res://HexTile.tscn")
const HEX_SIZE = 40.0
const VERSION = "0.1.0"

# Axiale Koordinaten für die Karte (gleich wie dein bisheriges Spiel)
const MAP_LAYOUT = [
	Vector2i(0,0),  Vector2i(1,0),  Vector2i(-1,0),
	Vector2i(0,1),  Vector2i(0,-1), Vector2i(1,-1),
	Vector2i(-1,1), Vector2i(2,0),  Vector2i(-2,0),
	Vector2i(0,2),  Vector2i(0,-2), Vector2i(2,-1),
	Vector2i(-2,1), Vector2i(1,1),  Vector2i(-1,-1),
	Vector2i(2,-2), Vector2i(-2,2), Vector2i(1,-2),
	Vector2i(-1,2), Vector2i(3,0),  Vector2i(-3,0),
	Vector2i(0,3),  Vector2i(0,-3), Vector2i(3,-1),
	Vector2i(-3,1), Vector2i(2,1),  Vector2i(-2,-1),
	Vector2i(1,2),  Vector2i(-1,-2),Vector2i(3,-2),
	Vector2i(-3,2), Vector2i(2,-3), Vector2i(-2,3),
	Vector2i(3,-3), Vector2i(-3,3), Vector2i(4,0),
	Vector2i(-4,0)
]

const HEX_DIRS = [
	Vector2i(1,0), Vector2i(-1,0),
	Vector2i(0,1), Vector2i(0,-1),
	Vector2i(1,-1),Vector2i(-1,1)
]

const TERRAIN_WEIGHTS = {
	"plain":    6,
	"forest":   4,
	"mountain": 3, 
	"city":     3,
	"river":    2
}

const PLAYER_NAMES = [
	"Player 1", "Player 2", "Player 3", "Player 4",
	"Player 5", "Player 6", "Player 7", "Player 8"
]

const PLAYER_COLOR_NAMES = [
	"[color=#5aa0e8]", "[color=#e86060]", "[color=#55c870]", "[color=#f0c030]",
	"[color=#b060e8]", "[color=#f08030]", "[color=#30d0d0]", "[color=#e860c0]"
]

const PLAYER_FACTIONS = ["usa", "ussr", "germany", "usa", "ussr", "germany", "usa", "ussr"]

var tiles = {}   # speichert alle HexTile Nodes
var selected_tile = null
var selected_coord = null
var current_player := 0
var round := 1
var players_alive := [0, 1, 2, 3, 4, 5, 6, 7]
var attacked_this_turn := []
var ai_players := [1, 2, 3, 4, 5, 6, 7]
var gameOver := false

@onready var label_round = $UI/TopBar/LabelRound
@onready var label_player = $UI/TopBar/LabelPlayer
@onready var battle_log = $UI/LogPanel/BattleLog
@onready var version_label = $UI/VersionLabel

func _ready() -> void:
	_build_map()
	update_ui()
	version_label.text = VERSION
	
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_SPACE and event.pressed:
			end_turn()

func _build_map() -> void:
	var center = get_viewport().get_visible_rect().size / 2
	
	var coords_shuffled = MAP_LAYOUT.duplicate()
	coords_shuffled.shuffle()
	
	for i in coords_shuffled.size():
		var coord = coords_shuffled[i]
		var tile = HEX_SCENE.instantiate()
		var pos = _axial_to_pixel(coord.x, coord.y)
		tile.position = center + pos
		tile.name = "Hex_%d_%d" % [coord.x, coord.y]
		add_child(tile)
		tiles[coord] = tile
		tile.set_owner_id(i % 8)
		tile.faction = PLAYER_FACTIONS[i % 8]
		tile.set_terrain(_random_terrain())
		tile.level = 1
		tile._refresh()
		tile.tile_clicked.connect(_on_tile_clicked.bind(coord))

func _axial_to_pixel(q: int, r: int) -> Vector2:
	var x = HEX_SIZE * 1.5 * q
	var y = HEX_SIZE * sqrt(3) * (r + q / 2.0)
	return Vector2(x, y)
	
func get_neighbors(coord: Vector2i) -> Array:
	var result = []
	
	for dir in HEX_DIRS:
		var neighbor = coord + dir
		
		if tiles.has(neighbor):
			result.append(neighbor)
	
	return result
	
func _clear_highlights() -> void:
	for coord in tiles:
		tiles[coord].deselect()
	
func _on_tile_clicked(coord: Vector2i) -> void:
	if current_player in ai_players:
		return
	
	var tile = tiles[coord]
	
	if selected_coord != null:
		var sel_tile = tiles[selected_coord]
		if sel_tile.owner_id == current_player and tile.owner_id != current_player:
			var neighbors = get_neighbors(selected_coord)
			if coord in neighbors:
				if selected_coord in attacked_this_turn:
					log_battle("[color=#888888]This tile had already attacked![/color]")
					return
					
				_start_battle(selected_coord, coord)
				attacked_this_turn.append(selected_coord)
				_clear_highlights()
				selected_tile = null
				selected_coord = null
				return
	
	_clear_highlights()
	
	if tile.owner_id == current_player and tile.level > 1 and not coord in attacked_this_turn:
		selected_tile = tiles
		selected_coord = coord
		tile.select()
		
		for neighbor_coord in get_neighbors(coord):
			var neighbor = tiles[neighbor_coord]
			
			if neighbor.owner_id != current_player:
				neighbor.highlight_as_target()
			else:
				neighbor.highlight_as_friendly()
	else:
		selected_tile = null
		selected_coord = null
		
func _start_battle(from_coord: Vector2i, to_coord: Vector2i) -> void:
	var attacker = tiles[from_coord]
	var defender = tiles[to_coord]
	
	var atk_bonus = defender.get_atk_bonus()
	var def_bonus = defender.get_def_bonus()
	var atk_dice = max(1, attacker.level + atk_bonus)
	
	var atk_rolls = []
	var def_rolls = []
	
	for i in atk_dice:
		atk_rolls.append(randi_range(1, 6))
	for i in defender.level:
		def_rolls.append(randi_range(1, 6))
		
	var atk_total = atk_rolls.reduce(func(a, b): return a + b)
	var def_total = def_rolls.reduce(func(a, b): return a + b) + def_bonus
	
	log_battle("[color=#c8a84b]--- Battle ---[/color]")
	log_battle("Terrain: %s (Def+%d Atk%d)" % [defender.get_terrain_label(), def_bonus, atk_bonus])
	log_battle("Attacker: %s = %d" % [str(atk_rolls), atk_total])
	log_battle("Defender: %s = %d" % [str(def_rolls), def_total])
	
	if atk_total > def_total:
		var moved = attacker.level - 1
		defender.set_owner_id(attacker.owner_id)
		defender.faction = attacker.faction
		defender.level = moved
		defender._refresh()
		attacker.level = 1
		attacker._refresh()
		log_battle("[color=#70c870]VICTORY! Stregth %d moved in[/color]" % moved)
	else:
		attacker.level = 1
		attacker._refresh()
		log_battle("[color=#c87050]REPELLED! Back to level 1[/color]")
		
	_check_win()
		
func end_turn() -> void:
	if gameOver:
		return
		
	_give_reinforcements(current_player)
	
	var current_index = players_alive.find(current_player)
	current_index = (current_index + 1) % players_alive.size()
	current_player = players_alive[current_index]
	
	if current_player == players_alive[0]:
		round += 1
		
	attacked_this_turn.clear()
	_clear_highlights()
	selected_tile = null
	selected_coord = null
	update_ui()
	
	if current_player in ai_players and not gameOver:
		await do_ai_turn()
	
func _give_reinforcements(pid: int) -> void:
	var largest = _get_largest_connected(pid)
	var pts = max(1, largest / 2)
	
	var owned = []
	
	for coord in tiles:
		if tiles[coord].owner_id == pid:
			owned.append(coord)
	
	owned.sort_custom(func(a, b): return tiles[a].level < tiles[b].level)
	
	var i = 0
	while pts > 0 and owned.size() > 0:
		var t = tiles[owned[i % owned.size()]]
		
		if t.level < 8:
			t.level += 1
			t._refresh()
			pts -= 1
		
		i += 1
		if i > owned.size() * 3:
			break
	
func _get_largest_connected(pid: int) -> int:
	var visited = []
	var largest = 0
	
	for coord in tiles:
		if tiles[coord].owner_id != pid or coord in visited:
			continue
		
		var quere = [coord]
		var size = 0
		while quere.size() > 0:
			var cur = quere.pop_front()
			if cur in visited:
				continue
			
			visited.append(cur)
			size += 1
			
			for nb in get_neighbors(cur):
				if tiles[nb].owner_id == pid and not nb in visited:
					quere.append(nb)
		
		largest = max(largest, size)
	
	return largest

func _check_win() -> void:
	var to_remove = []
	
	for pid in players_alive:
		var has_territory = false
		
		for coord in tiles:
			if tiles[coord].owner_id == pid:
				has_territory = true
				break
		
		if not has_territory:
			to_remove.append(pid)
			log_battle("[color=#8888cc]Player %d eliminated![/color]" % pid)
	
	for pid in to_remove:
		players_alive.erase(pid)
		ai_players.erase(pid)
		
	if players_alive.size() == 1:
		gameOver = true
		log_battle("[color=#c8a84b]🏆 PLAYER %d WINS in round %d![/color]" % [players_alive[0], round])

func update_ui() -> void:
	label_round.text = "Round %d" % round
	label_player.clear()
	var color = PLAYER_COLOR_NAMES[current_player]
	label_player.append_text("On the move: %s%s[/color]" % [color, PLAYER_NAMES[current_player]])
	
func log_battle(msg: String) -> void:
	battle_log.append_text("\n" + msg)
	battle_log.scroll_to_line(battle_log.get_line_count())
	
func _random_terrain() -> String:
	var pool = []
	for terrain in TERRAIN_WEIGHTS:
		for i in TERRAIN_WEIGHTS[terrain]:
			pool.append(terrain)
	
	return pool[randi() % pool.size()]
	
func do_ai_turn() -> void:
	var pid = current_player
	await get_tree().create_timer(0.3).timeout
	
	var attackers = []
	for coord in tiles:
		var tile = tiles[coord]
		if tile.owner_id == pid and tile.level > 1 and not coord in attacked_this_turn:
			for nb in get_neighbors(coord):
				if tiles[nb].owner_id != pid:
					attackers.append(coord)
					break
	
	for from_coord in attackers:
		if not from_coord in tiles:
			continue
		
		var attacker = tiles[from_coord]
		if attacker.owner_id != pid or attacker.level <= 1:
			continue
			
		var best_target = null
		var best_score = -INF
		
		for nb in get_neighbors(from_coord):
			var target = tiles[nb]
			if target.owner_id == pid:
				continue
				
			var score = attacker.level - target.level + target.get_atk_bonus()
			if score > best_score:
				best_score = score
				best_target = nb
				
		if best_target == null or best_score < -2:
			continue
			
		_start_battle(from_coord, best_target)
		attacked_this_turn.append(from_coord)
		await get_tree().create_timer(0.2).timeout
		
		_check_win()
		
		if gameOver:
			return
	
	end_turn()
