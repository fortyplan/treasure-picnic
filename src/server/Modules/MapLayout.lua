--!strict
-- MapLayout: "소풍 공원" 맵의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- MapBuilder(파트·지형 생성)와 SpawnPlan(보물 후보 지점 계산)이 같은 값을 쓰도록 한 곳에 모았다.
-- 좌표 단위는 스터드. 평지 땅 높이가 y = 0. 남쪽(+Z)에 출발선, 북쪽(-Z)으로 들어간다.
--
-- v1.7 (기획서 4.3절): 440 x 440 크기의 진짜 지형(Roblox Terrain) 공원
--   * 북동쪽 큰 언덕(꼭대기 정자), 북서쪽 숲 언덕, 서쪽 연못(가로지르는 나무 다리),
--     연못에서 동쪽으로 흐르는 시냇물(돌다리·나무 다리), 가운데 동상 광장(분수),
--     포장 산책로와 흙길, 숲과 나무 울타리, 바깥쪽 둔덕
--   * groundHeight(x, z)가 지형 높이를 그대로 계산하므로 보물·소품·NPC가 땅에 맞게 놓인다

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local MapLayout = {}

-- 맵 정보 (MapRegistry가 읽는다)
MapLayout.ID = "PicnicPark"
MapLayout.NAME_KEY = "Map.PicnicPark"
MapLayout.ID_PREFIX = "PP" -- 보물 후보 지점 ID 앞머리
MapLayout.ORIGIN = Vector3.zero -- 맵 중심의 월드 위치
MapLayout.SEED = 101 -- 소품 배치 난수 씨앗
MapLayout.LAYOUT_COUNT = 4
MapLayout.PROPS_PER_LAYOUT = 56
MapLayout.VERSION = 3 -- 지형을 바꾸면 올린다. 예전에 만든 맵이 있으면 새로 만든다

MapLayout.PARK_HALF_SIZE = 220 -- 공원은 440 x 440 (울타리 안)
MapLayout.HALF_SIZE = MapLayout.PARK_HALF_SIZE
MapLayout.LOBBY_CENTER = Vector3.new(0, 0, 450) -- 공원 울타리에서 약 160스터드 (보물 표시 반경 60보다 훨씬 멀리)
MapLayout.LOBBY_HALF_SIZE = 70
MapLayout.START_LINE_Z = 190
MapLayout.WATER_LEVEL = -1 -- 연못·시냇물 수면 높이

-- 지형을 만드는 범위 (로컬 좌표, 4의 배수). 울타리 밖 둔덕과 숲까지 포함
MapLayout.TERRAIN = { minX = -300, maxX = 300, minZ = -300, maxZ = 300, minY = -12, maxY = 40 }

-- 구역 7개
MapLayout.ZONES = {
	Pond = Vector3.new(-110, 0, -5),
	Playground = Vector3.new(125, 0, 75),
	Hill = Vector3.new(110, 0, -135),
	Picnic = Vector3.new(-115, 0, 115),
	Flowers = Vector3.new(-5, 0, -120),
	Camp = Vector3.new(-178, 0, -100),
	Plaza = Vector3.new(0, 0, 55),
}
MapLayout.ZONE_ORDER = { "Pond", "Playground", "Hill", "Picnic", "Flowers", "Camp", "Plaza" }

-- 연못 (타원, 가장자리는 살짝 구불구불)
MapLayout.POND_RADIUS_X = 44
MapLayout.POND_RADIUS_Z = 33

-- 언덕
MapLayout.HILL = { center = Vector3.new(110, 0, -135), radius = 80, height = 24, flat = 10 }
MapLayout.FOREST_HILL = { center = Vector3.new(-150, 0, -175), radius = 55, height = 12 }

-- 동상 광장
MapLayout.PLAZA_COBBLE_RADIUS = 24
MapLayout.FOUNTAIN_RADIUS = 9
MapLayout.PLAZA_BENCH_ANGLES = { 60, 120, 240, 300 }
MapLayout.PLAZA_BENCH_RADIUS = 17

-- 놀이터 세부 위치 (구역 중심 기준 오프셋)
MapLayout.PLAYGROUND_TOWER = Vector3.new(-8, 0, 5)
MapLayout.PLAYGROUND_SWING = Vector3.new(10, 0, -8)
MapLayout.PLAYGROUND_GYM = Vector3.new(8, 0, 10)
MapLayout.PLAYGROUND_SANDBOX_HALF = 20

-- 소풍존
MapLayout.PICNIC_MATS = { Vector3.new(-12, 0, -8), Vector3.new(6, 0, -10), Vector3.new(-4, 0, 10) }
MapLayout.PICNIC_BENCHES = { Vector3.new(16, 0, 4), Vector3.new(16, 0, 14) }

-- 꽃밭: 화단 4개 (구역 중심 기준)
MapLayout.FLOWER_BEDS = {
	Vector3.new(-10, 0, -7),
	Vector3.new(-10, 0, 7),
	Vector3.new(10, 0, -7),
	Vector3.new(10, 0, 7),
}
MapLayout.FLOWER_BED_SIZE = Vector3.new(14, 0.8, 8)

-- 캠핑존
MapLayout.CAMP_TENT = Vector3.new(0, 0, -8)
MapLayout.CAMP_FIRE = Vector3.new(0, 0, 6)

-- 평평하게 다진 곳 (높이 0)
MapLayout.PADS = {
	{ center = Vector3.new(0, 0, 195), radius = 40, height = 0 }, -- 출발선
	{ center = MapLayout.ZONES.Plaza, radius = 28, height = 0 },
	{ center = MapLayout.ZONES.Playground, radius = 32, height = 0 },
	{ center = MapLayout.ZONES.Picnic, radius = 28, height = 0 },
	{ center = MapLayout.ZONES.Flowers, radius = 24, height = 0 },
	{ center = MapLayout.ZONES.Camp, radius = 18, height = 0 },
}

-- 산책로 (가운데 선, 폭, 지형 재질)
local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end
MapLayout.PATHS = {
	{ name = "Main", width = 8, material = "Pavement", points = { v(0, 232), v(0, -100) } },
	{ name = "West", width = 7, material = "Pavement", points = { v(0, 55), v(-50, 72), v(-90, 100), v(-115, 115) } },
	{ name = "East", width = 7, material = "Pavement", points = { v(0, 55), v(60, 62), v(125, 75) } },
	{
		name = "PondWalk",
		width = 6,
		material = "Ground",
		points = { v(-115, 115), v(-110, 72), v(-110, -55), v(-130, -74), v(-178, -100) },
	},
	{
		name = "HillTrail",
		width = 6,
		material = "Ground",
		points = { v(0, -62), v(40, -82), v(75, -108), v(110, -135) },
	},
	{
		name = "EastLoop",
		width = 6,
		material = "Ground",
		points = { v(125, 75), v(155, 10), v(160, -42), v(150, -80), v(128, -112) },
	},
}

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------

-- 시냇물 가운데 선 (연못 동쪽 끝에서 동쪽으로)
function MapLayout.streamZ(x: number): number
	return -28 + 16 * math.sin((x + 60) / 42)
end
local STREAM_START_X = -75
local STREAM_BED, STREAM_HALF, STREAM_BANK = -1.6, 5, 12

-- 시냇물까지 거리 (시냇물이 없는 곳은 아주 큰 값)
local function streamDistance(x: number, z: number): number
	if x < STREAM_START_X then
		return math.huge
	end
	local slope = 16 / 42 * math.cos((x + 60) / 42)
	return math.abs(z - MapLayout.streamZ(x)) / math.sqrt(1 + slope * slope)
end
MapLayout.streamDistance = streamDistance

-- 연못 중심 기준 "정규화 거리" (1 = 연못 가장자리 기준선)
local function pondRatio(x: number, z: number): number
	local c = MapLayout.ZONES.Pond
	local dx, dz = (x - c.X) / MapLayout.POND_RADIUS_X, (z - c.Z) / MapLayout.POND_RADIUS_Z
	local a = math.atan2(dz, dx)
	return math.sqrt(dx * dx + dz * dz) * (1 + 0.07 * math.sin(3 * a) + 0.04 * math.cos(5 * a))
end
MapLayout.pondRatio = pondRatio

-- 연못 가장자리에서 ratio만큼 떨어진 점 (angle: 도)
function MapLayout.pondPoint(ratio: number, degrees: number): Vector3
	local c = MapLayout.ZONES.Pond
	local a = math.rad(degrees)
	local dx, dz = math.cos(a), math.sin(a)
	-- 같은 방향에서 pondRatio가 ratio가 되는 거리 (pondRatio는 거리에 비례)
	local unit = pondRatio(c.X + dx * MapLayout.POND_RADIUS_X, c.Z + dz * MapLayout.POND_RADIUS_Z)
	local s = ratio / unit
	return Vector3.new(c.X + dx * MapLayout.POND_RADIUS_X * s, 0, c.Z + dz * MapLayout.POND_RADIUS_Z * s)
end

local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, MapLayout.PATHS)
end
MapLayout.pathDistance = pathDistance

-- 물을 파기 전 높이 (잔잔한 굴곡 + 언덕 + 바깥 둔덕)
MapLayout.pathDistance = pathDistance

local function landHeight(x: number, z: number): number
	-- 잔잔한 굴곡은 0 이상 (평지보다 낮아지면 물웅덩이가 생기므로)
	local u = 0.8 * (1 + math.sin(x / 31 + 1.3) * math.cos(z / 27)) + 0.3 * (1 + math.sin((x + z) / 19))
	u *= smoothstep(6, 16, pathDistance(x, z)) -- 길은 평평하게
	local hill = MapLayout.HILL
	local fh = MapLayout.FOREST_HILL
	local h = u
		+ bump((Vector3.new(x, 0, z) - hill.center).Magnitude, hill.radius, hill.height, hill.flat)
		+ bump((Vector3.new(x, 0, z) - fh.center).Magnitude, fh.radius, fh.height)
	local e = math.max(math.abs(x), math.abs(z)) - MapLayout.HALF_SIZE
	if e > 6 then
		h += 18 * smoothstep(6, 55, e) + 2 * math.sin(x / 13) * math.cos(z / 11) * smoothstep(6, 30, e)
	end
	return TerrainShape.applyPads(x, z, h, MapLayout.PADS, function()
		return 0
	end)
end

function MapLayout.groundHeight(x: number, z: number): number
	local h = landHeight(x, z)
	-- 연못
	local r = pondRatio(x, z)
	if r < 1.35 then
		if r < 1 then
			h = -1.8 - 5 * (1 - r * r)
		else
			h = lerp(-1.8, h, smoothstep(1, 1.35, r))
		end
	end
	-- 시냇물
	local w = streamDistance(x, z)
	if w < STREAM_BANK then
		local bed = if w < STREAM_HALF then STREAM_BED - 2 * (1 - (w / STREAM_HALF) ^ 2) else STREAM_BED
		h = math.min(h, lerp(bed, h, smoothstep(STREAM_HALF, STREAM_BANK, w)))
	end
	return h
end

function MapLayout.isWater(x: number, z: number): boolean
	return MapLayout.groundHeight(x, z) < MapLayout.WATER_LEVEL + 0.1
end

-- 지형 재질 (TerrainBuilder가 부른다). slope: 기울기
function MapLayout.terrainMaterial(x: number, z: number, h: number, slope: number): string
	if h < MapLayout.WATER_LEVEL + 0.4 then
		return "Mud" -- 물 밑과 물가
	end
	if slope > 0.9 then
		return "Rock"
	end
	local plaza = MapLayout.ZONES.Plaza
	if (Vector3.new(x, 0, z) - plaza).Magnitude < MapLayout.PLAZA_COBBLE_RADIUS then
		return "Cobblestone"
	end
	for _, path in MapLayout.PATHS do
		if TerrainShape.polylineDistance(x, z, path.points) < path.width / 2 then
			return path.material
		end
	end
	if (Vector3.new(x, 0, z) - MapLayout.ZONES.Camp).Magnitude < 12 then
		return "Ground"
	end
	if (Vector3.new(x, 0, z) - MapLayout.FOREST_HILL.center).Magnitude < MapLayout.FOREST_HILL.radius + 10 then
		return "LeafyGrass"
	end
	if math.max(math.abs(x), math.abs(z)) > MapLayout.HALF_SIZE + 8 then
		return "LeafyGrass"
	end
	if math.sin(x / 23) * math.cos(z / 19) > 0.55 then
		return "LeafyGrass"
	end
	return "Grass"
end

---------------------------------------------------------------------------
-- 다리 (지형 위에 놓는 파트). 길이는 물과 둑을 넉넉히 덮도록 계산한다
---------------------------------------------------------------------------

-- (x, z)에서 (dx, dz) 방향으로, 땅이 물가 둑보다 높아질 때까지의 거리
local function spanTo(x: number, z: number, dx: number, dz: number): number
	local d = 0
	while d < 80 and MapLayout.groundHeight(x + dx * d, z + dz * d) < -0.25 do
		d += 1
	end
	return d + 3
end

local function makeBridge(id: string, x: number, z: number, width: number, deckTop: number, style: string)
	local north = spanTo(x, z, 0, -1)
	local south = spanTo(x, z, 0, 1)
	return {
		id = id,
		center = Vector3.new(x, 0, z + (south - north) / 2), -- 다리 가운데
		length = north + south,
		width = width,
		deckTop = deckTop,
		style = style, -- "Stone" | "Wood"
	}
end

MapLayout.BRIDGES = {
	makeBridge("StoneBridge", 0, MapLayout.streamZ(0), 10, 1.6, "Stone"),
	makeBridge("PondBridge", -110, MapLayout.ZONES.Pond.Z, 7, 1.0, "Wood"),
	makeBridge("EastBridge", 160, MapLayout.streamZ(160), 7, 1.4, "Wood"),
}
MapLayout.BRIDGE_RAMP = 6 -- 다리 양 끝 경사로 길이

-- 연못가 갈대 수풀 (각도, 도). 다리·시냇물 자리는 비운다
MapLayout.REED_ANGLES = { 15, 45, 120, 150, 180, 210, 240, 300, 330 }
MapLayout.REED_RATIO = 1.27
MapLayout.SHORE_ROCK_ANGLES = { 30, 135, 195, 225, 315 }
MapLayout.SHORE_ROCK_RATIO = 1.2

-- 밤에만 켜지는 가로등 12개 (길 옆)
function MapLayout.lampSpots(): { Vector3 }
	return {
		v(6, 160),
		v(6, 110),
		v(-6, 18),
		v(6, -40),
		v(-6, -80),
		v(-46, 79),
		v(-86, 107),
		v(55, 69),
		v(92, 64),
		v(-104, 60),
		v(-120, -72),
		v(42, -90),
	}
end

-- 가장 가까운 구역 이름
function MapLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Pond", math.huge
	for _, name in MapLayout.ZONE_ORDER do
		local c = MapLayout.ZONES[name]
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

-- 물, 길, 다진 곳(구조물), 급경사 (장식 나무와 소품 공통)
local function isBlockedBase(x: number, z: number): boolean
	if pondRatio(x, z) < 1.45 or streamDistance(x, z) < 14 then
		return true
	end
	if pathDistance(x, z) < 5 then
		return true
	end
	if z > 160 and math.abs(x) < 40 then
		return true -- 출발선 주변
	end
	local Z = MapLayout.ZONES
	if near(x, z, Z.Plaza, 30) or near(x, z, Z.Picnic, 25) or near(x, z, Z.Camp, 17) then
		return true
	end
	if inBox(x, z, Z.Playground, 28, 28) or inBox(x, z, Z.Flowers, 22, 16) then
		return true
	end
	if near(x, z, MapLayout.HILL.center, 14) then
		return true -- 정자
	end
	for _, lamp in MapLayout.lampSpots() do
		if near(x, z, lamp, 5) then
			return true
		end
	end
	if TerrainShape.slope(MapLayout.groundHeight, x, z) > 0.6 then
		return true
	end
	return false
end

-- 장식 나무 (고정): 숲 몇 군데 + 울타리 밖 두 줄. 소품 배치와 상관없이 늘 있다
local sceneryCache: { { position: Vector3, scale: number, inside: boolean } }? = nil
local GROVES = {
	{ center = v(-150, -175), radius = 50, count = 22 }, -- 북서쪽 숲 언덕
	{ center = v(175, 160), radius = 35, count = 8 },
	{ center = v(-180, 175), radius = 30, count = 7 },
	{ center = v(195, -5), radius = 22, count = 5 },
	{ center = v(40, -192), radius = 28, count = 7 },
	{ center = v(-200, 40), radius = 18, count = 4 },
}
function MapLayout.sceneryTrees()
	if sceneryCache then
		return sceneryCache
	end
	local rng = TerrainShape.rng(MapLayout.SEED * 31 + 7)
	local list = {}
	local function farFromOthers(p: Vector3, gap: number): boolean
		for _, t in list do
			if (t.position - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	local edge = MapLayout.HALF_SIZE - 6
	for _, grove in GROVES do
		local placed, tries = 0, 0
		while placed < grove.count and tries < grove.count * 30 do
			tries += 1
			local a, r = rng.range(0, math.pi * 2), grove.radius * math.sqrt(rng.next())
			local x, z = grove.center.X + math.cos(a) * r, grove.center.Z + math.sin(a) * r
			local p = Vector3.new(x, 0, z)
			if math.abs(x) < edge and math.abs(z) < edge and not isBlockedBase(x, z) and farFromOthers(p, 10) then
				table.insert(list, { position = p, scale = rng.range(1.0, 1.5), inside = true })
				placed += 1
			end
		end
	end
	-- 울타리 밖 숲 (두 줄)
	local half = MapLayout.HALF_SIZE
	for _, offset in { 14, 32, 52 } do
		local d = -half - offset
		while d <= half + offset do
			for _, p in
				{
					v(d, -half - offset),
					v(d, half + offset),
					v(-half - offset, d),
					v(half + offset, d),
				}
			do
				local jitter = Vector3.new(rng.range(-5, 5), 0, rng.range(-5, 5))
				local at = p + jitter
				local inStream = streamDistance(at.X, at.Z) < 14
				local behindStart = math.abs(at.X) < 30 and at.Z > 0 -- 대기실 쪽 길목은 비운다
				if not inStream and not behindStart then
					table.insert(list, { position = at, scale = rng.range(1.1, 1.7), inside = false })
				end
			end
			d += 20
		end
	end
	sceneryCache = list
	return list
end

-- 소품(나무, 바위 등)을 두면 안 되는 곳인지
function MapLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = MapLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	if isBlockedBase(x, z) then
		return true
	end
	for _, t in MapLayout.sceneryTrees() do
		if t.inside and near(x, z, t.position, 8) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (기획서 v1.6, 4.7절). 로컬 좌표. lookAt = 바라보는 곳. 힌트를 주는 NPC는 라운드마다 무작위로 고른다.
-- 보물 후보 지점과 NPC_CLEARANCE 이상 떨어지게 둔다 (tests/npc.spec.luau가 확인)
---------------------------------------------------------------------------
local P = MapLayout.ZONES.Picnic
MapLayout.NPCS = {
	{ id = "PP_Teacher1", role = "Teacher", position = v(14, 33), lookAt = v(0, 55) },
	{ id = "PP_Teacher2", role = "Teacher", position = v(98, 100), lookAt = v(125, 75) },
	{ id = "PP_Teacher3", role = "Teacher", position = v(-98, 54), lookAt = v(-110, -5) },
	{ id = "PP_Teacher4", role = "Teacher", position = v(-189, -101), lookAt = v(-178, -96) },
	{ id = "PP_Mom", role = "Mom", position = P + v(-5, 11), lookAt = P + v(-2.5, 9) },
	{ id = "PP_Kid", role = "Kid", position = P + v(-2.5, 9), lookAt = P + v(-5, 11) },
	{ id = "PP_Dad", role = "Dad", position = P + v(7, -11), lookAt = P + v(-3, 10) },
}

-- 소품 배치(Layout)에 쓰는 소품 종류 (여러 번 넣으면 더 자주 나옴)
MapLayout.PROP_KINDS =
	{ "Tree", "Tree", "Bush", "Bush", "Bush", "Rock", "Rock", "Rock", "Crate", "Crate", "Basket", "Stump", "Bench" }

-- 소품 종류별 쪽지 숨길 자리 (진짜 보물찾기처럼: 가지 위, 바위 밑·틈, 벤치 위 등)
-- offset은 소품 바닥 중심 기준 로컬 위치(높이 포함), approach는 봇이 서는 자리. 자세한 형식은 SpawnPlan.PropSpot
MapLayout.PROP_SPOTS = {
	Tree = {
		{
			pose = "Branch",
			offset = Vector3.new(1.6, 5.05, 0),
			approach = Vector3.new(2.8, 0, 1.4),
			spot = "TreeBranch",
		},
		{ pose = "Ground", offset = Vector3.new(-2.2, 0, 0.4), spot = "Tree" }, -- 나무 뿌리 옆
	},
	Bench = {
		{
			pose = "Seat",
			offset = Vector3.new(1.3, 2.32, -0.25),
			approach = Vector3.new(1.3, 0, -2.6),
			spot = "BenchSeat",
			unscaled = true,
		},
		{ pose = "Ground", offset = Vector3.new(-1, 0, 0.1), approach = Vector3.new(-1, 0, -2.6), unscaled = true }, -- 벤치 아래
	},
	-- 뒤져 보는 소품 (4.10절): 돋보기가 뜨고, 찾아보기 전에는 쪽지가 있는지 알 수 없다
	Bush = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.7, 0),
			approach = Vector3.new(3.2, 0, 1.6),
			spot = "BushIn",
		},
	},
	Rock = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(-0.1, 2.3, 1.2),
			approach = Vector3.new(4.2, 0, 0.8),
			spot = "RockUnder",
		},
	},
	Stump = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 1.75, 0),
			approach = Vector3.new(2.8, 0, 0),
			spot = "StumpIn",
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
	Basket = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 1.6, 0),
			approach = Vector3.new(0, 0, -2.8),
			spot = "BasketIn",
			unscaled = true,
		},
	},
}

---------------------------------------------------------------------------
-- 고정 구조 주변 보물 후보 지점 (SpawnPlan이 부른다)
--   add(zone, 로컬 위치, 힌트용 장소 이름?, 파트 위?, 봇이 서는 자리?), onGround(x, z) → 땅 위 로컬 위치, polar(중심, 반지름, 각도)
---------------------------------------------------------------------------
function MapLayout.fixedPoints(add, onGround, polar)
	local Z = MapLayout.ZONES
	local function dry(x: number, z: number): boolean
		return MapLayout.groundHeight(x, z) > MapLayout.WATER_LEVEL + 0.5
	end

	-- 연못: 갈대 수풀 바깥쪽, 물가 바위 바깥쪽 ("연못 근처 수풀")
	for _, angle in MapLayout.REED_ANGLES do
		local p = MapLayout.pondPoint(MapLayout.REED_RATIO + 0.14, angle)
		if dry(p.X, p.Z) then
			add("Pond", onGround(p.X, p.Z), "Bush")
		end
	end
	for _, angle in MapLayout.SHORE_ROCK_ANGLES do
		local p = MapLayout.pondPoint(MapLayout.SHORE_ROCK_RATIO + 0.15, angle)
		if dry(p.X, p.Z) then
			add("Pond", onGround(p.X, p.Z), "Rock")
		end
	end

	-- 다리: 양 끝 경사로 옆 ("연못 근처 다리 옆")
	for _, bridge in MapLayout.BRIDGES do
		local half = bridge.length / 2 + 2
		for _, dz in { -half, half } do
			for _, side in { -1, 1 } do
				local x, z = bridge.center.X + side * (bridge.width / 2 + 2.5), bridge.center.Z + dz
				if dry(x, z) then
					local p = onGround(x, z)
					add(MapLayout.nearestZone(p), p, "Bridge")
				end
			end
		end
	end

	-- 동상 광장: 분수대 둘레, 벤치 아래
	for i = 1, 8 do
		add("Plaza", polar(Z.Plaza, MapLayout.FOUNTAIN_RADIUS + 2.2, i * 45 + 22.5), "Statue")
	end
	for _, angle in MapLayout.PLAZA_BENCH_ANGLES do
		add("Plaza", polar(Z.Plaza, MapLayout.PLAZA_BENCH_RADIUS, angle), "Bench")
	end

	-- 놀이터
	local tower = Z.Playground + MapLayout.PLAYGROUND_TOWER
	-- 미끄럼틀 탑 아래. 탑 위에서는 높아서 못 줍는다: 봇은 탑 옆 땅에 선다
	add("Playground", onGround(tower.X, tower.Z), "Slide", nil, onGround(tower.X + 4.5, tower.Z))
	add("Playground", onGround(tower.X + 3.5, tower.Z - 18), "Slide") -- 미끄럼틀 끝 옆
	add("Playground", onGround(tower.X - 3.5, tower.Z + 9), "Slide") -- 계단 옆
	local swing = Z.Playground + MapLayout.PLAYGROUND_SWING
	add("Playground", onGround(swing.X - 3, swing.Z - 2.5), "Swing") -- 그네 아래
	add("Playground", onGround(swing.X + 3, swing.Z + 2.5), "Swing")
	add("Playground", onGround(swing.X - 7.5, swing.Z), "Swing") -- 그네 기둥 옆
	local gym = Z.Playground + MapLayout.PLAYGROUND_GYM
	-- 놀이대 아래. 낮아서 기어들 수 없으니 가장자리 쪽에 두어 옆에 서면 손이 닿게
	add("Playground", onGround(gym.X, gym.Z - 3), nil, nil, onGround(gym.X, gym.Z - 6))
	add("Playground", onGround(gym.X + 5, gym.Z + 5))
	local s = MapLayout.PLAYGROUND_SANDBOX_HALF - 2
	for _, corner in { v(-s, -s), v(s, -s), v(-s, s), v(s, s) } do
		add("Playground", onGround(Z.Playground.X + corner.X, Z.Playground.Z + corner.Z), "Sandbox")
	end

	-- 언덕: 정자 둘레, 중턱, 기슭
	local hill = MapLayout.HILL.center
	for i = 1, 6 do
		add("Hill", polar(hill, 10, i * 60 + 30), "Gazebo")
	end
	for _, ring in { { 26, 0 }, { 46, 20 }, { 64, 40 } } do
		for i = 1, 6 do
			local a = math.rad(i * 60 + ring[2])
			local x, z = hill.X + math.cos(a) * ring[1], hill.Z + math.sin(a) * ring[1]
			if pathDistance(x, z) > 3 and dry(x, z) and math.abs(x) < MapLayout.HALF_SIZE - 10 then
				if math.abs(z) < MapLayout.HALF_SIZE - 10 then
					add("Hill", onGround(x, z))
				end
			end
		end
	end

	-- 소풍존: 돗자리 모서리, 바구니, 벤치 아래·뒤
	for _, mat in MapLayout.PICNIC_MATS do
		local c = Z.Picnic + mat
		add("Picnic", onGround(c.X + 4, c.Z + 4), "Mat")
		add("Picnic", onGround(c.X - 4, c.Z - 4), "Mat")
	end
	add("Picnic", onGround(Z.Picnic.X - 9.5, Z.Picnic.Z - 8), "Basket") -- 바구니 옆
	for _, bench in MapLayout.PICNIC_BENCHES do
		local c = Z.Picnic + bench
		add("Picnic", onGround(c.X, c.Z), "Bench") -- 벤치 아래
		add("Picnic", onGround(c.X + 2.5, c.Z), "Bench") -- 벤치 뒤
	end

	-- 꽃밭: 화단 양 끝 + 가운데
	for _, bed in MapLayout.FLOWER_BEDS do
		local c = Z.Flowers + bed
		local half = MapLayout.FLOWER_BED_SIZE.X / 2 + 1.2
		add("Flowers", onGround(c.X - half, c.Z))
		add("Flowers", onGround(c.X + half, c.Z))
	end
	add("Flowers", onGround(Z.Flowers.X, Z.Flowers.Z))

	-- 캠핑존: 텐트 안, 텐트 옆, 통나무 의자 뒤
	local tent = Z.Camp + MapLayout.CAMP_TENT
	add("Camp", onGround(tent.X, tent.Z), "Tent")
	add("Camp", onGround(tent.X, tent.Z - 5.5), "Tent")
	add("Camp", onGround(tent.X + 5.5, tent.Z + 2), "Tent")
	local fire = Z.Camp + MapLayout.CAMP_FIRE
	add("Camp", onGround(fire.X + 6, fire.Z + 2), "Campfire")
	add("Camp", onGround(fire.X - 6, fire.Z + 2), "Campfire")
	add("Camp", onGround(fire.X, fire.Z + 5), "Campfire")

	-- 가로등 기둥 아래
	for _, lamp in MapLayout.lampSpots() do
		local p = onGround(lamp.X + 1.5, lamp.Z + 1.5)
		add(MapLayout.nearestZone(p), p, "Lamp")
	end

	-- 숲 나무 뿌리 근처 (공원 안 숲 나무 중 일부)
	local n = 0
	for i, t in MapLayout.sceneryTrees() do
		if t.inside and i % 2 == 0 then
			local a = math.rad(i * 77)
			local x, z = t.position.X + math.cos(a) * 2.6, t.position.Z + math.sin(a) * 2.6
			if not isBlockedBase(x, z) then
				local p = onGround(x, z)
				add(MapLayout.nearestZone(p), p, "Tree")
				n += 1
			end
		end
		if n >= 18 then
			break
		end
	end
end

return MapLayout
