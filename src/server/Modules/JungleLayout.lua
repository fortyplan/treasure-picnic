--!strict
-- JungleLayout: 다섯 번째 맵 "밀림 유적지"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 남쪽(+Z) 골짜기에 출발선, 북쪽(-Z)으로 갈수록 산이 높아진다.
--
-- 기획서 v1.30 (4.3절): 440 x 440 산과 밀림
--   * 다른 맵은 평지에 언덕을 얹었지만, 이 맵은 산이 먼저고 길(PATHS)과 터(PADS)를 산에 파서 만든다.
--     길 점의 Y가 그 자리 길 높이다. 골짜기(0~2) → 항아리 마당(10) → 대신전(22) → 보물 창고(24)
--   * 실내 3곳(ROOMS): 산 위 대신전, 산허리 보물 창고, 큰 폭포 뒤 동굴. 등불이 낮에도 켜져 있다
--   * 강은 폭포 못에서 시작해 수로 아치 밑을 지나 골짜기를 가로지른다 (돌다리, 나무다리 2개)

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local JungleLayout = {}

JungleLayout.ID = "JungleRuins"
JungleLayout.NAME_KEY = "Map.JungleRuins"
JungleLayout.ID_PREFIX = "JR"
JungleLayout.ORIGIN = Vector3.new(1200, 0, 1200) -- 해변(1200, 0)·과자 나라(0, 1200)와 멀리 (4의 배수)
JungleLayout.SEED = 527
JungleLayout.LAYOUT_COUNT = 4
JungleLayout.PROPS_PER_LAYOUT = 44 -- 실내 소품은 indoorProps가 더한다
JungleLayout.VERSION = 1

JungleLayout.HALF_SIZE = 220 -- 440 x 440
JungleLayout.START_LINE_Z = 190
JungleLayout.WATER_LEVEL = -1
JungleLayout.DRY_MARGIN = 0.25
JungleLayout.MAX_NOTE_GROUND = 28 -- 이보다 높은 산꼭대기에는 쪽지·소품을 두지 않는다

JungleLayout.TERRAIN = { minX = -280, maxX = 280, minZ = -280, maxZ = 280, minY = -12, maxY = 84 }

-- 지형 재질 색은 모든 맵이 함께 쓴다. 이 맵은 다른 맵이 쓰는 재질(Rock 절벽, Ground 흙길)만 써서 색을 바꾸지 않는다

JungleLayout.WATER = {
	WaterColor = Color3.fromRGB(48, 160, 160),
	WaterTransparency = 0.5,
}

-- 지붕 밑은 Ambient로만 밝다. 등불 빛이 보이도록 조금 어둡게 (쪽지는 보이는 밝기)
JungleLayout.LIGHTING = {
	Day = {
		lighting = {
			Brightness = 2.7,
			Ambient = Color3.fromRGB(82, 80, 74),
			OutdoorAmbient = Color3.fromRGB(128, 138, 122),
		},
		atmosphere = { Density = 0.28, Color = Color3.fromRGB(196, 218, 200) },
	},
	Sunset = { lighting = { Ambient = Color3.fromRGB(92, 78, 70) } },
	Night = { lighting = { Ambient = Color3.fromRGB(70, 74, 92) } },
} :: { [string]: any }

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

---------------------------------------------------------------------------
-- 실내 3곳. floor = 바닥 윗면, half = 안쪽 절반 크기, doors = 문 (side 벽의 가운데에서 at만큼 떨어진 곳)
---------------------------------------------------------------------------
export type Room = {
	id: string,
	center: Vector3,
	half: Vector3,
	floor: number,
	height: number,
	doors: { { side: string, at: number, width: number } },
	slots: { { at: Vector3, face: string } }, -- 뒤져 볼 소품 자리 (방 좌표), face = 앞면이 보는 쪽
	kinds: { string },
	pick: number, -- 배치마다 slots 중 몇 곳을 쓰는지
}

JungleLayout.ROOM_WALL = 2
JungleLayout.DOOR_HEIGHT = 10
JungleLayout.ROOMS = {
	{
		id = "Temple",
		center = v(0, -120),
		half = v(26, 18),
		floor = 22.6,
		height = 17,
		doors = {
			{ side = "S", at = 0, width = 11 },
			{ side = "W", at = 4, width = 8 },
			{ side = "E", at = 4, width = 8 },
		},
		slots = {
			{ at = v(-20, -16), face = "S" },
			{ at = v(-12, -16), face = "S" },
			{ at = v(12, -16), face = "S" },
			{ at = v(20, -16), face = "S" },
			{ at = v(-24, -8), face = "E" },
			{ at = v(24, -8), face = "W" },
			{ at = v(-19, 16), face = "N" },
			{ at = v(-10.5, 16), face = "N" },
			{ at = v(10.5, 16), face = "N" },
			{ at = v(19, 16), face = "N" },
		},
		kinds = { "RuinChest", "RuinJar", "MiniIdol" },
		pick = 6,
	},
	{
		id = "Treasury",
		center = v(-140, -128),
		half = v(20, 16),
		floor = 24.6,
		height = 15,
		doors = { { side = "S", at = 0, width = 9 }, { side = "E", at = 6, width = 8 } },
		slots = {
			{ at = v(-15, -14), face = "S" },
			{ at = v(-7, -14), face = "S" },
			{ at = v(7, -14), face = "S" },
			{ at = v(15, -14), face = "S" },
			{ at = v(-18, -6), face = "E" },
			{ at = v(-18, 2), face = "E" },
			{ at = v(18, -6), face = "W" },
			{ at = v(-13, 14), face = "N" },
			{ at = v(12, 14), face = "N" },
		},
		kinds = { "RuinChest", "RuinChest", "RuinJar" },
		pick = 7,
	},
	{
		id = "Cave",
		center = v(130, -130),
		half = v(18, 19),
		floor = 2.2,
		height = 15,
		doors = { { side = "S", at = 0, width = 13 } },
		slots = {
			{ at = v(-12, -17), face = "S" },
			{ at = v(-3, -17), face = "S" },
			{ at = v(-16, -8), face = "E" },
			{ at = v(-16, 2), face = "E" },
			{ at = v(-16, 11), face = "E" },
			{ at = v(16, 11), face = "W" },
			{ at = v(16, -12), face = "W" },
		},
		kinds = { "RuinJar", "RuinChest", "MiniIdol" },
		pick = 5,
	},
} :: { Room }

-- 구역 9개
JungleLayout.ZONES = {
	Temple = v(0, -118), -- 대신전
	Treasury = v(-140, -120), -- 보물 창고
	Cave = v(130, -134), -- 폭포 뒤 등불 동굴
	Falls = v(126, -78), -- 큰 폭포
	Aqueduct = v(150, 4), -- 수로 아치
	Idols = v(0, 40), -- 석상 길
	Pottery = v(-135, 18), -- 항아리 마당
	GiantTree = v(-128, 130), -- 큰 나무
	ExpeditionCamp = v(112, 132), -- 탐험대 캠프
} :: { [string]: Vector3 }
JungleLayout.ZONE_ORDER =
	{ "Temple", "Treasury", "Cave", "Falls", "Aqueduct", "Idols", "Pottery", "GiantTree", "ExpeditionCamp" }

local Z = JungleLayout.ZONES

---------------------------------------------------------------------------
-- 길 (Y = 길 높이)과 터
---------------------------------------------------------------------------
local function p(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

JungleLayout.PATHS = {
	{
		name = "Main",
		width = 12,
		material = "Cobblestone",
		points = { p(0, 0, 232), p(0, 0, 120), p(0, 1, 60), p(0, 2, -18) },
	},
	{ name = "Stairs", width = 20, material = "Cobblestone", points = { p(0, 2, -18), p(0, 22, -58), p(0, 22, -98) } },
	{
		name = "West",
		width = 8,
		material = "Ground",
		points = { p(0, 1, 60), p(-50, 3, 56), p(-95, 8, 34), p(-116, 10, 24) },
	},
	{
		name = "Ridge",
		width = 8,
		material = "Ground",
		points = { p(-140, 10, 2), p(-160, 15, -24), p(-152, 21, -60), p(-140, 24, -92), p(-140, 24, -108) },
	},
	{
		name = "High",
		width = 8,
		material = "Ground",
		points = { p(-114, 24, -100), p(-74, 23, -96), p(-44, 22, -112), p(-32, 22, -116) },
	},
	{
		name = "East",
		width = 8,
		material = "Ground",
		points = {
			p(0, 1, 60),
			p(50, 2, 48),
			p(100, 1, 32),
			p(114, 1, -20),
			p(97, 1.6, -60),
			p(97, 1.8, -96),
			p(110, 1.8, -106),
			p(130, 1.8, -107),
		},
	},
	{
		name = "Climb",
		width = 8,
		material = "Ground",
		points = { p(97, 1.6, -62), p(76, 9, -50), p(60, 16, -76), p(42, 22, -98), p(32, 22, -114) },
	},
	{
		name = "SouthWest",
		width = 8,
		material = "Ground",
		points = { p(0, 0, 130), p(-54, 0.6, 130), p(-96, 1.5, 130), p(-112, 3, 130) },
	},
	{
		name = "TreeLink",
		width = 7,
		material = "Ground",
		points = { p(-130, 3, 108), p(-136, 7, 72), p(-135, 10, 40) },
	},
	{ name = "SouthEast", width = 8, material = "Ground", points = { p(0, 0, 130), p(60, 0.4, 138), p(92, 1, 134) } },
	{ name = "CampLink", width = 7, material = "Ground", points = { p(110, 1, 114), p(110, 1, 70), p(101, 1, 34) } },
}

-- 네모난 터 (방과 앞마당)와 둥근 터. blend가 짧을수록 둘레가 절벽이 된다
local BOXES = {
	{ x0 = -44, x1 = 44, z0 = -147, z1 = -60, h = 22, blend = 9 }, -- 대신전
	{ x0 = -167, x1 = -113, z0 = -150, z1 = -90, h = 24, blend = 9 }, -- 보물 창고
	{ x0 = 106, x1 = 154, z0 = -155, z1 = -106, h = 1.8, blend = 6 }, -- 폭포 뒤 동굴
}
local PADS = {
	{ center = v(0, 195), radius = 40, height = 0 }, -- 출발선
	{ center = Z.Pottery, radius = 26, height = 10, blend = 12 },
	{ center = Z.GiantTree, radius = 24, height = 3, blend = 14 },
	{ center = Z.ExpeditionCamp, radius = 24, height = 1, blend = 14 },
	{ center = v(0, 44), radius = 24, height = 1.3, blend = 16 }, -- 석상 길
	{ center = v(116, -72), radius = 28, height = 1.5, blend = 12 }, -- 폭포 못가 (길에서 폭포가 보이게 트인 자리)
}

-- 대신전 돌계단: 앞(남쪽)이 낮다. 지형을 조금 낮추고 그 위에 돌 디딤판을 놓는다
JungleLayout.STAIR = { width = 22, z0 = -18, z1 = -58, y0 = 2, y1 = 22, steps = 20 }

---------------------------------------------------------------------------
-- 물
---------------------------------------------------------------------------
JungleLayout.BASIN = { center = v(130, -78), radius = 22 } -- 폭포 못
JungleLayout.POND = { center = v(152, 4), radius = 23 } -- 수로 밑 연못
JungleLayout.RIVER_HALF = 8
JungleLayout.RIVER = {
	v(130, -78),
	v(148, -44),
	v(152, 4),
	v(150, 60),
	v(112, 88),
	v(50, 93),
	v(0, 92),
	v(-50, 98),
	v(-78, 135),
	v(-95, 190),
	v(-112, 290),
}
JungleLayout.FALLS = { center = v(130, -99), width = 28, top = 44 } -- 절벽 앞면의 물줄기
JungleLayout.AQUEDUCT = { z = 4, pillars = { 122, 142, 162, 182 }, top = 25, depth = 6 }

JungleLayout.BRIDGES = {
	{ id = "StoneBridge", center = v(0, 92), length = 36, width = 13, deckTop = 1.8, style = "Stone", yaw = 0 },
	{ id = "VineBridge", center = v(-74, 130), length = 38, width = 8, deckTop = 2, style = "Wood", yaw = math.pi / 2 },
	{ id = "CampBridge", center = v(110, 89), length = 38, width = 8, deckTop = 2, style = "Wood", yaw = 0 },
}

-- 강·못 가장자리까지 거리 (음수 = 물 안쪽)
local function riverDistance(x: number, z: number): number
	local d = TerrainShape.polylineDistance(x, z, JungleLayout.RIVER) - JungleLayout.RIVER_HALF
	for _, pool in { JungleLayout.BASIN, JungleLayout.POND } do
		d = math.min(d, (v(x, z) - pool.center).Magnitude - pool.radius)
	end
	return d
end
JungleLayout.riverDistance = riverDistance

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------
local PEAKS = {
	{ center = v(0, -214), radius = 74, height = 52 },
	{ center = v(-84, -198), radius = 46, height = 34 },
	{ center = v(70, -200), radius = 48, height = 30 },
	{ center = v(-196, -62), radius = 62, height = 46 },
	{ center = v(130, -160), radius = 66, height = 30 },
	{ center = v(204, -8), radius = 62, height = 54 },
	{ center = v(196, 92), radius = 46, height = 34 },
	{ center = v(-196, 172), radius = 56, height = 44 },
	{ center = v(196, 178), radius = 56, height = 42 },
	{ center = v(-58, 2), radius = 38, height = 24 },
	{ center = v(56, -4), radius = 38, height = 26 },
	{ center = v(-66, 178), radius = 34, height = 20 },
	{ center = v(70, 188), radius = 34, height = 19 },
	{ center = v(-200, 62), radius = 48, height = 34 },
}

local function wildHeight(x: number, z: number): number
	local at = v(x, z)
	local rise = smoothstep(14, -90, z)
	local h = 1.6 + 1.3 * math.sin(x / 29 + 1) * math.cos(z / 25) + 0.6 * math.sin((x + z) / 12)
	h += 23 * rise + 2.4 * rise * math.sin(x / 13) * math.sin(z / 17)
	for _, peak in PEAKS do
		h += bump((at - peak.center).Magnitude, peak.radius, peak.height)
	end
	-- 울타리 대신 산이 맵을 두른다
	local e = math.max(math.abs(x), math.abs(z)) - JungleLayout.HALF_SIZE
	return math.min(h + 24 * smoothstep(-8, 44, e), 80)
end

local function boxDistance(x: number, z: number, b): number
	local dx = math.max(b.x0 - x, 0, x - b.x1)
	local dz = math.max(b.z0 - z, 0, z - b.z1)
	return math.sqrt(dx * dx + dz * dz)
end

-- 길 중심까지 거리와 그 자리의 길 높이
local function pathAt(points: { Vector3 }, x: number, z: number): (number, number)
	local best, height = math.huge, 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		local cx, cz = a.X + dx * t - x, a.Z + dz * t - z
		local d = cx * cx + cz * cz
		if d < best then
			best, height = d, lerp(a.Y, b.Y, t)
		end
	end
	return math.sqrt(best), height
end

local PATH_BLEND = 11
function JungleLayout.groundHeight(x: number, z: number): number
	local h = wildHeight(x, z)
	for _, b in BOXES do
		local d = boxDistance(x, z, b)
		if d < b.blend then
			h = lerp(h, b.h, smoothstep(b.blend, 0, d))
		end
	end
	h = TerrainShape.applyPads(x, z, h, PADS, wildHeight)
	for _, path in JungleLayout.PATHS do
		local d, height = pathAt(path.points, x, z)
		local half = path.width / 2
		if d < half + PATH_BLEND then
			h = lerp(h, height, smoothstep(half + PATH_BLEND, half + 1, d))
		end
	end
	local s = JungleLayout.STAIR
	if math.abs(x) < s.width / 2 and z < s.z0 - 1 and z > s.z1 + 1 then
		h -= 1.4 -- 디딤판이 땅에 묻히지 않게
	end
	local d = riverDistance(x, z)
	if d < 6 then
		h = lerp(-5, h, smoothstep(-5, 5, d))
	end
	return h
end

function JungleLayout.isWater(x: number, z: number): boolean
	return riverDistance(x, z) < 6 and JungleLayout.groundHeight(x, z) < JungleLayout.WATER_LEVEL + 0.1
end

local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, JungleLayout.PATHS)
end
JungleLayout.pathDistance = pathDistance

function JungleLayout.terrainMaterial(x: number, z: number, h: number, slope: number): string
	if h < JungleLayout.WATER_LEVEL + 0.8 then
		return "Ground"
	end
	if slope > 0.85 then
		return "Rock"
	end
	for _, path in JungleLayout.PATHS do
		if TerrainShape.polylineDistance(x, z, path.points) < path.width / 2 then
			return path.material
		end
	end
	for _, b in BOXES do
		if boxDistance(x, z, b) == 0 then
			return if math.sin(x / 5) * math.cos(z / 6) > 0.1 then "Grass" else "Cobblestone"
		end
	end
	return if math.sin(x / 19) + math.cos(z / 23) + 0.5 * math.sin((x - z) / 9) > 0.2 then "LeafyGrass" else "Grass"
end

function JungleLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Idols", math.huge
	for _, name in JungleLayout.ZONE_ORDER do
		if name ~= "Cave" then -- 동굴은 안에 있는 것만 (Room이 직접 정한다)
			local d = (v(position.X, position.Z) - Z[name]).Magnitude
			if d < bestDist then
				best, bestDist = name, d
			end
		end
	end
	return best
end

---------------------------------------------------------------------------
-- 구조물 자리
---------------------------------------------------------------------------
JungleLayout.IDOLS = { -- 큰 석상: 위치, 바라보는 쪽 (길을 본다)
	{ position = v(-17, 74), yaw = -math.pi / 2 },
	{ position = v(17, 74), yaw = math.pi / 2 },
	{ position = v(-17, 40), yaw = -math.pi / 2 },
	{ position = v(17, 40), yaw = math.pi / 2 },
	{ position = v(-17, 16), yaw = -math.pi / 2 },
	{ position = v(17, 16), yaw = math.pi / 2 },
}
JungleLayout.GUARDIANS = { v(-18, -14), v(18, -14) } -- 돌계단 양옆의 큰 얼굴
JungleLayout.COLUMNS = { -- 무너진 기둥: 위치, 높이
	{ position = v(-38, -68), height = 13 },
	{ position = v(38, -68), height = 9 },
	{ position = v(-25, -68), height = 5 },
	{ position = v(25, -68), height = 12 },
	{ position = v(-39, -138), height = 10 },
	{ position = v(39, -138), height = 14 },
	{ position = v(-160, -96), height = 11 },
	{ position = v(-120, -94), height = 6 },
	{ position = v(-152, 38), height = 9 },
	{ position = v(-116, 2), height = 7 },
	{ position = v(88, -8), height = 8 },
	{ position = v(84, 14), height = 12 },
}
JungleLayout.KILN = v(-151, 12)
JungleLayout.BIG_JARS = { v(-126, 6), v(-122, 34), v(-146, 30), v(-150, -1) }
JungleLayout.POTTERY_WALLS = { -- 허물어진 벽: 가운데, 길이, 방향
	{ center = v(-158, 22), length = 14, yaw = math.pi / 2 },
	{ center = v(-124, 14), length = 11, yaw = 0.3 },
}
JungleLayout.GIANT_TREE = { center = v(-132, 131), radius = 6 }
JungleLayout.TENTS = { { position = v(122, 144), yaw = -2.6 }, { position = v(103, 146), yaw = 2.9 } }
JungleLayout.CAMPFIRE = v(112, 131)
JungleLayout.CAMP_TABLE = v(126, 126)
JungleLayout.CANOE = v(78, 108)

local ROUND: { { center: Vector3, radius: number } } = {}
local function round(center: Vector3, radius: number)
	table.insert(ROUND, { center = center, radius = radius })
end
for _, idol in JungleLayout.IDOLS do
	round(idol.position, 4.6)
end
for _, c in JungleLayout.GUARDIANS do
	round(c, 6.5)
end
for _, c in JungleLayout.COLUMNS do
	round(c.position, 3)
end
for _, c in JungleLayout.BIG_JARS do
	round(c, 3)
end
for _, x in JungleLayout.AQUEDUCT.pillars do
	round(v(x, JungleLayout.AQUEDUCT.z), 5.5)
end
for _, tent in JungleLayout.TENTS do
	round(tent.position, 6)
end
round(JungleLayout.KILN, 6)
round(JungleLayout.GIANT_TREE.center, 11)
round(JungleLayout.CAMPFIRE, 4)
round(JungleLayout.CAMP_TABLE, 5)
round(JungleLayout.CANOE, 5.5)

local function near(x: number, z: number, center: Vector3, radius: number): boolean
	local dx, dz = x - center.X, z - center.Z
	return dx * dx + dz * dz < radius * radius
end

local function roomAt(x: number, z: number, pad: number): string?
	for _, room in JungleLayout.ROOMS do
		if math.abs(x - room.center.X) < room.half.X + pad and math.abs(z - room.center.Z) < room.half.Z + pad then
			return room.id
		end
	end
	return nil
end

-- 방 안쪽 (SearchService: 벽 너머에서는 못 뒤진다)
function JungleLayout.houseAt(x: number, z: number): string?
	return roomAt(x, z, 0)
end
function JungleLayout.isIndoors(x: number, z: number): boolean
	return roomAt(x, z, 0) ~= nil
end

local function isDry(x: number, z: number): boolean
	return JungleLayout.groundHeight(x, z) > JungleLayout.WATER_LEVEL + JungleLayout.DRY_MARGIN
end
JungleLayout.isDry = isDry

local function inStructure(x: number, z: number, pad: number?): boolean
	local r = pad or 0
	if roomAt(x, z, JungleLayout.ROOM_WALL + 1 + r) then
		return true
	end
	-- 폭포 절벽 밑 (동굴 앞 바위 처마)
	if math.abs(x - 130) < 27 + r and z < -99 + r and z > -160 then
		return true
	end
	local s = JungleLayout.STAIR
	if math.abs(x) < s.width / 2 + 3 + r and z < s.z0 + 3 + r and z > s.z1 - 3 - r then
		return true
	end
	for _, item in ROUND do
		if near(x, z, item.center, item.radius + r) then
			return true
		end
	end
	for _, wall in JungleLayout.POTTERY_WALLS do
		local c, k = math.cos(wall.yaw) * wall.length / 2, math.sin(wall.yaw) * wall.length / 2
		local w = wall.center
		if TerrainShape.segmentDistance(x, z, w.X - c, w.Z + k, w.X + c, w.Z - k) < 1.8 + r then
			return true
		end
	end
	for _, b in JungleLayout.BRIDGES do
		local dx, dz = x - b.center.X, z - b.center.Z
		local along = dx * math.sin(b.yaw) + dz * math.cos(b.yaw)
		local across = dx * math.cos(b.yaw) - dz * math.sin(b.yaw)
		if math.abs(along) < b.length / 2 + r and math.abs(across) < b.width / 2 + 1 + r then
			return true
		end
	end
	return false
end
JungleLayout.inStructure = inStructure
JungleLayout.blocksDecor = inStructure

-- 밤에 켜지는 횃불 (길 옆)
function JungleLayout.lampSpots(): { Vector3 }
	return {
		v(9, 150),
		v(-9, 112),
		v(10, 67),
		v(-9, 28),
		v(9, 0),
		v(-48, 126),
		v(46, 130),
		v(-63, 42),
		v(66, 50),
		v(104, 6),
		v(90, -80),
		v(68, -72),
		v(-150, -30),
		v(-132, -84),
		v(-84, -90),
	}
end

local function isBlockedBase(x: number, z: number): boolean
	if riverDistance(x, z) < 6 or not isDry(x, z) then
		return true
	end
	if pathDistance(x, z) < 4.5 then
		return true
	end
	if z > 150 and math.abs(x) < 40 then
		return true -- 출발선
	end
	if inStructure(x, z, 4) then
		return true
	end
	for _, lamp in JungleLayout.lampSpots() do
		if near(x, z, lamp, 5) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 장식 나무: 비탈까지 덮는 밀림 (고정)
---------------------------------------------------------------------------
export type JungleTree = { position: Vector3, scale: number, inside: boolean, kind: string }
local sceneryCache: { JungleTree }? = nil
JungleLayout.TREE_COUNT = 112
function JungleLayout.sceneryTrees(): { JungleTree }
	if sceneryCache then
		return sceneryCache
	end
	local rng = TerrainShape.rng(JungleLayout.SEED * 31 + 7)
	local list: { JungleTree } = {}
	local edge = JungleLayout.HALF_SIZE - 8
	local tries = 0
	while #list < JungleLayout.TREE_COUNT and tries < 4000 do
		tries += 1
		local at = v(rng.range(-edge, edge), rng.range(-edge, edge))
		local kind = if rng.next() < 0.3 then "Palm" else "Tree"
		local scale = if kind == "Palm" then rng.range(1.1, 1.6) else rng.range(1.25, 1.9)
		local ok = not isBlockedBase(at.X, at.Z) and TerrainShape.slope(JungleLayout.groundHeight, at.X, at.Z) < 1.3
		for _, other in list do
			if ok and (other.position - at).Magnitude < 13.5 then
				ok = false
			end
		end
		if ok then
			table.insert(list, { position = at, scale = scale, inside = true, kind = kind })
		end
	end
	-- 맵을 두른 산의 숲
	local half = JungleLayout.HALF_SIZE
	for _, offset in { 14, 36 } do
		local d = -half - offset
		while d <= half + offset do
			for _, at in { v(-half - offset, d), v(half + offset, d), v(d, half + offset), v(d, -half - offset) } do
				local x, z = at.X + rng.range(-5, 5), at.Z + rng.range(-5, 5)
				table.insert(list, { position = v(x, z), scale = rng.range(1.3, 1.9), inside = false, kind = "Tree" })
			end
			d += 22
		end
	end
	sceneryCache = list
	return list
end

function JungleLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = JungleLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	if isBlockedBase(x, z) or JungleLayout.groundHeight(x, z) > JungleLayout.MAX_NOTE_GROUND then
		return true
	end
	-- 상자가 비탈에 떠 보이지 않게, 옆에 서는 자리까지 완만한 곳만
	for _, o in { v(0, 0), v(3, 0), v(-3, 0), v(0, 3), v(0, -3) } do
		if TerrainShape.slope(JungleLayout.groundHeight, x + o.X, z + o.Z) > 0.42 then
			return true
		end
	end
	for _, t in JungleLayout.sceneryTrees() do
		if t.inside and near(x, z, t.position, 7) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (4.7절). 로컬 좌표
---------------------------------------------------------------------------
JungleLayout.NPCS = {
	{ id = "JR_Explorer1", role = "Explorer", position = v(99, 125), lookAt = v(112, 131) },
	{ id = "JR_Explorer2", role = "Explorer", position = v(90, -66), lookAt = v(125, -85) },
	{ id = "JR_Scholar1", role = "Archaeologist", position = v(-27, -78), lookAt = v(-10, -66) },
	{ id = "JR_Scholar2", role = "Archaeologist", position = v(-127, -98), lookAt = v(-138, -96) },
	{ id = "JR_Teacher", role = "Teacher", position = v(-13, 104), lookAt = v(0, 120) },
	{ id = "JR_Kid", role = "Kid", position = v(12, 28), lookAt = v(17, 40) },
	{ id = "JR_Mom", role = "Mom", position = v(-114, 118), lookAt = v(-125, 128) },
	{ id = "JR_Dad", role = "Dad", position = v(-136, 27), lookAt = v(-145, 18) },
}

---------------------------------------------------------------------------
-- 소품
---------------------------------------------------------------------------
JungleLayout.PROP_KINDS = {
	"Tree",
	"Palm",
	"Palm",
	"Bush",
	"Bush",
	"Bush",
	"Rock",
	"Rock",
	"RuinJar",
	"RuinJar",
	"RuinJar",
	"RuinChest",
	"RuinChest",
	"MiniIdol",
	"MiniIdol",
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

JungleLayout.PROP_SPOTS = {
	Tree = {
		{
			pose = "Branch",
			offset = Vector3.new(1.6, 5.05, 0),
			approach = Vector3.new(2.8, 0, 1.4),
			spot = "TreeBranch",
		},
		{ pose = "Ground", offset = Vector3.new(-2.2, 0, 0.4), spot = "Tree" },
	},
	Palm = {
		{ pose = "Ground", offset = Vector3.new(-1.8, 0, 0.8), spot = "Palm" },
	},
	-- 뒤져 보는 소품 (4.10절)
	Bush = { searchSpot(Vector3.new(0, 2.7, 0), Vector3.new(3.2, 0, 1.6), "BushIn", true) },
	Rock = { searchSpot(Vector3.new(0, 2.6, 0.6), Vector3.new(3.6, 0, 1.2), "RockUnder", true) },
	RuinJar = { searchSpot(Vector3.new(0, 3.3, 0), Vector3.new(0, 0, -3), "JarIn") },
	RuinChest = { searchSpot(Vector3.new(0, 2.6, 0), Vector3.new(0, 0, -3), "ChestIn") },
	MiniIdol = { searchSpot(Vector3.new(0, 4.2, 0), Vector3.new(0, 0, -3), "IdolIn") },
}

-- 앞면(-Z)이 보는 쪽 → 도는 각도
local FACE_YAW = { N = 0, S = math.pi, E = -math.pi / 2, W = math.pi / 2 }

-- 방마다 배치별로 자리를 바꿔 뒤져 볼 소품을 놓는다 (SpawnPlan.layout이 부른다). position.Y = 바닥 높이
function JungleLayout.indoorProps(rng)
	local list = {}
	for _, room in JungleLayout.ROOMS do
		local c, y = room.center, room.floor
		local low = Vector3.new(c.X - room.half.X, y - 1, c.Z - room.half.Z)
		local high = Vector3.new(c.X + room.half.X, y + room.height, c.Z + room.half.Z)
		local slots = table.clone(room.slots)
		for k = 1, room.pick do
			local slot = table.remove(slots, rng.int(1, #slots)) :: any
			table.insert(list, {
				kind = room.kinds[(k - 1) % #room.kinds + 1],
				position = Vector3.new(c.X + slot.at.X, y, c.Z + slot.at.Z),
				yaw = FACE_YAW[slot.face],
				scale = rng.range(0.85, 1.2),
				zone = room.id,
				floor = 1,
				room = { min = low, max = high },
			})
		end
	end
	return list
end

-- 방 안의 눈에 보이는 쪽지 자리 (방 좌표)
JungleLayout.ROOM_NOTES = {
	Temple = { { v(-10, -8), "TempleHall" }, { v(16, 8), "TempleHall" }, { v(6.5, -14.5), "Altar" } },
	Treasury = { { v(6.5, -3), "GoldPile" }, { v(-6, 6), "GoldPile" }, { v(11, -7), "GoldPile" } },
	Cave = { { v(-6, -6), "CaveFloor" }, { v(5, 11), "CaveFloor" }, { v(9, -14.5), "CavePool" } },
}

---------------------------------------------------------------------------
-- 고정 구조 주변 보물 후보 지점
---------------------------------------------------------------------------
function JungleLayout.fixedPoints(add, onGround, _polar)
	local function addAt(zone: string?, x: number, z: number, spot: string?)
		if not isDry(x, z) or pathDistance(x, z) <= 1 or inStructure(x, z) then
			return
		end
		if riverDistance(x, z) < 2 or JungleLayout.groundHeight(x, z) > JungleLayout.MAX_NOTE_GROUND then
			return
		end
		if TerrainShape.slope(JungleLayout.groundHeight, x, z) < 0.6 then
			local at = onGround(x, z)
			add(zone or JungleLayout.nearestZone(at), at, spot)
		end
	end
	local function ringAround(zone: string?, c: Vector3, r: number, count: number, turn: number, spot: string)
		for k = 0, count - 1 do
			local a = math.rad(k * 360 / count + turn)
			addAt(zone, c.X + math.cos(a) * r, c.Z + math.sin(a) * r, spot)
		end
	end

	for _, room in JungleLayout.ROOMS do
		for _, note in JungleLayout.ROOM_NOTES[room.id] do
			local at = room.center + note[1]
			add(room.id, Vector3.new(at.X, room.floor + 0.12, at.Z), note[2], true)
		end
	end

	-- 대신전 바깥 벽 밑과 앞마당
	for _, o in { v(-14, 23.5), v(14, 23.5), v(-31, -8), v(31, -8), v(-31, 14), v(31, 14), v(-12, -24), v(12, -24) } do
		addAt("Temple", o.X, -120 + o.Z, "RuinWall")
	end
	-- 보물 창고 앞마당
	for _, o in { v(-14, 21.5), v(14, 21.5), v(25.5, -4), v(-22, 30) } do
		addAt("Treasury", -140 + o.X, -128 + o.Z, "RuinWall")
	end
	-- 무너진 기둥
	for i, c in JungleLayout.COLUMNS do
		ringAround(nil, c.position, 4.6, 2, i * 53, "Column")
	end
	-- 석상과 계단 옆 큰 얼굴
	for i, idol in JungleLayout.IDOLS do
		ringAround("Idols", idol.position, 6, 3, i * 40, "Idol")
	end
	for i, c in JungleLayout.GUARDIANS do
		ringAround("Idols", c, 8, 3, i * 70, "Guardian")
	end
	-- 폭포 못, 강가, 수로
	ringAround("Falls", JungleLayout.BASIN.center, JungleLayout.BASIN.radius + 5, 10, 12, "Falls")
	ringAround("Aqueduct", JungleLayout.POND.center, JungleLayout.POND.radius + 5, 12, 8, "Lake")
	for _, x in JungleLayout.AQUEDUCT.pillars do
		for _, side in { -1, 1 } do
			addAt("Aqueduct", x - 2, JungleLayout.AQUEDUCT.z + side * 7.5, "ArchPillar")
		end
	end
	for _, b in JungleLayout.BRIDGES do
		for _, side in { -1, 1 } do
			for _, across in { -1, 1 } do
				local s, c = math.sin(b.yaw), math.cos(b.yaw)
				local along, off = side * (b.length / 2 - 1), across * (b.width / 2 + 4)
				addAt(nil, b.center.X + s * along + c * off, b.center.Z + c * along - s * off, "Bridge")
			end
		end
	end
	-- 항아리 마당
	ringAround("Pottery", JungleLayout.KILN, 7.5, 4, 25, "Kiln")
	for i, c in JungleLayout.BIG_JARS do
		ringAround("Pottery", c, 4.4, 2, i * 61, "BigJar")
	end
	for _, wall in JungleLayout.POTTERY_WALLS do
		local nx, nz = math.sin(wall.yaw), math.cos(wall.yaw)
		for _, side in { -1, 1 } do
			addAt("Pottery", wall.center.X + nx * side * 2.8, wall.center.Z + nz * side * 2.8, "RuinWall")
		end
	end
	-- 큰 나무 뿌리
	ringAround("GiantTree", JungleLayout.GIANT_TREE.center, 12.5, 9, 15, "Roots")
	-- 탐험대 캠프
	for i, tent in JungleLayout.TENTS do
		ringAround("ExpeditionCamp", tent.position, 7.5, 3, i * 50, "Tent")
	end
	ringAround("ExpeditionCamp", JungleLayout.CAMPFIRE, 6, 3, 80, "Campfire")
	ringAround("ExpeditionCamp", JungleLayout.CAMP_TABLE, 6.5, 2, 20, "CampTable")
	ringAround("ExpeditionCamp", JungleLayout.CANOE, 7, 3, 60, "Canoe")

	-- 횃불 아래
	for _, lamp in JungleLayout.lampSpots() do
		addAt(nil, lamp.X + 1.6, lamp.Z + 1.6, "Torch")
	end
	-- 장식 나무 밑동
	local n = 0
	for i, tree in JungleLayout.sceneryTrees() do
		if tree.inside and i % 3 == 1 and n < 14 then
			local a = math.rad(i * 67)
			local x, z = tree.position.X + math.cos(a) * 3.2, tree.position.Z + math.sin(a) * 3.2
			if not isBlockedBase(x, z) then
				addAt(nil, x, z, if tree.kind == "Palm" then "Palm" else "Tree")
				n += 1
			end
		end
	end
end

return JungleLayout
