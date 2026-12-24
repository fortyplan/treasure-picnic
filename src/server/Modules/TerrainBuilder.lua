-- TerrainBuilder: 맵 정의(def)의 높이·재질 함수로 Roblox Terrain(지형)을 만든다 (기획서 v1.7, 4.3절)
--
--   def.TERRAIN = { minX, maxX, minZ, maxZ, minY, maxY }   지형을 만들 범위 (로컬 좌표, 4의 배수)
--   def.groundHeight(x, z)                                  땅 높이
--   def.terrainMaterial(x, z, height, slope)                재질 이름 ("Grass", "Sand" 등)
--   def.WATER_LEVEL                                         이 높이보다 낮은 땅 위는 물로 채운다
--
-- 4스터드 칸(복셀)마다 "얼마나 차 있는지(occupancy)"를 정해 매끈한 언덕을 만든다.
-- 맵마다 범위가 겹치지 않으므로 서로 지우지 않는다.

local TerrainBuilder = {}

-- 기간 한정 테마(크리스마스 에디션 등)가 땅 재질을 바꿀 때 쓰는 고리 (MapRegistry가 채운다, 4.9절)
--   surface(def, x, z, height, 재질 이름) → 바꿀 재질 이름 또는 nil
--   colors: 재질 이름 → 색
-- 이 모듈은 단위 테스트에서 game 없이 불러오므로 테마 모듈을 직접 require하지 않는다.
TerrainBuilder.theme =
	nil :: { surface: (any, number, number, number, string) -> string?, colors: { [string]: Color3 } }?

local RES = 4
local CHUNK = 32 -- 한 번에 쓰는 칸 수 (가로·세로)

-- 칸 [y0, y0+4) 안에서 표면이 y0 + s (0~4)에 오도록 하는 occupancy.
-- 아래 칸은 꽉 차 있고 위 칸은 비어 있다고 보고, 칸 중심 사이를 직선으로 잇는 방식에 맞춘 값
local function occupancyFor(s: number): number
	if s <= 0 then
		return 0
	elseif s >= 4 then
		return 1
	elseif s <= 2 then
		return 1 - 2 / (s + 2)
	else
		return 2 / (6 - s)
	end
end
TerrainBuilder.occupancyFor = occupancyFor

local materialCache: { [string]: Enum.Material } = {}
local function material(name: string): Enum.Material
	local m = materialCache[name]
	if not m then
		m = (Enum.Material :: any)[name]
		materialCache[name] = m
	end
	return m
end

-- 기본 물. 맵 정의에 def.WATER가 있으면 그 맵을 하는 동안 그 값으로 바꾼다 (과자 나라의 초콜릿 강)
TerrainBuilder.WATER = {
	WaterColor = Color3.fromRGB(60, 140, 170),
	WaterTransparency = 0.6,
	WaterWaveSize = 0.08,
	WaterWaveSpeed = 8,
	WaterReflectance = 0.35,
}

-- 물 모양은 Terrain 전체에 하나뿐이라, 맵을 고를 때마다 그 맵의 물로 바꾼다 (MapService.setMap)
function TerrainBuilder.applyWater(def)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end
	for key, value in TerrainBuilder.WATER do
		local override = def and def.WATER and def.WATER[key]
		pcall(function()
			(terrain :: any)[key] = if override ~= nil then override else value
		end)
	end
end

-- 지형 재질 색과 풀 흔들림. 재질 색은 모든 맵이 함께 쓴다 (def.TERRAIN_COLORS는 그 맵만 쓰는 재질)
local function styleTerrain(terrain: Terrain, def)
	pcall(function()
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(106, 168, 79))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(88, 145, 64))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(210, 182, 128)) -- 크림색 쪽지가 묻히지 않게 조금 진한 모래색
		terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(150, 118, 82))
		terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(196, 190, 178))
		terrain:SetMaterialColor(Enum.Material.WoodPlanks, Color3.fromRGB(170, 125, 80))
		for name, color in def.TERRAIN_COLORS or {} do
			terrain:SetMaterialColor((Enum.Material :: any)[name], color)
		end
		for name, color in TerrainBuilder.theme and TerrainBuilder.theme.colors or {} do
			terrain:SetMaterialColor((Enum.Material :: any)[name], color)
		end
	end)
	pcall(function()
		terrain.Decoration = true -- 풀잎이 바람에 흔들린다
	end)
end

-- 높이 격자 (테두리 한 칸 더) → 기울기 계산에 쓴다
local function heightGrid(def, x0: number, z0: number, nx: number, nz: number)
	local grid = {}
	for i = 0, nx + 1 do
		local column = {}
		local x = x0 + (i - 0.5) * RES
		for k = 0, nz + 1 do
			column[k] = def.groundHeight(x, z0 + (k - 0.5) * RES)
		end
		grid[i] = column
	end
	return grid
end

local function writeChunk(terrain: Terrain, def, x0: number, z0: number, nx: number, nz: number)
	local t = def.TERRAIN
	local ny = (t.maxY - t.minY) / RES
	local water = def.WATER_LEVEL or -math.huge
	local heights = heightGrid(def, x0, z0, nx, nz)
	local materials, occupancies = {}, {}
	local air, waterMat, ground = Enum.Material.Air, Enum.Material.Water, Enum.Material.Ground
	local theme = TerrainBuilder.theme
	for i = 1, nx do
		local mx, ox = {}, {}
		local x = x0 + (i - 0.5) * RES
		for j = 1, ny do
			mx[j], ox[j] = {}, {}
		end
		for k = 1, nz do
			local z = z0 + (k - 0.5) * RES
			local h = heights[i][k]
			local gx = (heights[i + 1][k] - heights[i - 1][k]) / (2 * RES)
			local gz = (heights[i][k + 1] - heights[i][k - 1]) / (2 * RES)
			local slope = math.sqrt(gx * gx + gz * gz)
			local surfaceName = def.terrainMaterial(x, z, h, slope)
			if theme and h >= water + 0.5 then
				surfaceName = theme.surface(def, x, z, h, surfaceName) or surfaceName
			end
			local surface = material(surfaceName)
			for j = 1, ny do
				local y0 = t.minY + (j - 1) * RES
				local solid = occupancyFor(h - y0)
				local m, o = air, 0
				if solid >= 1 then
					-- 겉에서 4스터드 안쪽까지는 겉 재질 (비탈이 자연스럽게 보이도록)
					m, o = if h - (y0 + RES) < RES then surface else ground, 1
				elseif solid > 0 and (h >= water or solid >= 0.5) then
					m, o = surface, solid
				elseif water > y0 then
					m, o = waterMat, occupancyFor(water - y0)
				end
				mx[j][k] = m
				ox[j][k] = o
			end
		end
		materials[i] = mx
		occupancies[i] = ox
	end
	local origin = def.ORIGIN
	local region =
		Region3.new(origin + Vector3.new(x0, t.minY, z0), origin + Vector3.new(x0 + nx * RES, t.maxY, z0 + nz * RES))
	terrain:WriteVoxels(region, RES, materials, occupancies)
end

-- def의 지형을 만든다. 성공하면 true
function TerrainBuilder.build(def): boolean
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain or not def.TERRAIN then
		return false
	end
	styleTerrain(terrain, def)
	local t = def.TERRAIN
	local ok, err = pcall(function()
		local x0 = t.minX
		while x0 < t.maxX do
			local nx = math.min(CHUNK, (t.maxX - x0) / RES)
			local z0 = t.minZ
			while z0 < t.maxZ do
				local nz = math.min(CHUNK, (t.maxZ - z0) / RES)
				writeChunk(terrain, def, x0, z0, nx, nz)
				z0 += nz * RES
			end
			x0 += nx * RES
			task.wait() -- 서버가 멈추지 않게 조금씩
		end
	end)
	if not ok then
		warn("[TerrainBuilder] " .. def.ID .. " 지형을 만들지 못했습니다: " .. tostring(err))
	end
	return ok
end

-- def의 지형 범위를 비운다 (맵을 새로 만들 때)
function TerrainBuilder.clear(def)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain or not def.TERRAIN then
		return
	end
	local t = def.TERRAIN
	pcall(function()
		local region = Region3.new(
			def.ORIGIN + Vector3.new(t.minX, t.minY, t.minZ),
			def.ORIGIN + Vector3.new(t.maxX, t.maxY, t.maxZ)
		)
		terrain:FillRegion(region, RES, Enum.Material.Air)
	end)
end

-- 지형 위 실제 땅 높이 (월드 좌표). 지형이 없으면 fallbackY
function TerrainBuilder.surfaceY(position: Vector3, fallbackY: number): number
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return fallbackY
	end
	local ok, hit = pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		params.IgnoreWater = true
		return workspace:Raycast(Vector3.new(position.X, fallbackY + 8, position.Z), Vector3.new(0, -20, 0), params)
	end)
	if ok and hit then
		return hit.Position.Y
	end
	return fallbackY
end

return TerrainBuilder
