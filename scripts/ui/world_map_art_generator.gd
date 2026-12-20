class_name WorldMapArtGenerator
extends RefCounted
## Generates a parchment-styled illustrated fantasy map texture from the actual
## FirstFrontierWorld geography (-56..56 in X and Z) plus a dynamic exploration fog texture.

const MAP_EXTENT := 56.0
const TEX_SIZE := 512

static var _cached_map_tex: ImageTexture


static func get_asteria_map_texture() -> ImageTexture:
	if _cached_map_tex != null:
		return _cached_map_tex
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var col_parchment := Color(0.24, 0.27, 0.21)
	var col_meadow := Color(0.28, 0.36, 0.22)
	var col_fields := Color(0.34, 0.36, 0.21)
	var col_forest := Color(0.14, 0.24, 0.17)
	var col_mountain := Color(0.23, 0.22, 0.24)
	var col_river := Color(0.16, 0.39, 0.56)
	var col_shore := Color(0.30, 0.42, 0.44)
	var col_road := Color(0.49, 0.43, 0.31)
	var col_town := Color(0.42, 0.37, 0.29)
	var col_wall := Color(0.68, 0.58, 0.38)

	for y in TEX_SIZE:
		var wz := lerpf(-MAP_EXTENT, MAP_EXTENT, float(y) / float(TEX_SIZE - 1))
		for x in TEX_SIZE:
			var wx := lerpf(-MAP_EXTENT, MAP_EXTENT, float(x) / float(TEX_SIZE - 1))
			var v := Vector2(wx, wz)
			var n := sin(wx * 0.22) * cos(wz * 0.22) * 0.5 + sin((wx + wz) * 0.11) * 0.5
			var c := col_parchment.lerp(col_meadow, clampf(0.45 + n * 0.25, 0.0, 1.0))

			# Whispering Fields (East: X > 10, Z in -10..26)
			if wx > 8.0 and wz > -14.0 and wz < 30.0:
				var d_fields := v.distance_to(Vector2(20.0, 10.0))
				if d_fields < 22.0:
					c = c.lerp(col_fields, clampf(1.0 - d_fields / 22.0, 0.0, 0.85))

			# Beginner Meadow (South-West: -16, 20)
			var d_meadow := v.distance_to(Vector2(-16.0, 20.0))
			if d_meadow < 18.0:
				c = c.lerp(Color(0.32, 0.43, 0.24), clampf(1.0 - d_meadow / 18.0, 0.0, 0.78))

			# Forest Outskirts & Ancient Forest (West & North-West)
			var d_outskirts := v.distance_to(Vector2(-22.0, -10.0))
			var d_ancient := v.distance_to(Vector2(-14.0, -28.0))
			if d_outskirts < 18.0 or d_ancient < 20.0:
				var canopy := sin(wx * 0.85) * cos(wz * 0.85)
				var f_str := maxf(1.0 - d_outskirts / 18.0, 1.0 - d_ancient / 20.0)
				c = c.lerp(col_forest if canopy > -0.2 else col_forest.darkened(0.18), clampf(f_str * 0.9, 0.0, 0.92))

			# Northern Mountains & Forgotten Catacombs Ruins (North-West & North)
			if wz < -28.0 and wx < -14.0:
				var d_mtn := v.distance_to(Vector2(-28.0, -38.0))
				if d_mtn < 22.0:
					c = c.lerp(col_mountain, clampf(1.0 - d_mtn / 22.0, 0.0, 0.88))

			# Northern Frontier River (Z around -42 with gentle meander)
			var river_center := -42.0 + sin(wx * 0.14) * 2.2
			var dist_river := absf(wz - river_center)
			if dist_river < 3.6:
				c = col_shore if dist_river > 2.4 else col_river

			# Roads: N-S main road (X = 0), Town East-West road (Z = 0), Meadow path, Whispering Fields path
			var on_ns_road := absf(wx) < 2.1 and wz > -46.0 and wz < 38.0
			var on_ew_road := absf(wz) < 1.8 and wx > -24.0 and wx < 24.0
			var on_catacomb_path := absf((wx + 12.0) - (wz + 30.0) * 0.6) < 1.6 and wz < -22.0 and wz > -36.0
			if on_ns_road or on_ew_road or on_catacomb_path:
				c = col_road

			# Town of Asteria Cobblestone Plaza (-14..14)
			if absf(wx) <= 14.0 and absf(wz) <= 14.0:
				c = col_town
				if absf(wx) > 13.0 or absf(wz) > 13.0:
					c = col_wall
				elif v.length() < 3.2:
					c = Color(0.32, 0.56, 0.72) # Asteria Sanctuary Fountain

			# Subtle parchment vignette border
			var edge := maxf(absf(wx) / MAP_EXTENT, absf(wz) / MAP_EXTENT)
			if edge > 0.88:
				c = c.darkened(clampf((edge - 0.88) * 3.2, 0.0, 0.45))

			img.set_pixel(x, y, c)

	_cached_map_tex = ImageTexture.create_from_image(img)
	return _cached_map_tex


static func build_exploration_fog_texture(discovered_positions: Array[Vector3]) -> ImageTexture:
	var fog_sz := 128
	var img := Image.create(fog_sz, fog_sz, false, Image.FORMAT_RGBA8)
	for y in fog_sz:
		var wz := lerpf(-MAP_EXTENT, MAP_EXTENT, float(y) / float(fog_sz - 1))
		for x in fog_sz:
			var wx := lerpf(-MAP_EXTENT, MAP_EXTENT, float(x) / float(fog_sz - 1))
			var v := Vector2(wx, wz)
			# Town of Asteria is always visible
			var min_d := v.length() * 0.85
			for dp: Vector3 in discovered_positions:
				var d := v.distance_to(Vector2(dp.x, dp.z))
				if d < min_d:
					min_d = d
			var alpha := clampf((min_d - 16.0) / 10.0, 0.0, 0.72)
			img.set_pixel(x, y, Color(0.03, 0.04, 0.08, alpha))
	return ImageTexture.create_from_image(img)
