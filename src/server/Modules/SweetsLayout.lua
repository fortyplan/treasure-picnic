--!strict
-- SweetsLayout: 네 번째 맵 "과자 나라"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 남쪽(+Z)에 출발선과 지팡이 사탕 문, 가운데에 과자 집, 북쪽(-Z) 끝에 왕케이크.
-- MapLayout·BeachLayout·DreamLayout과 같은 형태라 SpawnPlan·LayoutBuilder·BotService가 그대로 쓴다.
--
-- 기획서 v1.23 (4.3절): 440 x 440, 헨젤과 그레텔의 과자 집처럼 온통 과자와 사탕인 나라
--   * 지팡이 사탕 문 → 쿠키 길 → 안에 들어갈 수 있는 과자 집 → 왕케이크
--   * 서북쪽 막대사탕 숲, 동북쪽 초콜릿 폭포, 동쪽 아이스크림 언덕, 서쪽 솜사탕 숲,
--     서남쪽 도넛 마당, 동남쪽 젤리 곰 마당
--   * 초콜릿 강(진짜 물 지형, 색만 초콜릿)이 폭포에서 호수까지 흐르고 웨하스 다리 2개로 건넌다
--   * 땅은 딸기·민트·포도·복숭아 크림색으로 알록달록하되, 크림색 쪽지가 보이도록 한 단계 진한 색만 쓴다

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local SweetsLayout = {}

SweetsLayout.ID = "SweetsLand"
SweetsLayout.NAME_KEY = "Map.SweetsLand"
SweetsLayout.ID_PREFIX = "SL"
SweetsLayout.ORIGIN = Vector3.new(0, 0, 1200) -- 공원(0)·대기실(z 450)·해변·놀이공원·시상대와 멀리 (4의 배수)
SweetsLayout.SEED = 1225
SweetsLayout.LAYOUT_COUNT = 4
SweetsLayout.PROPS_PER_LAYOUT = 56
SweetsLayout.VERSION = 1

SweetsLayout.HALF_SIZE = 220 -- 440 x 440
SweetsLayout.START_LINE_Z = 190
SweetsLayout.WATER_LEVEL = -1
SweetsLayout.DRY_MARGIN = 0.25

SweetsLayout.TERRAIN = { minX = -300, maxX = 300, minZ = -300, maxZ = 300, minY = -12, maxY = 36 }

-- 이 맵에서만 쓰는 지형 재질과 색 (Terrain 재질 색은 모든 맵이 함께 쓰므로, 다른 맵이 안 쓰는 재질만 고른다)
SweetsLayout.TERRAIN_COLORS = {
	Limestone = Color3.fromRGB(232, 128, 160), -- 딸기 크림
	Concrete = Color3.fromRGB(112, 194, 156), -- 민트 크림
	Salt = Color3.fromRGB(166, 138, 214), -- 포도 크림
	Basalt = Color3.fromRGB(240, 160, 108), -- 복숭아 크림
	Sandstone = Color3.fromRGB(196, 138, 82), -- 쿠키
	Asphalt = Color3.fromRGB(116, 72, 48), -- 초콜릿
}

-- 이 맵을 하는 동안의 물 (초콜릿 강). MapService가 맵을 고를 때 바꾼다
SweetsLayout.WATER = {
	WaterColor = Color3.fromRGB(98, 54, 30),
	WaterTransparency = 0,
	WaterReflectance = 0.08,
	WaterWaveSize = 0.05,
	WaterWaveSpeed = 5,
}

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- 구역 8개
SweetsLayout.ZONES = {
	House = v(0, -35), -- 과자 집
	Cake = v(0, -172), -- 왕케이크
	Lollipops = v(-135, -115), -- 막대사탕 숲
	Falls = v(120, -135), -- 초콜릿 폭포
	IceCream = v(168, 0), -- 아이스크림 언덕
	Cotton = v(-155, 30), -- 솜사탕 숲
	Donuts = v(-125, 145), -- 도넛 마당
	Gummies = v(140, 150), -- 젤리 곰 마당
}
SweetsLayout.ZONE_ORDER = { "House", "Cake", "Lollipops", "Falls", "IceCream", "Cotton", "Donuts", "Gummies" }

local Z = SweetsLayout.ZONES

-- 길: 큰길은 쿠키, 샛길은 초콜릿
SweetsLayout.PATHS = {
	{ name = "Main", width = 10, material = "Sandstone", points = { v(0, 232), v(0, -19) } },
	{ name = "North", width = 9, material = "Sandstone", points = { v(0, -51), v(0, -142) } },
	{ name = "Cross", width = 7, material = "Asphalt", points = { v(-150, 10), v(165, 10) } },
	{
		name = "Ring",
		width = 7,
		material = "Asphalt",
		points = { v(-45, 10), v(-45, -78), v(150, -78), v(165, 10), v(172, 80), v(150, 122) },
	},
	{ name = "Lollipops", width = 6, material = "Asphalt", points = { v(-45, -78), v(-122, -100) } },
	{ name = "Falls", width = 6, material = "Asphalt", points = { v(66, -78), v(84, -122) } },
	{ name = "Donuts", width = 6, material = "Asphalt", points = { v(0, 118), v(-106, 134) } },
	{ name = "Gummies", width = 6, material = "Asphalt", points = { v(0, 118), v(60, 130), v(124, 138) } },
	{ name = "Cotton", width = 6, material = "Asphalt", points = { v(-150, 10), v(-172, 60), v(-138, 122) } },
}

-- 평평한 광장: 중심, 반지름, 재질
SweetsLayout.PLAZAS = {
	{ center = Z.House, radius = 32, material = "Basalt" },
	{ center = v(0, -168), radius = 32, material = "Limestone" },
	{ center = v(0, 160), radius = 18, material = "Sandstone" },
}

-- 과자 집: X 폭, 벽 높이, Z 깊이. 앞문(남쪽)과 뒷문(북쪽)이 열려 있다
SweetsLayout.HOUSE_SIZE = Vector3.new(38, 13, 28)
SweetsLayout.HOUSE_WALL = 1.4
SweetsLayout.HOUSE_DOOR = 8 -- 문 폭
SweetsLayout.HOUSE_FLOOR = 0.4 -- 바닥 윗면 높이
-- 집 안 가구 (집 가운데 기준): 화덕, 식탁, 침대, 사탕 항아리 선반
SweetsLayout.OVEN = v(-14, -9.5)
SweetsLayout.TABLE = v(10, 1)
SweetsLayout.BED = v(-13.5, 7)
SweetsLayout.SHELF = v(12, -11.6)

-- 왕케이크 3단: 반지름, 높이
SweetsLayout.CAKE_TIERS = { { 19, 8 }, { 13, 7 }, { 7.5, 6 } }

-- 초콜릿 강과 못
SweetsLayout.POOL = { center = v(125, -138), radius = 21 }
SweetsLayout.LAKE = { center = v(92, 88), radius = 20 }
SweetsLayout.RIVER = { v(125, -138), v(110, -110), v(98, -78), v(92, -45), v(98, 10), v(104, 42), v(92, 88) }
SweetsLayout.FALLS = v(128, -164) -- 폭포 절벽 가운데

-- 웨하스 다리 (길이 방향이 X축이 되게 90도 돌린다)
SweetsLayout.BRIDGES = {
	{
		id = "WaferBridgeSouth",
		center = v(98, 10),
		length = 36,
		width = 9,
		deckTop = 1.6,
		style = "Wood",
		yaw = math.pi / 2,
	},
	{
		id = "WaferBridgeNorth",
		center = v(98, -78),
		length = 38,
		width = 9,
		deckTop = 1.6,
		style = "Wood",
		yaw = math.pi / 2,
	},
}

-- 둥근 구조물: 중심, 반지름. 나무·소품·쪽지는 이 안에 두지 않는다
SweetsLayout.CONES = { v(188, -22), v(190, 24), v(146, -34) } -- 큰 아이스크림
SweetsLayout.POPSICLES = { v(150, 36), v(186, 52), v(140, -8) }
SweetsLayout.COTTON_CART = v(-150, 34)
SweetsLayout.DONUT_ARCHES = { v(-122, 160), v(-160, 140) } -- 서 있는 도넛 (구멍으로 지나갈 수 있다)
SweetsLayout.DONUT_FLATS = { v(-98, 158), v(-140, 176), v(-92, 118) }
SweetsLayout.MACARONS = { v(-140, 134), v(-108, 180), v(-168, 170) }
SweetsLayout.BEARS = { v(140, 166), v(116, 160), v(168, 156), v(124, 188), v(160, 186) }
SweetsLayout.JELLY_CUBES = { v(100, 140 + 34), v(186, 140), v(186, 178) }

local ROUND: { { center: Vector3, radius: number } } = {}
local function round(list: { Vector3 }, radius: number)
	for _, c in list do
		table.insert(ROUND, { center = c, radius = radius })
	end
end
round(SweetsLayout.CONES, 6)
round(SweetsLayout.POPSICLES, 3.5)
round({ SweetsLayout.COTTON_CART }, 5)
round(SweetsLayout.DONUT_FLATS, 6.5)
round(SweetsLayout.MACARONS, 5)
round(SweetsLayout.BEARS, 5.5)
round(SweetsLayout.JELLY_CUBES, 4.5)
round({ Z.Cake }, SweetsLayout.CAKE_TIERS[1][1] + 1.5)

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------
local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, SweetsLayout.PATHS)
end
SweetsLayout.pathDistance = pathDistance

-- 강·못의 가장자리까지 거리 (음수 = 안쪽)
local function chocolateDistance(x: number, z: number): number
	local d = TerrainShape.polylineDistance(x, z, SweetsLayout.RIVER) - 7
	for _, pond in { SweetsLayout.POOL, SweetsLayout.LAKE } do
		local dx, dz = x - pond.center.X, z - pond.center.Z
		d = math.min(d, math.sqrt(dx * dx + dz * dz) - pond.radius)
	end
	return d
end
SweetsLayout.chocolateDistance = chocolateDistance

local MOUNTAIN = { center = v(135, -196), radius = 52, height = 26 }
local HILLS = {
	MOUNTAIN,
	{ center = v(-190, -185), radius = 50, height = 10 },
	{ center = v(200, -90), radius = 34, height = 6 },
	{ center = v(-200, 100), radius = 32, height = 6 },
	{ center = v(-60, 60), radius = 30, height = 3 },
	{ center = v(45, 60), radius = 26, height = 2.5 },
}

local PADS = {
	{ center = v(0, 195), radius = 40, height = 0 }, -- 출발선
	{ center = Z.House, radius = 32, height = 0 },
	{ center = v(0, -168), radius = 32, height = 0 },
	{ center = v(-122, 160), radius = 14, height = 0 },
	{ center = v(-160, 140), radius = 14, height = 0 },
}

local function rawHeight(_x: number, _z: number): number
	return 0
end

function SweetsLayout.groundHeight(x: number, z: number): number
	local p = Vector3.new(x, 0, z)
	-- 크림처럼 완만한 굴곡 (길에서는 평평)
	local h = 0.8 * math.sin(x / 21) * math.cos(z / 24) * smoothstep(3, 14, pathDistance(x, z))
	for _, hill in HILLS do
		h += bump((p - hill.center).Magnitude, hill.radius, hill.height)
	end
	local e = math.max(math.abs(x), math.abs(z)) - SweetsLayout.HALF_SIZE
	if e > 6 then
		h = math.max(h, lerp(h, 14, smoothstep(6, 55, e)))
	end
	h = TerrainShape.applyPads(x, z, h, PADS, rawHeight)
	local d = chocolateDistance(x, z)
	if d < 8 then
		h = lerp(-4.5, h, smoothstep(-5, 5, d))
	end
	return h
end

function SweetsLayout.isWater(x: number, z: number): boolean
	return SweetsLayout.groundHeight(x, z) < SweetsLayout.WATER_LEVEL + 0.1
end

-- 구역마다 다른 크림색 땅 (경계는 물결 모양)
local GROUND = {
	House = "Basalt",
	Cake = "Limestone",
	Lollipops = "Concrete",
	Falls = "Salt",
	IceCream = "Limestone",
	Cotton = "Salt",
	Donuts = "Basalt",
	Gummies = "Concrete",
}

function SweetsLayout.nearestZone(position: Vector3): string
	local best, bestDist = "House", math.huge
	for _, name in SweetsLayout.ZONE_ORDER do
		local d = (Vector3.new(position.X, 0, position.Z) - SweetsLayout.ZONES[name]).Magnitude
		if d < bestDist then
			best, bestDist = name, d
		end
	end
	return best
end

function SweetsLayout.terrainMaterial(x: number, z: number, h: number, _slope: number): string
	if chocolateDistance(x, z) < 3 then
		return "Asphalt" -- 강바닥과 초콜릿이 묻은 강가
	end
	for _, path in SweetsLayout.PATHS do
		if TerrainShape.polylineDistance(x, z, path.points) < path.width / 2 then
			return path.material
		end
	end
	for _, plaza in SweetsLayout.PLAZAS do
		if (v(x, z) - plaza.center).Magnitude < plaza.radius then
			return plaza.material
		end
	end
	if h > 5 and (v(x, z) - MOUNTAIN.center).Magnitude < MOUNTAIN.radius then
		return "Asphalt" -- 초콜릿 산
	end
	local wx = x + 11 * math.sin(z / 17) + 5 * math.sin(z / 7 + 2)
	local wz = z + 11 * math.sin(x / 19 + 1) + 5 * math.sin(x / 8)
	-- 출발선에서 과자 집까지의 남쪽 들판은 딸기 크림
	if math.abs(wx) < 62 and wz > 12 then
		return "Limestone"
	end
	return GROUND[SweetsLayout.nearestZone(v(wx, wz))]
end

-- 밤에 켜지는 사탕 가로등 (길 옆)
function SweetsLayout.lampSpots(): { Vector3 }
	return {
		v(8, 142),
		v(-8, 104),
		v(8, 66),
		v(-8, 28),
		v(-51, -30),
		v(51, -30),
		v(8, -92),
		v(-8, -126),
		v(-100, 16),
		v(72, 16),
		v(132, 16),
		v(-90, -84),
		v(130, -72),
		v(72, -100),
		v(-60, 134),
		v(60, 137),
		v(176, 60),
		v(-172, 30),
	}
end

-- 큰길 옆 지팡이 사탕 (Z 위치, 양쪽 한 쌍씩)
SweetsLayout.CANE_Z = { 124, 88, 48, -64, -110 }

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
	return SweetsLayout.groundHeight(x, z) > SweetsLayout.WATER_LEVEL + SweetsLayout.DRY_MARGIN
end
SweetsLayout.isDry = isDry

-- 구조물 자리 (보물 후보 지점·장식 나무·NPC가 들어가면 안 되는 곳). pad = 여유
local function inStructure(x: number, z: number, pad: number?): boolean
	local m = pad or 0
	local hs = SweetsLayout.HOUSE_SIZE
	if inBox(x, z, Z.House, hs.X / 2 + 2 + m, hs.Z / 2 + 2 + m) then
		return true
	end
	for _, c in ROUND do
		if near(x, z, c.center, c.radius + m) then
			return true
		end
	end
	for _, c in SweetsLayout.DONUT_ARCHES do
		if inBox(x, z, c, 12 + m, 3 + m) then
			return true
		end
	end
	if inBox(x, z, SweetsLayout.FALLS, 18 + m, 7 + m) then
		return true
	end
	for _, b in SweetsLayout.BRIDGES do
		if inBox(x, z, b.center, b.length / 2 + m, b.width / 2 + 1 + m) then
			return true
		end
	end
	for _, cz in SweetsLayout.CANE_Z do
		if math.abs(math.abs(x) - 8) < 1.5 + m and math.abs(z - cz) < 1.5 + m then
			return true
		end
	end
	for _, lamp in SweetsLayout.lampSpots() do
		if near(x, z, lamp, 1 + m) then
			return true
		end
	end
	-- 지팡이 사탕 문
	return inBox(x, z, v(0, 160), 20 + m, 3 + m) and math.abs(x) > 5
end
SweetsLayout.inStructure = inStructure

-- 크리스마스 장식을 두지 않을 곳 (집 안에 눈사람이 들어가지 않게)
SweetsLayout.blocksDecor = inStructure

local function isBlockedBase(x: number, z: number): boolean
	if not isDry(x, z) or chocolateDistance(x, z) < 5 then
		return true
	end
	if pathDistance(x, z) < 5 or inStructure(x, z, 5) then
		return true
	end
	if z > 150 and math.abs(x) < 40 then
		return true -- 출발선·문
	end
	return TerrainShape.slope(SweetsLayout.groundHeight, x, z) > 0.55
end

-- 장식 나무 (고정). kind: Lollipop(막대사탕) | Cotton(솜사탕) | Gumdrop(젤리 봉우리)
export type SweetTree = { position: Vector3, scale: number, inside: boolean, kind: string }
local sceneryCache: { SweetTree }? = nil
local GROVES = {
	{ center = Z.Lollipops, radius = 52, count = 26, kind = "Lollipop" },
	{ center = v(-185, -175), radius = 30, count = 7, kind = "Lollipop" },
	{ center = Z.Cotton, radius = 46, count = 17, kind = "Cotton" },
	{ center = v(-70, 62), radius = 30, count = 5, kind = "Lollipop" },
	{ center = v(48, 62), radius = 26, count = 4, kind = "Cotton" },
	{ center = v(-70, -150), radius = 28, count = 5, kind = "Gumdrop" },
	{ center = v(60, -165), radius = 24, count = 5, kind = "Gumdrop" },
	{ center = v(190, -60), radius = 26, count = 5, kind = "Gumdrop" },
	{ center = v(190, 95), radius = 26, count = 4, kind = "Lollipop" },
	{ center = v(-190, 195), radius = 24, count = 4, kind = "Cotton" },
	{ center = v(70, 165), radius = 22, count = 3, kind = "Gumdrop" },
}
local OUTSIDE = { "Lollipop", "Cotton", "Gumdrop", "Cotton" }
function SweetsLayout.sceneryTrees(): { SweetTree }
	if sceneryCache then
		return sceneryCache
	end
	local rng = TerrainShape.rng(SweetsLayout.SEED * 31 + 7)
	local list: { SweetTree } = {}
	local function farFromOthers(p: Vector3, gap: number): boolean
		for _, t in list do
			if (t.position - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	local edge = SweetsLayout.HALF_SIZE - 7
	for _, grove in GROVES do
		local placed, tries = 0, 0
		while placed < grove.count and tries < grove.count * 30 do
			tries += 1
			local a, r = rng.range(0, math.pi * 2), grove.radius * math.sqrt(rng.next())
			local x, z = grove.center.X + math.cos(a) * r, grove.center.Z + math.sin(a) * r
			local p = v(x, z)
			if math.abs(x) < edge and math.abs(z) < edge and not isBlockedBase(x, z) and farFromOthers(p, 10) then
				table.insert(list, { position = p, scale = rng.range(0.8, 1.35), inside = true, kind = grove.kind })
				placed += 1
			end
		end
	end
	-- 울타리 밖 나무
	local half = SweetsLayout.HALF_SIZE
	for _, offset in { 14, 34 } do
		local d = -half - offset
		while d <= half + offset do
			for _, p in { v(-half - offset, d), v(half + offset, d), v(d, half + offset), v(d, -half - offset) } do
				local at = p + v(rng.range(-5, 5), rng.range(-5, 5))
				local kind = OUTSIDE[1 + math.floor(rng.next() * #OUTSIDE) % #OUTSIDE]
				if not (math.abs(at.X) < 30 and at.Z > 0) then
					table.insert(list, { position = at, scale = rng.range(1.2, 1.7), inside = false, kind = kind })
				end
			end
			d += 24
		end
	end
	sceneryCache = list
	return list
end

function SweetsLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = SweetsLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge or isBlockedBase(x, z) then
		return true
	end
	for _, t in SweetsLayout.sceneryTrees() do
		if t.inside and near(x, z, t.position, 6.5) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (4.7절). 로컬 좌표
---------------------------------------------------------------------------
SweetsLayout.NPCS = {
	{ id = "SL_Hansel", role = "Hansel", position = v(12, -7), lookAt = v(4, 6) },
	{ id = "SL_Gretel", role = "Gretel", position = v(17, -5), lookAt = v(8, 8) },
	{ id = "SL_Witch", role = "Witch", position = v(-14, -7), lookAt = v(-4, 6) },
	{ id = "SL_Baker1", role = "Baker", position = v(-15, -143), lookAt = v(-4, -132) },
	{ id = "SL_Baker2", role = "Baker", position = v(-140, 26), lookAt = v(-134, 14) },
	{ id = "SL_Teacher", role = "Teacher", position = v(16, 126), lookAt = v(4, 134) },
	{ id = "SL_Kid", role = "Kid", position = v(130, 146), lookAt = v(138, 160) },
	{ id = "SL_Mom", role = "Mom", position = v(153, 22), lookAt = v(146, 12) },
}

-- 소품 배치에 쓰는 소품
SweetsLayout.PROP_KINDS = {
	"LollipopTree",
	"LollipopTree",
	"DonutSeat",
	"CottonBush",
	"CottonBush",
	"CookieJar",
	"CookieJar",
	"CookieJar",
	"Cupcake",
	"Cupcake",
	"Cupcake",
	"JellyRock",
	"JellyRock",
	"GiftBox",
}

local function searchSpot(offset: Vector3, approach: Vector3, spot: string, scaled: boolean?)
	return {
		search = true,
		pose = "Seat",
		offset = offset,
		approach = approach,
		spot = spot,
		unscaled = not scaled,
	}
end

SweetsLayout.PROP_SPOTS = {
	LollipopTree = {
		-- 막대에 묶은 리본에 꽂힌 쪽지
		{
			pose = "Branch",
			offset = Vector3.new(0.9, 4, 0),
			approach = Vector3.new(2.8, 0, 1),
			spot = "LollipopBow",
			unscaled = true,
		},
		{ pose = "Ground", offset = Vector3.new(-2, 0, 0.4), spot = "Lollipop" },
	},
	DonutSeat = {
		{
			pose = "Seat",
			offset = Vector3.new(1.55, 1.5, 0),
			approach = Vector3.new(4, 0, 0),
			spot = "DonutTop",
			unscaled = true,
		},
	},
	-- 뒤져 보는 소품 (4.10절)
	CottonBush = { searchSpot(Vector3.new(0, 2.8, 0), Vector3.new(3.2, 0, 1.6), "CottonIn", true) },
	JellyRock = { searchSpot(Vector3.new(0, 2.6, 0), Vector3.new(3.2, 0, 1.2), "JellyIn", true) },
	CookieJar = { searchSpot(Vector3.new(0, 2.9, 0), Vector3.new(0, 0, -3), "CookieJarIn") },
	Cupcake = { searchSpot(Vector3.new(0, 2.5, 0), Vector3.new(0, 0, -3), "CupcakeIn") },
	GiftBox = { searchSpot(Vector3.new(0, 2.2, 0), Vector3.new(0, 0, -3), "GiftBoxIn") },
}

---------------------------------------------------------------------------
-- 고정 구조 주변 보물 후보 지점
---------------------------------------------------------------------------
function SweetsLayout.fixedPoints(add, onGround, _polar)
	local function addAt(zone: string?, x: number, z: number, spot: string?)
		if isDry(x, z) and pathDistance(x, z) > 1 and not inStructure(x, z) then
			if TerrainShape.slope(SweetsLayout.groundHeight, x, z) < 0.6 then
				local p = onGround(x, z)
				add(zone or SweetsLayout.nearestZone(p), p, spot)
			end
		end
	end
	local function ringAround(zone: string?, c: Vector3, r: number, count: number, turn: number, spot: string)
		for k = 0, count - 1 do
			local a = math.rad(k * 360 / count + turn)
			addAt(zone, c.X + math.cos(a) * r, c.Z + math.sin(a) * r, spot)
		end
	end

	-- 과자 집 안: 화덕 옆, 식탁 밑, 침대 옆, 선반 옆, 구석
	local h = Z.House
	local hs = SweetsLayout.HOUSE_SIZE
	local function inside(p: Vector3, spot: string)
		add("House", Vector3.new(h.X + p.X, SweetsLayout.HOUSE_FLOOR + 0.12, h.Z + p.Z), spot, true)
	end
	inside(SweetsLayout.OVEN + v(6, 0.5), "Oven")
	inside(SweetsLayout.TABLE + v(0.4, 0.3), "HouseTable")
	inside(SweetsLayout.BED + v(5, 0), "HouseBed")
	inside(SweetsLayout.SHELF + v(0, 3), "HouseShelf")
	inside(v(15.5, 10), "HouseCorner")
	-- 집 바깥 둘레
	for _, side in { -1, 1 } do
		addAt("House", h.X + side * (hs.X / 2 + 4), h.Z - 9, "HouseWall")
		addAt("House", h.X + side * (hs.X / 2 + 4), h.Z + 8, "HouseWall")
		addAt("House", h.X + side * 13, h.Z - hs.Z / 2 - 4, "HouseWall")
	end

	-- 왕케이크 둘레
	ringAround("Cake", Z.Cake, SweetsLayout.CAKE_TIERS[1][1] + 4, 10, 18, "Cake")

	-- 초콜릿 폭포·강·못
	for _, side in { -1, 1 } do
		addAt("Falls", SweetsLayout.FALLS.X + side * 21, SweetsLayout.FALLS.Z + 5, "Falls")
	end
	ringAround("Falls", SweetsLayout.POOL.center, SweetsLayout.POOL.radius + 6, 10, 10, "ChocoShore")
	ringAround(nil, SweetsLayout.LAKE.center, SweetsLayout.LAKE.radius + 6, 9, 20, "ChocoShore")
	for _, b in SweetsLayout.BRIDGES do
		for _, side in { -1, 1 } do
			addAt(nil, b.center.X + side * (b.length / 2 - 1), b.center.Z - side * 9, "WaferBridge")
		end
	end

	-- 아이스크림 언덕
	for i, c in SweetsLayout.CONES do
		ringAround("IceCream", c, 8, 3, i * 40, "IceCream")
	end
	for i, c in SweetsLayout.POPSICLES do
		ringAround("IceCream", c, 5.5, 2, i * 55, "Popsicle")
	end

	-- 솜사탕 숲
	ringAround("Cotton", SweetsLayout.COTTON_CART, 7.5, 5, 30, "CottonCart")

	-- 도넛 마당
	for _, c in SweetsLayout.DONUT_ARCHES do
		for _, side in { -1, 1 } do
			addAt("Donuts", c.X + side * 9, c.Z + side * 5, "DonutArch")
		end
	end
	for i, c in SweetsLayout.DONUT_FLATS do
		ringAround("Donuts", c, 8.5, 2, i * 70, "BigDonut")
	end
	for i, c in SweetsLayout.MACARONS do
		ringAround("Donuts", c, 7, 2, i * 50, "Macaron")
	end

	-- 젤리 곰 마당
	for i, c in SweetsLayout.BEARS do
		ringAround("Gummies", c, 7.5, 2, i * 47 + 20, "GummyBear")
	end
	for i, c in SweetsLayout.JELLY_CUBES do
		ringAround("Gummies", c, 6.5, 2, i * 80, "JellyCube")
	end

	-- 가로등 아래, 지팡이 사탕 문 옆
	for _, lamp in SweetsLayout.lampSpots() do
		addAt(nil, lamp.X + 1.7, lamp.Z + 1.7, "Lamp")
	end
	for _, side in { -1, 1 } do
		addAt(nil, side * 24, 162, "CandyGate")
	end

	-- 장식 나무 밑동
	local n = 0
	for i, tree in SweetsLayout.sceneryTrees() do
		if tree.inside and i % 4 == 1 and n < 18 then
			local a = math.rad(i * 67)
			local r = if tree.kind == "Gumdrop" then 3.5 * tree.scale + 2 else 3 -- 젤리 봉우리는 밑동이 넓다
			local x, z = tree.position.X + math.cos(a) * r, tree.position.Z + math.sin(a) * r
			if not isBlockedBase(x, z) then
				addAt(nil, x, z, if tree.kind == "Lollipop" then "Lollipop" else tree.kind)
				n += 1
			end
		end
	end
end

return SweetsLayout
