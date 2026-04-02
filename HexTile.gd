extends Area2D

const SIZE = 40.0

var owner_id := -1
var level := 1
var terrain := "plain"
var faction := "germany"
var is_capital := false
var is_selected := false

const PLAYER_COLORS = [
	Color(0.18, 0.42, 0.71),  # Blau
	Color(0.71, 0.19, 0.19),  # Rot
	Color(0.18, 0.58, 0.25),  # Grün
	Color(0.72, 0.57, 0.04),  # Gelb
	Color(0.44, 0.19, 0.72),  # Lila
	Color(0.78, 0.31, 0.06),  # Orange
	Color(0.06, 0.53, 0.53),  # Cyan
	Color(0.72, 0.19, 0.56),  # Pink
]

const TERRAIN_DATA = {
	"plain":    {"color": Color(0.23, 0.29, 0.16), "def_bonus": 0,  "atk_bonus": 0,  "res_bonus": 1, "label": "Ebene"},
	"forest":   {"color": Color(0.14, 0.29, 0.14), "def_bonus": 1,  "atk_bonus": -1, "res_bonus": 0, "label": "Wald"},
	"mountain": {"color": Color(0.29, 0.25, 0.25), "def_bonus": 2,  "atk_bonus": -1, "res_bonus": 0, "label": "Gebirge"},
	"city":     {"color": Color(0.23, 0.23, 0.32), "def_bonus": 1,  "atk_bonus": 0,  "res_bonus": 2, "label": "Stadt"},
	"river":    {"color": Color(0.16, 0.25, 0.32), "def_bonus": 1,  "atk_bonus": -2, "res_bonus": 1, "label": "Fluss"},
}

const TERRAIN_ICONS = {
	"plain":    "🌾",
	"forest":   "🌲",
	"mountain": "⛰",
	"city":     "🏙",
	"river":    "💧",
}

const TERRAIN_SPRITES = {
	"plain":	"res://assets/terrain/plains_0.png"
}

const UNIT_SPRITES = {
	"usa": {
		1: "res://assets/units/usa/us_soldier_1.png",
		2: "res://assets/units/usa/us_soldier_2.png",
		3: "res://assets/units/usa/us_soldier_3.png",
		4: "res://assets/units/usa/m4a3e8.png",
		5: "res://assets/units/usa/m4a3e8_soldier_1.png",
		6: "res://assets/units/usa/m4a3e8_soldier_2.png",
		7: "res://assets/units/usa/m4a3e8_soldier_3.png",
		8: "res://assets/units/usa/m4a3e8_2.png",
	},
	"ussr": {
		1: "res://assets/units/ussr/ussr_soldier_1.png",
		2: "res://assets/units/ussr/ussr_soldier_2.png",
		3: "res://assets/units/ussr/ussr_soldier_3.png",
		4: "res://assets/units/ussr/t_34.png",
		5: "res://assets/units/ussr/t_34_soldier_1.png",
		6: "res://assets/units/ussr/t_34_soldier_2.png",
		7: "res://assets/units/ussr/t_34_soldier_3.png",
		8: "res://assets/units/ussr/t_34_2.png",
	},
	"germany": {
		1: "res://assets/units/germany/germany_soldier_1.png",
		2: "res://assets/units/germany/germany_soldier_2.png",
		3: "res://assets/units/germany/germany_soldier_3.png",
		4: "res://assets/units/germany/pzkpfw_4g.png",
		5: "res://assets/units/germany/pzkpfw_4g_soldier_1.png",
		6: "res://assets/units/germany/pzkpfw_4g_soldier_2.png",
		7: "res://assets/units/germany/pzkpfw_4g_soldier_3.png",
		8: "res://assets/units/germany/pzkpfw_4g_2.png",
	}
}

const NEUTRAL_COLOR = Color(0.23, 0.29, 0.16)

signal tile_clicked

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_draw_hex()
	input_pickable = true
	_refresh()
	
func _draw_hex() -> void:
	var points = PackedVector2Array()
	var col_points = PackedVector2Array()
	
	for i in 6:
		var angle = deg_to_rad(60.0 * i)
		var point = Vector2(cos(angle), sin(angle)) * SIZE
		points.append(point)
		col_points.append(point)
		
	$Polygon2D.polygon = points
	$CollisionPolygon2D.polygon = col_points
	_update_color()
	
func _update_color() -> void:
	var base_color: Color
	if owner_id == -1:
		base_color = TERRAIN_DATA[terrain]["color"]
		$Polygon2D.color = base_color
	else:
		base_color = PLAYER_COLORS[owner_id % PLAYER_COLORS.size()]
		base_color.a = 0.75
		$Polygon2D.color = base_color
			
func set_owner_id(id: int) -> void:
	owner_id = id
	_update_color()
	_refresh()
	
func set_terrain(t: String) -> void:
	terrain = t
	_update_color()
	_refresh()
			
func select() -> void:
	is_selected = true
	$Polygon2D.color = $Polygon2D.color.lightened(0.4)
	
func deselect() -> void:
	is_selected = false
	_update_color()
		
func highlight_as_target() -> void:
	$Polygon2D.color = Color(0.8, 0.2, 0.2)

func highlight_as_friendly() -> void:
	$Polygon2D.color = $Polygon2D.color.lightened(0.2)
	
func get_def_bonus() -> int:
	return TERRAIN_DATA[terrain]["def_bonus"]

func get_atk_bonus() -> int:
	return TERRAIN_DATA[terrain]["atk_bonus"]
	
func get_terrain_label() -> String:
	return TERRAIN_DATA[terrain]["label"]

func update_labels() -> void:
	$LevelLabel.text = str(level)
	$TerrainLabel.text = TERRAIN_ICONS[terrain]
	
func update_unit_sprite() -> void:
	if not UNIT_SPRITES.has(faction):
		return
		
	var path = UNIT_SPRITES[faction].get(level, "")
	if path == "":
		$UnitSprite.texture = null
		return
	
	var tex = load(path)
	if tex:
		$UnitSprite.texture = tex
		$UnitSprite.scale = Vector2(0.5, 0.5) # 128px -> ~36px
		$UnitSprite.position = Vector2(0, 0)
		
func update_terrain_sprite() -> void:
	var path = TERRAIN_SPRITES.get(terrain, "")
	if path == "":
		$TerrainSprite.texture = null
		return
		
	var tex = load(path)
	if tex:
		print("Terraintextur geladen")
		$TerrainSprite.texture = tex
		$TerrainSprite.scale = Vector2(0.65, 0.65)
		$TerrainSprite.position = Vector2(0, 0)
		
func _refresh() -> void:
	update_labels()
	update_unit_sprite()
	update_terrain_sprite()
	
func _input_event(viewport: Viewport, event: InputEvent, shape_idx: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			tile_clicked.emit()
	
