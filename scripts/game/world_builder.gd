extends RefCounted
## Builds the static scene: lighting/sky environment, terrain, sea and spawn gate.
## (The castle is a live object — see castle.gd.)

const LevelMap = preload("res://scripts/map/level_map.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Palette = preload("res://scripts/core/palette.gd")

## Builds everything static for a map in the given biome under `parent` (free it to unload).
static func build(parent: Node3D, map: LevelMap, biome_id: String) -> void:
	var biome := Palette.biome(biome_id)
	_build_environment(parent, biome)
	_add_mesh(parent, MeshFactory.terrain(map, biome), Vector3.ZERO, 0.0, true)
	_add_mesh(parent, MeshFactory.ocean(biome["ocean"]), Vector3.ZERO, 0.0, false)
	_add_mesh(parent, MeshFactory.spawn_gate(), map.cell_to_world(map.start),
		facing(map.path_cells[1] - map.path_cells[0]), true)

## Y rotation that makes a model built along +X face along `dir` (grid direction).
static func facing(dir: Vector2i) -> float:
	return atan2(float(dir.x), float(dir.y)) - PI * 0.5

static func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot_y: float, shadows: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _build_environment(parent: Node3D, biome: Dictionary) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = biome["sky_top"]
	sky_mat.sky_horizon_color = biome["sky_horizon"]
	sky_mat.ground_horizon_color = biome["sky_horizon"]
	sky_mat.ground_bottom_color = Color(0.3, 0.55, 0.8)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = biome["fog"]
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-38), 0)
	sun.light_color = biome["sun"]
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	parent.add_child(sun)
