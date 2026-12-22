extends SceneTree

const EXPECTED_TEXTURES := {
	"res://assets/prologue/backgrounds/astarim_workshop_16x9.png": Vector2i(1672, 941),
	"res://assets/prologue/backgrounds/astarim_training_ground_16x9.png": Vector2i(1672, 941),
	"res://assets/prologue/backgrounds/astarim_final_ship_16x9.png": Vector2i(1672, 941),
	"res://assets/prologue/items/wood_table_background.png": Vector2i(1672, 941),
	"res://assets/prologue/items/rolled_map_scroll_alpha.png": Vector2i(1014, 548),
	"res://assets/prologue/items/rolled_blueprint_scroll_alpha.png": Vector2i(1058, 618),
	"res://assets/prologue/items/astarim_map_sheet_alpha.png": Vector2i(1443, 826),
	"res://assets/prologue/items/blueprint_sheet_alpha.png": Vector2i(995, 991),
	"res://assets/prologue/items/training_target_alpha_cropped.png": Vector2i(750, 810),
	"res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png": Vector2i(767, 1385),
	"res://assets/prologue/actors/astarim_topdown_anchor_alpha_cropped.png": Vector2i(662, 449),
	"res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png": Vector2i(466, 615),
	"res://assets/actors/resonator_crystal_base.png": Vector2i(464, 610),
	"res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png": Vector2i(444, 608),
	"res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png": Vector2i(706, 954),
	"res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png": Vector2i(742, 961),
	"res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png": Vector2i(850, 966),
}

const ALPHA_TEXTURES := [
	"res://assets/actors/resonator_crystal_base.png",
	"res://assets/prologue/items/rolled_map_scroll_alpha.png",
	"res://assets/prologue/items/rolled_blueprint_scroll_alpha.png",
	"res://assets/prologue/items/astarim_map_sheet_alpha.png",
	"res://assets/prologue/items/blueprint_sheet_alpha.png",
	"res://assets/prologue/items/training_target_alpha_cropped.png",
	"res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png",
	"res://assets/prologue/actors/astarim_topdown_anchor_alpha_cropped.png",
	"res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png",
	"res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png",
	"res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png",
	"res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png",
	"res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png",
]

func _init() -> void:
	await process_frame
	for texture_path in EXPECTED_TEXTURES:
		var texture := load(texture_path) as Texture2D
		if texture == null:
			_fail("prologue texture does not load: %s" % texture_path)
			return
		if texture.get_size() != Vector2(EXPECTED_TEXTURES[texture_path]):
			_fail("prologue texture dimensions changed: %s" % texture_path)
			return
	for texture_path in ALPHA_TEXTURES:
		var image := (load(texture_path) as Texture2D).get_image()
		var last := image.get_size() - Vector2i.ONE
		if (
			image.get_pixel(0, 0).a > 0.01
			or image.get_pixel(last.x, 0).a > 0.01
			or image.get_pixel(0, last.y).a > 0.01
			or image.get_pixel(last.x, last.y).a > 0.01
		):
			_fail("alpha asset keeps an opaque chroma-key corner: %s" % texture_path)
			return
	print("PROLOGUE_ASSETS_SMOKE_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
