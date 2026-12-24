--!strict
-- SweetsLayout: 네 번째 맵 "과자 나라"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 남쪽(+Z)에 출발선과 지팡이 사탕 문, 다리를 건너면 과자 마을.
-- MapLayout·BeachLayout·DreamLayout과 같은 형태라 SpawnPlan·LayoutBuilder·BotService가 그대로 쓴다.
--
-- 기획서 v1.23 (4.3절): 340 x 340 (다른 맵보다 작다). 바깥보다 "집 안"을 뒤지는 맵
--   * 테마가 다른 2층 과자집 6채: 생강 과자, 초콜릿, 케이크, 아이스크림, 사탕, 젤리
--     모두 1층·2층에 들어갈 수 있고, 뒤져 볼 가구가 층마다 있다. 2층 뒷문에는 밖으로 나가는 미끄럼틀
--   * 가운데 광장에 왕케이크, 마을 앞으로 초콜릿 강이 흐르고 웨하스 다리 2개로 건넌다
--   * 땅은 크림색으로 알록달록하되, 크림색 쪽지가 보이도록 한 단계 진한 색만 쓴다

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local SweetsLayout = {}

SweetsLayout.ID = "SweetsLand"
SweetsLayout.NAME_KEY = "Map.SweetsLand"
SweetsLayout.ID_PREFIX = "SL"
SweetsLayout.ORIGIN = Vector3.new(0, 0, 1200) -- 공원(0)·대기실(z 450)·해변·놀이공원·시상대와 멀리 (4의 배수)
SweetsLayout.SEED = 1225
SweetsLayout.LAYOUT_COUNT = 4
SweetsLayout.PROPS_PER_LAYOUT = 20 -- 집 밖 소품. 집 안 가구는 indoorProps가 더한다
SweetsLayout.VERSION = 1
SweetsLayout.OUTDOOR_NOTES = 9 -- 한 판 33개 중 집 밖에는 많아야 이만큼. 나머지는 집 안에

SweetsLayout.HALF_SIZE = 170 -- 340 x 340
SweetsLayout.START_LINE_Z = 140
SweetsLayout.WATER_LEVEL = -1
SweetsLayout.DRY_MARGIN = 0.25

SweetsLayout.TERRAIN = { minX = -252, maxX = 252, minZ = -252, maxZ = 252, minY = -12, maxY = 32 }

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

-- 집 안이 눈부시지 않게: 벽과 바닥이 밝은 색이라 시간대 기본값이면 하얗게 뜬다 (Ambient = 실내 밝기)
SweetsLayout.LIGHTING = {
	Day = {
		lighting = {
			Brightness = 2.3,
			Ambient = Color3.fromRGB(70, 68, 72),
			OutdoorAmbient = Color3.fromRGB(122, 120, 124),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.3,
			ExposureCompensation = -0.2,
		},
	},
	Sunset = {
		lighting = {
			Brightness = 1.9,
			Ambient = Color3.fromRGB(78, 66, 64),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.3,
			ExposureCompensation = -0.05,
		},
	},
	Night = {
		lighting = { EnvironmentSpecularScale = 0.3, ExposureCompensation = 0.15 },
		colorCorrection = { Brightness = 0.02 },
	},
}

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- 과자집 6채. face = 앞문이 보는 방향, size = X 폭 · Z 깊이 (앞문이 +Z인 집 기준 좌표)
--   flip: 계단과 미끄럼틀이 좌우로 바뀐다, loft: 2층 가운데가 뚫려 아래층이 내려다보인다
--   furniture: 이 집에서 뒤져 볼 가구 종류 (SweetsLayout.PROP_SPOTS)
export type House = {
	id: string,
	center: Vector3,
	face: string,
	size: Vector3,
	flip: boolean?,
	loft: boolean?,
	furniture: { string },
}
SweetsLayout.HOUSES = {
	{
		id = "Ginger",
		center = v(0, -112),
		face = "S",
		size = v(50, 38),
		loft = true,
		furniture = { "Cabinet", "CookieJar", "CandyChest" },
	},
	{
		id = "Choco",
		center = v(-108, -62),
		face = "E",
		size = v(42, 34),
		furniture = { "Barrel", "CandyChest", "GiftBox" },
	},
	{
		id = "CakeShop",
		center = v(108, -62),
		face = "W",
		size = v(42, 34),
		flip = true,
		furniture = { "Cupcake", "Cabinet", "GiftBox" },
	},
	{
		id = "IceParlor",
		center = v(108, 30),
		face = "W",
		size = v(42, 34),
		loft = true,
		furniture = { "Barrel", "Cupcake", "CandyChest" },
	},
	{
		id = "Candy",
		center = v(-108, 30),
		face = "E",
		size = v(42, 34),
		flip = true,
		furniture = { "CookieJar", "Cushions", "GiftBox" },
	},
	{
		id = "Jelly",
		center = v(-78, 122),
		face = "E",
		size = v(42, 34),
		loft = true,
		furniture = { "JellyBlock", "Barrel", "Cupcake" },
	},
} :: { House }
SweetsLayout.HOUSE_WALL = 1.4
SweetsLayout.HOUSE_DOOR = 8 -- 앞문 폭
SweetsLayout.FLOORS = { 0.4, 15.4 } -- 1층, 2층 바닥 윗면 높이. 층이 높아야 휴대폰 카메라가 천장에 안 걸리고, 다른 층 쪽지를 못 줍는다
SweetsLayout.WALL_TOP = 28.8
SweetsLayout.STAIR = { width = 7.5, bottom = 10, top = -11 } -- 옆벽에 붙은 계단: 폭, 시작 Z, 끝 Z
SweetsLayout.SLIDE = { width = 5, length = 23, inset = 6 } -- 2층 뒷문 미끄럼틀. inset = 옆벽에서 떨어진 거리
SweetsLayout.LOFT = { minX = -9, maxX = 3, minZ = -5, maxZ = 5 } -- 2층 가운데 구멍

local FACE_YAW = { S = 0, E = math.pi / 2, N = math.pi, W = -math.pi / 2 }
function SweetsLayout.houseYaw(house: House): number
	return FACE_YAW[house.face]
end

-- 집 좌표 (x, z) → 맵 좌표. 뒤집힌 집은 x 부호를 바꾼다
function SweetsLayout.houseToMap(house: House, x: number, z: number): Vector3
	local yaw = FACE_YAW[house.face]
	local c, s = math.cos(yaw), math.sin(yaw)
	if house.flip then
		x = -x
	end
	return house.center + v(x * c + z * s, -x * s + z * c)
end

-- 맵 좌표 → 집 좌표
function SweetsLayout.mapToHouse(house: House, x: number, z: number): (number, number)
	local yaw = FACE_YAW[house.face]
	local c, s = math.cos(yaw), math.sin(yaw)
	local dx, dz = x - house.center.X, z - house.center.Z
	local lx, lz = dx * c - dz * s, dx * s + dz * c
	return if house.flip then -lx else lx, lz
end

-- 집 안쪽 절반 폭·깊이 (벽 두께를 뺀 것)
function SweetsLayout.houseInner(house: House): (number, number)
	return house.size.X / 2 - SweetsLayout.HOUSE_WALL, house.size.Z / 2 - SweetsLayout.HOUSE_WALL
end

-- 구역 8개: 집 6채 + 광장 + 초콜릿 호수
SweetsLayout.ZONES = { Square = v(0, -30), ChocoLake = v(88, 118) } :: { [string]: Vector3 }
SweetsLayout.ZONE_ORDER = {}
for _, house in SweetsLayout.HOUSES do
	SweetsLayout.ZONES[house.id] = house.center
	table.insert(SweetsLayout.ZONE_ORDER, house.id)
end
table.insert(SweetsLayout.ZONE_ORDER, "Square")
table.insert(SweetsLayout.ZONE_ORDER, "ChocoLake")

local Z = SweetsLayout.ZONES

-- 길: 큰길은 쿠키, 샛길은 초콜릿
SweetsLayout.PATHS = {
	{ name = "Main", width = 10, material = "Sandstone", points = { v(0, 186), v(0, -6) } },
	{ name = "Ginger", width = 9, material = "Sandstone", points = { v(0, -54), v(0, -94) } },
	{ name = "Choco", width = 7, material = "Asphalt", points = { v(-22, -38), v(-70, -62), v(-91, -62) } },
	{ name = "CakeShop", width = 7, material = "Asphalt", points = { v(22, -38), v(70, -62), v(91, -62) } },
	{ name = "Candy", width = 7, material = "Asphalt", points = { v(-18, -14), v(-70, 30), v(-91, 30) } },
	{ name = "IceParlor", width = 7, material = "Asphalt", points = { v(18, -14), v(70, 30), v(91, 30) } },
	{ name = "West", width = 6, material = "Asphalt", points = { v(-70, -62), v(-70, 30), v(-46, 58), v(-46, 100) } },
	{ name = "East", width = 6, material = "Asphalt", points = { v(70, -62), v(70, 30), v(126, 70), v(132, 118) } },
	{ name = "Jelly", width = 7, material = "Asphalt", points = { v(0, 122), v(-61, 122) } },
	{ name = "JellyLink", width = 6, material = "Asphalt", points = { v(-46, 100), v(-46, 122) } },
	{ name = "Lake", width = 6, material = "Asphalt", points = { v(0, 122), v(56, 130), v(76, 152) } },
}

-- 평평한 광장: 중심, 반지름, 재질
SweetsLayout.PLAZAS = {
	{ center = Z.Square, radius = 26, material = "Basalt" },
	{ center = v(0, 114), radius = 15, material = "Sandstone" },
}

SweetsLayout.GATE_Z = 110 -- 지팡이 사탕 문

-- 광장의 왕케이크 3단: 반지름, 높이
SweetsLayout.CAKE_TIERS = { { 12, 6 }, { 8.5, 5.5 }, { 5, 5 } }

-- 초콜릿 강과 호수. 강이 출발선과 과자 마을 사이를 가른다
SweetsLayout.LAKE = { center = v(88, 122), radius = 20 }
SweetsLayout.RIVER = { v(88, 122), v(46, 90), v(0, 78), v(-46, 79), v(-100, 82), v(-250, 74) }
SweetsLayout.FALLS = v(88, 97) -- 폭포 절벽 가운데

-- 웨하스 다리 (길이 방향이 Z축)
SweetsLayout.BRIDGES = {
	{ id = "WaferBridgeMain", center = v(0, 78), length = 36, width = 11, deckTop = 1.6, style = "Wood", yaw = 0 },
	{ id = "WaferBridgeWest", center = v(-46, 79), length = 36, width = 9, deckTop = 1.6, style = "Wood", yaw = 0 },
}

-- 둥근 구조물: 중심, 반지름. 나무·소품·쪽지는 이 안에 두지 않는다
SweetsLayout.CONES = { v(144, 44), v(148, -4) } -- 큰 아이스크림
SweetsLayout.POPSICLES = { v(84, 0), v(92, 62) }
SweetsLayout.COTTON_CART = v(-50, -8)
SweetsLayout.DONUT_ARCHES = { v(-58, -108) } -- 서 있는 도넛 (구멍으로 지나갈 수 있다)
SweetsLayout.DONUT_FLATS = { v(-84, -112), v(-48, -132) }
SweetsLayout.MACARONS = { v(62, -104), v(90, -112), v(48, -130) }
SweetsLayout.BEARS = { v(-134, 108), v(-142, 144), v(-46, 148) }
SweetsLayout.JELLY_CUBES = { v(-112, 104), v(-106, 156) }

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
round({ Z.Square }, SweetsLayout.CAKE_TIERS[1][1] + 1.5)

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------
local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, SweetsLayout.PATHS)
end
SweetsLayout.pathDistance = pathDistance

-- 강·호수의 가장자리까지 거리 (음수 = 안쪽)
local function chocolateDistance(x: number, z: number): number
	local d = TerrainShape.polylineDistance(x, z, SweetsLayout.RIVER) - 7
	local lake = SweetsLayout.LAKE
	return math.min(d, (v(x, z) - lake.center).Magnitude - lake.radius)
end
SweetsLayout.chocolateDistance = chocolateDistance

local MOUNTAIN = { center = v(138, -138), radius = 42, height = 16 }
local HILLS = {
	MOUNTAIN,
	{ center = v(-140, -138), radius = 38, height = 9 },
	{ center = v(142, 140), radius = 26, height = 4 },
	{ center = v(-35, 38), radius = 22, height = 2.5 },
	{ center = v(36, 42), radius = 22, height = 2.5 },
}

local PADS = {
	{ center = v(0, 145), radius = 34, height = 0 }, -- 출발선
	{ center = Z.Square, radius = 26, height = 0 },
	{ center = v(-58, -108), radius = 13, height = 0 },
}
for _, house in SweetsLayout.HOUSES do
	-- 집터: 집과 문 앞, 미끄럼틀이 닿는 곳까지
	table.insert(PADS, { center = house.center, radius = if house.id == "Ginger" then 36 else 31, height = 0 })
	table.insert(PADS, {
		center = SweetsLayout.houseToMap(house, -house.size.X / 2 + 7, -house.size.Z / 2 - SweetsLayout.SLIDE.length),
		radius = 8,
		height = 0,
	})
end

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
		h = math.max(h, lerp(h, 14, smoothstep(6, 50, e)))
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
	Ginger = "Concrete",
	Choco = "Salt",
	CakeShop = "Limestone",
	IceParlor = "Concrete",
	Candy = "Limestone",
	Jelly = "Salt",
	Square = "Basalt",
	ChocoLake = "Basalt",
}

function SweetsLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Square", math.huge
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
	-- 출발선 앞 들판은 민트 크림
	if math.abs(wx) < 40 and wz > 78 then
		return "Concrete"
	end
	return GROUND[SweetsLayout.nearestZone(v(wx, wz))]
end

-- 밤에 켜지는 사탕 가로등 (길 옆)
function SweetsLayout.lampSpots(): { Vector3 }
	return {
		v(9, 100),
		v(-9, 54),
		v(9, 20),
		v(24, -52),
		v(-24, -52),
		v(-8, -84),
		v(-64, -50),
		v(64, -50),
		v(-64, 38),
		v(64, 38),
		v(-76, -14),
		v(76, -20),
		v(-40, 116),
		v(34, 134),
		v(132, 78),
		v(138, 112),
	}
end

-- 큰길 옆 지팡이 사탕 (Z 위치, 양쪽 한 쌍씩)
SweetsLayout.CANE_Z = { 40, 8, -68 }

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
	for _, house in SweetsLayout.HOUSES do
		local lx, lz = SweetsLayout.mapToHouse(house, x, z)
		local hx, hz = house.size.X / 2, house.size.Z / 2
		if math.abs(lx) < hx + 1.5 + m and math.abs(lz) < hz + 1.5 + m then
			return true
		end
		-- 미끄럼틀 아래와 내리는 곳
		local slide = SweetsLayout.SLIDE
		if
			math.abs(lx - (-hx + SweetsLayout.HOUSE_WALL + slide.inset)) < slide.width / 2 + 1 + m
			and lz < 0
			and lz > -hz - slide.length - 4 - m
		then
			return true
		end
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
		if inBox(x, z, b.center, b.width / 2 + 1 + m, b.length / 2 + m) then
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
	return inBox(x, z, v(0, SweetsLayout.GATE_Z), 20 + m, 3 + m) and math.abs(x) > 5
end
SweetsLayout.inStructure = inStructure

-- 어느 과자집 안인지 (벽 바깥이면 nil)
function SweetsLayout.houseAt(x: number, z: number): string?
	for _, house in SweetsLayout.HOUSES do
		local lx, lz = SweetsLayout.mapToHouse(house, x, z)
		if math.abs(lx) < house.size.X / 2 and math.abs(lz) < house.size.Z / 2 then
			return house.id
		end
	end
	return nil
end

-- 과자집 안인지 (봇이 돌아다닐 곳과 집 안 쪽지를 고를 때 쓴다)
function SweetsLayout.isIndoors(x: number, z: number): boolean
	return SweetsLayout.houseAt(x, z) ~= nil
end

-- 크리스마스 장식을 두지 않을 곳 (집 안에 눈사람이 들어가지 않게)
SweetsLayout.blocksDecor = inStructure

local function isBlockedBase(x: number, z: number): boolean
	if not isDry(x, z) or chocolateDistance(x, z) < 5 then
		return true
	end
	if pathDistance(x, z) < 5 or inStructure(x, z, 5) then
		return true
	end
	if z > 104 and math.abs(x) < 34 then
		return true -- 출발선·문
	end
	return TerrainShape.slope(SweetsLayout.groundHeight, x, z) > 0.55
end

-- 장식 나무 (고정). kind: Lollipop(막대사탕) | Cotton(솜사탕) | Gumdrop(젤리 봉우리)
export type SweetTree = { position: Vector3, scale: number, inside: boolean, kind: string }
local sceneryCache: { SweetTree }? = nil
local GROVES = {
	{ center = v(-135, -128), radius = 34, count = 11, kind = "Lollipop" },
	{ center = v(128, -128), radius = 34, count = 9, kind = "Gumdrop" },
	{ center = v(-144, 40), radius = 26, count = 7, kind = "Cotton" },
	{ center = v(142, 130), radius = 24, count = 6, kind = "Lollipop" },
	{ center = v(-32, 34), radius = 24, count = 5, kind = "Lollipop" },
	{ center = v(38, 38), radius = 24, count = 5, kind = "Cotton" },
	{ center = v(-148, -20), radius = 24, count = 4, kind = "Gumdrop" },
	{ center = v(148, -40), radius = 22, count = 4, kind = "Cotton" },
	{ center = v(40, -84), radius = 18, count = 3, kind = "Lollipop" },
	{ center = v(-38, -84), radius = 18, count = 3, kind = "Cotton" },
	{ center = v(50, 150), radius = 14, count = 2, kind = "Gumdrop" },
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
		-- 젤리 봉우리는 밑동이 넓다
		local gap = if t.kind == "Gumdrop" then 3.5 * t.scale + 5 else 6.5
		if t.inside and near(x, z, t.position, gap) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (4.7절). 로컬 좌표
---------------------------------------------------------------------------
SweetsLayout.NPCS = {
	{ id = "SL_Hansel", role = "Hansel", position = v(11, -86), lookAt = v(3, -76) },
	{ id = "SL_Gretel", role = "Gretel", position = v(16, -84), lookAt = v(5, -74) },
	{ id = "SL_Witch", role = "Witch", position = v(-14, -86), lookAt = v(-3, -76) },
	{ id = "SL_Baker1", role = "Baker", position = v(84, -52), lookAt = v(72, -60) },
	{ id = "SL_Baker2", role = "Baker", position = v(-38, -12), lookAt = v(-26, -4) },
	{ id = "SL_Teacher", role = "Teacher", position = v(20, 101), lookAt = v(4, 116) },
	{ id = "SL_Kid", role = "Kid", position = v(-50, 134), lookAt = v(-42, 124) },
	{ id = "SL_Mom", role = "Mom", position = v(80, 21), lookAt = v(72, 30) },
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
	-- 집 안 가구
	JellyBlock = { searchSpot(Vector3.new(0, 2.6, 0), Vector3.new(0, 0, -3.2), "JellyIn", true) },
	Cabinet = { searchSpot(Vector3.new(0, 2.8, -0.6), Vector3.new(0, 0, -3), "CabinetIn") },
	CandyChest = { searchSpot(Vector3.new(0, 2.3, 0), Vector3.new(0, 0, -3), "CandyChestIn") },
	Barrel = { searchSpot(Vector3.new(0, 3, 0), Vector3.new(0, 0, -3), "BarrelIn") },
	Cushions = { searchSpot(Vector3.new(0, 2.4, 0), Vector3.new(0, 0, -3), "CushionsIn") },
}

-- 집 안에서 뒤져 볼 가구 자리 (집 좌표). 앞면이 방 안쪽을 본다
local NORTH, SOUTH, EAST = 0, math.pi, -math.pi / 2 -- 가구 앞면이 보는 쪽 (집 좌표: 앞문이 남쪽)
local function furnitureSlots(house: House, floor: number): { { at: Vector3, yaw: number } }
	local ix, iz = SweetsLayout.houseInner(house)
	if floor == 1 then
		return {
			{ at = v(-ix + 2, 9), yaw = EAST },
			{ at = v(-ix + 2, -3), yaw = EAST },
			{ at = v(-10, -iz + 2), yaw = SOUTH },
			{ at = v(3, -iz + 2), yaw = SOUTH },
			{ at = v(-10, iz - 2), yaw = NORTH },
			{ at = v(8.5, iz - 2), yaw = NORTH },
		}
	end
	return {
		{ at = v(-ix + 2, 9), yaw = EAST },
		{ at = v(-ix + 2, -6), yaw = EAST },
		{ at = v(-5, -iz + 2), yaw = SOUTH },
		{ at = v(5, -iz + 2), yaw = SOUTH },
		{ at = v(-9, iz - 2), yaw = NORTH },
		{ at = v(8, iz - 2), yaw = NORTH },
	}
end
SweetsLayout.furnitureSlots = furnitureSlots

-- 배치마다 층별로 가구 4개씩 (SpawnPlan.layout이 부른다). position.Y = 서 있는 바닥 높이
SweetsLayout.FURNITURE_PER_FLOOR = 4
function SweetsLayout.indoorProps(rng)
	local list = {}
	for _, house in SweetsLayout.HOUSES do
		local ix, iz = SweetsLayout.houseInner(house)
		local a, b = SweetsLayout.houseToMap(house, -ix, -iz), SweetsLayout.houseToMap(house, ix, iz)
		for floor, y in SweetsLayout.FLOORS do
			-- 이 층의 방: 이 안에 있는 사람에게만 돋보기가 뜬다 (바닥 바로 밑 ~ 다음 층 바닥 바로 밑)
			local low = Vector3.new(math.min(a.X, b.X), y - 1, math.min(a.Z, b.Z))
			local high = Vector3.new(math.max(a.X, b.X), y + 14, math.max(a.Z, b.Z))
			local slots = furnitureSlots(house, floor)
			for k = 1, SweetsLayout.FURNITURE_PER_FLOOR do
				local slot = table.remove(slots, rng.int(1, #slots)) :: any
				local p = SweetsLayout.houseToMap(house, slot.at.X, slot.at.Z)
				table.insert(list, {
					kind = house.furniture[(k - 1) % #house.furniture + 1],
					position = Vector3.new(p.X, y, p.Z),
					yaw = SweetsLayout.houseYaw(house) + (if house.flip then -slot.yaw else slot.yaw),
					scale = rng.range(0.85, 1.2),
					zone = house.id,
					floor = floor,
					room = { min = low, max = high },
				})
			end
		end
	end
	return list
end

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

	-- 집마다: 눈에 보이는 쪽지 자리 (1층 2곳, 2층 2곳)와 집 바깥 벽 밑
	for _, house in SweetsLayout.HOUSES do
		local ix, iz = SweetsLayout.houseInner(house)
		local function inside(floor: number, x: number, z: number, spot: string)
			local p = SweetsLayout.houseToMap(house, x, z)
			add(house.id, Vector3.new(p.X, SweetsLayout.FLOORS[floor] + 0.12, p.Z), spot, true)
		end
		inside(1, -1, -6.5, "Room1F")
		inside(1, ix - 4, SweetsLayout.STAIR.top + 4, "UnderStairs")
		inside(2, -ix + 2.5, 1, "Wall2F")
		inside(2, ix - SweetsLayout.STAIR.width - 3, -7, "Rail2F")
		local hx, hz = house.size.X / 2, house.size.Z / 2
		for _, p in { v(-11, hz + 3.5), v(hx + 3.5, 3), v(-hx - 3.5, 5), v(8, -hz - 3.5) } do
			local q = SweetsLayout.houseToMap(house, p.X, p.Z)
			addAt(house.id, q.X, q.Z, "HouseWall")
		end
	end

	-- 왕케이크 둘레
	ringAround("Square", Z.Square, SweetsLayout.CAKE_TIERS[1][1] + 4, 6, 18, "Cake")

	-- 초콜릿 폭포·강·못
	for _, side in { -1, 1 } do
		addAt("ChocoLake", SweetsLayout.FALLS.X + side * 21, SweetsLayout.FALLS.Z - 2, "Falls")
	end
	ringAround("ChocoLake", SweetsLayout.LAKE.center, SweetsLayout.LAKE.radius + 6, 9, 20, "ChocoShore")
	for _, b in SweetsLayout.BRIDGES do
		for _, side in { -1, 1 } do
			addAt(nil, b.center.X - side * 10, b.center.Z + side * (b.length / 2 - 1), "WaferBridge")
		end
	end

	-- 아이스크림 언덕
	for i, c in SweetsLayout.CONES do
		ringAround(nil, c, 8, 3, i * 40, "IceCream")
	end
	for i, c in SweetsLayout.POPSICLES do
		ringAround(nil, c, 5.5, 2, i * 55, "Popsicle")
	end

	-- 솜사탕 숲
	ringAround(nil, SweetsLayout.COTTON_CART, 7.5, 5, 30, "CottonCart")

	-- 도넛 마당
	for _, c in SweetsLayout.DONUT_ARCHES do
		for _, side in { -1, 1 } do
			addAt(nil, c.X + side * 9, c.Z + side * 5, "DonutArch")
		end
	end
	for i, c in SweetsLayout.DONUT_FLATS do
		ringAround(nil, c, 8.5, 2, i * 70, "BigDonut")
	end
	for i, c in SweetsLayout.MACARONS do
		ringAround(nil, c, 7, 2, i * 50, "Macaron")
	end

	-- 젤리 곰 마당
	for i, c in SweetsLayout.BEARS do
		ringAround(nil, c, 7.5, 2, i * 47 + 20, "GummyBear")
	end
	for i, c in SweetsLayout.JELLY_CUBES do
		ringAround(nil, c, 6.5, 2, i * 80, "JellyCube")
	end

	-- 가로등 아래, 지팡이 사탕 문 옆
	for _, lamp in SweetsLayout.lampSpots() do
		addAt(nil, lamp.X + 1.7, lamp.Z + 1.7, "Lamp")
	end
	for _, side in { -1, 1 } do
		addAt(nil, side * 24, SweetsLayout.GATE_Z + 1, "CandyGate")
	end

	-- 장식 나무 밑동
	local n = 0
	for i, tree in SweetsLayout.sceneryTrees() do
		if tree.inside and i % 4 == 1 and n < 12 then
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
