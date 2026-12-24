--!strict
-- BeachLayout: 두 번째 맵 "햇살 해변"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 남쪽(+Z)에 출발선, 북쪽(-Z)이 바다.
-- MapLayout(소풍 공원)과 같은 형태를 갖춰서 SpawnPlan·LayoutBuilder·BotService가 그대로 쓴다.
--
-- v1.7 (기획서 4.3절): 440 x 440 크기의 진짜 지형(Roblox Terrain) 해변
--   * 북쪽은 진짜 물(바다), 완만하게 바다로 내려가는 모래사장, 줄지어 선 모래 언덕(풀),
--     바다로 뻗은 나무 부두, 서쪽 갯바위와 물웅덩이, 동쪽에서 바다로 흐르는 개울(나무 다리),
--     남쪽 잔디밭과 야자수 숲, 나무 데크 길

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local BeachLayout = {}

BeachLayout.ID = "SunnyBeach"
BeachLayout.NAME_KEY = "Map.SunnyBeach"
BeachLayout.ID_PREFIX = "SB"
BeachLayout.ORIGIN = Vector3.new(1200, 0, 0) -- 공원·대기실과 멀리 떨어진 곳 (4의 배수)
BeachLayout.SEED = 577
BeachLayout.LAYOUT_COUNT = 4
BeachLayout.PROPS_PER_LAYOUT = 56
BeachLayout.VERSION = 4

-- 시간대별 조명 보정 (MapService가 LightingPresets 위에 덮어쓴다).
-- 낮에는 넓은 모래사장이 빛을 받아 눈부시고 크림색 쪽지가 묻혀서 조금 어둡고 대비를 높게.
BeachLayout.LIGHTING = {
	Day = {
		lighting = {
			Brightness = 2.1,
			OutdoorAmbient = Color3.fromRGB(118, 118, 122),
			ExposureCompensation = -0.3,
		},
		colorCorrection = { Contrast = 0.12, Saturation = 0.12 },
	},
}

BeachLayout.HALF_SIZE = 220 -- 440 x 440 (북쪽 일부는 바다)
BeachLayout.START_LINE_Z = 190
BeachLayout.WATER_LEVEL = -1
BeachLayout.DRY_MARGIN = 0.25 -- 보물·소품은 수면보다 이만큼 높은 땅에만

-- 지형 범위: 북쪽은 수평선까지 바다
BeachLayout.TERRAIN = { minX = -300, maxX = 300, minZ = -480, maxZ = 300, minY = -16, maxY = 32 }

-- 구역 7개
BeachLayout.ZONES = {
	Pier = Vector3.new(-90, 0, -150), -- 나무 부두
	Lifeguard = Vector3.new(80, 0, -120), -- 안전요원 망루
	Dunes = Vector3.new(60, 0, -20), -- 모래 언덕
	Sandcastles = Vector3.new(-20, 0, -100), -- 모래성 마당
	Huts = Vector3.new(95, 0, 85), -- 알록달록 탈의실 오두막
	RockPool = Vector3.new(-170, 0, -115), -- 갯바위 웅덩이
	Palms = Vector3.new(-100, 0, 110), -- 야자수 숲과 매점
}
BeachLayout.ZONE_ORDER = { "Pier", "Lifeguard", "Dunes", "Sandcastles", "Huts", "RockPool", "Palms" }

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- 나무 데크 길
BeachLayout.PATHS = {
	{ name = "Main", width = 7, material = "WoodPlanks", points = { v(0, 232), v(0, -70) } },
	{ name = "West", width = 6, material = "WoodPlanks", points = { v(0, 60), v(-60, 50), v(-90, 10), v(-90, -126) } },
	{
		name = "East",
		width = 6,
		material = "WoodPlanks",
		points = { v(0, 60), v(60, 68), v(125, 70), v(150, 85), v(232, 85) },
	},
	{ name = "Rocks", width = 5, material = "WoodPlanks", points = { v(-90, 10), v(-140, -50), v(-158, -92) } },
	{ name = "Palms", width = 5, material = "WoodPlanks", points = { v(0, 140), v(-60, 125), v(-100, 110) } },
}

-- 모래 언덕: 중심, 반지름, 높이 (길이 지나가는 곳은 낮아져 길이 난다)
BeachLayout.DUNES = {
	{ center = v(-150, -25), radius = 30, height = 7 },
	{ center = v(-110, -48), radius = 22, height = 6 },
	{ center = v(-45, -20), radius = 24, height = 7 },
	{ center = v(45, -30), radius = 26, height = 9 },
	{ center = v(82, -5), radius = 22, height = 7 },
	{ center = v(125, -35), radius = 24, height = 6 },
	{ center = v(190, -20), radius = 26, height = 8 },
	{ center = v(22, 12), radius = 16, height = 5 },
	{ center = v(-190, 12), radius = 22, height = 6 },
}

-- 부두 (구역 중심 기준). 남쪽 끝 경사로로 올라간다
BeachLayout.PIER_X = -90
BeachLayout.PIER_SOUTH_Z = -132 -- 모래 위 시작
BeachLayout.PIER_NORTH_Z = -206 -- 바다 쪽 끝
BeachLayout.PIER_WIDTH = 12
BeachLayout.PIER_DECK_TOP = 2.5
BeachLayout.PIER_CRATES = { v(-4, -175), v(4, -190), v(-4, -200) } -- 데크 위 나무 상자 (로컬)

-- 망루
BeachLayout.TOWER_HALF = 4 -- 기둥 사이 절반 거리
BeachLayout.TOWER_HEIGHT = 9

-- 모래성 5개 (구역 중심 기준)
BeachLayout.CASTLES = {
	Vector3.new(-12, 0, -8),
	Vector3.new(6, 0, -12),
	Vector3.new(-4, 0, 10),
	Vector3.new(14, 0, 6),
	Vector3.new(-18, 0, 12),
}

-- 오두막 4채 (구역 중심 기준, x 방향으로 한 줄)
BeachLayout.HUTS = { Vector3.new(-18, 0, 0), Vector3.new(-6, 0, 0), Vector3.new(6, 0, 0), Vector3.new(18, 0, 0) }
BeachLayout.HUT_SIZE = Vector3.new(8, 9, 8)

-- 갯바위 물웅덩이 (지형을 파서 바닷물이 고이게)
BeachLayout.ROCK_SHELF_RADIUS = 30
BeachLayout.ROCK_SHELF_HEIGHT = 1.4
BeachLayout.POOLS = {
	{ center = v(-166, -122), radius = 7 },
	{ center = v(-182, -106), radius = 5 },
	{ center = v(-156, -138), radius = 6 },
}
BeachLayout.HEADLANDS = {
	{ center = v(-218, -150), radius = 46, height = 12 },
	{ center = v(-196, -188), radius = 24, height = 7 },
	{ center = v(-240, -95), radius = 30, height = 9 },
}

-- 매점 (야자수 숲)
BeachLayout.KIOSK = v(-100, 110)

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------

-- 바닷가 선 (이 선에서 땅 높이 = 수면)
function BeachLayout.shoreZ(x: number): number
	return -150 + 7 * math.sin(x / 38) + 4 * math.sin(x / 17 + 1)
end

-- 개울 가운데 선 (남쪽에서 바다로)
function BeachLayout.creekX(z: number): number
	return 165 + 14 * math.sin(z / 35)
end
local CREEK_BED, CREEK_HALF, CREEK_BANK = -1.6, 5, 11

local function creekDistance(x: number, z: number): number
	local slope = 14 / 35 * math.cos(z / 35)
	return math.abs(x - BeachLayout.creekX(z)) / math.sqrt(1 + slope * slope)
end
BeachLayout.creekDistance = creekDistance

local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, BeachLayout.PATHS)
end
BeachLayout.pathDistance = pathDistance

local PADS = {
	{ center = v(0, 195), radius = 40, height = 0 }, -- 출발선
	{ center = BeachLayout.ZONES.Huts, radius = 30, height = 0 },
	{ center = BeachLayout.KIOSK, radius = 14, height = 0 },
	{ center = BeachLayout.ZONES.Sandcastles, radius = 22 },
	{ center = BeachLayout.ZONES.Lifeguard, radius = 12 },
}

-- 모래사장 + 바다 바닥 (언덕 없음)
local function beachProfile(x: number, z: number): number
	local shore = BeachLayout.shoreZ(x)
	if z < shore then
		return math.max(-12, BeachLayout.WATER_LEVEL - (shore - z) * 0.15)
	end
	local back = 20
	if z >= back then
		return 0
	end
	return BeachLayout.WATER_LEVEL * (1 - math.sqrt((z - shore) / (back - shore)))
end

local function landHeight(x: number, z: number): number
	local p = Vector3.new(x, 0, z)
	local pathMask = smoothstep(5, 16, pathDistance(x, z))
	local h = beachProfile(x, z)
	if z > 20 then
		h += 0.5 * math.sin(x / 29) * math.cos(z / 23) * pathMask
	end
	local dunes = 0
	for _, dune in BeachLayout.DUNES do
		dunes += bump((p - dune.center).Magnitude, dune.radius, dune.height)
	end
	h += dunes * pathMask
	for _, rock in BeachLayout.HEADLANDS do
		h += bump((p - rock.center).Magnitude, rock.radius, rock.height)
	end
	-- 바깥 둔덕 (바다 쪽인 북쪽은 없음)
	-- 바깥 둔덕: 남쪽과 동서쪽 잔디밭 뒤에만. 모래사장과 바다는 옆으로 계속 이어진다
	local e = math.max(math.abs(x), z) - BeachLayout.HALF_SIZE
	if e > 6 then
		h += 14 * smoothstep(6, 55, e) * smoothstep(-10, 40, z)
	end
	h = TerrainShape.applyPads(x, z, h, PADS, beachProfile)
	-- 갯바위 바닥(평평한 바위판) + 물웅덩이
	local shelf = (p - BeachLayout.ZONES.RockPool).Magnitude
	local R = BeachLayout.ROCK_SHELF_RADIUS
	if shelf < R + 10 then
		h = lerp(h, math.max(h, BeachLayout.ROCK_SHELF_HEIGHT), smoothstep(R + 10, R, shelf))
	end
	for _, pool in BeachLayout.POOLS do
		local d = (p - pool.center).Magnitude
		if d < pool.radius then
			h = lerp(-2.2, h, smoothstep(pool.radius * 0.55, pool.radius, d))
		end
	end
	return h
end

function BeachLayout.groundHeight(x: number, z: number): number
	local h = landHeight(x, z)
	local w = creekDistance(x, z)
	if w < CREEK_BANK then
		local bed = if w < CREEK_HALF then CREEK_BED - 1.6 * (1 - (w / CREEK_HALF) ^ 2) else CREEK_BED
		h = math.min(h, lerp(bed, h, smoothstep(CREEK_HALF, CREEK_BANK, w)))
	end
	return h
end

function BeachLayout.isWater(x: number, z: number): boolean
	return BeachLayout.groundHeight(x, z) < BeachLayout.WATER_LEVEL + 0.1
end

local function inRocks(x: number, z: number): boolean
	local p = Vector3.new(x, 0, z)
	for _, rock in BeachLayout.HEADLANDS do
		if bump((p - rock.center).Magnitude, rock.radius, rock.height) > 1.2 then
			return true
		end
	end
	return false
end

function BeachLayout.terrainMaterial(x: number, z: number, h: number, slope: number): string
	local p = Vector3.new(x, 0, z)
	if inRocks(x, z) or slope > 1.1 then
		return "Rock"
	end
	if (p - BeachLayout.ZONES.RockPool).Magnitude < BeachLayout.ROCK_SHELF_RADIUS then
		return if h < BeachLayout.WATER_LEVEL + 0.3 then "Sand" else "Slate"
	end
	if h < BeachLayout.WATER_LEVEL + 0.5 then
		return "Sand" -- 젖은 모래·물 밑
	end
	for _, path in BeachLayout.PATHS do
		if TerrainShape.polylineDistance(x, z, path.points) < path.width / 2 then
			return path.material
		end
	end
	-- 모래 언덕 뒤(남쪽)는 잔디밭. 경계선은 구불구불하게
	if z > 40 + 12 * math.sin(x / 27) then
		if math.sin(x / 21) * math.cos(z / 17) > 0.45 and z < 120 then
			return "Sand"
		end
		return if math.max(math.abs(x), z) > BeachLayout.HALF_SIZE + 8 then "LeafyGrass" else "Grass"
	end
	return "Sand"
end

---------------------------------------------------------------------------
-- 다리: 개울을 건너는 나무 다리 (동서 방향)
---------------------------------------------------------------------------
local function spanAlongX(x: number, z: number, dir: number): number
	local d = 0
	while d < 60 and BeachLayout.groundHeight(x + dir * d, z) < -0.25 do
		d += 1
	end
	return d + 3
end

local function creekBridge()
	local z = 85
	local x = BeachLayout.creekX(z)
	local west, east = spanAlongX(x, z, -1), spanAlongX(x, z, 1)
	return {
		id = "CreekBridge",
		center = Vector3.new(x + (east - west) / 2, 0, z),
		length = west + east,
		width = 7,
		deckTop = 1.4,
		style = "Wood",
		yaw = math.pi / 2, -- 길이 방향을 X축으로
	}
end
BeachLayout.BRIDGES = { creekBridge() }

-- 밤에 켜지는 횃불 (데크 길 옆)
function BeachLayout.lampSpots(): { Vector3 }
	return {
		v(6, 160),
		v(-6, 110),
		v(6, 40),
		v(-6, -40),
		v(-84, -20),
		v(-96, -100),
		v(40, 74),
		v(130, 91),
		v(-55, 133),
		v(-128, -48),
	}
end

function BeachLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Pier", math.huge
	for _, name in BeachLayout.ZONE_ORDER do
		local c = BeachLayout.ZONES[name]
		local d = (Vector3.new(position.X, 0, position.Z) - c).Magnitude
		if d < bestDist then
			best, bestDist = name, d
		end
	end
	return best
end

---------------------------------------------------------------------------
-- 소품을 둘 수 없는 곳
---------------------------------------------------------------------------
local function near(x: number, z: number, center: Vector3, radius: number): boolean
	local dx, dz = x - center.X, z - center.Z
	return dx * dx + dz * dz < radius * radius
end

local function inBox(x: number, z: number, center: Vector3, hx: number, hz: number): boolean
	return math.abs(x - center.X) < hx and math.abs(z - center.Z) < hz
end

local function isDry(x: number, z: number): boolean
	return BeachLayout.groundHeight(x, z) > BeachLayout.WATER_LEVEL + BeachLayout.DRY_MARGIN
end
BeachLayout.isDry = isDry

local function isBlockedBase(x: number, z: number): boolean
	if not isDry(x, z) or creekDistance(x, z) < 13 then
		return true
	end
	if z < BeachLayout.shoreZ(x) + 14 then
		return true -- 물가 바로 앞
	end
	if pathDistance(x, z) < 5 then
		return true
	end
	if z > 160 and math.abs(x) < 40 then
		return true
	end
	local Z = BeachLayout.ZONES
	if inBox(x, z, Z.Pier, 14, 30) or inBox(x, z, Z.Lifeguard, 14, 12) or inBox(x, z, Z.Huts, 28, 12) then
		return true
	end
	if near(x, z, Z.Sandcastles, 26) or near(x, z, Z.RockPool, BeachLayout.ROCK_SHELF_RADIUS + 4) then
		return true
	end
	if near(x, z, BeachLayout.KIOSK, 14) or inRocks(x, z) then
		return true
	end
	for _, lamp in BeachLayout.lampSpots() do
		if near(x, z, lamp, 5) then
			return true
		end
	end
	if TerrainShape.slope(BeachLayout.groundHeight, x, z) > 0.6 then
		return true
	end
	return false
end

-- 장식 야자수 (고정)
local sceneryCache: { { position: Vector3, scale: number, inside: boolean } }? = nil
local GROVES = {
	{ center = v(-100, 110), radius = 45, count = 14 },
	{ center = v(165, 150), radius = 32, count = 7 },
	{ center = v(-185, 165), radius = 26, count = 6 },
	{ center = v(45, 135), radius = 22, count = 5 },
	{ center = v(-185, 40), radius = 22, count = 4 },
	{ center = v(195, 40), radius = 18, count = 3 },
}
function BeachLayout.sceneryTrees()
	if sceneryCache then
		return sceneryCache
	end
	local rng = TerrainShape.rng(BeachLayout.SEED * 31 + 7)
	local list = {}
	local function farFromOthers(p: Vector3, gap: number): boolean
		for _, t in list do
			if (t.position - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	local edge = BeachLayout.HALF_SIZE - 6
	for _, grove in GROVES do
		local placed, tries = 0, 0
		while placed < grove.count and tries < grove.count * 30 do
			tries += 1
			local a, r = rng.range(0, math.pi * 2), grove.radius * math.sqrt(rng.next())
			local x, z = grove.center.X + math.cos(a) * r, grove.center.Z + math.sin(a) * r
			local p = Vector3.new(x, 0, z)
			if math.abs(x) < edge and math.abs(z) < edge and not isBlockedBase(x, z) and farFromOthers(p, 10) then
				table.insert(list, { position = p, scale = rng.range(1.0, 1.4), inside = true })
				placed += 1
			end
		end
	end
	-- 울타리 밖 야자수 (서·동·남쪽)
	local half = BeachLayout.HALF_SIZE
	for _, offset in { 14, 34 } do
		local d = -half - offset
		while d <= half + offset do
			for _, p in { v(-half - offset, d), v(half + offset, d), v(d, half + offset) } do
				local at = p + Vector3.new(rng.range(-5, 5), 0, rng.range(-5, 5))
				local behindStart = math.abs(at.X) < 30 and at.Z > 0
				if isDry(at.X, at.Z) and creekDistance(at.X, at.Z) > 13 and not behindStart then
					if at.Z > BeachLayout.shoreZ(at.X) + 30 and not inRocks(at.X, at.Z) then
						table.insert(list, { position = at, scale = rng.range(1.1, 1.5), inside = false })
					end
				end
			end
			d += 22
		end
	end
	sceneryCache = list
	return list
end

function BeachLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = BeachLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	if isBlockedBase(x, z) then
		return true
	end
	for _, t in BeachLayout.sceneryTrees() do
		if t.inside and near(x, z, t.position, 8) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (기획서 v1.6, 4.7절). 로컬 좌표. 북쪽(-Z)이 바다.
---------------------------------------------------------------------------
local SC = BeachLayout.ZONES.Sandcastles
BeachLayout.NPCS = {
	{ id = "SB_Lifeguard", role = "Lifeguard", position = v(68, -121), lookAt = v(68, -200) },
	{ id = "SB_Kid", role = "Kid", position = SC + v(0, -3), lookAt = SC + v(2, 2) },
	{ id = "SB_Mom", role = "Mom", position = SC + v(10, -3), lookAt = SC + v(0, -3) },
	{ id = "SB_Beachgoer1", role = "Beachgoer", position = v(95, 96), lookAt = v(95, 130) },
	{ id = "SB_Beachgoer2", role = "Beachgoer", position = v(-152, -100), lookAt = v(-170, -115) },
}

-- 소품 배치에 쓰는 해변 소품
BeachLayout.PROP_KINDS = {
	"Palm",
	"Palm",
	"Umbrella",
	"Chair",
	"Rock",
	"Rock",
	"Rock",
	"Bucket",
	"Bucket",
	"Crate",
	"Crate",
	"Cooler",
	"Cooler",
}

-- 소품 종류별 쪽지 숨길 자리 (MapLayout.PROP_SPOTS와 같은 형식)
BeachLayout.PROP_SPOTS = {
	Palm = {
		{
			pose = "Wedge", -- 야자나무 줄기 틈에 끼움
			offset = Vector3.new(1.0, 2.6, 0),
			yawOffset = math.pi / 2,
			approach = Vector3.new(2.8, 0, 0),
			spot = "PalmTrunk",
		},
		{ pose = "Ground", offset = Vector3.new(-2.4, 0, 0), spot = "Palm" }, -- 밑동
	},
	Umbrella = {
		{ pose = "Ground", offset = Vector3.new(-1.8, 0, 0.6), spot = "Umbrella" }, -- 파라솔 아래 수건 위
	},
	Chair = {
		{
			pose = "Seat",
			offset = Vector3.new(0.1, 1.47, -0.5),
			approach = Vector3.new(0, 0, -3.2),
			spot = "ChairSeat",
			unscaled = true,
		},
		{ pose = "Ground", offset = Vector3.new(3, 0, 0), spot = "Chair", unscaled = true },
	},
	-- 뒤져 보는 소품 (4.10절): 돋보기가 뜨고, 찾아보기 전에는 쪽지가 있는지 알 수 없다
	Rock = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(-0.1, 2.3, 1.2),
			approach = Vector3.new(4.2, 0, 0.8),
			spot = "RockUnder",
		},
	},
	Bucket = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 1.6, 0),
			approach = Vector3.new(2.6, 0, 0),
			spot = "BucketIn",
		},
	},
	Crate = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.1, 0),
			approach = Vector3.new(0, 0, -3),
			spot = "CrateIn",
			unscaled = true,
		},
	},
	Cooler = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 1.8, 0),
			approach = Vector3.new(0, 0, -2.8),
			spot = "CoolerIn",
			unscaled = true,
		},
	},
}

---------------------------------------------------------------------------
-- 고정 구조 주변 보물 후보 지점
---------------------------------------------------------------------------
function BeachLayout.fixedPoints(add, onGround, polar)
	local Z = BeachLayout.ZONES
	local function addIfDry(zone: string?, x: number, z: number, spot: string?)
		if isDry(x, z) and pathDistance(x, z) > 1 then
			local p = onGround(x, z)
			add(zone or BeachLayout.nearestZone(p), p, spot)
		end
	end

	-- 부두: 데크 위 나무 상자 옆 (파트 위 지점), 부두 입구 양옆 모래
	local deckY = BeachLayout.PIER_DECK_TOP + 0.35
	for _, crate in BeachLayout.PIER_CRATES do
		local side = if crate.X < 0 then 2.6 else -2.6
		add("Pier", Vector3.new(BeachLayout.PIER_X + crate.X + side, deckY, crate.Z), "Crate", true)
	end
	add("Pier", Vector3.new(BeachLayout.PIER_X, deckY, BeachLayout.PIER_NORTH_Z + 3), "Crate", true) -- 부두 끝
	for _, dz in { 4, 12 } do
		for _, side in { -1, 1 } do
			addIfDry("Pier", BeachLayout.PIER_X + side * 9, BeachLayout.PIER_SOUTH_Z + dz)
		end
	end

	-- 망루: 아래, 기둥 옆, 사다리 옆
	local t = Z.Lifeguard
	local h = BeachLayout.TOWER_HALF
	addIfDry("Lifeguard", t.X, t.Z)
	addIfDry("Lifeguard", t.X - h - 1.5, t.Z - h - 1.5)
	addIfDry("Lifeguard", t.X + h + 1.5, t.Z - h - 1.5)
	addIfDry("Lifeguard", t.X + h + 1.5, t.Z + h + 1.5)
	addIfDry("Lifeguard", t.X - 2.5, t.Z + h + 3)
	addIfDry("Lifeguard", t.X + 9, t.Z + 2) -- 구명 부표 옆

	-- 모래 언덕: 꼭대기, 중턱
	for i, dune in BeachLayout.DUNES do
		local c = dune.center
		if pathDistance(c.X, c.Z) > 6 then
			addIfDry(nil, c.X, c.Z, "Dune")
		end
		for k = 1, 2 do
			local a = math.rad(k * 180 + i * 40)
			local x, z = c.X + math.cos(a) * dune.radius * 0.5, c.Z + math.sin(a) * dune.radius * 0.5
			if pathDistance(x, z) > 6 and creekDistance(x, z) > 13 then
				addIfDry(nil, x, z, "Dune")
			end
		end
	end

	-- 모래성: 성마다 양옆
	for _, castle in BeachLayout.CASTLES do
		local c = Z.Sandcastles + castle
		addIfDry("Sandcastles", c.X + 4, c.Z + 1)
		addIfDry("Sandcastles", c.X - 3, c.Z - 3.5)
	end
	addIfDry("Sandcastles", Z.Sandcastles.X + 2, Z.Sandcastles.Z + 2) -- 마당 가운데 삽 옆

	-- 오두막: 앞, 사이, 뒤
	for i, hut in BeachLayout.HUTS do
		local c = Z.Huts + hut
		addIfDry("Huts", c.X, c.Z + 6.5) -- 문 앞
		if i < #BeachLayout.HUTS then
			addIfDry("Huts", c.X + 6, c.Z) -- 오두막 사이 틈
		end
	end
	addIfDry("Huts", Z.Huts.X - 24, Z.Huts.Z - 6)
	addIfDry("Huts", Z.Huts.X + 24, Z.Huts.Z - 6)

	-- 갯바위: 물웅덩이 둘레
	for _, pool in BeachLayout.POOLS do
		local count = math.floor(pool.radius - 1)
		for k = 1, count do
			local a = math.rad(k * 360 / count + pool.radius * 10)
			local x, z =
				pool.center.X + math.cos(a) * (pool.radius + 2.5), pool.center.Z + math.sin(a) * (pool.radius + 2.5)
			local inOther = false
			for _, other in BeachLayout.POOLS do
				if near(x, z, other.center, other.radius + 1) then
					inOther = true
				end
			end
			if not inOther then
				addIfDry("RockPool", x, z, "Rock")
			end
		end
	end

	-- 개울 다리 양 끝
	for _, bridge in BeachLayout.BRIDGES do
		for _, dx in { -1, 1 } do
			for _, side in { -1, 1 } do
				addIfDry(nil, bridge.center.X + dx * (bridge.length / 2 + 2), bridge.center.Z + side * 6, "Bridge")
			end
		end
	end

	-- 매점: 앞, 옆, 뒤
	local k = BeachLayout.KIOSK
	addIfDry("Palms", k.X - 7, k.Z + 2, "Kiosk")
	addIfDry("Palms", k.X + 7, k.Z - 2, "Kiosk")
	addIfDry("Palms", k.X + 2, k.Z - 7, "Kiosk")
	addIfDry("Palms", k.X - 3, k.Z + 8, "Kiosk")

	-- 횃불 아래
	for _, lamp in BeachLayout.lampSpots() do
		local p = onGround(lamp.X + 1.5, lamp.Z + 1.5)
		add(BeachLayout.nearestZone(p), p, "Torch")
	end

	-- 야자수 숲 밑동
	local n = 0
	for i, tree in BeachLayout.sceneryTrees() do
		if tree.inside and i % 2 == 1 then
			local a = math.rad(i * 67)
			local x, z = tree.position.X + math.cos(a) * 2.6, tree.position.Z + math.sin(a) * 2.6
			if not isBlockedBase(x, z) then
				addIfDry(nil, x, z, "Palm")
				n += 1
			end
		end
		if n >= 12 then
			break
		end
	end
end

return BeachLayout
